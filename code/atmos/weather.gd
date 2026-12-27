extends Node3D
# [FICTIONAL] Audio and visual effects use authored game timing and response curves.

const Fire=preload("res://code/atmos/fire.gd")
const CLOUD = preload("res://code/atmos/cloud.gdshader")
const DEPOSIT = preload("res://code/atmos/deposit.gdshader")
const FALL = preload("res://code/atmos/precipitation.gdshader")
const Ruts=preload("res://code/terrain/ruts.gd")
const N_DROP = [7600, 15200, 24600]
const DUST = 0
const SMOKE = 1
const CINDER = 2
const SPRAY = 3
const FLAME = 4
const FLASH = 5
var wake=preload("res://code/atmos/ground_wake.gd").new()
var soil=preload("res://code/atmos/soil.gd").new()
const Styles=preload("res://code/atmos/signatures.gd")
var trace
var motors=preload("res://code/atmos/motors.gd").new()
var screens=preload("res://code/atmos/screen.gd").new()
var glows = []
const SOIL = ["b19a7d", "968472", "aaa29a", "c9a078", "b1afa7"]
var sim
var terrain
var climate: int
var quality = 1
var rng = RandomNumberGenerator.new()
var drops: MultiMeshInstance3D
var ejecta=preload("res://code/atmos/spray.gd").new()
var burst=preload("res://code/atmos/discharge.gd").new()
var billows=preload("res://code/atmos/billows.gd").new()
var particles: Batch
var chips
var trails: Batch
var prints: Batch
var scars: Batch
var squalls = []
var previous = {}
var press = preload("res://code/growth/press.gd").new()
var splash_left = 0.
var sweep = 0
# Match field_time, including the animated briefing before sim.time starts.
var now = 0.
var last_scan = -1.
var next_sort = 0.
var next_sweep = 0.
var eye = Vector3.ZERO

# Fixed-capacity ring; the shader integrates from the birth state. The renderer
# gets one draw per active family, not a node, tween or timer per flake or boot.
class Batch:
	var mesh = MultiMesh.new()
	var node = MultiMeshInstance3D.new()
	var cursor = 0
	var contacts={}
	var expires = 0.0

	func _init(parent, capacity, geometry, material, colored=false):
		mesh.transform_format = MultiMesh.TRANSFORM_3D
		mesh.use_custom_data = true
		mesh.use_colors = colored
		mesh.mesh = geometry
		mesh.instance_count = capacity
		mesh.visible_instance_count = 0
		mesh.custom_aabb = AABB(Vector3(-760., -65., -760.), Vector3(1520., 210., 1520.))
		node.multimesh = mesh
		node.material_override = material
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(node)

	func add(xform, data, tint=Color.WHITE):
		mesh.set_instance_transform(cursor, xform)
		mesh.set_instance_custom_data(cursor, data)
		if mesh.use_colors: mesh.set_instance_color(cursor, tint)
		if cursor >= mesh.visible_instance_count: mesh.visible_instance_count = cursor + 1
		cursor = (cursor + 1) % mesh.instance_count
		expires = maxf(expires, data.r + 1. / data.g)

	func retire(t):
		if mesh.visible_instance_count > 0 and t > expires:
			cursor = 0
			mesh.visible_instance_count = 0
			contacts.clear()

	func erase(at:Vector2,radius:float,span:Vector2,yaw:float):
		for i in contacts.keys():
			var delta=contacts[i]-at
			if radius>0.:
				if delta.length_squared()>radius*radius: continue
			else:
				var q=delta.rotated(yaw).abs()-span*.5
				if maxf(q.x,q.y)>0.: continue
			mesh.set_instance_custom_data(i,Color(0.,1.,0.,0.))
			contacts.erase(i)

func setup(game, field, weather):
	sim = game
	terrain = field
	climate = weather
	terrain.contact_erased.connect(_discard)
	rng.seed = sim.cfg.seed + 6257
	add_child(ejecta)
	billows.bind(self,field,weather)
	screens.bind(self)
	motors.bind(self)
	soil.bind(self)
	wake.bind(self)
	burst.bind(self)
	var quad = QuadMesh.new()
	var cloud = ShaderMaterial.new()
	cloud.shader = CLOUD
	cloud.set_shader_parameter("sheet", preload("res://code/atmos/density.png"))
	cloud.set_shader_parameter("earth", Color(SOIL[sim.cfg.region]))
	cloud.set_shader_parameter("snowy", climate == 3)
	cloud.render_priority = 1
	particles = Batch.new(self, 1024, quad, cloud, true)
	var film = ShaderMaterial.new()
	film.shader = DEPOSIT
	film.set_shader_parameter("sheet", preload("res://code/atmos/marks.png"))
	film.render_priority = -2
	var box = BoxMesh.new()
	trails = Batch.new(self, 2048, box, film)
	prints = Batch.new(self, 1024, box, Ruts.Sole.material())
	scars = Batch.new(self, 128, box, film)
	if climate == 2 or climate == 3:
		var material = ShaderMaterial.new()
		material.shader = FALL
		material.set_shader_parameter("snow", climate == 3)
		material.render_priority = 2
		var mm = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = quad
		mm.instance_count = N_DROP.back()
		# Positions are computed from the world lattice and current camera in
		# the shader. Initialize all transforms with one packed upload.
		var data = PackedFloat32Array()
		data.resize(mm.instance_count * 12)
		for j in mm.instance_count:
			data[12 * j] = 1.
			data[12 * j + 5] = 1.
			data[12 * j + 10] = 1.
		mm.buffer = data
		mm.custom_aabb = AABB(Vector3.ONE * -28., Vector3.ONE * 56.)
		drops = MultiMeshInstance3D.new()
		drops.multimesh = mm
		drops.material_override = material
		drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(drops)
		level(quality)

func level(tier):
	quality = tier
	billows.level(tier)
	motors.level(tier)
	soil.level(tier)
	wake.level(tier)
	if not tier: burst.clear()
	if drops:
		drops.multimesh.visible_instance_count = N_DROP[tier]
		drops.material_override.set_shader_parameter("density_gain", [1.39, 1.0, .79][tier])

func _puff(kind, p, velocity, width, life, opacity):
	var xform = Transform3D(Basis.from_scale(Vector3.ONE * width), p)
	var data = Color(now, 1.0 / life, kind + rng.randf() * .999, opacity)
	particles.add(xform, data, Color(velocity.x / 24. + .5, velocity.y / 24. + .5, velocity.z / 24. + .5))

func _discard(at:Vector2,radius:float,span:Vector2,yaw:float):
	trails.erase(at,radius,span,yaw)
	prints.erase(at,radius,span,yaw)

func _stamp(batch, center, yaw, size, tile, life, opacity):
	if batch==prints or batch==trails:
		batch.contacts[batch.cursor]=Vector2(center.x,center.z)
	var basis = Basis(Vector3.UP, yaw).scaled_local(size)
	batch.add(Transform3D(basis, center), Color(now, 1. / life, tile, opacity))

func _ground(p):
	return Vector3(p.x, terrain.height(p), p.y)

func _wake(e, origin, state, pose):
	var tracked=pose.belts!=null
	var side=pose.global_basis.x*pose.half_width
	# An idle vehicle still bends the stems between its actual axles.
	if press.active and now>=state.next and eye.distance_squared_to(origin)<42.*42.:
		var nose=origin+pose.global_basis.z*pose.front_station
		var tail=origin+pose.global_basis.z*pose.back_station
		var a=Vector2(nose.x,nose.z)
		var b=Vector2(tail.x,tail.z)
		var width=Vector2(side.x,side.z)
		press.wheel(b+width,a+width,not tracked)
		press.wheel(b-width,a-width,not tracked)
		state.next=now+.42
	var distance=eye.distance_to(origin)
	wake.wheel(pose,state,now,distance)
	var nearby=quality>0 and distance<94.
	# Short strokes appear as the wheel rolls away. Keep temporary decals,
	# airborne dust and grass swaths spaced at their own regular interval.
	var stride=.18+.82*smoothstep(13.,32.,distance) if nearby else 1.
	var strokes=Ruts.trace(terrain,pose,state,climate,nearby,stride)
	pose.gather(strokes,climate,terrain._region)
	for stroke in strokes:
		if nearby and distance<34.:
			if terrain.rain:
				var wet=terrain.rain.roll(pose,stroke[2],e.vel,ejecta,now)
				if wet&(terrain.Rain.REAR|terrain.Rain.ABOVE):
					state[stroke[2]*3]=stroke[1]
					continue
			ejecta.cast_soil(terrain,stroke,state,e.vel,climate,now)
			if chips: chips.crumbs.wheel(chips,stroke,pose.imprint_width,now)
		var a=stroke[0]
		var b=stroke[1]
		var sign_value=stroke[2]
		var road=stroke[3]
		var slot=sign_value*3
		if not state.has(slot): state[slot]=a
		a=state[slot]
		var path=b-a
		if path.length_squared()<(.72*.72 if tracked else .59*.59): continue
		state[slot]=b
		if press.active: press.wheel(a,b,not tracked)
		var p=_ground(a.lerp(b,.5))
		var alpha=lerpf(.34 if climate==1 else .48,.145,road)
		if nearby: alpha*=lerpf(.56,1.,road)
		var size=Vector3(pose.imprint_width*1.14,.33,path.length()*1.065)
		_stamp(trails,p,atan2(path.x,path.y),size,0 if tracked else 1,96.,alpha)
		if quality==0 and sign_value<0.: continue
		var speed=minf(e.vel.length()/5.2,1.)
		var ground=p+Vector3.UP*.18
		var reverse=pose.global_basis.z.dot(Vector3(e.vel.x,.0,e.vel.y))>.0
		var roll=pose.global_basis.z*(-.62 if reverse else .62)+side*(.17*sign_value)
		roll.y=rng.randf_range(.28,.82)
		var dust=lerpf(.09,.028,road)*(1.77 if sim.cfg.region==3 else 1.)
		if climate==2:
			roll.y+=.761*speed
			dust=.09 if tracked else .068
		elif quality: dust*=lerpf(.34,1.,smoothstep(51.,119.,distance))
		if not tracked: dust*=.71
		var age=.464 if climate==2 else (1.19 if climate==3 else 2.91)
		_puff(SPRAY if climate==2 else DUST,ground,roll,rng.randf_range(1.06,2.05),age,dust*speed)
		if nearby and speed>.26 and climate!=2 and road<=.81 and distance<69.:
			# [FICTIONAL] Space larger rolls by distance on each shoulder.
			# Slow on-road movement retains only the low, fine trail above.
			var lane=sign_value*5
			var previous_roll=state.get(lane,b)
			if b.distance_squared_to(previous_roll)>4.9 or not state.has(lane):
				state[lane]=b
				var lift=speed*(1.-road)*[.65,.52,.41,1.,.63][sim.cfg.region]
				# The long veil and tight rolls use their own draw budget.
				# Keep the coarser road grit in the middle distance.
				if distance>34.:
					soil.running(ground,roll,now,speed,tracked,distance)
					if tracked: billows.tracks(ground,roll,now,lift*.37*(1.-smoothstep(43.,69.,distance)))

# [FICTIONAL] Shift loose clouds, without creating another effect or a
# second shock event. Each cloud keeps its own displaced position.
func _push(at:Vector3,radius:float,strength:float,axis=Vector3.ZERO):
	if not quality: return
	var Pulse=preload("res://code/atmos/pulse.gd")
	if screens.playing:
		screens.pack.disturb(screens.playing,at,radius,strength,axis,now)
	Pulse.push(wake.active,now,at,radius,strength,axis)
	Pulse.push(motors.released,now,at,radius,strength*1.31,axis)
	Pulse.push(soil.active,now,at,radius,strength*.783,axis)


# [FICTIONAL] Camera-local light and dust have no effect on game outcomes.
func discharge(at:Vector3,bearing:Vector3,long_gun=false):
	var d2=eye.distance_squared_to(at)
	if d2>270.*270.: return
	_push(at,10.42 if long_gun else 8.796,2.81 if long_gun else 2.39,bearing)
	soil.report(at,bearing,Styles.HOWITZER if long_gun else Styles.MAIN,now,eye,ejecta)
	if quality==0 or d2>127.*127. or not burst.ignite(at,bearing,quality>1 and d2<53.*53.,long_gun):
		if long_gun:
			var side=bearing.cross(Vector3.UP).normalized()
			for offset in [side,-side,bearing]:
				var launch=at+offset*rng.randf_range(.48,1.02)
				_puff(FLASH,launch,offset*2.97,1.62,.067,.827)
				_puff(SMOKE,launch,offset*rng.randf_range(2.87,4.53)+Vector3.UP*.71,5.2,2.43,.63)
			return
		_puff(FLASH,at+bearing*1.31,bearing*3.1,rng.randf_range(4.27,5.13),.123,.94)
		for i in 2:
			var side=bearing.cross(Vector3.UP)*rng.randf_range(-.66,.66)
			_puff(SMOKE,at+bearing*(1.+i*.53)+side,bearing*(2.4+i*1.19)+Vector3.UP*.81,4.2,1.76+i*.74,.53-i*.22)
		return
	var near=d2<48.*48. and burst.residue.emit(at,bearing,terrain,climate,sim.cfg.region,quality>1 and d2<36.*36.,burst.serial,long_gun)
	billows.report(at,bearing,now,sim.cfg.region,near,long_gun)

# [FICTIONAL] Close views use the two world volumes. The long lens
# falls back to the shared flipbooks, and Fast keeps simple particles.
func liftoff(at:Vector3,bearing:Vector3,tail:Vector3,end:Vector3):
	var d2=eye.distance_squared_to(tail)
	if d2>270.*270.: return
	var close=d2<84.*84. and quality>0 and burst.lifts.emit(
		at,bearing,tail,terrain,sim.cfg.region,climate,quality>1 and d2<48.*48.,end)
	if not close:
		_puff(FLASH,tail-bearing*1.4,-bearing*5.,4.72,.184,.96)
		_puff(FLASH,at+bearing*.32,bearing*2.71,1.36,.113,.76)
		if not quality:
			_puff(SMOKE,tail-bearing,-bearing*2.6+Vector3.UP*2.,9.84,3.18,.91)
			for i in 5: _puff(SMOKE,at+bearing*i*1.68,bearing*(2.+i)+Vector3.UP*.98,5.,2.91,.63)
	if close: ejecta.backwash(terrain,tail,bearing,climate,now)
	if quality: billows.liftoff(at,bearing,tail,now,sim.cfg.region,close,end)

func _wash(origin,state,craft):
	if state.next>now and not press.active and not quality: return
	var power=smoothstep(.384,.93,craft.spool)
	if power<.003: return
	var over=origin.y-terrain.height(Vector2(origin.x,origin.z))
	var spread=(1.-smoothstep(5.17,21.,over))*power
	var wash=power*(.372+.88*craft.lift)
	var hub=craft.body.to_global(craft.crown.position)
	var force=power*(.13+.85*spread)*(.53+.578*craft.lift)
	press.rotor(hub,craft.main.tip,force,eye.distance_squared_to(hub))
	wake.rotor(hub,craft.main.tip,power,craft.lift,over,state,now,eye.distance_to(hub))
	if state.next>now: return
	state.next=now+[.17,.098,.072][quality]/maxf(.213,wash*(1.+1.83*spread))
	# Thin and close to the ground at hover height. Overlap intermittent
	# lobes beyond the inner clear patch rather than drawing a circular ring.
	var outward = Vector2.from_angle(rng.randf() * TAU)
	var source=Vector2(hub.x,hub.z)+outward*rng.randf_range(2.8,7.7)
	var side=Vector2(-outward.y,outward.x)
	outward=(outward+side*rng.randf_range(-.08,.387)).normalized()
	var ground = _ground(source) + Vector3.UP * rng.randf_range(.14, .72)
	var flow=Vector3(outward.x,rng.randf_range(.07,.38),outward.y)*rng.randf_range(3.3,7.8)
	flow*=power*(1.+.47*spread)
	var dry = sim.cfg.region == 3 and climate == 1
	var amount = .165 if dry else (.057 if climate == 2 else .098)
	amount*=wash*(1.+.464*spread)*(1.-terrain.road(source)*.57)
	if quality and climate!=2:
		amount*=lerpf(.34,1.,smoothstep(77.,146.,eye.distance_to(hub)))*(.19+.81*terrain.soft_ground(source))
	if climate==2:
		flow.y+=.535*power
		_puff(SPRAY,ground,flow,rng.randf_range(1.1,2.2),.446,amount)
	else: _puff(DUST,ground,flow,rng.randf_range(3.,5.),rng.randf_range(1.25,2.8),amount)

func _boots(node, state, audio):
	for k in node.get_child_count():
		var member = node.get_child(k)
		if not member.has_meta("member") or not member.visible: continue
		if quality>0 and terrain.rain and eye.distance_squared_to(member.global_position)<35.*35.:
			member.wade(terrain.rain,now)
		# Both heels can strike in one accelerated or throttled pose.
		_step(member.left,member.carriage*2,state,audio,member.height_scale)
		_step(member.right,member.carriage*2+1,state,audio,member.height_scale)

func _step(leg,slot:int,state,audio,size:float):
	if press.active and leg.bearing: press.tread(leg.foot,1,4.8)
	if chips and quality>0 and eye.distance_squared_to(leg.landing)<35.*35.:
		chips.crumbs.boot(chips,leg,size,now)
	var fresh = leg.strikes>state.get(slot,leg.strikes)
	state[slot] = leg.strikes
	if not fresh: return
	var p:Vector3 = leg.contact
	var point = Vector2(p.x,p.z)
	if press.active: press.tread(point,1,4.8)
	var road = terrain.road(point)
	audio.contact(p,road,leg.side<0.)
	if quality==0 or eye.distance_squared_to(p)>35.*35.: return
	if absf(p.y-terrain.height(point))>.116: return
	if terrain.rain: terrain.rain.touch(point,.72)
	var mark=Ruts.Sole.new()
	if mark.plant_leg(terrain,leg,size,climate):
		mark.project(prints,now)
	# A submerged slab can shed water even when it cannot take a print.
	if eye.distance_squared_to(p)<22.*22.:
		ejecta.cast_step(terrain,mark,now)
		wake.tread(point,now,eye.distance_to(p),size)

# [FICTIONAL] Use the actual part touching the ground. The first shift
# of the pack is still airborne and must not kick up soil.
func landing(point:Vector3,cue:String,rate:float):
	if quality==0 or cue=="shift" or eye.distance_squared_to(point)>42.*42.: return
	var at=Vector2(point.x,point.z)
	var height=terrain.height(at)
	if absf(height-point.y)>.109: return
	var broad=cue=="weight"
	var radius=.146 if broad else (.064 if cue=="knees" else .034)
	var strength=(.58 if broad else .19)+.409*smoothstep(.04,3.2,rate)
	if press.active: press.tread(at,2 if broad else 1,12.2 if broad else 5.1)
	if terrain.rain: terrain.rain.touch(at,strength*1.22)
	ejecta.cast_contact(terrain,at,strength,radius,climate,now)
	if climate in [2,3] or terrain._region==4: return
	var soft=terrain.soft_ground(at)
	if soft<.12 or (terrain.rain and terrain.rain.depth_at(at)>.014): return
	var count=3 if broad else 1
	var theta=rng.randf_range(.0,TAU)
	for i in count:
		var angle=theta+TAU*i/float(count)
		var side=Vector3(cos(angle),.0,sin(angle))
		var p=Vector3(at.x,height+.014,at.y)+side*radius
		_puff(DUST,p,side*.35*strength+Vector3.UP*.079,.407*strength,
			rng.randf_range(.33,.69),.243*soft*strength)


func _observe(roots, audio):
	var sort_now = now >= next_sort
	if sort_now:
		audio.begin_audition()
		next_sort = now + .132
	sweep += 1
	for id in roots:
		var e = sim.entities.get(id)
		if e == null or e.building or e.room or not e.visible: continue
		var node = roots[id]
		var position3 = node.global_position
		var d2 = eye.distance_squared_to(position3)
		if sort_now and e.kind >= 2: audio.audition(e, d2)
		if e.kind < 2:
			if d2 > 52. * 52.: continue
		elif e.kind in [2, 3, 8, 9]:
			if d2 > 190. * 190.: continue
		else: continue
		var state = previous.get(id)
		if state == null or state.seen != sweep - 1:
			state = {next=0.0}
			previous[id] = state
		state.seen = sweep
		if e.kind>=2 and e.hp>0. and e.hp<e.max_hp*.5 and not motors.owns_damage(id) and now>=state.get("smoulder",0.):
			state.smoulder = now+rng.randf_range(.16,.34)
			var origin = preload("res://code/aftermath.gd").contact(node)
			var amount = 1.-e.hp/e.max_hp*2.
			if quality>0:
				billows.smoulder(origin,now,amount)
			else:
				_puff(SMOKE,origin,Vector3(.48,1.48,-.32),1.1+amount*1.6,3.6,.22+.47*amount)
				if amount>.48: _puff(FLAME,origin,Vector3(.14,1.36,-.11),.47,.42,.59)
		if e.kind < 2: _boots(node, state, audio)
		elif e.kind == 8: _wash(position3,state,node)
		else: _wake(e, position3, state, node)
	if sort_now: audio.finish_audition(roots)
	if now > next_sweep:
		next_sweep = now + 3.
		for id in previous.keys():
			if previous[id].seen != sweep: previous.erase(id)

# [FICTIONAL] Illuminate the pocket under the moving assembly. Separate
# particles cool in flight while the catalogue plume remains anchored.
func flare(at:Vector3):
	_puff(FLASH,at,Vector3.UP*.326,4.43,.106,.91)
	if not quality: return
	var glow=OmniLight3D.new()
	glow.omni_range=8.
	glow.position=at+Vector3.UP*.278
	glow.light_color=Color("ffb262")
	add_child(glow)
	glows.append({node=glow,at=now,power=2.34})
	for i in 6+quality*10:
		var outward=Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(1.39,7.08)
		var v=Vector3(outward.x,rng.randf_range(.17,4.06),outward.y)
		_puff(CINDER,at+v*.125,v,rng.randf_range(.029,.102),rng.randf_range(.18,.59),.96)
		if i%3==0: _puff(DUST,at+v*.24,v*.56,rng.randf_range(1.1,2.06),.89,.41)

# [FICTIONAL] Smoke breaks up on the flight path. The next puff starts
# at the moving mark, leaving the previous puff in world space.
func trail_air(at:Vector3,motion:Vector3,power:float):
	if eye.distance_squared_to(at)>410.*410.: return
	var wind=Vector3(rng.randf_range(-.82,.94),rng.randf_range(1.024,2.481),rng.randf_range(-1.16,.318))
	var v=wind-.059*motion
	_puff(SMOKE,at,v,rng.randf_range(.861,1.581)+.73*power,2.161+power,.342+.46*power)
	if quality>0 and rng.randf()<.61:
		_puff(FLAME,at,v*.461,rng.randf_range(.473,1.05),.221,.53+power*.36)

# [FICTIONAL] The initial flash is at the first contact. Feed the slower
# flame, soot and sound from the same point on the sliding shell.
func ignite_air(anchor:Dictionary):
	var at=anchor.point
	if eye.distance_squared_to(at)>530.*530.: return
	var life=rng.randf_range(20.,32.)
	if quality>0:
		billows.ignition(at,now,life)
		billows.columns.back().anchor=anchor
	else:
		if squalls.size()>=20: squalls.pop_front()
		var fire=Fire.source(at,now,life)
		squalls.append({p=at,end=now+life,next=.0,start=now,departure=false,burning=true,fire=fire,anchor=anchor})


func tear_air(at:Vector3,motion:Vector3,size:float):
	for i in 3+3*quality:
		var v=Vector3(rng.randf_range(-4.,4.),rng.randf_range(.233,4.078),rng.randf_range(-5.,5.))
		_puff(CINDER,at+v*.058,v+motion*.138,rng.randf_range(.031,.079),.517,.67+.24*size)

func impact_spray(at:Vector3,slide:Vector2,normal:Vector3,force:float):
	var motion=Vector3(slide.x,.0,slide.y)
	for i in 5+6*quality:
		var theta=rng.randf_range(.0,TAU)
		var radial=Vector3(cos(theta),.0,sin(theta))
		var v=(radial*rng.randf_range(1.427,6.48)+normal*rng.randf_range(.14,2.936))*minf(1.38,force)
		_puff(DUST,at+radial*.561,v+.213*motion,rng.randf_range(1.09,2.763),1.64,.452)
		if i%3==0: _puff(CINDER,at+v*.063,v+.361*motion,.075,.387,.924)

func drag_air(at:Vector3,slide:Vector2,amount:float):
	var vel=Vector3(slide.x,.0,slide.y)
	var skid=Vector2(at.x,at.z)
	var floor_y=terrain.height(skid)
	var base=Vector3(at.x,floor_y+.042,at.z)
	var h=Vector3(rng.randf_range(-.614,.8),rng.randf_range(.56,2.),rng.randf_range(-.81,.47))
	_puff(DUST,at,.13*vel+h,.694+1.831*amount,1.37,.414*amount)
	_stamp(scars,base,atan2(slide.x,slide.y),Vector3(.553+amount,.18,1.261+1.679*amount),3,171.,.637*amount)
	if terrain.rain: terrain.rain.touch(skid,1.46)
	if press.active: press.tread(skid,2,8.46)

func disturb(ev, p):
	var breach = ev.type == "breach"
	var big = ev.type == "blast" or breach
	var burning = ev.get("source","")=="vehicle"
	var struck = ev.has("contact")
	var departure = ev.type == "launch"
	var radius = ev.get("radius", 4.) if big else (4.7 if departure else 1.1)
	var street=ev.get("street",radius)
	if big and not breach and street>.0:
		var surface=p
		if struck: surface.y=terrain.height(ev.pos)
		_stamp(scars, surface, rng.randf() * TAU, Vector3(street * 2., street * .55, street * 1.76), 3, 245., .83)
	if eye.distance_squared_to(p) > 530. * 530.: return
	if big and not ev.get("quiet",false): _push(p,clampf(radius*2.64,1.,18.),minf(radius*.863,4.8))
	var raised=soil.strike(ev,p,sim.entities.get(ev.get("id",0)),now,eye,ejecta)
	if burning: p.y += .264 if ev.get("airfall",false) else 1.18
	if big and not breach or struck:
		var power = radius if big else .4
		var burst = p+Vector3.UP*(.13 if struck else .66)
		_puff(FLASH,burst,Vector3.UP*.74,1.62*power,.15,.97)
		if quality>0:
			var glow = OmniLight3D.new()
			glow.omni_range = power*2.54+1.5
			glow.position = burst
			glow.light_color = Color("ffb262")
			add_child(glow)
			glows.append({node=glow,at=now,power=power})
		if struck:
			for j in 5+quality*3:
				var speed = Vector3(rng.randf_range(-3.7,3.7),rng.randf_range(.44,4.21),rng.randf_range(-3.7,3.7))
				_puff(CINDER,p,speed,rng.randf_range(.032,.089),rng.randf_range(.18,.63),.94)
	var n = (10 + quality * 4) if big or departure else (0 if raised else 2)
	var low=raised and big and ev.get("source","ground")=="ground"
	for i in n:
		var direction = Vector2.from_angle(rng.randf() * TAU)
		var v = Vector3(direction.x, rng.randf_range(.25, .98), direction.y) * radius * rng.randf_range(.41, 1.14)
		var from = p + v * .17 + Vector3.UP * .22
		if breach: from.y += rng.randf_range(.18,2.7)
		if burning and i%2==0:
			_puff(FLAME,from,v*.57,radius*rng.randf_range(.49,1.08),rng.randf_range(.31,.76),.91)
		if not low:
			_puff(DUST, from, v, radius * rng.randf_range(.46, .98), rng.randf_range(.79, 1.51) * (1.95 if big else 1.), .63 if big else .28)
		if big and quality > 0:
			_puff(CINDER, from, v * 1.2, rng.randf_range(.052, .14), rng.randf_range(.14, .6), .92)
	if ev.get("airfall",false): return
	if big and burning and quality>0:
		billows.ignition(p+Vector3.UP*.44,now,rng.randf_range(20.,32.))
	elif (big and not breach) or departure:
		if squalls.size() == 20: squalls.pop_front()
		var span=4. if departure else (rng.randf_range(20.,32.) if burning else rng.randf_range(3.,6.))
		var fire=Fire.source(p+Vector3.UP*.44,now,span) if burning else null
		squalls.append({p=p,end=now+span,next=0.,start=now,departure=departure,burning=burning,fire=fire})

func _smoke():
	for i in range(squalls.size() - 1, -1, -1):
		var s = squalls[i]
		if s.has("anchor"):
			s.p=s.anchor.point
			s.fire.point=s.p
		if now > s.end:
			squalls.remove_at(i)
			continue
		if s.next > now: continue
		s.next = now + ([.23,.106,.067][quality] if s.burning else [.49,.31,.21][quality])
		var fraction = (now - s.start) / (s.end - s.start)
		var p = s.p + Vector3(rng.randf_range(-.55, .55), .55, rng.randf_range(-.55, .55))
		var rise = Vector3(rng.randf_range(.43, 1.17), rng.randf_range(.87, 2.73), rng.randf_range(-.65, .14))
		if s.departure: p.y += 19. * fraction * fraction
		if s.burning:
			var fire = 1.-smoothstep(.14,.78,fraction)
			if fire>.06:
				_puff(FLAME,p,rise,rng.randf_range(.6,1.75)*fire,.63,.91*fire)
			p.y += .74
			rise.y += 1.4
			_puff(SMOKE,p,rise,rng.randf_range(2.1,4.4),rng.randf_range(4.5,7.3),.71*(1.-fraction))
			continue
		_puff(DUST if s.departure else SMOKE, p, rise, rng.randf_range(2.5, 4.6), rng.randf_range(4., 8.), .59 * (1. - fraction))

# [FICTIONAL] The ray and cloud resolves shade opaque surfaces after
# transparency. Protect the current draw, including the first puff.
func covers_surfaces() -> bool:
	return not (billows.columns.is_empty() and billows.visible.is_empty() and
		screens.playing.is_empty() and soil.active.is_empty() and
		motors.count==0 and motors.ordered.is_empty() and wake.active.is_empty())


func update(camera, dt, roots, audio):
	eye = camera.global_position
	if dt>.0: now+=dt
	if trace: trace.section()
	motors.begin()
	screens.draw(self,roots,audio,eye,camera)
	if trace: trace.split(4)
	motors.draw(self,roots,camera)
	if trace: trace.split(5)
	soil.draw(now,camera)
	if trace: trace.split(6)
	wake.draw(now,camera)
	if trace: trace.split(7)
	if drops: drops.global_position = eye
	if dt <= 0.:
		billows.draw(now,camera)
		return
	burst.draw(now,dt)
	for i in range(glows.size()-1,-1,-1):
		var g = glows[i]
		var age = (now-g.at)/.19
		if age>=1.:
			g.node.queue_free()
			glows.remove_at(i)
		else:
			g.node.light_energy = g.power*9.6*(1.-age)*(1.-age)
	if now - last_scan >= .032:
		last_scan = now
		press.begin(eye,now,quality)
		_observe(roots, audio)
		press.publish()
		_smoke()
		particles.retire(now)
		ejecta.retire(now)
		trails.retire(now)
		prints.retire(now)
		scars.retire(now)
	billows.draw(now,camera)
	# Complete on the next display tick without blocking play. A field
	# cut or scene transition synchronizes with any outstanding copies.
	terrain.ruts.focus=Vector2(eye.x,eye.z)
	terrain.ruts.pump()
	if climate == 2 and quality > 0 and eye.y < 30.:
		var look = -camera.global_basis.z
		splash_left += minf(dt, .1) * (74. if quality == 1 else 123.)
		while splash_left >= 1.:
			splash_left -= 1.
			var p = Vector2(eye.x, eye.z) + Vector2(look.x, look.z) * 9. + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(.4, 10.)
			_puff(SPRAY, _ground(p) + Vector3.UP * .015, Vector3.UP * .89, .068, .153, .53)
