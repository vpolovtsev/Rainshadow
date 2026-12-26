extends Camera3D
# [FICTIONAL] Game environment and presentation model. Values are artistic approximations.

const Book = preload("res://code/book.gd")
var terrain
var half = 0.0
var obstacles = []
var sites = {}
var facilities={}
var _roofs:Array[AABB]=[]
var treetops=preload("res://code/growth/crowns.gd").new()
var _avoid_trees=false
var focus = Vector2.ZERO
var focus_height = 0.0
var bearing = 0.0
var elevation = .76
var range_m = 76.0
var optical_axis = Vector3.ZERO
var span = 0.0
var follows = false
# Keep the Sandbox follow dolly on the subject between frame changes.
var dolly=false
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
	facilities={}
	_roofs.clear()
	treetops.stands=null
	treetops.revision=-1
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

func home(start, yaw, command_view=false):
	bearing = yaw + .42
	# [FICTIONAL] Aim over the near edge of the headquarters complex.
	# Keep both full roofs above the command deck, including at 720p.
	var at=start*(1.0-12.0/maxf(12.,start.length()))
	if command_view: at+=Vector2(sin(bearing),cos(bearing))*8.3
	jump(at)
	elevation = .74
	range_m = 86.0 if command_view else 82.0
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

# [FICTIONAL] Frame a recorded Sandbox edit after its owner has gone.
# Only the lens moves. A second press looks at the surroundings and
# a third restores the angle, distance and any surviving follow target.
func inspect_edit(lab,columns,selection:int):
	if not lab.last_point.is_finite(): return
	if lab.lens==2:
		var pose=lab.return_to
		jump(pose.focus)
		focus_height=pose.height
		bearing=pose.yaw
		elevation=pose.pitch
		range_m=pose.length
		_overview=pose.overview
		follows=pose.subject!=0 and selection==pose.subject
		lab.lens=0
		lab.return_to={}
		cut()
		return
	if lab.lens==0:
		lab.return_to={focus=focus,height=focus_height,yaw=bearing,pitch=elevation,length=range_m,
			overview=_overview,subject=selection if follows else 0}
		var hit=lab.last_contact
		jump(Vector2(hit.x,hit.z) if hit.is_finite() else lab.last_point)
		focus_height=maxf(.15,hit.y-terrain.height(focus)) if hit.is_finite() else .15
		range_m=8.63 if hit.is_finite() else 12.2
		elevation=.209 if hit.is_finite() else .511
	else:
		var mark=lab.last_contact
		jump(lab.last_point)
		focus_height=maxf(1.24,mark.y-terrain.height(focus)) if mark.is_finite() else .26
		range_m=29.84 if mark.is_finite() else 38.42
		elevation=.325 if mark.is_finite() else .763
		for i in range(columns.size()-1,-1,-1):
			var at=columns[i].point
			if Vector2(at.x,at.z).distance_squared_to(lab.last_point)>.72: continue
			# Include the downwind head as well as the base.
			# Leave the upper eighth of the picture for the clock.
			jump(lab.last_point+Vector2(4.61,1.475))
			focus_height=maxf(13.31,at.y-terrain.height(focus)+13.5)
			elevation=.218
			range_m=66.76
			break
	lab.lens+=1
	cut()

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
func mounted(frame:Transform3D,eye:Vector3,mark:Vector3,width:float,exposure=1.):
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
	_focus_lens.exposure_multiplier=exposure
	Optics.apply(_focus_lens,.0,range_m)
	# A subsequent exterior view must begin at the new exterior pose.
	cut()

# [FICTIONAL] Camera obstruction volumes keep the complete rendered height
# of each lot, including rotated gables and the cap of an exposed staircase.
# Navigation still uses the walkable plan. Refresh only when that plan changes.
func blocks(village,port:Array):
	obstacles=village.obstacles.duplicate()
	obstacles.append_array(port)
	_roofs.clear()
	for i in village._lots.size():
		var lot=village._lots[i]
		var box:AABB=lot.node.global_transform*lot.node.mesh.get_aabb()
		var wing=lot.node.get_node_or_null("Exterior")
		if wing:
			box=box.merge(wing.global_transform*wing.mesh.get_aabb())
		if lot.breached:
			var standing:Rect2=obstacles[i].grow(.24)
			box=box.intersection(AABB(Vector3(standing.position.x,box.position.y-1.,standing.position.y),
				Vector3(standing.size.x,box.size.y+2.,standing.size.y)))
		_roofs.append(box.grow(.253))
	# [FICTIONAL] Only substantial service sheds and stacks obstruct a
	# low eye. Open rafters and foliage can be inspected from underneath.
	for item in village.yards.items:
		if not item.id or not item.key in ["store","shelter","rounds","bales","silage"]: continue
		var bounds:AABB=item.node.global_transform*item.node.mesh.get_aabb()
		_roofs.append(bounds.grow(.124))
	if village.outdoors:
		for feature in village.outdoors.hard:
			_roofs.append((feature.global_transform*feature.mesh.get_aabb()).grow(.137))
	for area in port:
		var bottom=terrain.height(area.get_center())
		_roofs.append(AABB(Vector3(area.position.x,bottom,area.position.y),Vector3(area.size.x,9.,area.size.y)))

func _clearance(target:Vector3,eye:Vector3,floor_height:float=1.26) -> float:
	var start=Vector2(target.x,target.z)
	var end=Vector2(eye.x,eye.z)
	var offset=maxf(.0,terrain.height(end)+floor_height-eye.y)
	if _actual_pitch>.68 and eye.y-target.y>29.: return offset
	if _actual_pitch<=.68:
		var n=mini(18,ceili(_actual_range/4.))
		for k in range(1,n):
			var w=float(k)/n
			var p=start.lerp(end,w)
			offset=maxf(offset,(terrain.height(p)+.24-lerpf(target.y,eye.y,w))/w)
	var segment=Rect2(start,end-start).abs().grow(.001)
	for id in sites:
		var footprint:Rect2=sites[id]
		if not footprint.grow(.56).intersects(segment): continue
		var top=terrain.height(footprint.get_center())+6.
		var node=facilities.get(id)
		if node is MeshInstance3D and node.mesh:
			var bounds:AABB=node.global_transform*node.mesh.get_aabb()
			top=bounds.end.y+.24
		offset=maxf(offset,_roof(footprint.grow(.26),start,end,target.y,eye.y,top))
	for box in _roofs:
		if box.position.x>segment.end.x or box.position.z>segment.end.y: continue
		if box.end.x<segment.position.x or box.end.z<segment.position.y: continue
		if box.end.y<minf(target.y,eye.y): continue
		var footprint=Rect2(box.position.x,box.position.z,box.size.x,box.size.z)
		offset=maxf(offset,_roof(footprint,start,end,target.y,eye.y,box.end.y))
	if _avoid_trees and _actual_range>3.:
		var height=treetops.clearance(start,end,target.y,eye.y)
		offset=maxf(offset,height*smoothstep(3.,6.,_actual_range))
	return offset

func _roof(footprint:Rect2,start:Vector2,end:Vector2,target:float,eye:float,top:float) -> float:
	# Clip the entire segment against both slabs. The closest point to
	# the centre misses shallow corner crossings and the near roof edge.
	var lift=maxf(0.,top-eye) if footprint.has_point(end) else .0
	if footprint.has_point(start): return lift
	var delta=end-start
	var near_t=.0
	var far_t=1.
	for i in 2:
		if absf(delta[i])<.00001:
			if start[i]<footprint.position[i] or start[i]>footprint.end[i]: return lift
		else:
			var a=(footprint.position[i]-start[i])/delta[i]
			var b=(footprint.end[i]-start[i])/delta[i]
			near_t=maxf(near_t,minf(a,b))
			far_t=minf(far_t,maxf(a,b))
			if near_t>far_t: return lift
	# Let the camera inspect the outer face of the subject itself. Never
	# cap the lift needed to keep the eye clear of a tall room.
	var t=near_t if top>target else far_t
	if t<.073: return lift
	return maxf(lift,minf((top-lerpf(target,eye,t))/t,.93*_actual_range))

# The followed body needs its visible detail tier before the pose supplies
# its anchor. Share the same damping for a powered lens and a hard cut.
func next_range(dt:float,motion:bool) -> float:
	var amount = 1. if _boot or not motion else 1.-exp(-dt*14.)
	var result = lerpf(_actual_range,range_m,amount)
	return maxf(follow_min,result) if follows else result

func view(dt:float, brief:bool, motion:bool, enable_keys:bool, quality:int,hold_drift=false,eye_guide:Callable=Callable()):
	_avoid_trees=enable_keys or brief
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
	_aim = here if follows or _anchor_active or dolly else _aim.lerp(here,b)
	dolly=false
	if _boot: _cut_frame=Engine.get_process_frames()
	if _mounted: _focus_lens.exposure_multiplier=1.
	_mounted=false
	_boot = false
	near = clampf(_actual_range*.0035,.065,2.3)
	fov = lerpf(24.0,44.0,smoothstep(18.,106.,_actual_range))
	var backward = Vector3(sin(_actual_bearing)*cos(_actual_pitch),sin(_actual_pitch),cos(_actual_bearing)*cos(_actual_pitch))
	optical_axis = _aim
	if brief:
		var stage=preload("res://code/menu/geometry.gd").framing(get_viewport().get_visible_rect().size,_actual_range)
		fov=stage.x
		optical_axis -= Vector3(cos(_actual_bearing),0,-sin(_actual_bearing))*stage.y
	# Damped support head. Small angular corrections scale with the lens,
	# never with frame count; the command view and reduced-motion lens are fixed.
	var drift = follows and motion and not brief and not _overview
	var floating = (1.-smoothstep(37.,66.,_actual_range)) if drift else 0.
	if drift and not hold_drift: _float_time += dt
	var eye = optical_axis + backward*_actual_range
	var guide:Vector2=eye_guide.call(optical_axis,eye) if eye_guide.is_valid() else Vector2(1.26,.0)
	var lift = maxf(guide.y,_clearance(optical_axis,eye,guide.x))
	if _avoid_trees and motion and not _anchor_active and Engine.get_process_frames()!=_cut_frame:
		lift=maxf(lift,lerpf(_recovery,lift,1.-exp(-dt*8.91)))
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
