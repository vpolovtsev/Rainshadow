extends SceneTree
# [FICTIONAL] Store just the split bases and the two torn faces.
# The far and near crowns continue to use the same herbarium as the field.
const WORK="res://.work/wood47/"
const TARGET="res://assets/vegetation/heartwood.res"
func _initialize():
	var bark=Image.load_from_file(WORK+"bark_source.png")
	assert(bark.get_width()==1024)
	bark.generate_mipmaps()
	assert(bark.compress(Image.COMPRESS_BPTC)==OK)
	var result_map=ResourceSaver.save(bark,"res://assets/vegetation/rind.res")
	assert(result_map==OK)
	assert(bark.decompress()==OK)
	bark.clear_mipmaps()
	assert(bark.save_png(WORK+"rind.png")==OK)
	var library=MeshLibrary.new()
	library.set_meta(&"stone",FileAccess.get_file_as_bytes(WORK+"stone_beam.bin").to_vector3_array())
	for species in ["fir","spruce","lime","alder","oak"]:
		var points=FileAccess.get_file_as_bytes(WORK+species+"_beam.bin").to_vector3_array()
		assert(points.size()>8)
		library.set_meta(species,points)
		for end in ["heel","cap","heel_mid","cap_mid"]:
			var key=species+"_"+end
			var f=FileAccess.open(WORK+key+".bin",FileAccess.READ)
			var count=f.get_32()
			var n=f.get_32()
			var a=[]
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX]=f.get_buffer(count*12).to_vector3_array()
			a[Mesh.ARRAY_NORMAL]=f.get_buffer(count*12).to_vector3_array()
			a[Mesh.ARRAY_TEX_UV]=f.get_buffer(count*8).to_vector2_array()
			a[Mesh.ARRAY_TEX_UV2]=f.get_buffer(count*8).to_vector2_array()
			a[Mesh.ARRAY_COLOR]=f.get_buffer(count*16).to_color_array()
			a[Mesh.ARRAY_INDEX]=f.get_buffer(n*4).to_int32_array()
			assert(f.get_position()==f.get_length())
			f.close()
			var base=ArrayMesh.new()
			base.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
			var st=SurfaceTool.new()
			st.create_from(base,0)
			st.generate_tangents()
			var mesh=st.commit()
			assert(mesh.surface_get_array_index_len(0)==n)
			var id=library.get_last_unused_item_id()
			library.create_item(id)
			library.set_item_name(id,key)
			library.set_item_mesh(id,mesh)
			print(key," faces ",n/3," verts ",mesh.surface_get_array_len(0))
	var result=ResourceSaver.save(library,TARGET,ResourceSaver.FLAG_COMPRESS)
	if result!=OK: push_error(error_string(result))
	quit(result)
