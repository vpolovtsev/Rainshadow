extends RefCounted
# [FICTIONAL] Images in this library are linear fields shared by the sky,
# distant haze and moving shade. The two clocks have separate jobs. The
# calendar moves the sun and stars, while field time moves wet air.
const ROOT="res://assets/sky/"
const DATA={
	"air":[96,6144,Image.FORMAT_RGBAH,false],
	"shelves":[4096,1024,Image.FORMAT_RGBA8,true],
	"wisps":[4096,1024,Image.FORMAT_R8,true],
	"luna":[2048,1024,Image.FORMAT_R8,true],
	"stars":[4096,2048,Image.FORMAT_R8,true]
}
static var cache={}
var pattern=Vector4.ZERO
var key=Vector4.ZERO
var center=Vector4.INF

static func fetch(tag:String) -> ImageTexture:
	if cache.has(tag): return cache[tag]
	var size=DATA[tag]
	var raw=FileAccess.get_file_as_bytes(ROOT+tag+".bin")
	var field=Image.create_from_data(size[0],size[1],false,size[2],raw)
	if size[3]: field.generate_mipmaps()
	var texture=ImageTexture.create_from_image(field)
	cache[tag]=texture
	return texture

static func bind(sky:ShaderMaterial):
	for name in DATA: sky.set_shader_parameter(name,fetch(name))
	sky.set_shader_parameter(&"weather_layer",preload("res://assets/sky/clouds.hdr"))

func choose(sky:ShaderMaterial,config):
	# Independent of the generator which decides roads and addresses.
	# A dry basin has less low growth and more high ice in the blue.
	var n=int(config.get("seed",17091))
	var r=clampi(config.region,0,4)
	var angle=fposmod(n*.38196601125+.0731*r,1.)
	pattern=Vector4(angle,[.851,.987,.773,.276,.942][r],[.436,.303,.667,.933,.57][r],[.26,.39,.41,.58,.27][r])
	sky.set_shader_parameter(&"pattern",pattern)

static func heading(hour:float) -> Vector3:
	var t=(hour-6.37)*TAU/24.
	return Vector3(cos(t),.975*sin(t),-.61*sin(t)+.033).normalized()

static func moon(sun:Vector3) -> Vector3:
	# A low moon makes a long, cool shadow below the dark part of the sky.
	return Vector3(sun.x+.23*sun.z,.117-.139*sun.y,sun.z-.23*sun.x).normalized()

func frame(hour:float,camera:Camera3D,region:int) -> Vector3:
	var v=heading(hour)
	var next=Vector4(v.x,v.y,v.z,hour)
	if key!=next:
		RenderingServer.global_shader_parameter_set(&"valley_sun",next)
		key=next
	var p=camera.global_position
	var eye=Vector4(p.x,p.y,p.z,float(region))
	if center!=eye:
		RenderingServer.global_shader_parameter_set(&"valley_lens",eye)
		center=eye
	return v
