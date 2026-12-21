extends Node3D
# [FICTIONAL] Audio and visual effects use authored game timing and response curves.

const Book = preload("res://code/book.gd")
const Mixer = preload("res://code/atmos/mixer.gd")
const Weather = preload("res://code/atmos/weather.gd")
var entities_by_id: Dictionary = {}
var traces=[]
var report_take=0
var gun_take=0
var lift_take=0
var foot_take=0
var patrol_take=0
var landing_take=0
var sim
var terrain
var mix
var effects
var chips = preload("res://code/atmos/fragments.gd").new()
var options = {quality=1, volume=1., bank=0}

func setup(game, field):
	sim = game
	terrain = field
	var climate = Book.weather(sim.cfg)
	add_child(chips)
	chips.setup(terrain)
	mix = Mixer.new()
	add_child(mix)
	mix.setup(game, field, climate)
	effects = Weather.new()
	add_child(effects)
	effects.chips=chips
	chips.billows=effects.billows
	effects.setup(game, field, climate)
	settings(options)

func settings(gfx: Dictionary):
	options = gfx
	if mix:
		mix.settings(gfx)
		effects.level(gfx.quality)

# The model studies have one independent moving subject. Retarget the
# existing sound and weather emitters together; never carry marks back to play.
# A visible work crew has no field entity of its own. Give its boots
# the same contact sounds, rain, prints and debris as a passing section.
func crew_steps(group:Node3D,previous:Dictionary):
	if effects and effects.terrain:
		effects._boots(group,previous,mix)

func landing(at:Vector3,cue:String,rate:float):
	mix.landing(at,cue,rate)
	effects.landing(at,cue,rate)

func present(state, roots):
	entities_by_id = roots
	mix.stop_air()
	mix.sim = state
	mix.held_impacts.clear()
	mix.stop_glass()
	mix.stop_work()
	mix.stop_landings()
	mix.burning.stop()
	effects.sim = state
	effects.previous.clear()
	effects.billows.clear()
	effects.burst.clear()
	for trace in traces: trace.node.queue_free()
	traces.clear()
	effects.squalls.clear()
	for light in effects.glows: light.node.queue_free()
	effects.glows.clear()
	if terrain.ruts: terrain.ruts.clear()
	effects.press.clear()
	effects.next_sort = 0.
	for source in [effects.particles,effects.trails,effects.prints,effects.scars,effects.ejecta]:
		source.retire(INF)

# [FICTIONAL] Only the live field owns terrain edits. A viewer loss
# reuses the local ground spray and report without changing the map.
func watch_air(arrival):
	arrival.trail.connect(effects.trail_air)
	arrival.burning.connect(effects.ignite_air)
	arrival.drag.connect(effects.drag_air)
	arrival.struck.connect(_belly_hit.bind(arrival.study))
	arrival.sheared.connect(_tear)
	arrival.scatter.knock.connect(_loose_panel)
	mix.descending(arrival)

func _belly_hit(at:Vector3,slide:Vector2,normal:Vector3,force:float,preview:bool):
	if preview:
		var floor_pos=Vector2(at.x,at.z)
		if force>.582:
			effects.disturb({type="blast",pos=floor_pos,radius=clampf(force*1.813,1.14,3.16),
				street=.0,source="vehicle",airfall=true},at)
		else:
			effects.billows.smoulder(at+Vector3.UP,effects.now,.612)
	var reach=clampf(force*1.831,.48,3.517)
	_landing(Vector2(at.x,at.z),slide.limit_length(1.6),reach,false,.0)
	effects.impact_spray(at,slide,normal,force)
	var take=0 if force<.842 else (2 if force>1.745 else 1)
	mix._impact("belly",68,"crush%d"%take,at,38.+force*9.,-7.34+minf(force,1.68)*3.2)

func _tear(at:Vector3,motion:Vector3,size:float):
	effects.tear_air(at,motion,size)
	var take=1 if size>1. else (0 if size<.57 else 2)
	mix._impact("skin",71,"fold%d"%take,at,24.,-11.6+size*3.14)

func _loose_panel(at:Vector3,slide:Vector2,size:float,velocity:float):
	var push=slide.limit_length(1.16)
	_landing(Vector2(at.x,at.z),push,size,false,.0)
	mix._impact("panel",87,"link0" if size<.61 else "fold1",at,23.,-14.3+minf(velocity,12.)*.564)

func watch_debris(scatter,preview=false):
	if not scatter.landed.is_connected(_landing):
		scatter.landed.connect(_landing)
	if not scatter.dropped.is_connected(_thump):
		scatter.dropped.connect(_thump)
		scatter.clatter.connect(_clatter)
		scatter.jammed.connect(_rack_knock)
		scatter.shifted.connect(_loosen.bind(preview))

func _loosen(at:Vector3,mode:int,preview:bool):
	# The field already owns the first flash, report and blast. Add
	# a short version only in the otherwise isolated catalogue.
	if preview:
		effects.flare(at)
		mix._impact("blast",108,"settle",at,38.,-3.)
	if mode>0: mix._impact("unseat",67,"unseat",at,22.,-3.1)

func _thump(at:Vector2,slide:Vector2,radius:float,soft:bool,offset:float):
	_landing(at,slide.limit_length(.71),radius,soft,offset)
	var p=Vector3(at.x,terrain.height(at)+.116,at.y)
	mix._impact("landing",108,"land%d"%landing_take,p,31.,-2.7)
	landing_take=1-landing_take

# [FICTIONAL] The stop is above the deck, so the steel sound follows the
# pinned eye. Kicking up road dust here would put it in the wrong place.
func _rack_knock(at:Vector3,weight:float):
	mix._impact("rack",80,"link%d"%(2 if weight>.63 else 0),at,27.,-11.1+6.2*weight)

func _clatter(at:Vector2,slide:Vector2,count:int):
	_landing(at,slide,.384,false,.0)
	var p=Vector3(at.x,terrain.height(at)+.085,at.y)
	mix._impact("shoe",83,"link%d"%posmod(count-1,3),p,14.,-5.7-.8*count)

func _landing(at:Vector2,slide:Vector2,radius:float,soft:bool,offset:float):
	effects.billows.panel_contact(terrain,at,slide,radius,soft,effects.now+offset)

# [FICTIONAL] A shorter, private version of the wreck column for the viewer.
func wreck_preview(model,moving:bool):
	mix.burning.stop()
	effects.particles.retire(INF)
	effects.billows.clear()
	effects.burst.clear()
	if moving:
		if model.has_method("fall") and model.scatter: watch_debris(model.scatter,true)
		var at=preload("res://code/aftermath.gd").contact(model)
		if model.has_method("fall") and model.separation:
			at=model.body.to_global(model.separation.anchor)
		effects.billows.ignition(at,effects.now,5.2,true)

func update_view(camera: Camera3D, dt: float, held=false):
	while not traces.is_empty() and traces[0].end<=effects.now:
		traces.pop_front().node.queue_free()
	mix.pause_world(dt<=0. or held)
	effects.update(camera, dt, entities_by_id, mix)
	mix.burning.update(mix,effects.billows.columns,effects.squalls,effects.now,camera.global_position)
	if dt>0. and not held:
		mix.update_air(camera.global_position, dt)
		mix.update_motors(camera.global_position, dt, entities_by_id)

# [FICTIONAL] Use the selected model's hinge and muzzle, even on
# a slope or a sprung deck. Only a visible contact is passed to the rig.
func _mount(id:int):
	var actor=sim.entities.get(id)
	if not actor or actor.building or actor.design not in [2,3,13,14] or not actor.visible: return null
	var root=entities_by_id.get(id)
	if not root or not root.visible or root.wrecked: return null
	return root.mount

# [FICTIONAL] The field owns the target and impact. The visible
# performance can still be turning, moving or screened by another actor.
func _section(id:int):
	var actor=sim.entities.get(id)
	if not actor or actor.building or actor.kind>=2 or actor.room or not actor.visible: return null
	var group=entities_by_id.get(id)
	if not group or not group.visible: return null
	for member in group.members:
		if member.visible and member.posture and member.posture.carry: return group.observation
	return null

func sight(id:int,point:Vector2):
	if not point.is_finite() or maxf(absf(point.x),absf(point.y))>sim.half: return
	var mount=_mount(id)
	if mount: mount.preview(Vector3(point.x,terrain.height(point)+.67,point.y))
	else:
		var watch=_section(id)
		if watch: watch.look(Vector3(point.x,terrain.height(point)+.76,point.y))

func report(event):
	var mount=_mount(event.id)
	if mount:
		var point=event.pos
		var end=Vector3(point.x,terrain.height(point)+(1.17 if event.raised else .14),point.y)
		mount.cue_shot(end,liftoff if mount.design.hydraulic else (patrol_report if mount.patrol else discharge.bind(mount.long_gun)))
		return
	var watch=_section(event.id)
	if watch:
		var point=event.pos
		var end=Vector3(point.x,terrain.height(point)+(1.16 if event.raised else .12),point.y)
		watch.cue(end,_step_report.bind(false))

func _step_report(at:Vector3,axis:Vector3,end:Vector3,drawing:bool):
	if effects.eye.distance_squared_to(at)>163.*163.: return
	effects._puff(effects.FLASH,at+axis*.065,axis*1.09,.193,.051,.74)
	effects._puff(effects.SMOKE,at+axis*.04,axis*.72+Vector3.UP*.29,.246,.487,.337)
	if drawing and at.distance_squared_to(end)>2.25: _trace(at,end,.015)
	mix._impact("foot_report",52,"snap%d"%foot_take,at,39.,-3.94)
	foot_take=(foot_take+1)%3

# [FICTIONAL] A short-lived light, vapour and sound from the actual
# moving tip. Leave the independent hit event on the simulation clock.
func patrol_report(at:Vector3,bearing:Vector3,end:Vector3=Vector3.INF):
	var d2=effects.eye.distance_squared_to(at)
	if d2>201.*201.: return
	if effects.quality==0 or d2>71.*71. or not effects.burst.ignite(at,bearing,d2<31.*31.,false,true):
		effects._puff(effects.FLASH,at+bearing*.091,bearing*1.91,.289,.051,.841)
	var tip=bearing.cross(Vector3.UP)
	var drift=tip*sin(patrol_take*2.627+1.31)
	effects._puff(effects.SMOKE,at+bearing*.047,bearing*1.717+Vector3.UP*.367+drift*.162,.435,.741,.396)
	if d2<43.*43. and effects.quality>0:
		effects._puff(effects.SMOKE,at+bearing*.195,bearing*.735+Vector3.UP*.141-drift*.23,.237,.516,.33)
	if end.is_finite() and bearing.dot(end-at)>1.5: _trace(at,end,.021)
	mix._impact("patrol",70,"roof%d"%patrol_take,at,51.,-2.16)
	patrol_take=(patrol_take+1)%3

func discharge(at:Vector3,bearing:Vector3,long_gun=false):
	effects.discharge(at,bearing,long_gun)
	if long_gun:
		mix._impact("report",76,"gun%d"%gun_take,at,67.,-1.3)
		gun_take=1-gun_take
	else:
		mix._impact("report",76,"report%d"%report_take,at,53.,-1.8)
		report_take=1-report_take

# [FICTIONAL] Capture both ends on the same presentation tick. A bright
# travelling jet and a plume mark the release. The simulation has already
# resolved the event, even if the bed is still catching up with the cue.
func liftoff(at:Vector3,bearing:Vector3,tail:Vector3):
	effects.liftoff(at,bearing,tail)
	mix._impact("liftoff",78,"liftoff%d"%lift_take,tail,76.,-1.42)
	lift_take=1-lift_take

func _test_lift(at:Vector3,bearing:Vector3,tail:Vector3,end:Vector3):
	liftoff(at,bearing,tail)
	if bearing.dot(end-at)>1.5: _trace(at,end,.026)

func _test_discharge(at:Vector3,bearing:Vector3,end:Vector3,long_gun:bool):
	discharge(at,bearing,long_gun)
	if bearing.dot(end-at)>1.5: _trace(at,end)

# [FICTIONAL] A short exposure streak documents the selected source in
# Sandbox. Lifetime and length are art choices, independent of placement.
func test_trace(event):
	var root=entities_by_id.get(event.id)
	if not root or not root.visible: return
	var end:Vector3=event.contact
	if not end.is_finite(): end=Vector3(event.pos.x,terrain.height(event.pos)+.18,event.pos.y)
	var start=root.global_position
	var actor=sim.entities.get(event.id)
	if not actor: return
	var mount=_mount(event.id)
	if mount:
		if mount.design.hydraulic: mount.cue_shot(end,_test_lift.bind(end))
		elif mount.patrol: mount.cue_shot(end,patrol_report.bind(end))
		else: mount.cue_shot(end,_test_discharge.bind(end,mount.long_gun))
		return
	var watch=_section(event.id)
	if actor.kind<2:
		# An unarmed member has no source socket. Keep the ground edit
		# without adding a generic burst in the centre of the section.
		if watch and start.distance_squared_to(end)>3.: watch.cue(end,_step_report.bind(true))
		return
	if not actor.air: start+=Vector3.UP*2.29
	var axis=start.direction_to(end)
	if start.distance_squared_to(end)<3.: return
	var launch=start+axis*2.4
	effects._puff(effects.FLASH,launch,axis*2.,.95,.092,.84)
	effects._puff(effects.SMOKE,launch,axis+Vector3.UP*.76,1.17,.63,.48)
	_trace(start,end)

func _trace(start:Vector3,end:Vector3,width=.047):
	var axis=start.direction_to(end)
	var tip=start.lerp(end,.72)
	var head=tip-axis*minf(5.,start.distance_to(end)*.22)
	var side=axis.cross(effects.eye-tip).normalized()*width
	var strip=ImmediateMesh.new()
	var glow=StandardMaterial3D.new()
	glow.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.cull_mode=BaseMaterial3D.CULL_DISABLED
	glow.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.vertex_color_use_as_albedo=true
	glow.emission_enabled=true
	glow.emission=Color("ffaf62")
	glow.emission_energy_multiplier=2.4
	strip.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP,glow)
	strip.surface_set_color(Color(1.,.45,.14,.0))
	strip.surface_add_vertex(head+side*.42)
	strip.surface_add_vertex(head-side*.42)
	strip.surface_set_color(Color(1.,.83,.56,.9))
	strip.surface_add_vertex(tip+side)
	strip.surface_add_vertex(tip-side)
	strip.surface_end()
	var node=MeshInstance3D.new()
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.mesh=strip
	add_child(node)
	traces.append({node=node,end=effects.now+.064})

# [FICTIONAL] Brief local contact, no blast disc or crater. Repeated
# sliding metal can creak without shedding a fresh pile each tick.
func roll(event,clock:float,rubble:Array):
	var quiet=event.get("quiet",false)
	var family="metal"
	var scale=.44
	match event.kind:
		&"plant":
			family="stone" if event.index==4 else ("leaves" if event.index==0 else "timber")
			scale=.36 if event.index in [4,0] else .61
		&"bay":
			family=rubble.back().family if not rubble.is_empty() else "stone"
			scale=.91
		&"post":
			if event.label in ["linewood","linetwin","stake"]: family="timber"
			elif event.label=="waystone": family="stone"
			scale=.34
		&"stock",&"yard":
			family="metal" if event.label in ["reels","hopper","store"] else ("stone" if event.label in ["stops","pots"] else "timber")
			scale=.67
		&"car": scale=.54
	var p:Vector2=event.pos
	var point=Vector3(p.x,terrain.height(p)+.267,p.y)
	if event.first and not (event.kind==&"plant" and event.index==4):
		if rubble.is_empty():
			chips.scatter(p,scale,family,clock,options.quality,quiet,PackedVector3Array([point]),event.direction)
		else:
			for debris in rubble:
				chips.scatter(debris.p,scale,family,clock,options.quality,quiet,debris.sources,event.direction)
	if quiet: return
	if event.first:
		var slide=event.direction*clampf(.213+.061*event.speed,.218,1.194)
		effects.billows.panel_contact(terrain,p,slide,scale*1.38,family!="stone",clock)
	mix.press(event,point,family,clock)

func cue(event: Dictionary):
	var entity = sim.entities.get(event.get("id", 0))
	var p = Vector3.ZERO
	# The match emits observed local incidents plus command-wide notices.
	# A click, sector report or queue acknowledgement never places a world cue
	# at the destination of a command in unexplored territory.
	if event.type in ["hit", "blast", "breach", "spawn", "build", "finish", "launch"]:
		var point = event.pos
		p = Vector3(point.x, terrain.height(point), point.y)
		if entity != null and entity.air and entities_by_id.has(entity.id):
			p = entities_by_id[entity.id].global_position
		p = event.get("contact",p)
		if event.type in ["hit", "blast", "breach", "launch"]: effects.disturb(event, p)
	mix.event(event, p, entity)
