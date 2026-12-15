extends Node
# [FICTIONAL] Game environment and presentation model. Values are artistic approximations.

const SkyClock=preload("res://code/sky_clock.gd")
const S = 384
var plate = Image.create(S,S,false,Image.FORMAT_RGBA8)
var disks = {}
var recording:ImageTexture
var glass = MeshInstance3D.new()
var survey = ShaderMaterial.new()
var lens = ShaderMaterial.new()
var timer = 0.0
var width_m:float
var _front_version = -1
var _frontier:ImageTexture

func setup(camera,sim):
	width_m = 2.0*sim.half
	var plane = QuadMesh.new()
	plane.size = Vector2(2,2)
	glass.mesh = plane
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glass.extra_cull_margin = 9000.
	survey.shader = preload("res://art/survey.gdshader")
	survey.render_priority = 120
	survey.set_shader_parameter("width_m",width_m)
	recording = ImageTexture.create_from_image(plate)
	survey.set_shader_parameter("recorded",recording)
	glass.material_override = survey
	camera.add_child(glass)
	glass.position.z = -4.
	var negative = CanvasLayer.new()
	negative.layer = -1
	add_child(negative)
	var screen = ColorRect.new()
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	negative.add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lens.shader = preload("res://art/emulsion.gdshader")
	screen.material = lens

func _disk(radius:int) -> Image:
	if disks.has(radius): return disks[radius]
	var n = 2*radius+1
	var stamp = Image.create(n,n,false,Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var d = Vector2(x-radius,y-radius).length()/float(radius)
			stamp.set_pixel(x,y,Color(1.,1.,1.,1.-smoothstep(.73,1.,d)))
	disks[radius] = stamp
	return stamp

func _imprint(p:Vector2, metres:float):
	var radius = maxi(2,roundi(metres*1.16*S/width_m))
	var stamp = _disk(radius)
	var center = Vector2i(((p / width_m + Vector2(.5,.5))*S).round())
	plate.blend_rect(stamp,Rect2i(Vector2i.ZERO,stamp.get_size()),center-Vector2i(radius,radius))

func _record(sim):
	if _front_version!=sim.front.version:
		_front_version = sim.front.version
		var raster = Image.create_from_data(sim.front.N,sim.front.N,false,Image.FORMAT_R8,sim.front.friendly)
		if not _frontier:
			_frontier = ImageTexture.create_from_image(raster)
			survey.set_shader_parameter("front",_frontier)
		else: _frontier.update(raster)
	plate.fill(Color.BLACK)
	for e in sim.entities.values():
		if e.team == 0 and e.view2 > 0.0:
			_imprint(e.pos, sqrt(e.view2))
	for sector in sim.sectors:
		if sector.active and sector.team == 0: _imprint(sector.pos,sqrt(sector.view2))
	recording.update(plate)

func expose(sim,camera,delta:float,clean:bool,lighting,night_vision=true):
	var power = smoothstep(24.,155.,camera.span)
	var marks = not clean and power > .01
	glass.visible = marks
	if marks:
		survey.set_shader_parameter("strength",power)
		timer -= delta
		if timer<=0.:
			timer = .195
			_record(sim)
	lens.set_shader_parameter("iris",lerpf(.91,.31,power))
	lens.set_shader_parameter("gain",SkyClock.gain(lighting.is_dark,night_vision))

func _exit_tree():
	if is_instance_valid(glass): glass.queue_free()
