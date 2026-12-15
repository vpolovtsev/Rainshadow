extends SceneTree
# [FICTIONAL] Offline review of the indexed trees and brush actually drawn by the field.
const DEST="res://.work/wood47/"
const Scans=preload("res://code/growth/scans.gd")
const GRASS=["turf","blades","bent","fern_far","nettle_far","daisy_far","pasture","spike","flint"]
func _initialize():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DEST))
	for tree in ["fir","spruce","alder","lime","oak","hedge","stone"]+GRASS:
		for tier in ["","_wood","_far"]:
			if tree in GRASS and tier!="": continue
			if tree=="stone" and tier=="_wood": continue
			var key=tree+tier
			var mesh=Scans.mesh(key)
			var a=mesh.surface_get_arrays(0)
			var f=FileAccess.open(DEST+key+".bin",FileAccess.WRITE)
			f.store_32(a[Mesh.ARRAY_VERTEX].size())
			f.store_32(a[Mesh.ARRAY_INDEX].size())
			for field in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_COLOR, Mesh.ARRAY_INDEX]:
				if a[field]==null and field==Mesh.ARRAY_COLOR:
					var white=PackedColorArray()
					white.resize(a[Mesh.ARRAY_VERTEX].size())
					white.fill(Color.WHITE)
					f.store_buffer(white.to_byte_array())
				else: f.store_buffer(a[field].to_byte_array())
			f.close()
			print(key, " verts ",a[Mesh.ARRAY_VERTEX].size(), " tris ",a[Mesh.ARRAY_INDEX].size()/3," ",mesh.get_aabb())
	for key in ["canopy","micro","groves"]:
		var image=load("res://assets/vegetation/"+key+".res").duplicate()
		if image.is_compressed(): image.decompress()
		image.clear_mipmaps()
		image.convert(Image.FORMAT_RGBA8)
		assert(image.save_png(DEST+key+".png")==OK)
	quit()
