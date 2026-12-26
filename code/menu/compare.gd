extends "res://code/desk/ink.gd"
# [FICTIONAL] The comparison reads the active 64 formation records.
# Each bar uses the maximum of its own row, including decimal overrides.

signal pick(faction:int)
signal toggled(expanded:bool)

const Book=preload("res://code/book.gd")
const Plate=preload("res://code/menu/plate.gd")
const WINDOW=Vector2(760,692)
const TRAY=Vector2(484,84)
const SIDE=16
const COLUMN=146
const FIRST=160
const ROW=23
const TOP=326
const ORDER=[0,1,10,11,12,13,2,3,14,9,15,4,5,6,8,7]
const ROWS=[
	["cost","Credits","Cost to train one formation."],
	["time","Training  /  s","Time in match seconds."],
	["hp","Health","Starting strength of the whole formation."],
	["speed","Movement","Base rating before movement modifiers."],
	["sight","Sight","Base view rating in the fog of war."],
	["contact","Contact gain","Points per observation update."],
	["reach","Range","Encounter range. Zero disables attacks."],
	["damage","Damage","Strength points before armor and upgrades."],
	["cooldown","Delay  /  ticks","Action interval in match ticks. 30 ticks per second."],
	["penetration","Penetration","Attack rating against armor."],
	["armor_front","Front armor","Protection from the front."],
	["armor_side","Side armor","Protection from the flank."],
	["armor_back","Rear armor","Protection from behind."],
]

var expanded=false
var force=-1
var kind=2
var display=Vector2.ZERO
var browse=[]
var apply=[]
var open
var close
var back
var next
var hover=-1
var details=[]


func _ready():
	mouse_filter=Control.MOUSE_FILTER_STOP
	mouse_exited.connect(_exit_table)
	open=_button("Compare forces",toggle,Rect2(292,18,176,48),"C")
	open.tooltip_text="See training costs, armor and other ratings for every force"
	close=_button("Close",toggle,Rect2(640,12,104,38),"C")
	back=_button("‹",shift.bind(-1),Rect2(540,12,42,38))
	next=_button("›",shift.bind(1),Rect2(588,12,42,38))
	back.accessibility_name="Previous class"
	next.accessibility_name="Next class"
	back.tooltip_text="Previous class    /    Page Up"
	next.tooltip_text="Next class    /    Page Down"
	for i in ORDER.size():
		var role=ORDER[i]
		var nameplate=Book.UNITS[role].name if role!=1 else "Anti-armor"
		var button=_button(nameplate,inspect.bind(role),Rect2(SIDE+91.5*(i%8),60+61*(i/8),87.5,58))
		button.tile=true
		button.tone=Plate.CHOICE
		button.accessibility_name=Book.UNITS[role].name
		browse.append(button)
	for i in Book.FACTIONS.size():
		var button=_button(Book.FACTIONS[i],pick.emit.bind(i),Rect2(FIRST+COLUMN*i+2,636,COLUMN-4,40))
		button.emblem=i
		button.tone=Plate.CHOICE
		apply.append(button)


func _button(caption:String,method:Callable,box:Rect2,hint=""):
	var key=Plate.DeckButton.new()
	key.caption=caption
	key.hint=hint
	key.tone=Plate.BUTTON
	key.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	key.set_meta(&"bounds",box)
	key.pressed.connect(method)
	key.focus_entered.connect(key.queue_redraw)
	key.focus_exited.connect(key.queue_redraw)
	add_child(key)
	return key


func reflow(screen:Vector2,scale_by:float):
	display=screen
	density=scale_by
	size=((WINDOW if expanded else TRAY)*density).round()
	var y=(screen.y-size.y)*.5 if expanded else screen.y-size.y-18.*density
	position=Vector2(screen.x-size.x-SIDE*density,y).round()
	for key in get_children():
		key.visible=expanded!=(key==open)
		key.unit=density
		var rect=pixels(key.get_meta(&"bounds"))
		key.position=rect.position
		key.size=rect.size
		key.queue_redraw()
	queue_redraw()


func toggle():
	expanded=not expanded
	toggled.emit(expanded)
	hover=-1
	reflow(display,density)
	if expanded: close.grab_focus()
	else: open.grab_focus()


func sync(faction:int):
	if force==faction: return
	force=faction
	for i in ORDER.size():
		browse[i].set_card(ORDER[i],force,false)
		browse[i].tooltip_text=Book.UNITS[ORDER[i]].name+"    /    "+Book.title(ORDER[i],force)
	inspect(kind)


func inspect(role:int):
	kind=role
	for i in ORDER.size(): browse[i].set_choice(ORDER[i]==kind)
	details.clear()
	for row in ROWS:
		var high=.0
		for i in apply.size(): high=maxf(high,Book.unit(kind,i)[row[0]])
		var cells=[]
		for i in apply.size():
			var value=Book.unit(kind,i)[row[0]]
			var figure=str(int(value)) if value==int(value) else Book.points(value)
			cells.append([figure,value/high if high>0. else .0])
		details.append(cells)
	for i in apply.size():
		apply[i].set_choice(i==force)
		var description=Book.title(kind,i)
		for r in ROWS.size(): description+=". "+ROWS[r][1]+" "+details[r][i][0]
		apply[i].accessibility_name="Choose "+Book.FACTIONS[i]
		apply[i].accessibility_description=description
		apply[i].tooltip_text=("Current force" if i==force else "Choose "+Book.FACTIONS[i])+"    /    "+Book.title(kind,i)
	queue_redraw()


func shift(delta:int):
	inspect(ORDER[posmod(ORDER.find(kind)+delta,ORDER.size())])


func _exit_table():
	if hover!=-1:
		hover=-1
		queue_redraw()


func _row(cursor:Vector2):
	if not expanded: return -1
	var p=cursor/density
	if p.x<SIDE or p.x>WINDOW.x-SIDE or p.y<TOP or p.y>=TOP+ROW*ROWS.size(): return -1
	return floori((p.y-TOP)/ROW)


func _gui_input(event):
	if not expanded: return
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		shift(1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1)
		accept_event()
	if event is InputEventMouseMotion:
		var current=_row(event.position)
		if current!=hover:
			hover=current
			queue_redraw()


func _get_tooltip(at:Vector2) -> String:
	var i=_row(at)
	return ROWS[i][2] if i>=0 else ""


func _tray():
	plate(0,0,TRAY.x,TRAY.y,Art.HEADER)
	picture(12,10,102,64,kind,force)
	var caption=Book.FACTIONS[force].to_upper()+"   /   "+Book.UNITS[kind].name.to_upper()
	data(caption,126,19,158,fit(MONO,caption,158,12),AMBER)
	heading(Book.title(kind,force).to_upper(),126,41,157,23)
	var cost=Book.unit(kind,force)
	data("%d Cr   ·   %d s"%[cost.cost,cost.time],126,65,158,13,MINT)


func _draw():
	if force<0: return
	if not expanded:
		_tray()
		return
	plate(0,0,WINDOW.x,WINDOW.y)
	piece(Art.HEADER,0,0,WINDOW.x,55)
	title("COMPARE FORCES",SIDE+2,27,199,27)
	var order="%02d / %02d    "%[1+ORDER.find(kind),ORDER.size()]
	data(order+Book.UNITS[kind].name.to_upper(),223,28,309,14,AMBER)
	var yard=Book.BUILDINGS[Book.UNITS[kind].producer].name.to_upper()
	data("TRAIN AT",20,215,128,12,MUTED)
	heading(yard,20,237,128,21)
	data("FORMATION",20,271,128,12,MUTED)
	var count=Book.UNITS[kind].count
	title("%d SOLDIERS"%count if count>1 else ("1 AIRCRAFT" if Book.UNITS[kind].air else "1 VEHICLE"),20,293,128,21)
	for i in apply.size():
		var x=FIRST+i*COLUMN
		var chosen=i==force
		picture(x+2,190,COLUMN-4,95,kind,i,false,true,chosen)
		heading(Book.title(kind,i).to_upper(),x+2,303,COLUMN-4,20,AMBER if chosen else WHITE,HORIZONTAL_ALIGNMENT_CENTER)
		if chosen: fill(x+2,320,COLUMN-4,310,Color("d69a4020"))
	rule(SIDE,320,728,EDGE)
	for i in ROWS.size():
		var y=TOP+ROW*i
		if i==hover: fill(SIDE,y,728,ROW,Color("8fe4c629"))
		elif i%2==0: fill(SIDE,y,728,ROW,Color("02111b52"))
		if i in [2,6,10]: rule(SIDE,y,728,RULE)
		var hue=AMBER if i<2 else (MINT if i<6 else (Color("ee9f77") if i<10 else Color("9abed7")))
		label(ROWS[i][1],21,y+11.5,135,15,WHITE)
		for f in apply.size():
			var x=FIRST+COLUMN*f
			var cell=details[i][f]
			meter(x+10,y+9,55,cell[1],hue,5)
			data(cell[0],x+68,y+11.5,68,14,AMBER if force==f else WHITE,HORIZONTAL_ALIGNMENT_RIGHT)
	rule(SIDE,630,728,EDGE)
	data("CHOOSE FORCE",20,655,138,13,AMBER)
