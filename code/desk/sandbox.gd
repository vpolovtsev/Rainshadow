extends Control
# [FICTIONAL] Sandbox tools only edit the active field. The palette shares
# the same artwork, chassis titles and sizing rules as the model viewer.
signal action(key:String,value:Variant)
const Book = preload("res://code/book.gd")
const SkyClock = preload("res://code/sky_clock.gd")
const Plate = preload("res://code/menu/plate.gd")
const Lab = preload("res://code/sim/sandbox.gd")
var inspection=preload("res://code/desk/inspection_card.gd").new()
var layout=-1
var playback=preload("res://code/desk/playback.gd").new()
var panel = Plate.new("SANDBOX  /  FIELD TESTS",692)
var show_tools = Plate.DeckButton.new()
var categories = []
var forces = []
var regions=[]
var street_guide
var detail=Control.new()
var detail_title
var detail_note
var detail_index=-1
var fortify
var leave
var cards = []
var big_cards=false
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
	var tabs=["Units","Structures","Scenery","Streets","Yards","Cover"]
	var xpos=18
	for i in tabs.size():
		var width=[42,74,58,52,46,50][i]
		categories.append(panel.key(Rect2(xpos,91,width,32),tabs[i],_tab.bind(i),Plate.BASE))
		xpos+=width+2
	street_guide=panel.label(Rect2(18,127,332,32),"STREET DETAILS     /     R ROTATES",13,Plate.SECONDARY,true,HORIZONTAL_ALIGNMENT_CENTER)
	forces = panel.strip(Rect2(18,127,332,32),Book.FACTIONS,_force)
	for i in forces.size(): forces[i].emblem=i
	regions=panel.strip(Rect2(18,127,332,32),Book.REGIONS,_region)
	for b in regions: b.tone=Plate.BASE
	detail.mouse_filter=Control.MOUSE_FILTER_IGNORE
	detail.draw.connect(_photo)
	panel._place(detail,Rect2(18,374,96,60))
	detail_title=panel.label(Rect2(123,377,227,26),"",17,Plate.MINT)
	detail_note=panel.label(Rect2(123,405,227,23),"",13,Plate.SECONDARY,true)
	for i in Book.UNITS.size():
		var slot = Rect2(18+(i%2)*168,165+(i/2)*34,164,32)
		cards.append(panel.key(slot,"",_place.bind(i),Plate.CHOICE))
		if Book.CHASSIS[i] in [7,8]: cards.back().mouse_entered.connect(_prepare_card.bind(i))
	step_title = panel.label(Rect2(18,378,332,20),"CONSTRUCTION",13,Plate.SECONDARY,true)
	steps = panel.strip(Rect2(18,398,332,36),["Place complete","Watch build"],_build)
	panel.rules.append(441)
	summary = panel.label(Rect2(18,445,332,25),"",16,Plate.MINT)
	guide = panel.label(Rect2(18,471,332,22),"",13,Plate.PAPER,true)
	fortify=panel.key(Rect2(18,469,164,29),"Fortify",_send.bind("fortify"),Plate.CHOICE,"U")
	leave=panel.key(Rect2(186,469,164,29),"Leave",_send.bind("garrison"),Plate.CHOICE,"G")
	hits = panel.strip(Rect2(18,501,332,33),Lab.IMPACTS,_power)
	select = panel.key(Rect2(18,540,164,36),"Select",_send.bind("lab_select"),Plate.CHOICE,"V")
	fire = panel.key(Rect2(186,540,164,36),"Fire",_send.bind("lab_fire"),Plate.CHOICE,"F")
	panel.rules.append(586)
	panel.key(Rect2(18,597,64,35),"− 1 h",_send.bind("lab_hour",-1))
	sunlight = panel.key(Rect2(85,597,82,35),"",_send.bind("daybar"),Plate.BASE,"F9")
	sunlight.tooltip_text="Daylight   /   Drag the time or choose a minute"
	panel.key(Rect2(170,597,64,35),"+ 1 h",_send.bind("lab_hour",1))
	freeze = panel.key(Rect2(240,597,110,35),"Hold sun",_send.bind("lab_hold"),Plate.CHOICE)
	panel.key(Rect2(18,640,140,36),"Hide tools",_send.bind("lab_fold"),Plate.BUTTON,"F8")
	panel.key(Rect2(164,640,186,36),"Pause / Reset",_send.bind("pause"),Plate.BUTTON,"P")
	for button in panel.get_children():
		if button is BaseButton: button.focus_mode=FOCUS_NONE
	add_child(inspection)
	inspection.action.connect(action.emit)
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
	inspection.reflow(get_viewport().get_visible_rect().size,panel.unit)
	playback.reflow(get_viewport().get_visible_rect().size,panel.unit)
	show_tools.unit=panel.unit
	show_tools.size=(Vector2(132,38)*panel.unit).round()
	show_tools.position=(Vector2(18,18)*panel.unit).round()
	show_tools.queue_redraw()

func _send(key:String,value=null):
	action.emit(key,value)

func _photo():
	if detail_index>=0: Plate.DeckButton.Cards.draw_scenery(detail,Rect2(Vector2.ZERO,detail.size),detail_index)

func _region(n:int): _send("lab_region",n)
func _tab(n:int): _send("lab_tab",n)
func _force(n:int): _send("lab_force",n)
func _prepare_card(index:int):
	var game=playback.game
	if game and game.sandbox and game.sandbox.category==0:
		preload("res://code/flight/hangar.gd").prepare(Book.CHASSIS[index],game.sandbox.force)

func _place(n:int): _send("lab_place",n)
func _build(n:int): _send("lab_step",n)
func _power(n:int): _send("lab_impact",n)

func _card_layout(lab):
	if layout==lab.category: return
	layout=lab.category
	big_cards=lab.props.field
	for i in cards.size():
		var key=cards[i]
		key.tile=not lab.scenery
		var bounds=Rect2(18+(i%2)*168,165+(i/2)*34,164,32)
		if big_cards and i<3: bounds=Rect2(18,165+i*91,332,87)
		elif lab.structures: bounds=Rect2(18+(i%3)*111.5,165+(i/3)*70,109,68)
		elif not lab.scenery: bounds=Rect2(18+(i%4)*83.5,165+(i/4)*68.5,81.5,66.5)
		key.set_meta(&"bounds",bounds)
		key.cover_hint=""
		key.cover_rating=""
		if big_cards and i<3:
			key.cover_hint="BLOCKS VEHICLES" if i==0 else "CRUSHABLE"
			var field=preload("res://code/sim/field_cover.gd").FIELDS[i]
			key.cover_rating="%d%% damage reduction"%roundi(100.*(1.-Book.rules[field]))
		key.queue_redraw()
	panel.reflow(get_viewport().get_visible_rect().size)


func refresh(state:Dictionary):
	var lab = state.sim.sandbox
	panel.visible=not lab.folded
	show_tools.visible=lab.folded
	show_tools.caption="Frozen" if lab.frozen else "Sandbox"
	playback.visible=not lab.folded
	if lab.folded:
		inspection.hide()
		return
	playback.refresh(state)
	var placing = state.tool=="place"
	var firing = state.tool=="fire"
	for i in categories.size(): categories[i].set_choice(lab.category==i)
	for i in forces.size():
		forces[i].visible=not lab.scenery
		forces[i].set_choice(lab.force==i)
	street_guide.visible=lab.props.streets or lab.props.yards
	street_guide.text="YARD DETAILS     /     R ROTATES" if lab.props.yards else "STREET DETAILS     /     R ROTATES"
	for i in regions.size():
		regions[i].visible=lab.scenery and not street_guide.visible
		regions[i].set_choice(lab.props.page==i)
	_card_layout(lab)
	var hovered=-1
	var preview=lab.props.choice
	for i in cards.size():
		var key=cards[i]
		if lab.scenery:
			key.visible=i<lab.props.slots.size()
			if not key.visible: continue
			var item=lab.props.slots[i]
			key.caption=lab.props.caption(item)
			key.accessibility_name=key.caption+(' '+key.cover_hint+' '+key.cover_rating if big_cards else '')
			key.set_scenery(lab.props.atlas(item))
			key.set_choice(placing and i==lab.props.choice)
			if key.is_hovered(): preview=i
			continue
		key.visible=not lab.structures or i<Book.BUILDINGS.size()
		if not key.visible: continue
		key.caption=Book.BUILDINGS[i].name if lab.structures else ("Anti-armor" if i==1 else Book.UNITS[i].name)
		key.set_card(i,lab.force,lab.structures)
		key.set_choice(placing and i==(lab.site if lab.structures else lab.role))
		key.accessibility_name=key.caption if lab.structures else Book.title(i,lab.force)
		if key.is_hovered(): hovered=i
	inspection.refresh(state,hovered)
	for item in [detail,detail_title,detail_note]: item.visible=lab.scenery and not big_cards
	if lab.scenery and not big_cards:
		var subject=lab.props.slots[preview]
		var index=lab.props.atlas(subject)
		if index!=detail_index:
			detail_index=index
			detail.queue_redraw()
			panel.fit_line(detail_title,lab.props.caption(subject))
			var note="VACANT  /  G GARRISON"
			if lab.props.yards:
				note="SOLID  /  BREAKABLE" if subject in lab.props.Yards.SOLID else "DETAIL  /  BREAKABLE"
			elif lab.props.streets:
				note="MARKER  /  BREAKABLE"
				if preview<3: note="TWO POSTS  /  16 m RUN"
				elif preview<6: note="LAMP  /  LIT AT NIGHT"
			elif preview<3: note="PARKED  /  GLASS & BODY"
			elif preview<6: note="COVER  /  BREAKABLE"
			panel.fit_line(detail_note,note)
	step_title.visible=lab.structures
	for i in steps.size():
		steps[i].visible=lab.structures
		steps[i].set_choice(i==int(lab.building_up))
	for i in hits.size(): hits[i].set_choice(i==lab.impact)
	select.set_choice(state.tool=="select")
	fire.set_choice(firing)
	var line = "Pick a card or select a formation"
	var cue = "I Drive   Y Freight   SHIFT Y Launch"
	var room
	if not state.ids.is_empty():
		var actor=state.sim.entities.get(state.ids[0])
		if actor:
			cue="RIGHT Move   SPACE Follow   F Fire"
			if state.tool=="select" and not actor.building and actor.kind<2:
				room=state.sim.quarters.rooms.get(actor.room)
				cue="RIGHT Move or cover   G Garrison" if not room else "G Leave   U Fortify   SPACE Follow"
			if not room and state.sim.smoke.available(actor):
				var wait=state.sim.smoke.remaining(actor,state.sim.tick)
				var note="Z Smoke" if wait==0 else "Smoke  %d s"%ceili(wait/30.)
				cue="RIGHT Move   "+("G Shelter" if actor.kind<2 else "SPACE Follow")+"   "+note
			var title=Book.BUILDINGS[actor.kind].name if actor.building else Book.title(actor.design,actor.faction)
			line="%s   /   %d%%"%[title,ceili(actor.hp*100./actor.max_hp)]
			if not actor.building and actor.kind<2 and not room:
				var field=state.sim.ground.field
				var item=field.nearest(actor.pos)
				if item:
					line="%s   /   %d%% from covered side"%[field.LABELS[item.region][item.kind],roundi(100.*(1.-Book.rules[field.FIELDS[item.kind]]))]
	if lab.props.field:
		line="Right-click cover with infantry"
		cue="Protection applies across the obstacle"
	if placing:
		line="Place   /   "+lab.title()
		cue="R Rotate   SHIFT Repeat   RIGHT Cancel"
	elif firing:
		line="Fire   /   %s    ·    %d %s"%[Lab.IMPACTS[lab.impact],lab.shots,"shot" if lab.shots==1 else "shots"]
		cue="SHIFT Freeze   CTRL Ground   RIGHT Cancel"
	elif state.tool=="garrison": line="Choose a building or trench"
	if not state.message.is_empty(): line=state.message
	panel.fit_line(summary,line)
	guide.visible=not room
	fortify.visible=room!=null
	leave.visible=room!=null
	if room:
		var complete=room.progress>=1.
		fortify.set_choice(complete or room.working,complete or room.working)
		fortify.focus_mode=FOCUS_NONE
		fortify.caption="Fortified" if complete else ("Work %d%%"%floori(100.*room.progress) if room.working else "Fortify")
		fortify.hint="" if complete or room.working else "U"
	panel.fit_line(guide,cue)
	sunlight.caption=SkyClock.stamp(state.hour)
	var held = state.sim.cfg.get("day_minutes",SkyClock.DEFAULT)==0
	freeze.caption="Run sun" if held else "Hold sun"
	freeze.set_choice(held)
