extends Control
# [FICTIONAL] Sandbox tools only edit the active field. The palette shares
# the same artwork, chassis titles and sizing rules as the model viewer.
signal action(key:String,value:Variant)
const Book = preload("res://code/book.gd")
const SkyClock = preload("res://code/sky_clock.gd")
const Plate = preload("res://code/menu/plate.gd")
const Lab = preload("res://code/sim/sandbox.gd")
var playback=preload("res://code/desk/playback.gd").new()
var panel = Plate.new("SANDBOX  /  FIELD TESTS",692)
var show_tools = Plate.DeckButton.new()
var categories = []
var forces = []
var cards = []
var steps = []
var step_title
var hits = []
var select
var fire
var summary
var guide
var sunlight
var freeze

func _ready():
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(panel)
	panel.mouse_filter=Control.MOUSE_FILTER_STOP
	categories = panel.strip(Rect2(18,91,332,32),["Units","Structures"],_tab)
	forces = panel.strip(Rect2(18,127,332,32),Book.FACTIONS,_force)
	for i in Book.UNITS.size():
		var slot = Rect2(18+(i%2)*168,165+(i/2)*34,164,32)
		cards.append(panel.key(slot,"",_place.bind(i),Plate.CHOICE))
	step_title = panel.label(Rect2(18,346,332,22),"CONSTRUCTION",13,Plate.SECONDARY,true)
	steps = panel.strip(Rect2(18,372,332,39),["Place complete","Watch build"],_build)
	panel.rules.append(441)
	summary = panel.label(Rect2(18,445,332,25),"",16,Plate.MINT)
	guide = panel.label(Rect2(18,471,332,22),"",13,Plate.PAPER,true)
	hits = panel.strip(Rect2(18,501,332,33),Lab.IMPACTS,_power)
	select = panel.key(Rect2(18,540,164,36),"Select",_send.bind("lab_select"),Plate.CHOICE,"V")
	fire = panel.key(Rect2(186,540,164,36),"Fire",_send.bind("lab_fire"),Plate.CHOICE,"F")
	panel.rules.append(586)
	panel.key(Rect2(18,597,64,35),"− 1 h",_send.bind("lab_hour",-1))
	sunlight = panel.label(Rect2(82,597,88,35),"",16,Plate.PAPER,true,HORIZONTAL_ALIGNMENT_CENTER)
	panel.key(Rect2(170,597,64,35),"+ 1 h",_send.bind("lab_hour",1))
	freeze = panel.key(Rect2(240,597,110,35),"Hold sun",_send.bind("lab_hold"),Plate.CHOICE)
	panel.key(Rect2(18,640,140,36),"Hide tools",_send.bind("lab_fold"),Plate.BUTTON,"F8")
	panel.key(Rect2(164,640,186,36),"Pause / Reset",_send.bind("pause"),Plate.BUTTON,"P")
	for button in panel.get_children():
		if button is BaseButton: button.focus_mode=FOCUS_NONE
	add_child(playback)
	playback.action.connect(action.emit)
	add_child(show_tools)
	show_tools.caption="Sandbox"
	show_tools.hint="F8"
	show_tools.tone=Plate.BUTTON
	show_tools.focus_mode=FOCUS_NONE
	show_tools.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	show_tools.pressed.connect(_send.bind("lab_fold"))
	get_viewport().size_changed.connect(_size)
	_size()

func _size():
	panel.reflow(get_viewport().get_visible_rect().size)
	playback.reflow(get_viewport().get_visible_rect().size,panel.unit)
	show_tools.unit=panel.unit
	show_tools.size=(Vector2(132,38)*panel.unit).round()
	show_tools.position=(Vector2(18,18)*panel.unit).round()
	show_tools.queue_redraw()

func _send(key:String,value=null):
	action.emit(key,value)

func _tab(n:int): _send("lab_tab",n)
func _force(n:int): _send("lab_force",n)
func _place(n:int): _send("lab_place",n)
func _build(n:int): _send("lab_step",n)
func _power(n:int): _send("lab_impact",n)

func refresh(state:Dictionary):
	var lab = state.sim.sandbox
	panel.visible=not lab.folded
	show_tools.visible=lab.folded
	show_tools.caption="Frozen" if lab.frozen else "Sandbox"
	playback.visible=not lab.folded
	if lab.folded: return
	playback.refresh(state)
	var placing = state.tool=="place"
	var firing = state.tool=="fire"
	for i in categories.size(): categories[i].set_choice(int(lab.structures)==i)
	for i in forces.size(): forces[i].set_choice(lab.force==i)
	for i in cards.size():
		var key=cards[i]
		key.visible=not lab.structures or i<Book.BUILDINGS.size()
		if not key.visible: continue
		key.caption=Book.BUILDINGS[i].name if lab.structures else ("Anti-armor" if i==1 else Book.UNITS[i].name)
		key.set_card(i,lab.force,lab.structures)
		key.set_choice(placing and i==(lab.site if lab.structures else lab.role))
		key.accessibility_name=key.caption if lab.structures else Book.title(i,lab.force)
	step_title.visible=lab.structures
	for i in steps.size():
		steps[i].visible=lab.structures
		steps[i].set_choice(i==int(lab.building_up))
	for i in hits.size(): hits[i].set_choice(i==lab.impact)
	select.set_choice(state.tool=="select")
	fire.set_choice(firing)
	var line = "Pick a card or select a formation"
	var cue = "RIGHT Move   SPACE Follow   F Fire"
	if not state.ids.is_empty():
		var actor=state.sim.entities.get(state.ids[0])
		if actor:
			var title=Book.BUILDINGS[actor.kind].name if actor.building else Book.title(actor.design,actor.faction)
			line="%s   /   %d%%"%[title,ceili(actor.hp*100./actor.max_hp)]
	if placing:
		line="Place   /   "+lab.title()
		cue="R Rotate   SHIFT Repeat   RIGHT Cancel"
	elif firing:
		line="Fire   /   %s    ·    %d %s"%[Lab.IMPACTS[lab.impact],lab.shots,"shot" if lab.shots==1 else "shots"]
		cue="SHIFT Freeze   CTRL Ground   RIGHT Cancel"
	elif state.tool=="garrison": line="Choose a building"
	if not state.message.is_empty(): line=state.message
	panel.fit_line(summary,line)
	panel.fit_line(guide,cue)
	sunlight.text=SkyClock.stamp(state.hour)
	var held = state.sim.cfg.get("day_minutes",SkyClock.DEFAULT)==0
	freeze.caption="Run sun" if held else "Hold sun"
	freeze.set_choice(held)
