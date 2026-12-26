extends CanvasLayer
# [FICTIONAL] Deployment choices and handbook costs use the active game rules.

signal action(key: String, value: Variant)

const Book = preload("res://code/book.gd")
const Plate = preload("res://code/menu/plate.gd")
const Handbook = preload("res://code/menu/handbook.gd")
const Compare=preload("res://code/menu/compare.gd")
const FIELD=Plate.Geometry.SETUP-2*Plate.PAD
const LEFT = Plate.PAD
const RIGHT = Plate.WIDTH + LEFT
const W = Plate.INNER
const Sampling=preload("res://code/sampling.gd")
const SkyClock=preload("res://code/sky_clock.gd")
const TEAMS = ["1 v 1", "2 v 2", "3 v 3", "4 v 4", "5 v 5"]
const FREE = ["2", "4", "6", "8", "10"]
const PLAYERS = [2, 4, 6, 8, 10]
const QUESTIONS = {
	"quit": ["Quit to desktop?", "Close Rainshadow.", "Quit game"],
	"deploy": ["Restart match?", "Start over with the same map and bases.", "Restart"],
	"sandbox": ["Reset sandbox?", "Restore this map and clear your test changes.", "Reset"],
	"leave_sandbox": ["Leave sandbox?", "Discard these tests and return to deployment.", "Leave"],
	"brief": ["Leave this match?", "Return to deployment and discard this match.", "Leave"],
	"reset_gfx": ["Restore defaults?", "Reset graphics, display, camera and audio.", "Restore"],
}

var model: Dictionary
var screen = ""
var question = ""
var chapter = 0
var plate: Plate
var comparison:Compare
var overview
var strips = {}
var prior = {}
var prior_ray_capable = false
var labels = {}
var seed_box: LineEdit
var start_box: LineEdit
var volume: HSlider
var adjusting = false
var rng = RandomNumberGenerator.new()

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_viewport().size_changed.connect(_resize)

func refresh(state: Dictionary):
	model = state
	if screen != state.mode:
		screen = state.mode
		question = ""
		chapter = 0
		_rebuild()
	elif not strips.is_empty():
		_sync()

func _unhandled_key_input(event: InputEvent):
	if comparison and event.pressed and not event.echo and not event.ctrl_pressed and not event.alt_pressed:
		if get_viewport().gui_get_focus_owner() is LineEdit: return
		if event.keycode==KEY_C or (comparison.expanded and event.keycode==KEY_ESCAPE):
			comparison.toggle()
			get_viewport().set_input_as_handled()
			return
		if comparison.expanded and event.keycode in [KEY_PAGEUP,KEY_PAGEDOWN]:
			comparison.shift(1 if event.keycode==KEY_PAGEDOWN else -1)
			get_viewport().set_input_as_handled()
			return
	if not question.is_empty() and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		_ask("")
		get_viewport().set_input_as_handled()

func _resize():
	if plate:
		var pixels = get_viewport().get_visible_rect().size
		plate.reflow(pixels)
		if comparison: comparison.reflow(pixels,plate.unit)
		if overview: overview.reflow(pixels,plate.unit)
		if labels.has("output"):
			labels.output.text = "NATIVE   /   %d × %d" % [pixels.x, pixels.y]

func _rebuild():
	if overview:
		overview.hide()
		overview.queue_free()
		overview=null
	if comparison:
		comparison.hide()
		comparison.queue_free()
		comparison=null
	if plate:
		plate.hide()
		plate.queue_free()
		plate = null
	strips.clear()
	labels.clear()
	prior.clear()
	seed_box = null
	start_box = null
	volume = null
	adjusting = false
	visible = screen not in ["play","study"]
	if not visible:
		return
	if not question.is_empty():
		_confirm_panel()
	else:
		match screen:
			"brief": _deployment()
			"pause", "end": _report()
			"manual": _manual()
			"options": _options()
	add_child(plate)
	_resize()
	_sync()

func _send(command: String, value: Variant = null):
	action.emit(command, value)

func _ask(command: String):
	question = command
	_rebuild()

func _confirm():
	var command = question
	_ask("")
	_send(command)

func _confirm_panel():
	var content = QUESTIONS[question]
	plate = Plate.new("CONFIRMATION", 238)
	plate.label(Rect2(LEFT, 98, W, 32), content[0], 25)
	var detail = content[1]
	if question == "quit" and screen == "pause":
		detail = "Close Rainshadow and discard these tests." if model.sim.sandbox else "Close Rainshadow and discard this match."
	plate.label(Rect2(LEFT, 132, W, 24), detail, 16, Plate.SECONDARY)
	plate.key(Rect2(LEFT, 177, 161, 42), "Cancel", _ask.bind(""))
	plate.key(Rect2(189, 177, 161, 42), content[2], _confirm, Plate.ALERT)

func _choose(index: int, field: String, choices: Array):
	var value = index if choices.is_empty() else choices[index]
	if field == "speed":
		if model.speed != value:
			_send("speed", value)
		return
	var channel = "cfg" if screen == "brief" else "gfx"
	if model[channel][field] != value:
		var patch = {}
		patch[field] = value
		_send(channel, patch)

func _choice(field: String, y: int, captions: Array, values: Array = [], x: int = LEFT, width: int = W, height: int = 35):
	var buttons = plate.strip(Rect2(x, y, width, height), captions, _choose.bind(field, values))
	strips[field] = {buttons = buttons, values = values}

func _footer(y: int):
	plate.key(Rect2(LEFT, y, 117, 39), "Manual", _send.bind("manual"), Plate.BUTTON, "F1")
	plate.key(Rect2(142, y, 119, 39), "Options", _send.bind("options"), Plate.BUTTON, "F5")
	plate.key(Rect2(268, y, 82, 39), "Quit", _ask.bind("quit"))

func _deployment():
	plate=Plate.new("SKIRMISH  /  DEPLOYMENT",692,FIELD+2*LEFT)
	plate.column=plate.extent.x
	plate.heading(89,"Your force")
	_choice("faction",110,Book.FACTIONS,[],LEFT,FIELD,44)
	for i in Book.FACTIONS.size(): strips.faction.buttons[i].emblem=i
	labels.format=plate.heading(158,"Match format")
	_choice("ffa",179,["Teams","Free-for-all"],[false,true],LEFT,FIELD,31)
	_choice("players",212,FREE if model.cfg.ffa else TEAMS,PLAYERS,LEFT,FIELD,31)
	labels.region=plate.heading(247,"Landscape")
	_choice("region",268,Book.REGIONS,[],LEFT,FIELD,65)
	for i in Book.REGIONS.size(): strips.region.buttons[i].landscape=i
	labels.weather=plate.heading(337,"Weather")
	_choice("weather",358,Book.WEATHER,[],LEFT,FIELD,32)
	labels.light=plate.heading(394,"Start time")
	_choice("light",415,Book.TIMES,[],LEFT,FIELD,32)
	for i in 4:
		strips.weather.buttons[i].symbol=["land","sun","rain","snow"][i]
		strips.light.buttons[i].symbol=["dawn","sun","dusk","moon"][i]
	labels.cycle=plate.heading(451,"Day length")
	_choice("day_minutes",472,["24 min","48 min","96 min","Fixed"],SkyClock.LENGTHS,LEFT,FIELD,32)
	plate.label(Rect2(LEFT,511,186,20),"MAP SEED",13,Plate.SECONDARY,true)
	plate.label(Rect2(224,511,186,20),"START SEED",13,Plate.SECONDARY,true)
	seed_box=_number(LEFT,"seed","Map seed","Same map seed and region keep the main roads and ground.")
	start_box=_number(224,"start_seed","Start seed","Roll a new layout for the bases. Use 0 for the original formation.")
	plate.key(Rect2(135,534,77,34),"Shuffle",_shuffle).tooltip_text="Change the map. Keep your starting positions."
	plate.key(Rect2(341,534,77,34),"Roll",_reroll).tooltip_text="Move every base. Restart keeps both seeds."
	plate.rules.append(576)
	plate.key(Rect2(LEFT, 584, 146, 46), "Deploy", _send.bind("deploy"), Plate.PRIMARY)
	plate.key(Rect2(169, 584, 116, 46), "Sandbox", _send.bind("sandbox"), Plate.BUTTON, "F8")
	plate.key(Rect2(290, 584, 128, 46), "Unit viewer", _send.bind("studies"), Plate.BUTTON, "F4")
	plate.key(Rect2(LEFT,636,146,39),"Manual",_send.bind("manual"),Plate.BUTTON,"F1")
	plate.key(Rect2(169,636,116,39),"Options",_send.bind("options"),Plate.BUTTON,"F5")
	plate.key(Rect2(290,636,128,39),"Quit",_ask.bind("quit"))
	comparison=Compare.new()
	add_child(comparison)
	comparison.pick.connect(_choose.bind("faction",[]))
	var compare=plate.key(Rect2(298,86,120,22),"Compare",comparison.toggle,Plate.BASE,"C")
	compare.tooltip_text="Compare the active formation ratings"
	comparison.toggled.connect(func(on): compare.caption="Close" if on else "Compare")


func _number(x:int,field:String,caption:String,hint:String):
	var edit=plate.number(Rect2(x,534,112,34))
	edit.accessibility_name=caption
	edit.tooltip_text=hint
	edit.text_changed.connect(_digits.bind(edit))
	edit.focus_entered.connect(edit.select_all,CONNECT_DEFERRED)
	edit.text_submitted.connect(func(_text): edit.release_focus())
	edit.focus_exited.connect(_commit_seed.bind(edit,field))
	return edit


func _digits(text:String,edit:LineEdit):
	var filtered=""
	for c in text:
		if c>="0" and c<="9": filtered+=c
	if filtered!=text:
		var caret=edit.caret_column
		edit.text=filtered
		edit.caret_column=caret-(text.length()-filtered.length())


func _commit_seed(edit:LineEdit,field:String):
	if screen!="brief": return
	var next=int(edit.text) if edit.text else int(model.cfg.get(field,0))
	edit.text=str(next)
	if next!=model.cfg.get(field,0):
		var patch={}
		patch[field]=next
		_send("cfg",patch)


func _reroll():
	_send("roll_starts")


func _shuffle():
	var next = rng.randi_range(10000, 99999)
	if next == model.cfg.seed:
		next = 10000 if next == 99999 else next + 1
	_send("cfg", {seed = next})

func _options():
	plate = Plate.new("OPTIONS", 664, 2 * Plate.WIDTH)
	plate.dividers.append(Rect2(Plate.WIDTH, 96, 1, 476))
	labels.sampling = plate.heading(96, "Graphics")
	_choice("quality", 120, ["Fast", "High", "Cinematic"])
	plate.heading(166, "Display", "F11")
	_choice("fullscreen", 190, ["Windowed", "Fullscreen"], [false, true])
	plate.label(Rect2(LEFT, 236, 158, 20), "V-SYNC  F6", 13, Plate.SECONDARY, true)
	plate.label(Rect2(192, 236, 158, 20), "FPS COUNTER", 13, Plate.SECONDARY, true)
	_choice("vsync", 260, ["Off", "On"], [false, true], LEFT, 158)
	_choice("fps", 260, ["Off", "On"], [false, true], 192, 158)
	plate.heading(306, "Frame limit", "FPS")
	_choice("limit", 330, ["Off", "60", "120", "144", "240"], [0, 60, 120, 144, 240])
	plate.label(Rect2(LEFT, 376, 158, 20), "CAMERA MOTION", 13, Plate.SECONDARY, true)
	plate.label(Rect2(192, 376, 158, 20), "NIGHT VISION  F7", 13, Plate.SECONDARY, true)
	_choice("motion", 400, ["Still", "Drift"], [false, true], LEFT, 158)
	_choice("night_vision", 400, ["Off", "Auto"], [false, true], 192, 158)
	labels.algorithm=plate.heading(446,"Anti-aliasing")
	_choice("sampling",470,Sampling.TITLES)
	plate.label(Rect2(LEFT,516,158,20),"SOUND MIX  F2",13,Plate.SECONDARY,true)
	plate.label(Rect2(192,516,100,20),"VOLUME",13,Plate.SECONDARY,true)
	labels.gain=plate.label(Rect2(287,516,63,20),"",13,Plate.MINT,true,HORIZONTAL_ALIGNMENT_RIGHT)
	_choice("bank",540,["Field","Radio"],[],LEFT,158)
	volume = plate.fader(Rect2(192,540,158,32))
	volume.drag_started.connect(func(): adjusting = true)
	volume.drag_ended.connect(_finish_fade)
	volume.value_changed.connect(_gain)

	plate.label(Rect2(RIGHT, 13, 186, 32), "Lighting & lens", 24)
	labels.bypass = plate.label(Rect2(RIGHT + 160, 16, W - 160, 26), "OFF IN FAST", 13, Plate.AMBER, true, HORIZONTAL_ALIGNMENT_RIGHT)
	labels.lighting = plate.label(Rect2(RIGHT, 46, W, 22), "", 15, Plate.SECONDARY)
	labels.rays = _lighting_group(94, "Hardware ray tracing")
	_effect("bounce", 118, "Indirect light", "Full uses more GPU time than Balanced.", ["Off", "Balanced", "Full"], [])
	_effect("sun_rays", 206, "Sun shadows", "Off keeps standard sun shadows.")
	plate.dividers.append(Rect2(RIGHT, 295, W, 1))
	_effect("reflections", 300, "Reflections", "Hybrid adds rays for objects outside the view.", ["Off","Screen","Hybrid"], [])
	_effect("mist", 394, "Volumetric fog", "Scatters light through mist and haze.")
	_effect("optics", 488, "Camera lens", "", preload("res://code/optics.gd").NAMES, [])
	plate.label(Rect2(RIGHT+180,488,W-180,20),"KEY O",13,Plate.SECONDARY,true,HORIZONTAL_ALIGNMENT_RIGHT)
	labels.lens=plate.label(Rect2(RIGHT, 551, W, 22), "", 15, Plate.SECONDARY)

	plate.rules.append(587)
	plate.key(Rect2(LEFT, 602, 165, 44), "Restore defaults", _ask.bind("reset_gfx"))
	labels.output = plate.label(Rect2(Plate.WIDTH - W * 0.5, 602, W, 44), "", 13, Plate.SECONDARY, true, HORIZONTAL_ALIGNMENT_CENTER)
	plate.key(Rect2(RIGHT + W - 165, 602, 165, 44), "Done", _send.bind("close"), Plate.PRIMARY)

func _lighting_group(y: int, title: String, readout: String = "") -> Label:
	plate.label(Rect2(RIGHT, y, 176, 20), title.to_upper(), 13, Plate.PAPER, true)
	return plate.label(Rect2(RIGHT + 180, y, W - 180, 20), readout, 13, Plate.SECONDARY, true, HORIZONTAL_ALIGNMENT_RIGHT)

func _effect(field: String, y: int, title: String, note: String, captions: Array = ["Off", "On"], values: Array = [false, true]):
	plate.label(Rect2(RIGHT, y, W, 20), title.to_upper(), 13, Plate.SECONDARY, true)
	_choice(field, y + 24, captions, values, RIGHT)
	for button in strips[field].buttons:
		button.accessibility_name = title + ": " + button.caption
	if not note.is_empty(): plate.label(Rect2(RIGHT, y + 63, W, 22), note, 15, Plate.SECONDARY)

func _finish_fade(changed: bool):
	adjusting = false
	if changed:
		_gain(volume.value)

func _gain(percent: float):
	labels.gain.text = "%d%%" % percent
	# Move the readout continuously, but persist a drag only once.
	if not adjusting and not is_equal_approx(model.gfx.volume, percent * 0.01):
		_send("gfx", {volume = percent * 0.01})

func _sync():
	if strips.is_empty():
		return
	var settings = model.cfg if screen == "brief" else model.gfx
	if screen == "pause":
		if prior.get("speed", -1) == model.speed:
			return
		settings = {speed = model.speed}
	elif settings == prior and (screen != "options" or prior_ray_capable == model.ray_capable):
		return
	prior = settings.duplicate()
	var fast = screen == "options" and settings.quality == 0
	for field in strips:
		var strip = strips[field]
		var inactive = false
		match field:
			"bounce", "sun_rays": inactive = fast or not model.ray_capable
			"reflections", "mist", "optics", "sampling": inactive = fast
		# Show the effective Off position without overwriting the saved choice.
		var current = 0
		if not inactive:
			current = settings[field] if strip.values.is_empty() else strip.values.find(settings[field])
		var unsupported = field=="reflections" and not model.ray_capable
		if unsupported and current==2: current=1
		for i in strip.buttons.size():
			strip.buttons[i].set_choice(i==current and not (inactive and field=="sampling"), inactive or (unsupported and i==2))
	if screen == "options":
		prior_ray_capable = model.ray_capable
		labels.sampling.text = Sampling.label(settings.quality,settings.sampling)
		labels.algorithm.text = "FXAA in Fast" if fast else "Native"
		for i in Sampling.HINTS.size():
			var button=strips.sampling.buttons[i]
			button.tooltip_text="Use High or Cinematic to choose a mode." if fast else Sampling.HINTS[i]
			button.accessibility_name="Anti-aliasing "+Sampling.TITLES[i]
		labels.bypass.visible = fast
		labels.lighting.text = "Use High or Cinematic to edit effects." if fast else "Fast skips these effects and keeps your choices."
		var tracing = model.ray_capable and not fast and (settings.bounce > 0 or settings.sun_rays or settings.reflections==2)
		var color = Plate.MINT if tracing else Plate.SECONDARY
		labels.rays.text = "AVAILABLE / ON" if tracing else "AVAILABLE / OFF"
		if not model.ray_capable:
			labels.rays.text = "UNAVAILABLE"
			color = Plate.AMBER
		labels.rays.add_theme_color_override(&"font_color", color)
		var profile=0 if fast else settings.optics
		var hints=["No depth of field or motion blur.","Deeper focus and a short exposure.","Soft backgrounds and longer exposure."]
		labels.lens.text=hints[profile]
		if not settings.motion and profile>0: labels.lens.text="Still keeps focus and disables motion blur."
		for i in hints.size(): strips.optics.buttons[i].tooltip_text=hints[i]
		strips.motion.buttons[0].tooltip_text="Disable camera drift and motion blur."
		strips.motion.buttons[1].tooltip_text = "Camera drift" if profile==0 else "Camera drift and shutter blur"
		if not adjusting:
			volume.set_value_no_signal(settings.volume * 100.0)
			labels.gain.text = "%d%%" % volume.value
	elif screen == "brief":
		comparison.sync(settings.faction)
		var count = int(settings.players)
		var team = count / 2
		labels.format.text = "%d opponents" % (count - 1) if settings.ffa else "%d per team" % team
		if count == 2:
			labels.format.text = "1 opponent"
		for i in PLAYERS.size():
			var button = strips.players.buttons[i]
			var caption = FREE[i] if settings.ffa else TEAMS[i]
			button.caption = caption
		var meters = 800 + 60 * (count - 2)
		labels.region.text = "%d × %d m" % [meters, meters]
		labels.weather.text = Book.WEATHER[Book.weather(settings)] if settings.weather == 0 else ""
		labels.light.text = SkyClock.stamp(SkyClock.START[settings.light])
		labels.cycle.text = "LOCKED TO START" if settings.day_minutes==0 else "AT NORMAL SPEED"
		if not seed_box.has_focus():
			seed_box.text = str(settings.seed)
		if not start_box.has_focus(): start_box.text=str(settings.get("start_seed",0))

func _report():
	var paused = screen == "pause"
	var sim = model.sim
	var lab = sim.sandbox
	var victory = sim.winner == 0
	if not lab:
		overview=preload("res://code/menu/summary.gd").new()
		add_child(overview)
		overview.collect(sim)
	plate = Plate.new("SANDBOX  /  PAUSED" if lab else ("MATCH  /  PAUSED" if paused else "MATCH  /  RESULT"), 568 if paused else 471)
	var title = "Paused" if paused else ("Victory" if victory else "Defeat")
	var title_color = Plate.PAPER if paused else (Plate.MINT if victory else Plate.AMBER)
	plate.label(Rect2(LEFT, 96, W, 43), title, 34, title_color)
	var note = "Every force is under your control." if lab else "The last team with a command house wins."
	if lab and lab.frozen: note = "Frame held. Press K after closing to play."
	if not paused:
		note = "Your team holds the valley." if victory else "Your team lost the valley."
	plate.label(Rect2(LEFT, 143, W, 24), note)
	var elapsed = int(sim.time)
	var held = 0
	for sector in sim.sectors:
		if sector.active and sector.team == 0:
			held += 1
	var setup = sim.cfg
	var format = "%d FFA" % setup.players if setup.ffa else TEAMS[PLAYERS.find(int(setup.players))]
	if lab: format = "Sandbox"
	plate.heading(185, "Field", "%s  /  %s" % [Book.REGIONS[setup.region], format])
	plate.heading(212, "Elapsed", "%02d:%02d" % [elapsed / 60, elapsed % 60])
	if lab: plate.heading(239, "Placed  /  Test shots", "%d  /  %d" % [lab.placed, lab.shots])
	else: plate.heading(239, "Sectors held", "%d / %d" % [held, sim.sectors.size()])
	plate.heading(259,"Map   /   Starts","%d  /  %d"%[setup.seed,setup.get("start_seed",0)])
	plate.rules.append(281)
	if paused:
		plate.heading(291, "Playback speed" if lab else "Match speed")
		_choice("speed",315,lab.RATE_NAMES if lab else ["0.5×","0.8×","1×","2×","4×"])
		plate.key(Rect2(LEFT, 372, W, 48), "Resume", _send.bind("resume"), Plate.PRIMARY)
		plate.key(Rect2(LEFT, 429, 162, 40), "Reset sandbox" if lab else "Restart match", _ask.bind("sandbox" if lab else "deploy"))
		plate.key(Rect2(188, 429, 162, 40), "Change setup", _ask.bind("leave_sandbox" if lab else "brief"))
		plate.rules.append(490)
		_footer(511)
	else:
		plate.key(Rect2(LEFT, 295, W, 48), "Play again", _send.bind("deploy"), Plate.PRIMARY)
		plate.key(Rect2(LEFT, 353, W, 41), "Change setup", _send.bind("brief"), Plate.NAV)
		_footer(414)

func _open_chapter(index: int):
	if chapter != index:
		chapter = index
		_rebuild()

func _manual():
	plate = Plate.new("FIELD MANUAL", 640, 828)
	plate.label(Rect2(406, 22, 404, 38), "CHAPTER  %02d / %02d" % [chapter + 1, Handbook.TITLES.size()], 14, Plate.SECONDARY, true, HORIZONTAL_ALIGNMENT_RIGHT)
	var tabs = plate.strip(Rect2(LEFT, 98, 792, 38), Handbook.TITLES, _open_chapter)
	tabs[chapter].set_choice(true)
	var rows = Handbook.PAGES[chapter]
	for i in rows.size():
		var top = 146 + i * 58
		var entry = rows[i]
		plate.label(Rect2(LEFT, top, 192, 58), entry[0], 14, Plate.MINT, true)
		var text = plate.label(Rect2(216, top, 594, 58), entry[1].format(Book.rules), 17)
		# Wrap within the slot, not a minimum height cached before the first reflow.
		text.clip_text = true
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		plate.rules.append(top + 58)
	plate.key(Rect2(LEFT, 574, 149, 46), "Back", _send.bind("close"), Plate.BUTTON, "Esc")
	if chapter > 0:
		plate.key(Rect2(511, 574, 144, 46), "Previous", _open_chapter.bind(chapter - 1))
	if chapter + 1 < Handbook.TITLES.size():
		plate.key(Rect2(664, 574, 146, 46), "Next", _open_chapter.bind(chapter + 1), Plate.PRIMARY)
	else:
		plate.key(Rect2(664, 574, 146, 46), "Done", _send.bind("close"), Plate.PRIMARY)
