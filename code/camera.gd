extends Camera3D
# [FICTIONAL] Game environment and presentation model. Values are artistic approximations.

const Book = preload("res://code/book.gd")
var terrain
var half = 0.0
var obstacles = []
var sites = {}
var focus = Vector2.ZERO
var focus_height = 0.0
var bearing = 0.0
var elevation = .76
var range_m = 76.0
var optical_axis = Vector3.ZERO
var span = 0.0
var follows = false
var follow_min = 1.66
var _actual_range = 0.0
var _actual_pitch = 0.0
var _actual_bearing = 0.0
var _aim = Vector3.ZERO
var _boot = true
var _stamp = 0.0
var _overview = false
const Optics=preload("res://code/optics.gd")
var profile=Optics.FIELD
var _mounted=false
var _cut_frame=-1
var _focus_lens = CameraAttributesPractical.new()
var _anchor_pixel = Vector2.ZERO
var _anchor_world = Vector2.ZERO
var _anchor_active = false
var _recovery = 0.
var _float_time = 0.

func _ready():
	attributes = _focus_lens
	far = 10800.0
	current = true

func setup(field, sim, brief:bool):
	terrain = field
	half = sim.half
	obstacles = []
	sites = {}
	var start = sim.starts[0]
	var front = -start.normalized()
	var starboard = Vector2(-front.y,front.x)
	follows = false
	follow_min = 1.66
	_stamp = 0.0
	_recovery = 0.
	_float_time = 0.
	_anchor_active = false
	_overview = false
	_boot = true
	if brief:
		focus = start + front*19.9 + starboard*.3
		focus_height = 1.42
		bearing = sim.home_yaw + 2.72
		elevation = .057
		range_m = 27.8
	else:
		home(start, sim.home_yaw)

func home(start, yaw):
	jump(start * (1.0 - 12.0/maxf(12.,start.length())))
	bearing = yaw + .42
	elevation = .74
	range_m = 82.0
	_boot = true

# [FICTIONAL] A detail view may switch to the far side of the same body.
# Snap framing and clearance together so the lens never sweeps through it.
func cut():
	_boot=true
	_recovery=0.

func jump(p:Vector2):
	focus = _limit(p)
	focus_height = 0.
	follows = false
	_overview = false
	_anchor_active = false

func _limit(p:Vector2):
	return p.clamp(-Vector2.ONE*half,Vector2.ONE*half)

func frame_at(p:Vector2, h:float, inspect:bool):
	_anchor_active = false
	_overview = false
	focus = _limit(p)
	focus_height = h
	if inspect:
		range_m = 19.0 if h < 3.5 else 29.0
		elevation = .23

func wheel(steps:float, pixel:Vector2):
	if not follows:
		_anchor_pixel = pixel
		_anchor_world = ground_at(pixel)
		_anchor_active = _anchor_world.is_finite()
	range_m = clampf(range_m * pow(.823,steps), follow_min if follows else 3.4, _full_range())
	_overview = range_m >= _full_range() - .5
	if _overview:
		focus = Vector2.ZERO
		focus_height = 0.
		elevation = 1.54
		follows = false
		_anchor_active = false
	elif not follows and range_m > 42.:
		focus_height = 0.

func drag(delta:Vector2, orbit:bool):
	_anchor_active = false
	if orbit:
		bearing -= delta.x*.0051
		elevation = clampf(elevation + delta.y*.0041, .064, 1.54)
		return
	var metres = span / get_viewport().get_visible_rect().size.x
	pan(-delta*metres)

func pan(relative:Vector2):
	jump(focus + relative.rotated(-bearing))

func _full_range():
	var aspect = get_viewport().get_visible_rect().size.aspect()
	return half * 3.48 / minf(aspect,1.)

func ground_at(screen:Vector2) -> Vector2:
	# March the view ray to the first terrain crossing. Zooming from a low
	# lens over a ridge must not pick the flat plane behind the visible lip.
	var o = project_ray_origin(screen)
	var ray = project_ray_normal(screen)
	var lo = 0.0
	var hi = 0.0
	var length_limit = minf(4.4*half + _actual_range, far)
	for j in 88:
		var p = o + ray*hi
		var gap = p.y - terrain.height(Vector2(p.x,p.z))
		if gap <= 0.0:
			for i in 11:
				var mid = .5 * (hi+lo)
				var m = o + ray*mid
				if m.y > terrain.height(Vector2(m.x,m.z)):
					lo = mid
				else:
					hi = mid
			var hit = o + ray*hi
			if maxf(absf(hit.x),absf(hit.z)) > half: return Vector2.INF
			return Vector2(hit.x,hit.z)
		lo = hi
		hi += maxf(.26,gap/(maxf(.02,-ray.y)+.36))
		if hi >= length_limit: break
	return Vector2.INF

# [FICTIONAL] Parent the optical centre to a supplied local cabin frame.
# At this scale the normal roof lift and slow orbit would pan through
# the glass. Use a fixed eye and vary focal length for the scroll wheel.
func mounted(frame:Transform3D,eye:Vector3,mark:Vector3,width:float):
	var from=frame*eye
	optical_axis=frame*mark
	var local=Vector2(optical_axis.x,optical_axis.z)
	frame_at(local,optical_axis.y-terrain.height(local),false)
	look_at_from_position(from,optical_axis,frame.basis.y.normalized())
	var delta=from-optical_axis
	range_m=delta.length()
	bearing=atan2(delta.x,delta.z)
	span=width
	near=.024
	fov=rad_to_deg(2.*atan(.5*width/(range_m*get_viewport().get_visible_rect().size.aspect())))
	if not _mounted: _cut_frame=Engine.get_process_frames()
	_mounted=true
	Optics.apply(_focus_lens,.0,range_m)
	# A subsequent exterior view must begin at the new exterior pose.
	cut()

func _clearance(target:Vector3,eye:Vector3,floor_height:float=1.26) -> float:
	var offset = 0.0
	var start = Vector2(target.x,target.z)
	var end = Vector2(eye.x,eye.z)
	var field_y = terrain.height(end)
	offset = maxf(offset,field_y+floor_height-eye.y)
	if _actual_pitch > .68: return offset
	var n = mini(18,ceili(_actual_range / 4.))
	for k in range(1,n):
		var w = float(k)/n
		var p = start.lerp(end,w)
		offset = maxf(offset,(terrain.height(p)+.24-lerpf(target.y,eye.y,w))/w)
	for id in sites:
		offset = maxf(offset,_roof(sites[id],start,end,target.y,eye.y))
	for footprint in obstacles:
		offset = maxf(offset,_roof(footprint,start,end,target.y,eye.y))
	return minf(offset, .75*_actual_range)

func _roof(footprint:Rect2,start:Vector2,end:Vector2,target:float,eye:float) -> float:
	if footprint.has_point(start): return 0.
	var center = footprint.get_center()
	if center.distance_squared_to(start)>pow(_actual_range+footprint.size.length(),2.): return 0.
	var point = Geometry2D.get_closest_point_to_segment(center,start,end)
	if not footprint.has_point(point): return 0.
	var fraction = start.distance_to(point)/maxf(.01,start.distance_to(end))
	if fraction<=.13: return 0.
	var top = terrain.height(point)+minf(9.,.6*footprint.size.length())
	return (top-lerpf(target,eye,fraction))/fraction

# The followed body needs its visible detail tier before the pose supplies
# its anchor. Share the same damping for a powered lens and a hard cut.
func next_range(dt:float,motion:bool) -> float:
	var amount = 1. if _boot or not motion else 1.-exp(-dt*14.)
	var result = lerpf(_actual_range,range_m,amount)
	return maxf(follow_min,result) if follows else result

func view(dt:float, brief:bool, motion:bool, enable_keys:bool, quality:int,hold_drift=false,eye_guide:Callable=Callable()):
	if enable_keys and not _overview:
		var move = Vector2(float(Input.is_key_pressed(KEY_RIGHT))-float(Input.is_key_pressed(KEY_LEFT)),float(Input.is_key_pressed(KEY_DOWN))-float(Input.is_key_pressed(KEY_UP)))
		if move.length_squared() > 0.01: pan(move.normalized()*dt*maxf(8.,span*.61))
		elevation = clampf(elevation+dt*.82*(int(Input.is_key_pressed(KEY_PAGEUP))-int(Input.is_key_pressed(KEY_PAGEDOWN))),.064,1.54)
	if enable_keys:
		bearing += dt*1.06*(int(Input.is_key_pressed(KEY_Q))-int(Input.is_key_pressed(KEY_E)))
	if _overview:
		var z = absf(sin(bearing)) + absf(cos(bearing))
		range_m = _full_range()
		elevation = 1.54
		_actual_range = half*(z+.16)/tan(deg_to_rad(22.)) / minf(1.,get_viewport().get_visible_rect().size.aspect())
	var b = 1.0 if _boot or not motion else 1.0-exp(-dt*10.5)
	var here = Vector3(focus.x,terrain.height(focus)+focus_height,focus.y)
	var yaw = bearing
	var pitch = elevation
	if brief:
		if motion: _stamp += dt
		yaw += .107 * sin(_stamp*.071) + .027 * sin(_stamp*.114)
		pitch += .017 * sin(_stamp*.092)
	if not _overview: _actual_range = next_range(dt,motion)
	_actual_pitch = lerpf(_actual_pitch,pitch,b)
	_actual_bearing = lerp_angle(_actual_bearing,yaw,b)
	# Damp lens changes, never integrate lag behind a moving subject. At
	# 4x a compact aircraft can outpace its whole portrait in one frame.
	_aim = here if follows or _anchor_active else _aim.lerp(here,b)
	if _boot: _cut_frame=Engine.get_process_frames()
	_mounted=false
	_boot = false
	near = clampf(_actual_range*.0035,.065,2.3)
	fov = lerpf(24.0,44.0,smoothstep(18.,106.,_actual_range))
	var backward = Vector3(sin(_actual_bearing)*cos(_actual_pitch),sin(_actual_pitch),cos(_actual_bearing)*cos(_actual_pitch))
	optical_axis = _aim
	if brief:
		# Leave the deployment desk outside the principal subject.
		optical_axis -= Vector3(cos(_actual_bearing),0,-sin(_actual_bearing))*2.74
	# Damped support head. Small angular corrections scale with the lens,
	# never with frame count; the command view and reduced-motion lens are fixed.
	var drift = follows and motion and not brief and not _overview
	var floating = (1.-smoothstep(37.,66.,_actual_range)) if drift else 0.
	if drift and not hold_drift: _float_time += dt
	var eye = optical_axis + backward*_actual_range
	var guide:Vector2=eye_guide.call(optical_axis,eye) if eye_guide.is_valid() else Vector2(1.26,.0)
	var lift = maxf(guide.y,_clearance(optical_axis,eye,guide.x))
	if floating > 0.:
		_recovery = maxf(lift,lerpf(_recovery,lift,1.-exp(-dt*6.7)))
		var t = _float_time
		var horizontal = Vector3(cos(_actual_bearing),0.,-sin(_actual_bearing))
		var wave = .0034*sin(1.87*t) + .0012*sin(3.61*t) + .00028*sin(10.33*t)
		var nod = .0022*sin(2.31*t) + .00058*sin(5.44*t) + .00031*sin(9.2*t)
		optical_axis += (horizontal*wave + Vector3.UP*nod)*_actual_range*floating
	else:
		_recovery = lift
	eye.y += _recovery
	look_at_from_position(eye,optical_axis,Vector3.UP)
	if floating>0.: rotate_object_local(Vector3.BACK,.0021*sin(2.044*_float_time)*floating)
	if _anchor_active:
		_anchor_active = absf(range_m-_actual_range) > .01
		# A clearance lift changes the viewing ray. Usually one translation
		# is enough, but solve again over roofs before exposing the frame.
		for attempt in 4:
			var hit = ground_at(_anchor_pixel)
			if not hit.is_finite():
				_anchor_active = false
				break
			if hit.distance_squared_to(_anchor_world)<.000004: break
			var ray = project_ray_normal(_anchor_pixel)
			var next = _limit(focus+_anchor_world-hit)
			var baseline = terrain.height(focus)
			if ray.y < -.12:
				var rise = terrain.height(_anchor_world)-terrain.height(hit)
				for i in 3:
					var delta_y = terrain.height(next)-baseline-rise
					next = _limit(focus+_anchor_world-hit+Vector2(ray.x,ray.z)*(delta_y/ray.y))
			var shift = Vector3(next.x-focus.x,terrain.height(next)-baseline,next.y-focus.y)
			focus = next
			_aim += shift
			optical_axis += shift
			eye = optical_axis+backward*_actual_range
			var previous_lift = _recovery
			_recovery = _clearance(optical_axis,eye)
			eye.y += _recovery
			look_at_from_position(eye,optical_axis,Vector3.UP)
			if absf(_recovery-previous_lift)<.001: break
	span = 2.*_actual_range*tan(deg_to_rad(fov*.5))*get_viewport().get_visible_rect().size.aspect()
	refresh_lens(quality)

# The lens can change while a study is frozen. Never re-pose a figure or
# move the camera just to update its focus.
func refresh_lens(quality:int):
	if _mounted: return
	var plane=global_position.distance_to(optical_axis)
	var height=get_viewport().get_visible_rect().size.y
	var r=Optics.radius(profile,quality,height,fov,plane,_actual_pitch)
	Optics.apply(_focus_lens,r,plane)

func can_expose() -> bool:
	return profile!=Optics.CLEAR and span<74. and _cut_frame!=Engine.get_process_frames()
