extends SceneTree
# [FICTIONAL] Fit the artists' gloves on a private, shared copy of the
# original body. Preserve the imported surface channels, skin and all LODs.
const ARC="res://assets/units/people/"
const KIT="res://assets/fieldwork/"
const LoadPose=preload("res://code/people/load.gd")

func _initialize():
	var args=OS.get_cmdline_user_args()
	var dir=args[0]
	for f in 4:
		var person=load(ARC+"crew_%d.glb"%f).instantiate()
		var mesh:ArrayMesh=person.find_child("Walker",true,false).mesh
		var data=mesh.surface_get_arrays(0)
		var src=dir.path_join("rig%d.bin"%f)
		if "--bake" in args:
			bake(f,dir,mesh,data)
		else:
			var skin=person.find_child("Walker",true,false).skin
			var bones=person.find_child("Skeleton3D",true,false)
			var file=FileAccess.open(src,FileAccess.WRITE)
			var indices:PackedInt32Array=data[Mesh.ARRAY_INDEX]
			file.store_32(data[0].size())
			file.store_32(indices.size())
			file.store_buffer(data[0].to_byte_array())
			file.store_buffer(data[1].to_byte_array())
			file.store_buffer(data[6].to_byte_array())
			file.store_buffer(indices.to_byte_array())
			for j in 2:
				var id=bones.find_bone(["LHand","RHand"][j])
				var bind=-1
				for i in skin.get_bind_count():
					if skin.get_bind_name(i)==bones.get_bone_name(id) or skin.get_bind_bone(i)==id: bind=i
				assert(bind>=0)
				var weights:PackedFloat32Array=data[Mesh.ARRAY_WEIGHTS]
				var influence=PackedFloat32Array()
				influence.resize(data[0].size())
				for i in influence.size():
					for k in 4:
						if data[Mesh.ARRAY_BONES][i*4+k]==bind: influence[i]+=weights[4*i+k]
				file.store_buffer(influence.to_byte_array())
				var v=LoadPose.ROLL[j]
				var pose=Transform3D(Basis(Quaternion(v.normalized(),v.length())),LoadPose.CUFF[j])
				var frame=pose*skin.get_bind_pose(bind)
				file.store_buffer(PackedVector3Array([frame.basis.x,frame.basis.y,frame.basis.z,frame.origin]).to_byte_array())
			file.close()
		person.free()
	quit()

func bake(f,dir,mesh,data):
	var patch=FileAccess.open(dir.path_join("glove%d.bin"%f),FileAccess.READ)
	var count=patch.get_32()
	assert(count==data[0].size())
	var positions=patch.get_buffer(12*count).to_vector3_array()
	var normals=patch.get_buffer(12*count).to_vector3_array()
	var tangents:PackedFloat32Array=data[Mesh.ARRAY_TANGENT]
	for i in count:
		if positions[i]==data[0][i]: continue
		var t=Vector3(tangents[i*4],tangents[i*4+1],tangents[i*4+2])
		var next=t.slide(normals[i]).normalized()
		for j in 3: tangents[i*4+j]=next[j]
	data[Mesh.ARRAY_VERTEX]=positions
	data[Mesh.ARRAY_NORMAL]=normals
	data[Mesh.ARRAY_TANGENT]=tangents
	var src=RenderingServer.mesh_get_surface(mesh.get_rid(),0)
	var lod={}
	for item in src.lods:
		var raw:PackedByteArray=item.index_data
		if count<65536:
			var faces=PackedInt32Array()
			faces.resize(raw.size()/2)
			for j in faces.size(): faces[j]=raw.decode_u16(j*2)
			lod[item.edge_length]=faces
		else: lod[item.edge_length]=raw.to_int32_array()
	var result=ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,[],lod,mesh.surface_get_format(0)&0x1ffffff)
	result.set_meta("steps",lod.size())
	result.set_meta("tailoring",patch.get_buffer(24).to_vector3_array())
	assert(patch.get_position()==patch.get_length())
	var err=ResourceSaver.save(result,KIT+"sleeves%d.res"%f,ResourceSaver.FLAG_COMPRESS)
	assert(err==OK)
	print(f," ",count," ",lod.size())
