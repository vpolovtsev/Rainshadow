extends SceneTree
# [FICTIONAL] Export actual cells and fragments to the offline studio.
# Positions are world coordinates, time is seconds of the study clock.
const Glass=preload("res://code/hamlet/glass.gd")
const WORK="res://.work/cards/glass/"
var shards=Glass.new()

func _initialize(): call_deferred("make")
func height(_p): return .0

func _vec(v): return [v.x,v.y,v.z]

func dump(index:int,eye:Vector3):
	var key="station%d"%index
	var node=MeshInstance3D.new()
	node.mesh=load("res://assets/structures/"+key+".res")
	root.add_child(node)
	var rows=[]
	var house=Glass.address(node.global_position)
	for frame in shards.frames[key]:
		var tag=frame.tag
		var pose=frame.pose
		for y in (2 if tag.y else tag.w%16):
			for x in (tag.z if tag.y==0 or y==0 else tag.w%16):
				var seed_id=Glass.pane_seed(house,tag.x,y,x)
				var box=Glass.cell(tag,y,x)
				var origin=pose*Vector3(box.position.x,box.position.y,.0)
				rows.append({id=tag.x,seed=seed_id,sheet=Glass.sheet(seed_id),at=_vec(origin),
					u=_vec(pose.basis.x*box.size.x),v=_vec(pose.basis.y*box.size.y),normal=_vec(pose.basis.z),
					rect=[box.position.x,box.position.y,box.size.x,box.size.y]})
	var record=FileAccess.open(WORK+key+".json",FileAccess.WRITE)
	record.store_string(JSON.stringify(rows))
	record.close()
	var count=0
	var triangles=0
	var buffer=FileAccess.open(WORK+key+".bin",FileAccess.WRITE)
	for i in range(1,Glass.STEPS+1):
		var batch=shards.gather(node,self,key,float(i-1)/Glass.STEPS,float(i)/Glass.STEPS,1.,eye)
		if batch.count==0: continue
		count+=batch.count
		triangles+=batch.verts.size()/3
		for j in batch.verts.size():
			var fields=PackedFloat32Array([float(i)/Glass.STEPS])
			fields.append_array(_vec(batch.verts[j]))
			fields.append_array(_vec(batch.normals[j]))
			fields.append_array([batch.uvs[j].x,batch.uvs[j].y,batch.offsets[j].x,batch.offsets[j].y])
			fields.append_array(batch.pivot.slice(4*j,4*j+4))
			fields.append_array(batch.motion.slice(4*j,4*j+4))
			assert(fields.size()==19)
			buffer.store_buffer(fields.to_byte_array())
	buffer.close()
	print(key," ",rows.size()," lights and ",count," loose chips from ",triangles," triangles")
	node.free()

func make():
	shards.prepare()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(WORK))
	dump(0,Vector3(-3.,2.,-15.))
	dump(2,Vector3(-14.,3.,1.))
	quit()
