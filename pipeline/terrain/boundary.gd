extends SceneTree
# [FICTIONAL] Collect the visible F4 boundary and its rigid poses. The
# offline camera uses the intact and cut ground grids from section.gd.
const Field=preload("res://code/terrain.gd")
const Cover=preload("res://code/hamlet/cover_study.gd")
const Match=preload("res://code/match.gd")
const Book=preload("res://code/book.gd")
const Chips=preload("res://code/atmos/fragments.gd")
const Scans=preload("res://code/growth/scans.gd")
const OUT="res://.work/cards/cover/"
const FRAMES=84
const FIRST=27
var base=Vector3.ZERO

class Scatter extends Chips:
	var values=PackedFloat32Array()
	func _put(mm:MultiMesh,i:int,pose:Transform3D,c:Color,move:Color):
		for v in [pose.origin,pose.basis.x,pose.basis.y,pose.basis.z,Vector3(c.r,c.g,c.b),Vector3(move.r,move.g,move.b)]:
			values.append_array(PackedFloat32Array([v.x,v.y,v.z]))
		values.append(move.a)
		super._put(mm,i,pose,c,move)

func _initialize(): call_deferred("capture")

static func geometry(name:String,mesh:Mesh,folder:String=OUT):
	var data=mesh.surface_get_arrays(0)
	var file=FileAccess.open(folder+name+".mesh",FileAccess.WRITE)
	for k in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_INDEX,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2,Mesh.ARRAY_COLOR,Mesh.ARRAY_NORMAL]:
		if data[k]==null:
			file.store_32(0)
			continue
		var bytes=data[k].to_byte_array()
		file.store_32(bytes.size())
		file.store_buffer(bytes)
	file.close()

func _matrix(t:Transform3D,world=true):
	var loc=t.origin-base if world else t.origin
	var values=[]
	for v in [t.basis.x,t.basis.y,t.basis.z,loc]: values.append_array([v.x,v.y,v.z])
	return values

func record(node:MeshInstance3D,id:String,wall,mask,span=Vector2(0.,1.)):
	geometry(id,node.mesh)
	var trim=[]
	if wall.has("poses"):
		for item in wall.poses:
			if mask[item[0]] and item[3]>=span.x and item[3]<span.y: trim.append([_matrix(item[1],false),item[2].r])
	return {key=id,poses=[_matrix(node.transform)],trim=trim}

func scatter(chips,index:int):
	var batch=chips.patches.back()
	var id="scatter%d"%index
	geometry(id,batch.node.multimesh.mesh)
	FileAccess.open(OUT+id+".bin",FileAccess.WRITE).store_buffer(chips.values.to_byte_array())
	chips.values=PackedFloat32Array()
	return {key=id,pose=_matrix(batch.node.transform)}

func capture():
	Book.configure()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var sim=Match.new()
	sim.setup({faction=0,region=0,weather=1,light=1,seed=17091,players=2,ffa=false})
	var original=Field.new()
	root.add_child(original)
	original.setup(sim)
	var front=-sim.starts[0].normalized()
	var p=sim.starts[0]+front*37.+front.orthogonal()*13.
	base=Vector3(p.x,original.height(p),p.y)
	var atlas=preload("res://assets/vegetation/canopy.res").duplicate()
	if atlas.is_compressed(): assert(atlas.decompress()==OK)
	for entry in [["stone_far",9],["hedge",6]]:
		var name=entry[0]
		geometry(name,Scans.mesh(name))
		var section=atlas.get_region(Rect2i((entry[1]%4)*1024,(entry[1]/4)*1024,1024,1024))
		assert(section.save_png(OUT+name+".png")==OK)
	var data={steps=FRAMES,start=FIRST,studies=[]}
	for kind in 3:
		var field=Field.new()
		root.add_child(field)
		field.study_from(original)
		var scene=Cover.new()
		root.add_child(scene)
		scene.arrange(field,null,p,4.,.056,kind)
		var wall=scene.line
		var group={whole=record(wall.node,"whole%d"%kind,wall,wall.seen),pieces=[]}
		var chips=Scatter.new()
		root.add_child(chips)
		chips.setup(field)
		field.stamp(p,4.,.912)
		chips.scatter(p,4.,"earth",0.,2)
		if kind==0: data.earth=scatter(chips,3)
		else: chips.values=PackedFloat32Array()
		scene.break_line(p,4.,0.,false)
		group.rest=record(wall.node,"remain%d"%kind,wall,wall.seen)
		chips.scatter_deposit(scene.rubble[0],0.,2)
		group.bits=scatter(chips,kind)
		for item in scene.toppled.pieces:
			var subset=PackedByteArray()
			subset.resize(wall.seen.size())
			subset[item.bay]=1
			group.pieces.append(record(item.node,"loose%d-%02d-%02d"%[kind,item.bay,item.part],wall,subset,item.trim))
		for i in range(1,FRAMES-FIRST):
			scene.toppled.update(i/24.)
			for j in group.pieces.size():
				group.pieces[j].poses.append(_matrix(scene.toppled.pieces[j].node.transform))
		data.studies.append(group)
		print("Boundary ",kind,"  released ",group.pieces.size()," retained ",wall.seen.count(1))
		chips.free()
		scene.free()
		field.free()
	original.free()
	FileAccess.open(OUT+"poses.json",FileAccess.WRITE).store_string(JSON.stringify(data))
	quit()

