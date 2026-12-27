extends Node3D
# [FICTIONAL] RTS world clock, event timing and visual effects use game assumptions.

const Book = preload("res://code/book.gd")
const Optics=preload("res://code/optics.gd")
const SkyClock=preload("res://code/sky_clock.gd")
const STEP = 1./30.
const Sampling=preload("res://code/sampling.gd")
const DEFAULTS = {quality=1,sampling=Sampling.DEFAULT,bounce=1,sun_rays=true,reflections=1,mist=true,
	night_vision=true,vsync=false,fullscreen=false,fps=false,limit=120,volume=.72,bank=0,motion=true,optics=Optics.FIELD}
const MODULES = ["terrain","hamlet","growth","people","column","flight","drones","atmos","port","daylight","survey","menu","desk","reticle","company","match","controls","camera"]
var cfg = {faction=0,region=0,weather=1,light=1,day_minutes=SkyClock.DEFAULT,seed=17091,start_seed=0,players=2,ffa=false}
var gfx = DEFAULTS.duplicate()
var frame_trace # Enabled only in an explicit timing inspection.
var mode = "brief"
var ids = []
var nodes = {}
var hidden = false
var orbit = false
var speed = 2
var tool = "select"
var blueprint = -1
var message = ""
var busy = true
var refresh_due = 0.
var sim
var camera
var company
var terrain
var reticle
var controls
var hamlet
var growth
var lighting
var smoke_light=preload("res://code/atmos/screen_volume.gd").new()
var survey
var port
var atmos
var desk
var menu
var world
var _reticle_layer
var _libraries = {}
var _artists = []
var _splash
var _caption
var _elapsed = 0.0
var _message_time = 0.
var _accum = 0.
var _next_preview = -1.
var _return_mode = "brief"
var _brief = true
var studies
var daybar
var _preferences:String
var _state = {}
var _scripted = false
var _closing = false
var _deployments=RandomNumberGenerator.new()


func _new_starts():
	var next=_deployments.randi_range(10000,99999)
	if next==cfg.start_seed: next=10000 if next==99999 else next+1
	cfg.start_seed=next


func _next_match():
	# Preserve the two numbers across a restart or a Sandbox reset.
	# Returning from a completed or abandoned match is a new draw.
	if cfg.start_seed: _new_starts()
	_load_field(true)


func _startup_frame():
	if DisplayServer.get_name()=="headless":
		await get_tree().process_frame
	else:
		await RenderingServer.frame_post_draw

func _ready():
	get_window().min_size = Vector2i(1280,720)
	if DisplayServer.get_name()=="headless" and "--inspect-field" in OS.get_cmdline_user_args():
		# Only the dummy viewport accepts an explicit logical test size.
		for arg in OS.get_cmdline_user_args():
			if not arg.begins_with("--logic-size="): continue
			var dims=arg.trim_prefix("--logic-size=").split("x")
			if dims.size()==2:
				get_window().size=Vector2i(clampi(int(dims[0]),1280,3840),clampi(int(dims[1]),720,2160))
	if not Book.configure():
		get_tree().quit(2)
		return
	if "--edit-balance" in OS.get_cmdline_user_args():
		set_process(false)
		add_child(load("res://code/balance_editor.gd").new())
		return
	if "--check-balance" in OS.get_cmdline_user_args():
		print("Balance file ",Book.loaded_from if not Book.loaded_from.is_empty() else "built-in")
		print("Balance errors ",Book.issues.size())
		print("Income per hectare ",Book.rate)
		print("Fortification price ",Book.rules.fortification_price)
		print("Barracks price ",Book.BUILDINGS[1].cost)
		for f in Book.FACTIONS.size():
			for k in Book.CODES.size():
				var spec = Book.unit(k,f)
				print("%s / %s   cost %d   hp %d   contact %d"%[Book.FACTIONS[f],Book.CODES[k],spec.cost,spec.hp,spec.contact])
		get_tree().quit(0 if Book.issues.is_empty() else 1)
		return
	_preferences = OS.get_executable_path().get_base_dir().path_join("display.cfg")
	_scripted = "--inspect-field" in OS.get_cmdline_user_args()
	if not _scripted: _new_starts()
	elif "--deployments" in OS.get_cmdline_user_args():
		_deployments.seed=9516
		_new_starts()
	var saved = ConfigFile.new()
	if not _scripted and saved.load(_preferences)==OK:
		for k in gfx: gfx[k] = saved.get_value("display",k,gfx[k])
		# On older installations false/true means Off/Screen.
		gfx.sampling = Sampling.saved(gfx.sampling)
		gfx.reflections = reflection_mode(gfx.reflections)
		gfx.optics = Optics.saved(gfx.optics)
	_window()
	_opening()
	# The script compiler recursively resolves dependent scenes. Requesting
	# several such scripts from the worker pool can race those nested loads.
	await _startup_frame()
	for key in MODULES:
		var path = "res://code/"+key+".gd"
		_libraries[key] = load(path)
		if not _libraries[key] or not _libraries[key].can_instantiate():
			_caption.text = "Cannot open "+path
			push_error(_caption.text)
			return
		_caption.text = "  CONNECTING   /   %02d    ·    %s"%[_libraries.size(),key.to_upper()]
		if key in ["growth","flight","port","daylight"]: await _startup_frame()
	camera = _attach("camera",self)
	lighting = _attach("daylight",self)
	lighting.quality(gfx)
	camera.profile=gfx.optics
	lighting.shutter.profile=gfx.optics
	var people = _libraries.people.new()
	var column = _libraries.column.new()
	if DisplayServer.get_name()!="headless":
		await column.prepare_wreck(self)
		preload("res://code/sandbox_pick.gd").prepare_rubber()
	var flight = _libraries.flight.new()
	var drones = _libraries.drones.new()
	_artists = [people,people,column,column,drones,drones,drones,flight,flight,column]
	_reticle_layer = CanvasLayer.new()
	add_child(_reticle_layer)
	_reticle_layer.layer = 1
	reticle = _attach("reticle",_reticle_layer)
	controls = _attach("controls",self)
	desk = _libraries.desk.new()
	menu = _libraries.menu.new()
	for ui in [desk,menu]:
		ui.action.connect(action)
		add_child(ui)
	desk.layer = 3
	menu.layer = 6
	var instruments=CanvasLayer.new()
	instruments.layer=8
	add_child(instruments)
	daybar=preload("res://code/desk/daybar.gd").new()
	daybar.game=self
	instruments.add_child(daybar)
	await _load_field(true)
	get_tree().auto_accept_quit = false
	get_window().close_requested.connect(shutdown)
	if _scripted:
		var check = load("res://code/inspection.gd").new()
		add_child(check)
		check.run(self)

func shutdown(code:int=0):
	if _closing: return
	_closing = true
	# A close can arrive during the two frame hand-off between valleys.
	while busy: await get_tree().process_frame
	busy = true
	# AudioStreamPlayer.stop queues a fade on the audio thread. Removing
	# these voices in the final SceneTree teardown can leave the playbacks
	# referenced when the driver stops. Drain on the real mix clock, not
	# simulation time (the match can be paused or running accelerated).
	preload("res://code/flight/hangar.gd").close()
	smoke_light.shutdown()
	lighting.rays.shutdown()
	atmos.remove_child(atmos.mix)
	atmos.mix.queue_free()
	await _drain_sound(get_tree())
	get_tree().quit(code)

static func _drain_sound(tree: SceneTree) -> void:
	var headless = DisplayServer.get_name() == "headless"
	var boundary = Time.get_ticks_usec()
	var deadline = boundary + 250000
	var buffers = 0
	while buffers < 2 and Time.get_ticks_usec() < deadline:
		# A fixed-rate replay can burn through its entire frame budget in
		# less than one dummy-device buffer. Yield CPU time during shutdown.
		if headless: OS.delay_msec(4)
		await tree.process_frame
		var mixed = Time.get_ticks_usec() - roundi(AudioServer.get_time_since_last_mix()*1e6)
		if mixed > boundary + 500:
			buffers += 1
			boundary = mixed

func _attach(key:String,host):
	var node = _libraries[key].new()
	host.add_child(node)
	return node

func _opening():
	_splash = CanvasLayer.new()
	_caption = Label.new()
	_splash.layer = 99
	add_child(_splash)
	var shade = ColorRect.new()
	shade.color = Color("0b1518")
	_splash.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column = VBoxContainer.new()
	_splash.add_child(column)
	column.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	column.grow_horizontal = Control.GROW_DIRECTION_BOTH
	column.grow_vertical = Control.GROW_DIRECTION_BOTH
	var mark = TextureRect.new()
	mark.texture = preload("res://ui/desk/crest.svg")
	mark.custom_minimum_size.y = 84.
	mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	column.add_child(mark)
	var title = TextureRect.new()
	title.texture = preload("res://ui/menu/rainshadow.svg")
	title.custom_minimum_size = Vector2(322,36)
	title.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	title.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	title.modulate = Color("e1e4da")
	column.add_child(title)
	_caption.add_theme_font_override("font",preload("res://ui/mono.ttf"))
	_caption.add_theme_font_size_override("font_size",13)
	_caption.add_theme_color_override("font_color",Color("94bdb3"))
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_caption)

static func reflection_mode(value) -> int:
	if typeof(value) in [TYPE_BOOL,TYPE_INT]: return clampi(int(value),0,2)
	return DEFAULTS.reflections

func _window():
	if DisplayServer.get_name()=="headless": return
	var target = Window.MODE_FULLSCREEN if gfx.fullscreen else Window.MODE_WINDOWED
	if (get_window().mode == Window.MODE_FULLSCREEN) != gfx.fullscreen: get_window().mode = target
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if gfx.vsync else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = gfx.limit

func _settings(patch):
	gfx.merge(patch,true)
	if patch.has("optics") or patch.has("quality"):
		gfx.optics=Optics.saved(gfx.optics)
		camera.profile=gfx.optics
		lighting.shutter.profile=gfx.optics
		camera.refresh_lens(gfx.quality)
	if "fullscreen" in patch or "vsync" in patch or "limit" in patch: _window()
	if patch.has("sampling"): gfx.sampling=Sampling.saved(gfx.sampling)
	if "sampling" in patch or "quality" in patch or "bounce" in patch or "sun_rays" in patch or "reflections" in patch or "mist" in patch:
		lighting.quality(gfx)
	if patch.has("quality") or patch.has("reflections"):
		terrain.quality(gfx.quality,gfx.reflections>0)
		if studies and studies.earth.field:
			studies.earth.rain_settings()
	if patch.has("quality"):
		growth.quality(gfx.quality)
	atmos.settings(gfx)
	if not _scripted:
		var file = ConfigFile.new()
		for key in gfx: file.set_value("display",key,gfx[key])
		if file.save(_preferences)!=OK: push_warning("Could not save "+_preferences)

func _obstacles():
	camera.blocks(hamlet,port.obstacles)
	return camera.obstacles

var _pending_fragments=true

func _load_field(brief:bool, sandbox:bool=false):
	busy = true
	daybar.reset()
	_next_preview = -1.
	_splash.visible = true
	_caption.text = "  SURVEY   /   %s    ·    %d"%[Book.REGIONS[cfg.region].to_upper(),cfg.seed]
	await get_tree().process_frame
	if world:
		lighting.rays.clear_field()
		remove_child(world)
		world.queue_free()
		await get_tree().process_frame
	world = Node3D.new()
	world.name = "Valley"
	add_child(world)
	sim = _libraries["match"].new()
	sim.setup(cfg,sandbox)
	terrain = _attach("terrain",world)
	terrain.setup(sim)
	_artists[7].humidity=[.957,1.,.763,.127,.641][cfg.region]
	terrain.quality(gfx.quality,gfx.reflections>0)
	camera.setup(terrain,sim,brief)
	lighting.arrange(cfg)
	camera.view(0.,brief,gfx.motion,false,gfx.quality)
	lighting.expose(cfg,0.,camera)
	hamlet = _attach("hamlet",world)
	hamlet.setup(sim,terrain)
	if sim.sandbox: sim.sandbox.props.setup(hamlet)
	port = _attach("port",world)
	port.setup(sim,terrain)
	sim.set_obstacles(port.obstacles)
	hamlet.outdoors=preload("res://code/field/dressing.gd").new()
	world.add_child(hamlet.outdoors)
	var clearings=hamlet.outdoors.setup(sim,terrain,hamlet.yards.clearings)
	var obstacles = _obstacles()
	growth = _attach("growth",world)
	growth.setup(sim,terrain,obstacles+hamlet.yards.clearings,clearings)
	camera.treetops.stands=growth.stands
	growth.quality(gfx.quality)
	terrain.surround(sim,growth)
	company = _attach("company",world)
	company.sandbox_paint=sandbox
	company.setup(sim,hamlet,terrain,_artists)
	nodes = company.roots
	camera.sites = company.sites
	camera.facilities = company.roots
	company.place(1.)
	atmos = _attach("atmos",world)
	atmos.entities_by_id = nodes
	atmos.setup(sim,terrain)
	atmos.effects.screens.pack.device=smoke_light
	atmos.effects.screens.pack.sun=lighting.sun
	port.exhaust.air=atmos.effects
	company.wreck_ready.connect(atmos.watch_debris)
	company.flight_lost.connect(atmos.watch_air)
	company.fallen.contact.connect(atmos.landing)
	company.site_sound.connect(atmos.mix.construction)
	company.garrisons.contact.connect(atmos.mix.construction)
	company.garrisons.steps.connect(atmos.crew_steps)
	atmos.effects.billows.drift.bind(atmos.effects,hamlet.footing,hamlet.winter.skin)
	hamlet.panels.released.connect(atmos.effects.billows.collapse)
	hamlet.chips.released.connect(atmos.effects.billows.flake)
	hamlet.glazing.heard.connect(atmos.mix.glass)
	atmos.effects.press.bind(growth.sod)
	growth.timber.powder=atmos.effects.billows
	atmos.settings(gfx)
	if _pending_fragments and DisplayServer.get_name()!="headless":
		_pending_fragments=false
		var sample=hamlet.panels.prepare(camera,hamlet._material,terrain)
		await atmos.chips.prepare(camera)
		sample.queue_free()
	survey = _attach("survey",world)
	survey.setup(camera,sim)
	reticle.setup(self)
	controls.setup(self)
	_accum = 0.
	_elapsed = 0.
	speed = sim.sandbox.LIVE_RATE if sim.sandbox else 2
	ids.clear()
	orbit = false
	hidden = false
	message = ""
	reset_tool()
	_enter(brief)

func _enter(brief:bool):
	_brief = brief
	mode = "brief" if brief else "play"
	busy = false
	_splash.visible = false
	if not brief:
		camera.home(sim.starts[0],sim.home_yaw,not sim.sandbox)
		cue("confirm")
		if not sim.sandbox:
			_message(Book.balance_notice if not Book.balance_notice.is_empty() else "Push the green front outward to increase income   /   F1   Field notes",6.2)
	_update_ui()

func _update_ui():
	_state = {mode=mode,cfg=cfg,gfx=gfx,ray_capable=lighting.rays.capable,sim=sim,terrain=terrain,ids=ids,speed=speed,message=message,tool=tool,
		blueprint=blueprint,yaw=camera.rotation.y,center=camera.focus,span=camera.span,hour=lighting.hour,
		fps=float(Engine.get_frames_per_second()),hidden=hidden,orbit=orbit,labels=reticle.labels,groups=controls.groups if controls else {}}
	menu.refresh(_state)
	desk.refresh(_state)
	refresh_due = .083

func _message(text:String, life:float=2.45):
	message = text
	_message_time = life
	refresh_due = 0.

func cue(kind:String):
	atmos.cue({type=kind,pos=camera.focus})

func accept(error:String, text:String) -> bool:
	if error.is_empty():
		_message(text)
		cue("confirm")
		return true
	_message(error)
	cue("reject")
	return false

func reset_tool():
	tool = "select"
	blueprint = -1
	reticle.preview_yaw = 0.
	refresh_due = 0.

func refresh_sun():
	# [FICTIONAL] Refresh even if both presentation clocks stand still.
	lighting.last_update=-INF
	lighting.last_sky=-INF
	hamlet._last_sun=-INF
	hamlet._last_eye=Vector3.INF
	refresh_due=.0

func set_hour(value:float):
	if not daybar.active(): return
	var clock=.0 if studies else sim.time
	var delta=value-SkyClock.hour(sim.cfg,clock)
	sim.cfg.hour_offset=fposmod(float(sim.cfg.get("hour_offset",.0))+delta,24.)
	refresh_sun()

func _sandbox_tool(key:String,value):
	var lab=sim.sandbox
	if not lab or mode!="play": return
	controls.release()
	message=""
	match key:
		"lab_port":
			reset_tool()
			port.rehearse(camera,value)
			_message("Launch   /   Pan to release   ·   K to play or hold" if value else "Freight   /   Y to follow   ·   Shift Y to launch",4.)
		"lab_lane":
			var error=preload("res://code/sim/drive_lane.gd").new().prepare(self)
			if accept(error,"Drive test   /   K to roll   ·   Period to step"):
				_message("Drive test   /   K to roll   ·   Period to step",6.)
		"lab_tab":
			lab.category=value
			if tool=="place": reset_tool()
		"lab_region":
			var previous=lab.props.chosen()
			lab.props.select_region(value)
			if tool=="place" and lab.props.chosen()!=previous: reset_tool()
		"lab_force": lab.force=value
		"lab_step": lab.building_up=bool(value)
		"lab_place":
			if lab.scenery: lab.props.choice=value
			elif lab.structures: lab.site=value
			else: lab.role=value
			tool="place"
		"lab_select": reset_tool()
		"lab_impact","lab_fire":
			if key=="lab_impact": lab.impact=value
			tool="fire"
		"lab_fold": lab.folded=not lab.folded
		"lab_freeze": lab.hold(not lab.frozen)
		"lab_frame": lab.step_once()
		"lab_lens":
			camera.inspect_edit(lab,atmos.effects.billows.columns,0 if ids.is_empty() else ids[0])
		"lab_rate":
			speed=clampi(value,0,lab.RATES.size()-1)
			lab.hold(false)
		"lab_hour":
			set_hour(SkyClock.hour(sim.cfg,sim.time)+value)
		"lab_hold":
			var at=SkyClock.hour(sim.cfg,sim.time)
			var cycle=cfg.get("day_minutes",SkyClock.DEFAULT)
			if cycle==0: cycle=SkyClock.DEFAULT
			sim.cfg.day_minutes=cycle if sim.cfg.get("day_minutes",SkyClock.DEFAULT)==0 else 0
			sim.cfg.hour_offset=.0
			sim.cfg.hour_offset=at-SkyClock.hour(sim.cfg,sim.time)

func sandbox_click(at:Vector2,repeat:bool,ground:bool):
	var lab=sim.sandbox
	if not lab or mode!="play": return
	var p=camera.ground_at(at)
	if tool=="place":
		var problem=lab.place(sim,p,reticle.preview_yaw)
		if not accept(problem,lab.title()+"   /   Placed"): return
		if lab.scenery:
			growth.clear_lot(lab.footprint(p,reticle.preview_yaw),lab.props.field)
			_obstacles()
		else:
			ids.assign([lab.last])
			controls.member=-1
		camera.follows=false
		if not repeat: reset_tool()
	elif tool=="fire":
		var mark=preload("res://code/sandbox_pick.gd").mark(self,at,p,ground)
		var origin=0 if ids.is_empty() else ids[0]
		var grade=nodes[mark.id].global_position.y if mark.id and nodes.has(mark.id) else .0
		var problem=lab.fire(sim,mark.pos,mark.id,origin,mark.contact,mark.lot,grade)
		if not problem.is_empty():
			accept(problem,"")
			return
		if mark.skin.is_finite() and nodes.has(mark.id):
			# Pin the painted point before a destructive edit can retire the
			# actor or replace its exterior with loose pieces.
			company.damage.pin(nodes[mark.id],sim.entities[mark.id].strikes-1,mark.skin,lab.impact,mark.get("group",-1))
			if mark.has("running"):
				nodes[mark.id].band.mark(nodes[mark.id],mark.running,mark.iron,lab.impact)
			if mark.has("tyre"):
				if mark.dish.is_finite():
					nodes[mark.id].chip_wheel(mark.tyre,mark.dish,.094 if lab.impact==0 else .173)
				elif lab.impact<2:
					nodes[mark.id].scuff_tyre(mark.tyre,mark.azimuth,.38 if lab.impact==0 else .91)
				if lab.impact>=2: nodes[mark.id].last_tyre=mark.tyre
		if repeat: lab.hold(true)
		reticle.show_order(mark.pos)
		message=""
	refresh_due=.0

func action(key:String,value=null):
	if busy: return
	refresh_due = 0.
	if key not in ["center","roster","chart_order","gfx","cfg","order","train","upgrade","orbital"]: cue("ui")
	match key:
		"lab_port","lab_lane","lab_tab","lab_force","lab_region","lab_place","lab_select","lab_step","lab_fire","lab_impact","lab_fold","lab_hour","lab_hold","lab_freeze","lab_frame","lab_rate","lab_lens":
			_sandbox_tool(key,value)
		"daybar": daybar.toggle()
		"quit": shutdown()
		"roll_starts":
			if mode!="brief": return
			_new_starts()
			_next_preview=.43
		"cfg":
			cfg.merge(value,true)
			if value.size()==1 and value.has("day_minutes") and sim:
				sim.cfg.day_minutes=value.day_minutes
			else: _next_preview = .43
		"studies":
			if mode!="brief": return
			if cfg!=sim.cfg: await _load_field(true)
			mode = "study"
			studies = preload("res://code/studies.gd").new()
			world.add_child(studies)
			studies.setup(self)
			# A regenerated deployment plate must release navigation keys now.
			_update_ui()
		"deploy":
			if mode=="end" and cfg.start_seed: _new_starts()
			if _brief and cfg==sim.cfg:
				_next_preview = -1.
				_enter(false)
			else: _load_field(false)
		"sandbox": _load_field(false,true)
		"brief": _next_match()
		"leave_sandbox": _load_field(true)
		"pause":
			mode = "pause"
			controls.release()
		"manual","options":
			if mode not in ["manual","options"]: _return_mode = mode
			mode = key
			controls.release()
		"close":
			if mode=="study":
				daybar.restore_study()
				mode = "brief"
				studies.earth.release()
				studies.queue_free()
				studies = null
				company.visible = true
				atmos.present(sim,nodes)
				camera.setup(terrain,sim,true)
				camera.treetops.stands=growth.stands
				camera.sites = company.sites
				camera.facilities = company.roots
				_obstacles()
			elif mode in ["manual","options"]: mode = _return_mode
			elif mode=="pause": mode = "play"
			elif mode=="end": _next_match()
		"resume": mode = "play"
		"cycle_optics":
			if gfx.quality>0: _settings({optics=(gfx.optics+1)%Optics.NAMES.size()})
			if mode=="play":
				_message("Lens   /   "+Optics.NAMES[gfx.optics] if gfx.quality>0 else "Lens   /   Clear in Fast",1.35)
		"gfx": _settings(value)
		"reset_gfx": _settings(DEFAULTS)
		"speed": speed = value
		"center": camera.jump(value)
		"bearing": camera.bearing=0.
		"labels":
			if mode=="play" and not sim.sandbox: reticle.labels=not reticle.labels
		"rotate":
			if tool=="build": reticle.preview_yaw=wrapf(reticle.preview_yaw+PI*.5,-PI,PI)
		"roster": controls.roster(value)
		"chart_order": controls.chart_order(value)
		"hq": camera.home(sim.starts[0],sim.home_yaw,not sim.sandbox)
		"smoke":
			var withdraw=value==true
			if accept(sim.smoke.order(sim,ids,withdraw),"Smoke   /   Falling back" if withdraw else "Smoke deployed"):
				if not sim.sandbox: reset_tool()
		"order":
			if value == "stop":
				accept(sim.order(ids,"stop",Vector2.ZERO),"Holding position")
				reset_tool()
			elif value == "select": reset_tool()
			elif not ids.is_empty() and not sim.entities[ids[0]].building: tool = value
			else: accept("Select a formation","")
		"garrison":
			if not ids.is_empty():
				var unit = sim.entities[ids[0]]
				if not unit.building and unit.kind<2:
					if unit.room: accept(sim.shelter(unit.id,"leave"),"Section leaving cover")
					else:
						tool = "garrison"
						orbit = false
		"fortify":
			if not ids.is_empty(): accept(sim.shelter(ids[0],"fortify"),"Fortification started")
		"inspect_unit":
			if sim.entities.has(value):
				ids.assign([value])
				camera.follows = false
				reset_tool()
		"build":
			reset_tool()
			blueprint = value
			tool = "build"
			orbit = false
		"train":
			if not ids.is_empty(): accept(sim.train(ids[0],value),Book.title(value,cfg.faction)+" in production")
		"upgrade":
			if not ids.is_empty(): accept(sim.upgrade(ids[0],value),value.capitalize()+" issued")
		"orbit":
			orbit = not orbit
			reset_tool()
		"orbital": accept(sim.orbital(value),"Spaceport   /   "+value.capitalize())

func _events():
	hamlet.clock = _elapsed
	var following=0
	for event in sim.events:
		if frame_trace: frame_trace.event(sim.tick,event)
		following+=1
		match event.type:
			"discharge":
				if not event.get("paired",false): atmos.report(event)
				continue
			"discovery":
				company.discover(event)
				continue
			"test_trace":
				atmos.test_trace(event)
				continue
			"roll":
				if event.kind==&"plant":
					growth.roll(event,_elapsed)
				elif event.kind==&"field":
					hamlet.outdoors.impact(event,_elapsed)
				elif hamlet.roll(event):
					_obstacles()
				atmos.roll(event,_elapsed,hamlet.rubble)
				hamlet.rubble.clear()
				continue
			"blast":
				var radius = event.get("street",event.radius)
				var source = event.get("source","ground")
				var scale_depth = {"structure":.33,"ground":1.,"vehicle":.51,"cover":.61}[source]
				if radius>.0: terrain.stamp(event.pos,radius,minf(1.21,radius*.228)*scale_depth)
				if event.has("remains"): company.lost(event.remains,true)
				if radius>.0: company.settle(event.pos,radius)
				if radius>.0: growth.impact(event.pos,radius,_elapsed,event.get("quiet",false))
				if radius>.0: hamlet.outdoors.disturb(event.pos,radius,_elapsed,event.get("quiet",false))
				for hit in event.get("field",[]):
					hamlet.outdoors.impact(hit,_elapsed,event.get("quiet",false))
				if hamlet.impact(event.pos,radius,event.get("quiet",false),event.plots):
					_obstacles()
					company.refit_flights()
				var quiet = event.get("quiet",false)
				if radius>.0: atmos.chips.resettle(event.pos,radius)
				if radius>.0: atmos.effects.billows.drift.resettle(event.pos,radius,_elapsed)
				var family = {"ground":"earth","structure":"stone","vehicle":"metal","cover":"timber"}[source]
				if radius>.0 and (quiet or not event.has("shot")): atmos.chips.scatter(event.pos,radius,family,_elapsed,gfx.quality,quiet)
				for debris in hamlet.rubble:
					atmos.chips.scatter_deposit(debris,_elapsed,gfx.quality,quiet)
				hamlet.rubble.clear()
				if quiet: continue
				company.startle(event.pos,_elapsed,radius)
			"breach":
				atmos.chips.scatter(event.pos,4.1,"stone",_elapsed,gfx.quality)
				if not event.get("quiet",false): company.startle(event.pos,_elapsed,3.1)
			"hit":
				var target = sim.entities.get(event.id)
				if target and not target.building and target.kind>=2 and company.roots.has(event.id):
					var node = company.roots[event.id]
					company.refresh_damage(company.frames[event.id],target)
					if node.has_meta("last_hit"): event.contact = company.damage.contact(node)
			"lost":
				# The next edit refits every nearby piece on the new
				# grade. A deferred or unseen edit may arrive much later.
				var after=sim.events[following] if following<sim.events.size() else null
				var paired=after!=null and after.type=="blast" and after.pos==event.pos
				company.lost(event,false,paired)
				if event.owner==0: _message("Lost   /   "+(Book.BUILDINGS[event.kind].name if event.building else Book.title(event.get("design",event.kind),event.get("faction",cfg.faction))))
			"quarters": _message(event.notice)
			"move","order":
				if event.get("delayed",false): _message("Command buffered   /   No link")
				if event.has("phase"): _message("Spaceport   /   "+event.phase.capitalize())
				if event.has("linked"): _message("Link restored" if event.linked else "Formation outside command link")
			"build": growth.building_pad(event.pos,2.8)
			"finish","launch":
				if event.has("phase"): _message("Spaceport   /   "+event.phase.capitalize())
				elif event.get("owner",-1)==0: _message("Site complete")
			"capture":
				if event.get("team",-1)==0: _message("Sector secured   /   Link online")
			"spawn":
				if not sim.sandbox and event.get("owner",-1)==0: _message("Formation deployed")
		if event.has("shot"):
			# The simulator already applied any terrain, damage and
			# casualty edits. Wait for the visible flight only.
			var release=event.shot
			event.erase("shot")
			if atmos.report(release,event): continue
			if event.type=="blast":
				var width=event.get("street",event.radius)
				if width>.0: atmos.chips.scatter(event.pos,width,"earth",_elapsed,gfx.quality)
		atmos.cue(event)
	sim.events.clear()

func _publish_actions(advance_pose=true):
	if frame_trace: frame_trace.section()
	_events()
	if frame_trace: frame_trace.split(12)
	company.snapshot(advance_pose,_elapsed)
	if frame_trace: frame_trace.split(13)
	for i in range(ids.size()-1,-1,-1):
		if not sim.entities.has(ids[i]): ids.remove_at(i)
	if ids.is_empty() and tool in ["advance","ground","garrison"]: reset_tool()

# [FICTIONAL] Held edits start at the current frame, including the
# impact flash. A step bypasses the accumulator so the fractional part
# stays identical through arbitrarily many presses on a fast monitor.
func _held_frame(lab) -> float:
	if sim.flush_sandbox():
		_publish_actions(false)
	if not lab.consume_step(): return 0.
	sim.step(STEP)
	_publish_actions()
	refresh_due=0.
	return STEP

func _advance(delta:float):
	_accum += delta
	while _accum>=STEP:
		_accum -= STEP
		if frame_trace: frame_trace.section()
		sim.step(STEP)
		if frame_trace: frame_trace.split(11)
		_publish_actions()
		if sim.winner>=0 or sim.defeated:
			mode = "end"
			hidden = false
			controls.release()
			refresh_due = 0.
			_accum = 0.
			return

func _process(raw_delta:float):
	if busy: return
	if frame_trace: frame_trace.mark(0)
	var dt = minf(raw_delta,.12)
	if mode=="brief" and _next_preview >= 0.:
		_next_preview -= dt
		if _next_preview<0. and cfg!=sim.cfg:
			_load_field(true)
			return
	var playing = mode=="play"
	var moving = playing or mode=="brief"
	var lab=sim.sandbox if playing else null
	var held=lab!=null and lab.frozen
	# Lock before queued edits, and seek before advancing the field clock.
	if lab: atmos.mix.pause_world(held)
	var delta=dt if moving else 0.
	if held:
		delta=_held_frame(lab)
	elif playing:
		delta*=lab.RATES[speed] if lab else Book.SPEEDS[speed]
		_advance(delta)
	if studies:
		# [FICTIONAL] The first resumed step can release a roof and its
		# sound before update_view runs the rest of the effects.
		atmos.mix.pause_world(studies.playback==0)
		var before = studies.stream
		studies.update_view(dt)
		delta = studies.stream - before
	if frame_trace: frame_trace.mark(1)
	_elapsed += delta
	var posed = 0
	if not studies:
		company.place(_accum/STEP)
		if lab and tool=="fire" and not held and not ids.is_empty():
			atmos.sight(ids[0],reticle.point)
		if camera.follows and playing:
			if not ids.is_empty(): posed = company.pose_subject(ids[0],delta,_elapsed,camera.next_range(dt,gfx.motion))
			controls.follow(false)
		if lab: port.track(camera)
		camera.view(dt if moving else 0.,_brief,gfx.motion,playing,gfx.quality,held)
	if frame_trace: frame_trace.mark(2)
	# The inspection lens adds shutter blur independently of any motion
	# vectors used for the temporal resolve. Hold it off for static shots.
	var tracing = studies.playback > 0 if studies else playing and camera.follows and not held
	var expose_motion = gfx.motion and gfx.quality > 0 and tracing and camera.can_expose()
	if lighting.shutter.enabled != expose_motion:
		lighting.shutter.enabled = expose_motion
		lighting.develop.enabled = expose_motion
	lighting.expose(sim.cfg,0. if _brief else sim.time,camera)
	lighting.shade.illuminate(lighting.cloud_light,_elapsed,camera,gfx.quality)
	RenderingServer.global_shader_parameter_set("field_time",_elapsed)
	if frame_trace: frame_trace.mark(3)
	terrain.update_view(camera,delta)
	if frame_trace: frame_trace.mark(4)
	if not studies: company.animate(camera,delta,_elapsed,posed,frame_trace)
	if frame_trace: frame_trace.mark(5)
	hamlet.clock = _elapsed
	hamlet.update_view(camera,delta,nodes)
	hamlet.outdoors.update(_elapsed)
	if frame_trace: frame_trace.mark(6)
	growth.update_view(camera,delta,_elapsed)
	port.update_view(delta)
	if frame_trace: frame_trace.mark(7)
	atmos.update_view(camera,delta,held)
	if frame_trace: frame_trace.mark(8)
	lighting.present(self)
	if frame_trace: frame_trace.mark(9)
	survey.lens.set_shader_parameter(&"restore_detail",get_viewport().use_taa)
	survey.expose(sim,camera,dt,_brief or hidden or sim.sandbox!=null,lighting,gfx.night_vision)
	reticle.tick(dt)
	if _message_time > 0. and moving:
		_message_time -= dt
		if _message_time <= 0.: message = ""
	refresh_due -= dt
	if refresh_due <= 0.: _update_ui()
	if frame_trace: frame_trace.mark(10)
