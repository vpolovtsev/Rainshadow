extends Node3D
# [FICTIONAL] Game environment and presentation model. Values are artistic approximations.

const Book = preload("res://code/book.gd")
const SkyLens = preload("res://art/weather.gdshader")
const SkyClock=preload("res://code/sky_clock.gd")
var env = Environment.new()
var sky_mat = ShaderMaterial.new()
var skyfield=preload("res://code/atmos/skyfield.gd").new()
var sun = DirectionalLight3D.new()
var shutter = preload("res://code/exposure.gd").new()
var develop = shutter.Resolve.new(shutter)
var veil=preload("res://code/atmos/veil.gd").new()
var reveal=veil.Resolve.new(veil)
var rays = preload("res://code/rays/lighting.gd").new()
var irradiance = rays.Resolve.new(rays)
var shade = preload("res://code/cloudshade.gd").new()
var diffuse_sky:Color
var inversion = ShaderMaterial.new()
var water = 0.0
var cloud = 0.0
var hour = 0.0
var level = -1
var is_dark = false
var last_update = -INF
var last_sky = -INF
var cloud_light = Vector4.ZERO
var road_light=preload("res://code/column/road_light.gd").new()
var dipped=.0
var displayed=-1.

func _ready():
	add_child(road_light)
	var world = WorldEnvironment.new()
	world.environment = env
	world.compositor = Compositor.new()
	rays.veil=veil
	shade.coverage=veil
	world.compositor.compositor_effects = [rays,shutter,veil,reveal,develop,irradiance,shade]
	rays.unavailable.connect(_raster)
	add_child(world)
	env.background_mode = Environment.BG_SKY
	sky_mat.shader = SkyLens
	skyfield.bind(sky_mat)
	env.sky = Sky.new()
	env.sky.sky_material = sky_mat
	env.sky.radiance_size = Sky.RADIANCE_SIZE_256
	env.sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = .84
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_agx_white = 10.5
	env.tonemap_agx_contrast = 1.39
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.044
	env.glow_enabled = true
	env.glow_intensity = .31
	env.glow_strength = .76
	env.glow_hdr_threshold = 2.35
	env.glow_hdr_scale = .65
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.ssao_radius = 1.04
	env.ssao_intensity = 2.67
	env.ssao_sharpness = .96
	env.ssao_detail = .87
	env.ssao_power = 1.38
	env.ssao_light_affect = .39
	env.ssil_radius = 3.0
	env.ssil_intensity = .87
	env.ssil_sharpness = .94
	env.ssr_max_steps = 48
	env.ssr_depth_tolerance = .14
	env.ssr_fade_in = .18
	env.ssr_fade_out = 1.84
	env.fog_enabled = true
	env.fog_sun_scatter = .046
	env.fog_aerial_perspective = .177
	env.fog_sky_affect = .03
	env.volumetric_fog_length = 152.
	env.volumetric_fog_anisotropy = .57
	env.volumetric_fog_temporal_reprojection_enabled = false
	env.volumetric_fog_sky_affect = .32
	inversion.shader = preload("res://art/groundmist.gdshader")
	inversion.set_shader_parameter("bank",shade.density)
	var mist = FogVolume.new()
	mist.shape = RenderingServer.FOG_VOLUME_SHAPE_WORLD
	mist.material = inversion
	add_child(mist)
	add_child(sun)
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	sun.shadow_enabled = true
	sun.shadow_bias = .014
	sun.shadow_normal_bias = .49
	sun.shadow_opacity = .97
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_split_1 = .048
	sun.directional_shadow_split_2 = .148
	sun.directional_shadow_split_3 = .382
	sun.directional_shadow_fade_start = .78

func arrange(cfg):
	var climate = Book.weather(cfg)
	cloud = [0.,.065,.95,.77][climate]
	if cfg.region == 3 and climate == 1: cloud = .015
	water = [.08,.074,.91,.23][climate]
	last_sky = -INF
	last_update = -INF
	sky_mat.set_shader_parameter("cloud",cloud)
	skyfield.choose(sky_mat,cfg)
	shade.pattern=skyfield.pattern
	RenderingServer.global_shader_parameter_set("wetness",water)
	inversion.set_shader_parameter("particles",Color("e9d4b7") if cfg.region==3 else Color("d2dce8"))
	sun.light_angular_distance = lerpf(.60,2.24,cloud)

func _raster():
	irradiance.enabled = false
	env.ssil_enabled = level>0

func present(game):
	# [FICTIONAL] The isolated inspection rig can switch on its lamps in
	# sunshine. The rest of the world keeps its original sky and weather.
	var power=1. if game.studies and game.studies.lamp_view else dipped
	if not is_equal_approx(power,displayed):
		RenderingServer.global_shader_parameter_set("roadlight",power)
		displayed=power
	road_light.present(game,power,clampi(level,0,2))
	rays.present(game,sun,diffuse_sky)
	irradiance.enabled = rays.enabled
	# [FICTIONAL] Only pay for the extra resolves during a smoke event.
	var obscure=level>0 and (rays.enabled or shade.enabled) and game.atmos and game.atmos.effects and not game.atmos.effects.billows.columns.is_empty()
	if veil.enabled!=obscure:
		reveal.enabled=obscure
		if obscure: veil.enabled=true
		else: veil.stop()

func quality(gfx:Dictionary):
	var detailed = gfx.quality>0
	rays.configure(gfx)
	# Don't integrate the same local bounce a second time in screen space.
	env.ssil_enabled = detailed and (not rays.capable or gfx.bounce==0)
	env.ssr_enabled = detailed and gfx.reflections>0
	env.volumetric_fog_enabled = detailed and gfx.mist
	if shade.drifts!=env.volumetric_fog_enabled: last_update=-INF
	shade.drifts=env.volumetric_fog_enabled
	if level==gfx.quality: return
	level = gfx.quality
	env.ssao_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if level == 0 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	RenderingServer.directional_shadow_atlas_set_size(4096 if level==0 else 8192, true)
	# Filter distant normal variance instead of sparkling through small leaves
	# and glossy trim as the view moves. The in-focus finish stays unblurred.
	RenderingServer.screen_space_roughness_limiter_set_active(level>0,.31,.16)
	# Only exposed skin writes a diffusion mask. The material projects
	# physical scatter distance into UVs once, not again inside the filter.
	RenderingServer.sub_surface_scattering_set_scale(.01,0.)
	RenderingServer.sub_surface_scattering_set_quality([RenderingServer.SUB_SURFACE_SCATTERING_QUALITY_DISABLED,
		RenderingServer.SUB_SURFACE_SCATTERING_QUALITY_MEDIUM,RenderingServer.SUB_SURFACE_SCATTERING_QUALITY_HIGH][level])
	var port = get_viewport()
	port.scaling_3d_scale = 1.0
	port.msaa_3d = [Viewport.MSAA_DISABLED,Viewport.MSAA_2X,Viewport.MSAA_4X][level]
	port.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if level==0 else Viewport.SCREEN_SPACE_AA_DISABLED
	port.use_taa = false
	port.use_debanding = false

func expose(cfg, clock:float, camera):
	hour = SkyClock.hour(cfg,clock)
	var direction=skyfield.frame(hour,camera,cfg.region)
	# Aerial views lose the dense boundary layer, not all the air between
	# the viewer and the far ridges. Keep a small blue floor to extinction.
	var above = maxf(0.,camera.global_position.y)
	var high_air = .000108 + cloud*.000209
	env.fog_density = high_air + (.000161 + .00093*cloud) / (1.+above*.013)
	var dist = camera.global_position.distance_to(camera.optical_axis)
	var cover = dist*2.61
	if camera.focus_height > 3.:
		# A portrait in flight can include countryside hundreds of metres
		# behind the subject. Keep those trees in the outer cascade.
		var height = camera.focus_height + camera.global_position.y - camera.optical_axis.y
		cover = maxf(cover,1.38*height/maxf(.082,camera.global_basis.z.y))
	sun.directional_shadow_max_distance = clampf(cover,[94.,185.,218.][level],[260.,542.,760.][level])
	if clock >= last_update and clock-last_update < .08: return
	last_update = clock
	var light = smoothstep(-.122,.25,direction.y)
	var low = 1.-smoothstep(.04,.55,direction.y)
	var sunset = low*smoothstep(-.135,.011,direction.y)
	is_dark = light < .13
	dipped=road_light.brightness(light,water)
	# The luminance floor at night represents a low-light surveillance lens.
	var day_key = Color("fff1d9").lerp(Color("ffb377"),sunset*(1.-.53*cloud))
	day_key = day_key.lerp(Color("fffdf9"),cloud*.77)
	sun.light_color = Color("b4ceef").lerp(day_key,light)
	# The key changes direction gradually through blue hour. At grazing
	# angles a full strength reflection turns entire tree crowns white.
	var moon=smoothstep(.025,.178,-direction.y)
	var disc=smoothstep(-.016,.117,direction.y)
	sun.light_specular=lerpf(.017,1.,disc)
	sun.light_energy = (.097+.127*moon)*(1.-.66*cloud)+lerpf(3.45,1.81,low)*(1.-.84*cloud)*(.37*light+.63*disc)
	cloud_light = Vector4(direction.x,maxf(.0,direction.y),direction.z,light*(1.-.82*cloud))
	var key=direction.lerp(skyfield.moon(direction),smoothstep(.012,.094,-direction.y))
	key.y=maxf(key.y,.067)
	sun.look_at_from_position(key*60.,Vector3.ZERO,Vector3.UP)
	var haze = Color("99b6d1").lerp(Color("c0c4c7"),cloud).lerp(Color("eac09c"),sunset*.74)
	env.fog_light_color = Color("283e60").lerp(haze,light)
	env.fog_light_energy = lerpf(.204,.739,light)
	env.fog_sun_scatter=light*lerpf(.096,.041,cloud)
	var dawn = sunset*(1.-smoothstep(8.,12.,hour))
	var damp = .00032+cloud*.0029+dawn*.0048+sunset*.00077
	inversion.set_shader_parameter("moisture",damp*[1.,1.43,.74,.39,.89][cfg.region])
	env.volumetric_fog_density = .00022 + cloud*.00087 + sunset*.00039
	env.volumetric_fog_albedo = haze
	env.background_energy_multiplier = lerpf(.88,1.44-.264*cloud,light)
	env.ambient_light_color = Color("637c96").lerp(Color("b9b8aa"),light)
	env.ambient_light_sky_contribution = lerpf(.704,.84,light)
	env.ambient_light_energy = lerpf(1.927,.43+.39*cloud,light)
	# Hemispherical irradiance / pi, separate from the directional key.
	var blue_sky = Color(.225,.265,.312).lerp(Color(.40,.425,.442),cloud)
	var dusk_sky = blue_sky.lerp(Color(.28,.181,.114),sunset*(1.-.72*cloud))
	diffuse_sky = Color(.033,.048,.082).lerp(dusk_sky,light)
	# A distant crest sees the same light colour and the same source,
	# even beyond the last shadow cascade.
	key=key.normalized()
	RenderingServer.global_shader_parameter_set(&"ridge_sun",Vector4(key.x,key.y,key.z,sun.light_energy))
	var beam=sun.light_color.srgb_to_linear()
	var air=env.fog_light_color.srgb_to_linear()*env.fog_light_energy
	var strength=(.000049+.00042*cloud+.00039*dawn+.00016*sunset)*[.972,1.437,.774,.671,.94][cfg.region]
	var color=air.lerp(dusk_sky,light*.182)
	color*=lerpf(1.24,1.09,light)
	shade.glancing=light*(1.-cloud*.81)
	shade.veil=Vector4(color.r,color.g,color.b,strength)
	RenderingServer.global_shader_parameter_set(&"ridge_key",Vector4(beam.r,beam.g,beam.b,cloud))
	RenderingServer.global_shader_parameter_set(&"ridge_air",Vector4(air.r,air.g,air.b,env.fog_density))
	RenderingServer.global_shader_parameter_set(&"ridge_fill",Vector4(diffuse_sky.r,diffuse_sky.g,diffuse_sky.b,1. if shade.drifts else .0))
	env.tonemap_exposure = lerpf(2.4,.96+.16*cloud+.12*low,light)
	env.adjustment_saturation=lerpf(.693,1.071,maxf(light,.787*sunset))
	if clock-last_sky > .69 or clock < last_sky:
		last_sky = clock
		sky_mat.set_shader_parameter(&"exposure_key",skyfield.key)
