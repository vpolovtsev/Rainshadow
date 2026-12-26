extends SceneTree
# [FICTIONAL] Run with headless --script after --import. Keep the skin,
# portraits, material masks and pack stitching when the camera pulls back.
const JOB="res://pipeline/groundfall/repose.mjs"
const FILE="res://.work/repose.bin"
const DEST="res://assets/units/people/repose%d.res"


func compact(data:Array,indices:PackedInt32Array):
	var used=PackedInt32Array()
	var table=PackedInt32Array()
	table.resize(data[0].size())
	table.fill(-1)
	for i in indices.size():
		var j=indices[i]
		if table[j]<0:
			table[j]=used.size()
			used.append(j)
		indices[i]=table[j]
	var result=[]
	result.resize(Mesh.ARRAY_MAX)
	for k in Mesh.ARRAY_INDEX:
		if data[k]==null: continue
		var width=data[k].size()/data[0].size()
		var layer=data[k].slice(0,0)
		layer.resize(width*used.size())
		for i in used.size():
			if width==1: layer[i]=data[k][used[i]]
			else:
				for j in width: layer[i*width+j]=data[k][used[i]*width+j]
		result[k]=layer
	result[Mesh.ARRAY_INDEX]=indices
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,result,[],{},
		Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return mesh


func reduce(source:ArrayMesh,pack:bool):
	var arrays=source.surface_get_arrays(0)
	var stream=FileAccess.open(FILE,FileAccess.WRITE)
	stream.store_32(arrays[Mesh.ARRAY_VERTEX].size())
	stream.store_32(int(pack))
	for k in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2,Mesh.ARRAY_CUSTOM0,Mesh.ARRAY_INDEX]:
		stream.store_buffer(arrays[k].to_byte_array())
	stream.close()
	var log=[]
	if OS.execute("node",[ProjectSettings.globalize_path(JOB),ProjectSettings.globalize_path(FILE)],log,true)!=0:
		push_error(str(log))
		return []
	var levels=[]
	for i in range(1,3):
		var indices=FileAccess.get_file_as_bytes(FILE+str(i)).to_int32_array()
		levels.append(compact(arrays,indices))
	return levels


func _initialize():
	for faction in 4:
		var group=load("res://assets/units/people/crew_%d.glb"%faction).instantiate()
		var result=Resource.new()
		for node in group.find_children("*","MeshInstance3D",true,false):
			if node.name==&"Shades": continue
			var meshes=reduce(node.mesh,node.name!=&"Walker")
			if meshes.is_empty():
				group.free()
				quit(1)
				return
			result.set_meta(node.name,meshes)
			print(faction," ",node.name," verts ",node.mesh.surface_get_array_len(0)," -> ",
				meshes[0].surface_get_array_len(0)," / ",meshes[1].surface_get_array_len(0))
		group.free()
		if ResourceSaver.save(result,DEST%faction,ResourceSaver.FLAG_COMPRESS)!=OK:
			quit(1)
			return
	quit()
