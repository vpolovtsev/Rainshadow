extends RefCounted
# [FICTIONAL] Periodic fibres and open glove patterns. Channels are linear
# height slopes, diffuse variation and roughness. Keep the mips linear too.
static var _patterns={}

static func pattern(name:String) -> Texture2D:
	var width=512 if name=="twill" else 1024
	return linear_field("res://assets/units/people/"+name+".bin",width,width)

static func linear_field(path:String,width:int,height:int,format=Image.FORMAT_RGBA8) -> Texture2D:
	if not _patterns.has(path):
		var bytes=FileAccess.get_file_as_bytes(path)
		var image=Image.create_from_data(width,height,false,format,bytes)
		image.generate_mipmaps()
		_patterns[path]=ImageTexture.create_from_image(image)
	return _patterns[path]
