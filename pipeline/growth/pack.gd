extends SceneTree
# [FICTIONAL] Procedural world, surface response and animation use authored game values.

# Run in the private smoke project next to the meadow output. No import sidecars.
func _initialize():
	var source = ProjectSettings.globalize_path("res://").path_join("../meadow")
	var dest = "res://assets/vegetation/"
	var library = MeshLibrary.new()
	for file in DirAccess.get_files_at(source):
		if file.get_extension() == "bin":
			var f = FileAccess.open(source.path_join(file), FileAccess.READ)
			var nv = f.get_32()
			var ni = f.get_32()
			var data = []
			data.resize(Mesh.ARRAY_MAX)
			data[Mesh.ARRAY_VERTEX] = f.get_buffer(12 * nv).to_vector3_array()
			data[Mesh.ARRAY_NORMAL] = f.get_buffer(12 * nv).to_vector3_array()
			data[Mesh.ARRAY_TEX_UV] = f.get_buffer(8 * nv).to_vector2_array()
			data[Mesh.ARRAY_TEX_UV2] = f.get_buffer(8 * nv).to_vector2_array()
			var sky = f.get_buffer(nv)
			var colors = PackedColorArray()
			colors.resize(nv)
			for i in nv:
				var shade = sky[i] / 255.
				colors[i] = Color(shade,shade,shade)
			data[Mesh.ARRAY_COLOR] = colors
			data[Mesh.ARRAY_INDEX] = f.get_buffer(4 * ni).to_int32_array()
			var mesh = ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
			if data[Mesh.ARRAY_TEX_UV2][0].x >= 0:
				var st = SurfaceTool.new()
				st.create_from(mesh, 0)
				st.generate_tangents()
				mesh = st.commit()
			var index = library.get_last_unused_item_id()
			library.create_item(index)
			library.set_item_name(index,file.get_basename())
			library.set_item_mesh(index,mesh)
	var saved = ResourceSaver.save(library,dest + "herbarium.res",ResourceSaver.FLAG_COMPRESS)
	if saved != OK:
		push_error(error_string(saved))
		quit(1)
		return
	for key in ["canopy", "groves", "micro"]:
		var image = Image.load_from_file(source.path_join(key + ".png"))
		image.generate_mipmaps()
		var err = image.compress(Image.COMPRESS_BPTC)
		if err != OK:
			push_error(error_string(err))
			quit(1)
			return
		var status = ResourceSaver.save(image, dest + key + ".res")
		if status != OK:
			push_error(error_string(status))
			quit(1)
			return
		print("Packed ", key, " -> ", image.get_data_size())
	quit()
