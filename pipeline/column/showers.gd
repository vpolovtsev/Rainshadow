extends SceneTree
# [FICTIONAL] Bake the swept-time table losslessly. Keep the contact
# interval endpoints distinct even where a blade reverses at the edge.
const ROOT="res://.work/rain48/"
func _initialize():
	var image=Image.load_from_file(ROOT+"sweep.png")
	assert(image.get_size()==Vector2i(2304,1024))
	image.convert(Image.FORMAT_RGBA8)
	var status=ResourceSaver.save(image,"res://assets/units/column/rain.res",ResourceSaver.FLAG_COMPRESS)
	if status!=OK: push_error(error_string(status))
	quit(status)
