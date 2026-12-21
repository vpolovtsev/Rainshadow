extends Node
# [FICTIONAL] Audio and visual effects use authored game timing and response curves.

# Each match owns its buses. Overlapping scene teardown must not change the
# next field's levels, or the enclosing application's Master bus.
const LOOP = ["air", "gust", "rain", "city", "dawn", "night", "diesel", "patrol_low", "patrol_high", "tracks", "tyres", "shaft", "blade0", "blade1", "blade2", "blade3",
	"reheat0", "reheat1", "reheat2", "reheat3", "bypass0", "bypass1", "canopy0", "canopy1", "drone", "turbine", "hearth", "crackle"]
const JetVoice=preload("res://code/atmos/jet_voice.gd")
const SkyClock=preload("res://code/sky_clock.gd")
const RANGE = [0., 0., 22., 20., 11., 11., 7., 57., 43., 15.]
const PROFILE = ["", "", "diesel", "diesel", "drone", "drone", "drone", "turbine", "blade0", "diesel"]
const TONE = [1., 1., .85, .79, .86, 1.02, 1.23, .94, 1., 1.03]
const N_MOTORS = 8
const BUS = ["Mix", "Ambience", "Motion", "Interface", "Encounters"]
var sim
var terrain
var climate: int
var rng = RandomNumberGenerator.new()
var clips = preload("res://audio/field.gd").STREAMS
var buses = {}
var air = {}
var world = []
var desk = []
var steps = []
var landings=[]
var benches=[]
var panes=[]
var next_glass=[-INF,-INF]
var next_pressure={}
var previous_step={}
var strikes = []
var burning=preload("res://code/atmos/fire_audio.gd").new()
var engines = []
var rotor_near=.0
var nearest=.0
var thunder: AudioStreamPlayer
var next_roll = 0.0
var last = {}
var paused = false
var pending_pause=[]
var held_impacts={}
var muted = false
var short_list = []
var ranking = []
var ended = false
var lowpass = AudioEffectLowPassFilter.new()
var highpass = AudioEffectHighPassFilter.new()

func setup(game, field, weather):
	set_physics_process(false)
	sim = game
	terrain = field
	climate = weather
	rng.seed = sim.cfg.seed + 30211
	for channel in BUS:
		var index = AudioServer.bus_count
		AudioServer.add_bus()
		var key = StringName("Valley.%s.%s" % [get_instance_id(), channel])
		AudioServer.set_bus_name(index, key)
		buses[channel] = key
		if channel != "Mix": AudioServer.set_bus_send(index, buses.Mix)
	var ceiling = AudioEffectHardLimiter.new()
	ceiling.ceiling_db = -1.4
	AudioServer.add_bus_effect(_index("Mix"), ceiling)
	lowpass.cutoff_hz = 3780.0
	highpass.cutoff_hz = 295.0
	AudioServer.add_bus_effect(_index("Interface"), lowpass)
	AudioServer.add_bus_effect(_index("Interface"), highpass)
	for key in LOOP:
		clips[key].loop = true
	burning.setup(self)
	for i in 4: desk.append(_flat("Interface"))
	for i in 8: steps.append(_local("Motion"))
	for i in 10: landings.append(_local("Motion"))
	for i in 6: benches.append(_local("Motion"))
	for i in 6: panes.append(_local("Encounters"))
	for i in 12: strikes.append(_local("Encounters"))
	for i in N_MOTORS:
		engines.append({id=0, motor=_local("Motion"), ground=_local("Motion"), intake=null, patrol=false, descent=null, jet=null,
			load_ratio=.0, gain=0., phase=0., fading=false})
	for layer in ["air", "gust", "rain", "dawn", "night", "city"]:
		if layer == "rain" and climate != 2: continue
		if layer == "city" and sim.cfg.region != 2: continue
		if layer in ["dawn", "night"] and (sim.cfg.region == 4 or climate == 3): continue
		var sound = _flat("Ambience")
		sound.stream = clips[layer]
		sound.volume_db = -60.0
		sound.play(rng.randf() * sound.stream.get_length())
		air[layer] = sound
	if climate == 2:
		thunder = _flat("Ambience")
		thunder.stream = clips.thunder
		next_roll = rng.randf_range(36.0, 84.0)

func _exit_tree():
	set_physics_process(false)
	pending_pause.clear()
	held_impacts.clear()
	burning.stop()
	for player in world: player.stop()
	for player in desk: player.stop()
	for i in range(BUS.size() - 1, -1, -1):
		if buses.has(BUS[i]): AudioServer.remove_bus(_index(BUS[i]))

func _index(channel):
	return AudioServer.get_bus_index(buses[channel])

func settings(gfx):
	muted = gfx.volume <= 0.
	if muted: held_impacts.clear()
	var radio = gfx.bank == 1
	AudioServer.set_bus_mute(_index("Mix"), muted)
	AudioServer.set_bus_volume_db(_index("Mix"), linear_to_db(maxf(.0001, gfx.volume)))
	AudioServer.set_bus_volume_db(_index("Ambience"), -10.0 if radio else 0.0)
	AudioServer.set_bus_volume_db(_index("Motion"), -5.5 if radio else 0.0)
	AudioServer.set_bus_volume_db(_index("Encounters"), -5.0 if radio else 0.0)
	AudioServer.set_bus_volume_db(_index("Interface"), 3.0 if radio else 0.0)
	for i in 2: AudioServer.set_bus_effect_enabled(_index("Interface"), i, radio)

func _flat(channel):
	var player = AudioStreamPlayer.new()
	add_child(player)
	player.bus = buses[channel]
	if channel != "Interface": world.append(player)
	return player

func _local(channel):
	var player = AudioStreamPlayer3D.new()
	add_child(player)
	player.bus = buses[channel]
	player.attenuation_filter_cutoff_hz = 4200.0
	player.attenuation_filter_db = -14.0
	player.panning_strength = .84
	world.append(player)
	return player

# [FICTIONAL] A spatial sound can be requested on the same frame as a
# hold. Until the next audio update its playback can still be pending.
# Silence the field immediately and retry only the outstanding voices.
func _hold(sound):
	sound.stream_paused=true
	if sound.playing and not sound.stream_paused and sound not in pending_pause:
		pending_pause.append(sound)
		set_physics_process(true)

func _physics_process(_delta):
	for i in range(pending_pause.size()-1,-1,-1):
		var sound=pending_pause[i]
		sound.stream_paused=true
		if sound.stream_paused or not sound.playing:
			pending_pause.remove_at(i)
	if pending_pause.is_empty(): set_physics_process(false)

func pause_world(frozen):
	if paused == frozen: return
	paused=frozen
	pending_pause.clear()
	set_physics_process(false)
	for bus in ["Ambience","Motion","Encounters"]:
		AudioServer.set_bus_mute(_index(bus),frozen)
	for sound in world:
		if frozen: _hold(sound)
		else: sound.stream_paused=false
	if not frozen and not held_impacts.is_empty(): _resume_impacts()

func _volume(player, db):
	# Inverse distance is capped at the authored near-field level, even if
	# the lens crosses the source. Godot low-passes the distant tail.
	player.volume_db = db
	player.max_db = db

func _place(player, stream, p, size, db, pitch, loop=false, cursor=0.):
	player.stream = stream
	player.global_position = p
	player.pitch_scale = pitch
	player.unit_size = size
	player.max_distance = size * 14.0
	_volume(player, db)
	player.play(rng.randf() * stream.get_length() if loop else cursor)
	if paused: _hold(player)

func _available(pool):
	for sound in pool:
		if not sound.playing: return sound
	return null

func _permit(group, ms):
	var now = Time.get_ticks_msec()
	if now < last.get(group, 0): return false
	last[group] = now + ms
	return true

func _desk(key, gap, db, group=""):
	if not _permit(group if group != "" else key, gap): return
	var sound = _available(desk)
	if sound == null: sound = desk.back()
	sound.stream = clips[key]
	sound.volume_db = db
	sound.pitch_scale = rng.randf_range(.95, 1.05) if key == "ui" else 1.0
	sound.play()

# [FICTIONAL] A held Sandbox edit is silent until the world moves.
# Retain just the most recent contact and collapse. Single stepping
# consumes the sound's duration on the field clock, even in silence.
func _impact(group, interval, key, point, size, level):
	if paused:
		var lab=sim.get("sandbox")
		if lab and lab.frozen and not muted:
			held_impacts[group]={at=sim.time, key=key, point=point, size=size,
				level=level, interval=interval, pitch=rng.randf_range(.9,1.09)}
		return
	if _permit(group,interval): _positional(key,point,size,level)

func _resume_impacts():
	if not muted:
		for group in held_impacts:
			var cue=held_impacts[group]
			var cursor=(sim.time-cue.at)*cue.pitch
			var stream=clips[cue.key]
			if cursor<.0 or cursor>=stream.get_length(): continue
			var source=_available(strikes)
			if source==null: break
			last[group]=Time.get_ticks_msec()+cue.interval
			_place(source,stream,cue.point,cue.size,cue.level,cue.pitch,false,cursor)
	held_impacts.clear()

func _positional(key, p, size, db):
	if paused: return
	var source = _available(strikes)
	if source == null: return
	_place(source, clips[key], p, size, db, rng.randf_range(.9, 1.09))

# [FICTIONAL] The visible water surface selects the splash. A dry step on
# a raised porch above the same point still uses the ordinary ground set.
func step_bank(p:Vector3,road:float,field,weather:int):
	if field and field.rain:
		var point=Vector2(p.x,p.z)
		var level=field.rain.depth_at(point)
		if level>.014 and absf(p.y-field.height(point))<.116:
			return "edge" if level<.127 else "wade"
	if weather==3 or sim.cfg.region==4: return "frost"
	if weather==2 and road<.83: return "wet"
	return "hard" if road>.62 else "dry"

func step_take(surface):
	var bank=clips[surface]
	var previous=previous_step.get(surface,-1)
	var pick=rng.randi_range(0,bank.size()-(2 if previous>=0 else 1))
	if previous>=0 and pick>=previous: pick+=1
	previous_step[surface]=pick
	return bank[pick]

func stop_steps():
	for player in steps: player.stop()
	last.erase("step_l")
	last.erase("step_r")

func contact(p, road, left:bool,field=null,weather=-1):
	if muted or paused or not _permit("step_l" if left else "step_r",38): return
	var source = _available(steps)
	if source == null: return
	var surface=step_bank(p,road,field if field else terrain,weather if weather>=0 else climate)
	_place(source,step_take(surface),p,4.8,rng.randf_range(-9.,-5.),rng.randf_range(.91,1.08))

# [FICTIONAL] A close break has a short onset and a separate impact.
# Each group uses the field clock. Pausing or replaying the study therefore
# cannot dump a backlog of tiny hits into the next scene.
func glass(point:Vector3,time:float,count:int,landed:bool,raised:bool):
	if paused or muted or count<1: return
	var group=int(landed)
	if time<next_glass[group]: return
	var player=_available(panes)
	if not player: return
	var key="slivers" if landed else ("splinter" if count>=9 else "pane")
	var strength=clampf(sqrt(float(count)/27.),.12,1.)
	var level=lerpf(-20.,-8.,strength)
	var rate=rng.randf_range(.878,1.066)
	if landed:
		level-=3.9 if raised else 2.3
		rate*=.91 if raised else 1.045
	_place(player,step_take(key),point,5.8,level,rate)
	next_glass[group]=time+(.256 if landed else (.311 if count>=9 else .168))

# [FICTIONAL] Site sounds are short one-shots. Even at maximum speed
# the next stroke cannot steal a walking voice or halt an engine.
func press(event,point:Vector3,family:String,clock:float):
	if paused or muted: return
	var key="buckle" if family=="metal" else ("stone" if family=="stone" else "fibre")
	if not event.first and (event.kind!=&"car" or event.sheet.last_impulse<.0036): return
	if clock<next_pressure.get(key,-INF): return
	var player=_available(strikes)
	if not player: return
	var force=clampf(.219+.073*event.speed,.268,1.)
	var stream=clips.stone if key=="stone" else step_take(key)
	var gain=lerpf(-11.,-4.,force)-(.0 if event.first else 4.3)
	_place(player,stream,point,7.1,gain,rng.randf_range(.88,1.079))
	next_pressure[key]=clock+(.271 if key=="buckle" else .126)

func construction(point:Vector3,take:String,level:float):
	if paused or muted: return
	var voice=_available(benches)
	if not voice: return
	var size=5.4 if take=="cradle" else 4.1
	_place(voice,step_take(take),point,size,level,rng.randf_range(.953,1.058))

# [FICTIONAL] Use the part that contacted the surface. A single
# sound pasted to the start of a fall would run before the weight lands.
func landing(point:Vector3,cue:String,rate:float):
	if paused or muted: return
	var voice=_available(landings)
	if not voice: return
	var kind="fall_"+cue
	var gain=-9.2
	var size=4.8
	if cue=="shift": gain=-13.3
	elif cue=="metal": gain=-9.1
	elif cue=="buckle": gain=-9.7
	else:
		var road=terrain.road(Vector2(point.x,point.z)) if terrain and terrain.has_method("road") else .0
		var surface=step_bank(point,road,terrain,climate)
		if cue=="heel" or cue=="knees":
			kind=surface
			gain=-11.1 if cue=="heel" else -9.3
		elif cue=="weight":
			gain=-4.9
			size=7.4
			if surface=="hard": kind="fall_firm"
		if surface in ["edge","wade"]: kind=surface
	var level=gain+lerpf(-3.2,1.25,smoothstep(.0,3.56,rate))
	var speed=rng.randf_range(.908,1.058)*(.87 if cue=="knees" else 1.)
	_place(voice,step_take(kind),point,size,level,speed)


func stop_landings():
	for voice in landings: voice.stop()


func stop_work():
	for voice in benches: voice.stop()

func stop_glass():
	for voice in panes: voice.stop()
	next_glass=[-INF,-INF]

func event(ev, p, entity):
	if muted: return
	match ev.type:
		"ui": _desk("ui", 60, -16.)
		"confirm": _desk("confirm", 112, -7.)
		"reject": _desk("reject", 145, -5.)
		"move", "order":
			if ev.has("linked"):
				if sim.time > .5: _desk("connected" if ev.linked else "isolated", 4000, -10., "link")
			elif ev.has("contested"):
				if ev.contested:
					for s in sim.sectors:
						if s.pos == ev.pos and s.team == 0:
							_desk("contest", 4200, -7.)
							break
			elif ev.has("phase"):
				if sim.orbit.team == 0:
					if ev.phase in ["blocked", "interrupted"]: _desk("contest", 1300, -6.)
					else: _desk("confirm", 112, -7.)
			elif ev.get("delayed", false): _desk("isolated", 1400, -9., "link")
			else: _desk("confirm", 112, -7.)
		"build":
			_positional("assembly", p, 25., -8.)
			if entity != null and entity.owner == 0: _desk("confirm", 112, -7.)
		"spawn", "finish":
			if ev.has("winner"):
				if not ended: _desk("won" if ev.winner == 0 else "defeat", 2500, -4.)
				ended = true
			elif ev.has("phase"):
				if sim.orbit.team == 0: _desk("uplink" if ev.phase == "active" else "ready", 700, -6.)
			else:
				if entity != null and entity.owner == 0: _desk("ready", 850, -8.)
				_positional("assembly", p, 19., -11.)
		"capture":
			if ev.get("team", -1) == 0: _desk("capture", 1250, -6.)
		"launch":
			_positional("depart", p, 95., -4.)
			if sim.orbit.team == 0: _desk("uplink", 3000, -6.)
		"lost":
			if ev.get("owner", -1) == 0:
				if ev.building and ev.kind == 0:
					_desk("defeat", 2500, -4.)
					ended = true
				else: _desk("lost", 2800, -8.)
		"hit":
			var key = "metal" if entity != null and not entity.building and entity.kind > 1 else ("stone" if terrain.road(ev.pos) > .48 else "contact")
			_impact("hit",69,key,p,24.,-5.)
		"blast":
			if ev.get("airfall",false): return
			_impact("blast",108,"settle" if ev.get("radius",4.)>4.5 else "break",p,57.,-3.)

func _level(sound, db, follow):
	sound.volume_db = lerpf(sound.volume_db, db, follow)

func update_air(eye, dt):
	var hour = SkyClock.hour(sim.cfg,sim.time)
	var day = smoothstep(-.15, .24, sin((hour - 6.37) * TAU / 24.))
	var above = smoothstep(12., 160., eye.y)
	var exposed = sim.cfg.region in [3, 4] or climate == 3
	var f = 1.0 - exp(-dt * 3.6)
	_level(air.air, -8.0 - 6.5*rotor_near - 5.0 * above - (4.0 if climate == 2 else 0.), f)
	_level(air.gust, (-14. if exposed else -21.) - 4.*rotor_near + 8. * above, f)
	if air.has("city"): _level(air.city, -16. - 5. * above, f)
	if air.has("dawn"):
		var hush = (9.0 if climate == 2 else 0.0) + (9.0 if sim.cfg.region == 3 else 0.) + 15.0 * above
		_level(air.dawn, lerpf(-55., -13. if sim.cfg.region == 1 else -17., day) - hush - 24.*burning.nearby - 21.*rotor_near, f)
		_level(air.night, lerpf(-21., -53., day) - hush - 17.*burning.nearby - 14.*rotor_near, f)
	if climate == 2:
		_level(air.rain, -7.5 - 6.0 * above, f)
		if sim.time > next_roll and not thunder.playing:
			thunder.volume_db = rng.randf_range(-16., -12.)
			thunder.pitch_scale = rng.randf_range(.84, .98)
			thunder.play()
			next_roll = sim.time + rng.randf_range(72., 184.)

func begin_audition():
	short_list.clear()
	ranking.clear()

func audition(e, d2):
	if muted or e.get("hp",1.)<=.0: return
	var r = RANGE[e.kind]
	var cost = d2 / (r * r)
	if cost > 130.: return
	if not e.air and e.vel.length_squared() < .16: cost *= 3.6
	for v in engines:
		if v.id == e.id:
			cost *= .76
			break
	if ranking.size() == N_MOTORS and cost >= ranking.back(): return
	var slot = ranking.bsearch(cost)
	ranking.insert(slot, cost)
	short_list.insert(slot, e.id)
	if ranking.size() > N_MOTORS:
		ranking.pop_back()
		short_list.pop_back()

func finish_audition(roots):
	for v in engines:
		if v.id == 0: continue
		v.fading = not short_list.has(v.id)
		if not v.fading: short_list.erase(v.id)
	for v in engines:
		if short_list.is_empty(): break
		if v.id != 0: continue
		var id = short_list.pop_front()
		var e = sim.entities[id]
		var p = roots[id].global_position
		v.id = id
		v.phase = TONE[e.kind] * rng.randf_range(.95, 1.05)
		v.gain = 0.
		v.fading = false
		v.patrol=e.get("design",-1)==13
		if v.patrol:
			# A quiet approach and a close pass from the same recording.
			# Keep both voices running so there is no restart on a turn.
			if not v.intake: v.intake=_local("Motion")
			v.phase*=[.971,1.056,1.119,.924][e.faction]
			v.load_ratio=clampf(e.vel.length()/maxf(1.,e.pace),.0,1.)
			_place(v.intake,clips.patrol_high,p,RANGE[e.kind],-60.,v.phase,true)
		if e.kind==7:
			v.jet=JetVoice.new().start(self,v,e.faction,p)
			continue
		if e.kind==8:
			# A rotary-wing unit has no tread layer. Reuse that voice for
			# the independently accelerating engine above the crew.
			v.phase=lerpf(1.,v.phase,.307)
			_place(v.ground,clips.shaft,p,RANGE[e.kind]*.617,-60.,v.phase,true)
			_place(v.motor,clips["blade%d"%e.faction],p,RANGE[e.kind],-60.,v.phase,true)
			continue
		_place(v.motor,clips.patrol_low if v.patrol else clips[PROFILE[e.kind]],p,RANGE[e.kind],-60.,v.phase,true)
		if not e.air:
			_place(v.ground, clips.tyres if e.kind == 9 else clips.tracks, p, RANGE[e.kind] * .72, -60., v.phase, true)

func _release(v):
	v.motor.stop()
	v.ground.stop()
	if v.intake:
		v.intake.stop()
		v.intake.panning_strength=.84
	v.jet=null
	v.patrol=false
	v.descent=null
	v.id = 0

func descending(arrival):
	for v in engines:
		if v.id==arrival.unit_id:
			if v.jet:
				v.ground.stop()
				if v.intake: v.intake.stop()
			v.descent=arrival
			return
	# [FICTIONAL] A replay or a paused, newly spawned unit can have no
	# previous audition. Start on a free channel, preserving other motors.
	if muted or arrival.quiet: return
	for v in engines:
		if v.id: continue
		var k=8 if arrival.air.rotary else 7
		var at=arrival.air.global_position
		v.id=arrival.unit_id
		v.descent=arrival
		v.fading=false
		v.gain=1.
		v.phase=TONE[k]
		if k==8:
			_place(v.ground,clips.shaft,at,RANGE[k]*.617,-60.,v.phase,true)
			_place(v.motor,clips["blade%d"%arrival.style],at,RANGE[k],-60.,v.phase,true)
		else:
			_place(v.motor,clips["reheat%d"%arrival.style],at,RANGE[k],-60.,v.phase,true)
		return

func stop_air():
	for v in engines:
		if v.descent: _release(v)
	rotor_near=.0
	nearest=.0

func _fading_flight(v,eye,dt,ease):
	var drop=v.descent
	if muted or drop.finished or not is_instance_valid(drop.air):
		_release(v)
		return
	var p=drop.air.global_position
	var doppler=clampf(drop.body.speed.dot(p.direction_to(eye))/343.,-.14,.14)
	if drop.contact:
		v.gain=move_toward(v.gain,.0,dt*(1.803 if drop.air.rotary else 4.28))
	if v.gain<=.0001 and drop.contact:
		_release(v)
		return
	if drop.air.rotary:
		_flight_mix(v,drop.air,drop.style,eye,doppler,.0,ease)
	else:
		v.motor.global_position=p
		nearest=maxf(nearest,v.gain*(1.-smoothstep(42.,141.,p.distance_to(eye))))
		var pitch=(1.+doppler)*v.phase*(1.-smoothstep(.0,drop.drop.duration,drop.frame*drop.DT)*.42)
		v.motor.pitch_scale=lerpf(v.motor.pitch_scale,pitch,ease)
		_volume(v.motor,linear_to_db(maxf(.00001,v.gain))+1.9)

func _flight_mix(v,craft,style:int,eye:Vector3,doppler:float,speed:float,ease:float):
	var power=clampf(craft.spool,.0,1.06)
	var hub=craft.body.to_global(craft.crown.position)
	var column=craft.body.global_basis.y
	v.ground.global_position=hub-column*1.416+craft.body.global_basis.z*1.226
	v.motor.global_position=hub
	var away=hub.direction_to(eye)
	var close=1.-smoothstep(1.73,6.84,hub.distance_to(eye))
	var circle=1.-absf(away.dot(column))
	var load_factor=clampf(craft.lift,.0,1.)
	# The turbine starts first. Keep some spin under the decaying blades
	# until both are quiet. The slower layer keeps its own pulse train.
	var shaft=sqrt(power)
	var turbine=[1.042,1.188,.858,1.019][style]
	var rpm=v.phase*(.234+.796*shaft+doppler+.022*speed)*turbine
	v.ground.pitch_scale=lerpf(v.ground.pitch_scale,rpm,ease)
	var beat=v.phase*(maxf(.161,power)+doppler+.014*speed)
	v.motor.pitch_scale=lerpf(v.motor.pitch_scale,beat,ease)
	var whine=v.gain*smoothstep(.081,.537,shaft)*(.384-.129*load_factor+.134*close)
	var pulse=v.gain*smoothstep(.153,.776,power)*(.39+.537*load_factor+.141*circle)
	# A running rotor masks the quieter bed near the camera. Preserve
	# intelligibility of other unit cues in an overhead command view.
	var near=1.-smoothstep(31.,107.,hub.distance_to(eye))
	nearest=maxf(nearest,near*v.gain*smoothstep(.141,.84,power))
	_volume(v.ground,-6.3+near*3.3+linear_to_db(maxf(.00001,whine)))
	_volume(v.motor,-5.82+near*6.2-3.6*close+linear_to_db(maxf(.00001,pulse)))


func update_motors(eye, dt, roots):
	var ease = 1. - exp(-8.5 * dt)
	nearest=.0
	for v in engines:
		if v.id == 0: continue
		if v.descent:
			_fading_flight(v,eye,dt,ease)
			continue
		var e = sim.entities.get(v.id)
		if muted or e == null or not e.visible or not roots.has(v.id) or e.get("hp",1.)<=.0:
			_release(v)
			continue
		var p = roots[v.id].global_position + Vector3.UP * (.12 if e.air else .82)
		v.gain = move_toward(v.gain, 0. if v.fading else 1., dt * 6.2)
		if v.fading and v.gain == 0.:
			_release(v)
			continue
		if v.jet:
			v.jet.update(self,v,roots[v.id],eye,dt)
			continue
		var speed = minf(1., e.vel.length() / maxf(1., e.pace))
		var doppler = clampf(Vector3(e.vel.x, 0., e.vel.y).dot(p.direction_to(eye)) / 343., -.085, .085)
		if e.kind==8:
			_flight_mix(v,roots[v.id],e.faction,eye,doppler,speed,ease)
			continue
		var rpm = v.phase * (1. + doppler + (.055 if e.air else .29) * speed)
		if v.patrol:
			var response=4.46 if speed>v.load_ratio else 2.214
			v.load_ratio=lerpf(v.load_ratio,speed,1.-exp(-response*dt))
			rpm=v.phase*(.935+doppler+.232*v.load_ratio)
			v.intake.global_position=p-roots[v.id].global_basis.z*1.076
			var high=v.phase*(.802+.268*v.load_ratio+doppler+.122*maxf(.0,speed-v.load_ratio))
			v.intake.pitch_scale=lerpf(v.intake.pitch_scale,high,ease)
		v.motor.global_position = p
		v.motor.pitch_scale = lerpf(v.motor.pitch_scale, rpm, ease)
		var db = linear_to_db(maxf(.001, v.gain))
		if e.air:
			_volume(v.motor, db - 11.)
		else:
			var level=db+lerpf(-16.,-7.5,speed)
			if v.patrol:
				var blend=.071+.842*smoothstep(.036,.91,v.load_ratio)
				_volume(v.motor,level+linear_to_db(cos(blend*PI*.5)))
				_volume(v.intake,level+linear_to_db(sin(blend*PI*.5)))
			else: _volume(v.motor,level)
			v.ground.global_position = p - Vector3.UP * .61
			v.ground.pitch_scale = lerpf(v.ground.pitch_scale, .59 + speed * .67, ease)
			_volume(v.ground, db - 11. + linear_to_db(maxf(.001, speed)))
	rotor_near=lerpf(rotor_near,nearest,1.-exp(-dt*(6.71 if nearest>rotor_near else 1.32)))
