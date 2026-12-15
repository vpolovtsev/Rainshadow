extends RefCounted
# [FICTIONAL] One set of GPU textures serves both field vegetation and
# garden boundaries. The source images and credits stay in reference/growth.
const LIBRARY=preload("res://assets/vegetation/herbarium.res")
static var maps={}

static func bind(material:ShaderMaterial,trees:bool=false):
	if maps.is_empty():
		maps={
			canopy=ImageTexture.create_from_image(preload("res://assets/vegetation/canopy.res")),
			groves=ImageTexture.create_from_image(preload("res://assets/vegetation/groves.res")),
			rind=ImageTexture.create_from_image(preload("res://assets/vegetation/rind.res")),
			micro=ImageTexture.create_from_image(preload("res://assets/vegetation/micro.res"))
		}
	for key in maps:
		if key!="rind" or trees:
			material.set_shader_parameter(key,maps[key])

static func mesh(name:String) -> Mesh:
	if name=="blades": return preload("res://code/growth/blades.gd").mesh()
	return LIBRARY.get_item_mesh(LIBRARY.find_item_by_name(name))

