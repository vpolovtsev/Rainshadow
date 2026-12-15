extends SceneTree
# [FICTIONAL] Samples use the same mesh choices and compressed maps as
# the game. Export fixtures only when asked for the optional GL check.
const Field=preload("res://code/terrain.gd")
const ROOT="res://.work/soil/"
const CENTER=Vector2(96.,-96.)
const EYE=Vector3(98.375,2.9,-99.875)
var failures=0
var export_gl=false
var views=[]

func expect(ok,label):
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures+=1

func terrain():
	var t=Field.new()
	t._bench.resize(4096)
	t._paving.resize(4096)
	t._gravel.resize(4096)
	t._contour=Image.create_empty(2048,2048,false,Image.FORMAT_RF)
	t._spoil=Image.create_from_data(Field.SPOIL_EDGE,Field.SPOIL_EDGE,false,Image.FORMAT_RG8,FileAccess.get_file_as_bytes(Field.DATA+"spoil.bin"))
	t._work_map=ImageTexture.create_from_image(t._stamp_table())
	t._patch=PlaneMesh.new()
	t._patch.subdivide_width=63
	t._patch.subdivide_depth=63
	return t

func patches(t,mode,eye):
	t.quality(mode)
	t._place_patches(eye)
	var smallest=INF
	var count=0
	var plan=[]
	var allowed=true
	for i in t._active:
		var shape=t._pool[i].transform
		var center=Vector2(shape.origin.x,shape.origin.z)
		var size=shape.basis.x.x
		smallest=minf(size,smallest)
		if size<Field.MIN_TILE[mode]:
			count+=1
			var ix=floorf(center.x/Field.MIN_TILE[mode])+.5
			var iz=floorf(center.y/Field.MIN_TILE[mode])+.5
			var at=Vector2(ix,iz)*Field.MIN_TILE[mode]
			if size!=.5*Field.MIN_TILE[mode] or not t._bank_tile(at.x,at.y,size): allowed=false
		if export_gl and center.distance_to(CENTER)<20.+size*.72:
			plan.append([center.x,center.y,size])
	if export_gl:
		views.append({mode=mode,eye=[eye.x,eye.y,eye.z],tiles=plan,density=t._density})
	return {edge=smallest,count=count,allowed=allowed,total=t._active}

func stash(t):
	var ok=DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ROOT))==OK
	if not ok: return false
	var table=t._stamp_table()
	var output=FileAccess.open(ROOT+"edits.raw",FileAccess.WRITE)
	if not output: return false
	output.store_buffer(table.get_data())
	output.close()
	var test=PackedFloat32Array()
	for i in 161:
		for j in 161:
			var p=CENTER+Vector2(i-80,j-80)*.08203125
			test.append(p.x)
			test.append(p.y)
			test.append(t.height(p))
			test.append(t._clods(p))
	output=FileAccess.open(ROOT+"shape.raw",FileAccess.WRITE)
	output.store_buffer(test.to_byte_array())
	output.close()
	output=FileAccess.open(ROOT+"plan.json",FileAccess.WRITE)
	output.store_string(JSON.stringify({views=views,center=[CENTER.x,CENTER.y]}))
	output.close()
	return true

# [FICTIONAL] Decode the GPU material library for the optional software
# renderer. These assets are separate from the positional comparison.
func materials():
	var read=FileAccess.open(Field.DATA+"surfaces.bin",FileAccess.READ)
	var n=read.get_length()/(Field.LAYERS*2)
	for i in (Field.LAYERS*2+1):
		var side=1024 if i<Field.LAYERS*2 else 2048
		var name=(("photos" if i%2==0 else "detail")+str(i/2)) if side==1024 else "weathering"
		var bytes=read.get_buffer(n) if side==1024 else FileAccess.get_file_as_bytes(Field.DATA+"weathering.bin")
		var layer=Image.create_from_data(side,side,true,Image.FORMAT_BPTC_RGBA,bytes)
		if layer.decompress()!=OK: return false
		layer.clear_mipmaps()
		layer.convert(Image.FORMAT_RGBA8)
		var file=FileAccess.open(ROOT+name+".rgba",FileAccess.WRITE)
		if not file: return false
		file.store_buffer(layer.get_data())
		file.close()
	var plane=PlaneMesh.new()
	plane.size=Vector2.ONE
	plane.subdivide_width=63
	plane.subdivide_depth=63
	var arrays=plane.get_mesh_arrays()
	for pair in [["positions",Mesh.ARRAY_VERTEX],["indices",Mesh.ARRAY_INDEX]]:
		var file=FileAccess.open(ROOT+pair[0]+".raw",FileAccess.WRITE)
		if not file: return false
		file.store_buffer(arrays[pair[1]].to_byte_array())
		file.close()
	return true

# [FICTIONAL] The headless driver cannot read a MultiMesh back. Record
# exactly what the renderer receives for each physical clod.
class Loose extends "res://code/atmos/fragments.gd":
	var pieces=[]
	var moved=[]
	func _put(mm:MultiMesh,i:int,pose:Transform3D,color:Color,trajectory:Color):
		pieces.append([pose,color,trajectory])
		super._put(mm,i,pose,color,trajectory)
	func _kick(mm:MultiMesh,i:int,pose:Transform3D,cue:Color):
		moved.append(i)
		super._kick(mm,i,pose,cue)

func _piece_mesh(mesh:Mesh,key:String):
	var arrays=mesh.surface_get_arrays(0)
	var pos=arrays[Mesh.ARRAY_VERTEX]
	var nor=arrays[Mesh.ARRAY_NORMAL]
	var tags=arrays[Mesh.ARRAY_TEX_UV2]
	var uv=arrays[Mesh.ARRAY_TEX_UV]
	var index=arrays[Mesh.ARRAY_INDEX]
	var data=PackedFloat32Array()
	for i in pos.size():
		var v=pos[i]
		var n=nor[i]
		var a=uv[i]
		var b=tags[i] if tags else Vector2.ZERO
		data.append_array(PackedFloat32Array([v.x,v.y,v.z,n.x,n.y,n.z,a.x,a.y,b.x,b.y]))
	var file=FileAccess.open(ROOT+key+".raw",FileAccess.WRITE)
	file.store_buffer(data.to_byte_array())
	file.close()
	file=FileAccess.open(ROOT+key+"-faces.raw",FileAccess.WRITE)
	file.store_buffer(index.to_byte_array())
	file.close()

func _piece_copies(items,keys,center,key):
	var data=PackedFloat32Array()
	for i in keys:
		var pose=items[i][0]
		var t:Vector3=center+pose.origin
		for c in [pose.basis.x,pose.basis.y,pose.basis.z,t]:
			data.append_array(PackedFloat32Array([c.x,c.y,c.z,1. if c==t else 0.]))
		for c in [items[i][1],items[i][2]]:
			data.append_array(PackedFloat32Array([c.r,c.g,c.b,c.a]))
	var file=FileAccess.open(ROOT+key+"-draw.raw",FileAccess.WRITE)
	file.store_buffer(data.to_byte_array())
	file.close()

func inspect_ledges(t,scatter,batch):
	var enough=batch.has("shelves") and batch.shelves.spots.size()>3
	expect(enough,"broken field exposes multiple undercuts on the lip")
	if not enough: return
	var tears=batch.shelves
	var mm=tears.layer.multimesh
	var correct=mm.instance_count==tears.spots.size() and mm.mesh==scatter.ledges.mesh()
	for spot in tears.spots:
		var xform=scatter.ledges._seat(t,batch.node.position,spot)
		correct=correct and spot.active and xform!=null and xform.is_finite() and xform.basis.determinant()>0.
		correct=correct and t.height(spot.at)>.073+t.height(spot.at+spot.front*spot.depth*.218)-.00001
		correct=correct and t.soft_ground(spot.at)>.78
	var layers={}
	var data=mm.mesh.surface_get_arrays(0)
	for tag in data[Mesh.ARRAY_TEX_UV2]: layers[roundi(tag.x)]=true
	for v in data[Mesh.ARRAY_VERTEX]: correct=correct and v.is_finite()
	expect(correct and layers.size()==4,"%d supported shelves with earth, forked roots, grass and grit"%tears.spots.size())
	# Re-cut only the first anchor in a scratch copy of the terrain.
	var sandbox=Field.new()
	sandbox.study_from(t)
	var cut=tears.spots[0].at
	sandbox.stamp(cut,1.44,.72)
	scatter.ledges.update(sandbox,batch,cut,1.44)
	var held=0
	for spot in tears.spots:
		if spot.active: held+=1
	scatter.ledges.update(t,batch,cut,1.44)
	expect(not tears.spots[0].active and held>0,"a fresh opening removes unsupported turf without dislodging the whole bank")
	sandbox.free()

func turf(t):
	var scatter=Loose.new()
	t._surface=ShaderMaterial.new()
	t._surface.shader=Field.Surface
	scatter.setup(t)
	scatter.scatter(CENTER,4.,"earth",.0,2)
	var full=scatter.patches.back()
	inspect_ledges(t,scatter,full)
	var count=0
	var paired=false
	var seeded=false
	if full.has("turf"):
		var clumps=full.turf
		count=clumps.slots.size()
		var layer=clumps.layer
		var geometry=layer.multimesh.mesh
		paired=layer.get_parent()==full.node and layer.multimesh.instance_count==count
		paired=paired and layer.get_instance_shader_parameter(&"born")==full.node.get_instance_shader_parameter(&"born")
		var tags=geometry.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
		var exists={}
		for tag in tags: exists[roundi(tag.x)]=true
		paired=paired and exists.has(1) and exists.has(2) and exists.has(3) and exists.has(4)
		seeded=true
		for i in clumps.slots:
			var pos=full.offsets[i]
			seeded=seeded and t.soft_ground(CENTER+Vector2(pos.x,pos.z))>.79
			seeded=seeded and absf(scatter.pieces[i][1].a-fposmod(i*.618034,1.))<.00001
		var viewer=preload("res://code/earth_study.gd").new()
		viewer.center=CENTER
		viewer.source=terrain()
		viewer.field=t
		viewer.mode=1
		viewer._find_soil(full,4.)
		expect(viewer.soil_index>=0 and viewer.roots and clumps.slots.has(viewer.soil_index),"the close lens chooses a rooted piece on open terrain")
		if export_gl:
			var pos=viewer.soil_target
			var focus=Vector3(pos.x,t.height(pos)+.065,pos.y)
			var eye=focus+Vector3(sin(viewer.soil_bearing)*cos(.286),sin(.286),cos(viewer.soil_bearing)*cos(.286))*1.92
			var file=FileAccess.open(ROOT+"focus.json",FileAccess.WRITE)
			t._surface=null
			patches(t,2,eye)
			file.store_string(JSON.stringify({spot=[focus.x,focus.y,focus.z],bearing=viewer.soil_bearing,view=views.pop_back(),pick=viewer.soil_index}))
			file.close()
		viewer.source.free()
		viewer.free()
		if export_gl:
			_piece_mesh(scatter.clump,"dirt")
			_piece_mesh(geometry,"grass")
			_piece_copies(scatter.pieces,range(scatter.pieces.size()),full.node.position,"dirt")
			_piece_copies(scatter.pieces,clumps.slots.keys(),full.node.position,"grass")
		var first=clumps.slots.keys()[0]
		var offset=full.offsets[first]
		var p=CENTER+Vector2(offset.x,offset.z)
		scatter.crumbs.sweep(scatter,p-Vector2(.68,0.),p+Vector2(.68,0.),.32,0.,3.)
		paired=paired and first in scatter.moved
		scatter.resettle(CENTER,8.)
		paired=paired and layer.multimesh.instance_count==count and full.offsets[first]!=offset
	expect(paired and seeded and count>0 and count<=19,"%d rooted clods with soil crumbs share the same flight seed, first contact and following hop"%count)
	# The bare fixture has no implicit roads. Install one asphalt length
	# and prove the sample switches from soft soil to continuous pavement.
	var street=Vector2(.0,96.)
	expect(t.soft_ground(street)>.95,"blank terrain carries no hidden central road")
	t._bin(Vector4(0.,67.,0.,125.),t._paving,20.)
	expect(t.soft_ground(street)==0.,"fixture road is paved")
	scatter.scatter(street,2.,"earth",.0,2)
	var clear=not scatter.patches.back().has("turf") and not scatter.patches.back().has("shelves")
	t._region=3
	scatter.scatter(CENTER,4.,"earth",.0,2)
	clear=clear and not scatter.patches.back().has("turf") and not scatter.patches.back().has("shelves")
	t._region=0
	scatter.scatter(CENTER,4.,"earth",.0,0)
	expect(clear and not scatter.patches.back().has("turf") and not scatter.patches.back().has("shelves"),"skip roots on asphalt, in the desert and on Fast")
	scatter.free()
	t._surface=null

func _initialize():
	export_gl="--swatches" in OS.get_cmdline_user_args()
	var t=terrain()
	var high=patches(t,1,EYE)
	var cine=patches(t,2,EYE)
	expect(high.edge==4. and cine.edge==2. and high.count==0 and cine.count==0,"intact High and Cinematic use the original quadtree")
	var study=Field.new()
	study.study_from(t)
	study.stamp(CENTER,4.,.9)
	study._publish_stamps()
	var near=patches(t,1,EYE)
	expect(near.edge==2. and near.count>0 and t._work.is_empty(),"temporary cut refines the host patches and preserves the match history")
	t._publish_stamps()
	study.free()
	var after=patches(t,1,EYE)
	expect(after.total==high.total and after.count==0 and t._preview_cells.is_empty(),"leaving a terrain study drops all temporary refinement")
	views.clear()
	t.stamp(CENTER,4.,.9)
	expect(not t._last.is_finite(),"stationary observer notices a new nearby cut")
	t._publish_stamps()
	var low=patches(t,0,EYE)
	near=patches(t,1,EYE)
	var close=patches(t,2,EYE)
	expect(low.edge==16. and low.count==0,"Fast skips the near split")
	expect(near.allowed and near.edge==2. and near.count>0 and near.count<=88,"High covers only local cuts at 3.125 cm (%d extra tiles)"%(near.total-high.total))
	expect(close.allowed and close.edge==1. and close.count>0 and close.count<=240,"Cinematic reaches 1.5625 cm near the bank (%d extra tiles)"%(close.total-cine.total))
	var away=patches(t,2,EYE+Vector3(23.,0.,0.))
	var up=patches(t,1,EYE+Vector3.UP*23.)
	expect(away.count==0 and up.count==0,"no extra grid on distant ground or a high pass")
	if export_gl: expect(stash(t),"optional checked terrain and quadtree snapshots")
	if "--materials" in OS.get_cmdline_user_args():
		expect(materials(),"decode scan layers, weathering and actual PlaneMesh topology")
	turf(t)
	var valid=true
	for i in 64: t.stamp(CENTER+Vector2.from_angle(TAU*i/64.)*3.81,.42,.054)
	for s in [2.,4.]:
		for x in range(-3,4):
			for y in range(-3,4):
				var a=CENTER+Vector2(x+.5,y+.5)*s
				var required=a.distance_to(CENTER)<5.7
				if required: valid=valid and t._bank_tile(a.x,a.y,s*.5)
	expect(valid and t._subwork.size()>=4,"dense edits keep all occupied children across signed tile boundaries")
	t.free()
	print("END failures=",failures)
	quit(1 if failures else 0)
