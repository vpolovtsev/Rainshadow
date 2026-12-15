extends SceneTree
# [FICTIONAL] Immutable paint surfaces for the Sandbox cursor. Store the
# exact coordinates from the original mesh before any close panel swap.
const Factory=preload("res://code/column.gd")
const PATH="res://assets/units/column/shaped/paint.bin"

func _initialize():
	var file=FileAccess.open(PATH,FileAccess.WRITE)
	file.store_buffer("[FICTIONAL] Paint surfaces V1\n".to_utf8_buffer())
	file.seek(64)
	for _index in 160:
		for _value in 3: file.store_32(0)
	var fleet=Factory.new()
	for series in [2,3,9,13,14,15]:
		for side in 4:
			var key=series*10+side
			var mesh=fleet._mesh("body%d"%key)
			var faces=mesh.generate_triangle_mesh().get_faces()
			var original=faces.to_byte_array()
			var block=original.compress(FileAccess.COMPRESSION_ZSTD)
			var offset=file.get_position()
			file.seek(64+12*key)
			file.store_32(offset)
			file.store_32(block.size())
			file.store_32(original.size())
			file.seek(offset)
			file.store_buffer(block)
			print(key,"    ",faces.size()/3," faces    ",block.size()," bytes")
	print("Archive ",file.get_length()," bytes")
	file.close()
	quit()
