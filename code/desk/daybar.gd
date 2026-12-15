extends Control
# [FICTIONAL] A time-of-day editor for model studies and the Sandbox.
# The colour strip is a guide to the authored cycle, independent of weather.
const Plate=preload("res://code/menu/plate.gd")
const Clock=preload("res://code/sky_clock.gd")
const BOX=Vector2(568.,154.)
const RANGE=Rect2(22.,53.,524.,45.)
const HOURS=[6.7,12.37,18.25,22.5]
const LABELS=["Dawn","Noon","Dusk","Night"]
const SKY=[.0,5.08,5.97,6.64,7.68,12.37,16.3,17.97,18.45,19.17,20.6,24.]
const COLOR=["23344c","384d67","94758d","e59273","f5d195","94c7df","c9d8dd","eea868","c4686c","6e6287","283a56","23344c"]
var game
var opened=false
var moment=-1
var zoom=1.
var dragging=false
var gradient=Gradient.new()
var options=[]
var hold
var original={}
var last_view=Vector2.ZERO
var last_top=.0

func _control(title:String,area:Rect2,method:Callable,hint:String=""):
	var b=Plate.DeckButton.new()
	b.caption=title
	b.hint=hint
	b.tone=Plate.CHOICE
	b.focus_mode=Control.FOCUS_NONE
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.pressed.connect(method)
	b.set_meta(&"area",area)
	add_child(b)
	return b

func _ready():
	mouse_filter=Control.MOUSE_FILTER_STOP
	mouse_force_pass_scroll_events=false
	visible=false
	for i in SKY.size():
		var color=Color(COLOR[i])
		if i==0: gradient.set_color(0,color)
		elif i==SKY.size()-1: gradient.set_color(gradient.get_point_count()-1,color)
		else: gradient.add_point(SKY[i]/24.,color)
	hold=_control("Hold sun",Rect2(352,9,104,32),_toggle)
	_control("Hide",Rect2(460,9,96,32),toggle,"F9")
	_control("−1 min",Rect2(12,106,87,36),adjust.bind(-1))
	for i in HOURS.size():
		options.append(_control(LABELS[i],Rect2(103+i*91,106,87,36),seek.bind(roundi(HOURS[i]*60.))))
	_control("+1 min",Rect2(467,106,89,36),adjust.bind(1))

func _resize(screen:Vector2,top:float):
	last_view=screen
	last_top=top
	zoom=minf(clampf(minf(screen.x/1440.,screen.y/810.),1.,2.5),minf(screen.x/1280.,screen.y/720.))
	size=(BOX*zoom).round()
	position=Vector2(screen.x-size.x-18.*zoom,top*zoom).round()
	for child in get_children():
		var area:Rect2=child.get_meta(&"area")
		child.unit=zoom
		child.position=(area.position*zoom).round()
		child.size=(area.size*zoom).round()
		child.queue_redraw()
	queue_redraw()

func active() -> bool:
	return game!=null and not game.busy and (game.mode=="study" or (game.mode=="play" and game.sim.sandbox!=null))

func reset():
	opened=false
	dragging=false
	moment=-1
	original={}
	visible=false

func restore_study():
	if not original.is_empty():
		if original.has("hour_offset"): game.sim.cfg.hour_offset=original.hour_offset
		else: game.sim.cfg.erase("hour_offset")
		game.refresh_sun()
	reset()

func toggle():
	if not active(): return
	opened=not opened
	dragging=false
	if opened: moment=-1
	_process(.0)

func _toggle():
	if not active(): return
	if game.studies:
		if original.is_empty(): original=game.sim.cfg.duplicate()
		game.set_hour(Clock.hour(game.cfg,.0))
	else:
		game.action("lab_hold")

func _now() -> int:
	var h=Clock.hour(game.sim.cfg,0. if game.studies else game.sim.time)
	return posmod(floori(h*60.+.000001),1440)

func adjust(amount:int):
	if active(): seek(_now()+amount)

func seek(minutes:int):
	if not active(): return
	if game.studies:
		if original.is_empty(): original=game.sim.cfg.duplicate()
	elif game.sim.cfg.get("day_minutes",Clock.DEFAULT)!=0:
		game._sandbox_tool("lab_hold",null)
	game.set_hour(posmod(minutes,1440)/60.)
	_process(.0)

func _process(_dt:float):
	var show_tools=opened and active() and not (game.studies.clean if game.studies else game.hidden)
	if visible!=show_tools: visible=show_tools
	if not visible:
		dragging=false
		return
	var screen=get_viewport().get_visible_rect().size
	var top=14. if game.studies or game.sim.sandbox.folded else 108.
	if screen!=last_view or top!=last_top: _resize(screen,top)
	var held=game.sim.cfg.get("day_minutes",Clock.DEFAULT)==0
	hold.caption="Reset" if game.studies else ("Run sun" if held else "Hold sun")
	hold.set_choice(held and not game.studies)
	var time=_now()
	if moment==time: return
	moment=time
	for i in options.size(): options[i].set_choice(roundi(HOURS[i]*60.)==moment)
	queue_redraw()

func _pick(p:Vector2):
	var fraction=clampf((p.x-RANGE.position.x)/RANGE.size.x,.0,1.)
	var value=roundi(1439.*fraction)
	if value!=moment: seek(value)

func _gui_input(event):
	if not active(): return
	if event is InputEventMouseMotion and dragging:
		_pick(event.position/zoom)
		accept_event()
	elif event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_LEFT:
			var p=event.position/zoom
			dragging=event.pressed and RANGE.grow(6.).has_point(p)
			if dragging: _pick(p)
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP]:
			adjust(5 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -5)
		accept_event()

func handle(event:InputEventKey) -> bool:
	if not active() or event.alt_pressed or event.ctrl_pressed: return false
	if event.keycode==KEY_F9:
		toggle()
	elif event.keycode in [KEY_BRACKETLEFT,KEY_BRACKETRIGHT]:
		var step=15 if event.shift_pressed else 1
		adjust(-step if event.keycode==KEY_BRACKETLEFT else step)
	else: return false
	return true

func _write(label:String,x:float,y:float,point:int,ink:Color,center=false):
	var px=roundi(point*zoom)
	var w=Plate.MONO.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var origin=Vector2(x*zoom-(w*.5 if center else .0),y*zoom)
	draw_string(Plate.MONO,origin.round(),label,HORIZONTAL_ALIGNMENT_LEFT,-1,px,ink)

func _draw():
	if moment<0: return
	var rule=maxf(1.,roundf(zoom))
	draw_rect(Rect2(Vector2.ZERO,size),Color(Plate.INK,.956))
	draw_rect(Rect2(Vector2.ZERO,size).grow(-rule*.5),Plate.RAIL,false,rule)
	_write(Clock.stamp(moment/60.),16.,32.,22,Plate.MINT)
	_write("[ ]  1 MIN    SHIFT  15 MIN",106.,30.,13,Plate.SECONDARY)
	for i in 262:
		var col=gradient.sample(float(i)/261.)
		draw_rect(Rect2((22.+i*2.)*zoom,56.*zoom,2.*zoom+1.,15.*zoom),col)
	for i in 25:
		var x=roundf((22.+i*524./24.)*zoom)
		var major=i%3==0
		draw_line(Vector2(x,72.*zoom),Vector2(x,(78. if major else 75.)*zoom),Plate.PAPER if major else Plate.RAIL,rule)
		if major: _write("%02d"%i,x/zoom,94.,13,Plate.SECONDARY,true)
	var mark=roundf((22.+moment*524./1439.)*zoom)
	draw_line(Vector2(mark,52.*zoom),Vector2(mark,75.*zoom),Plate.INK,4.*zoom)
	draw_line(Vector2(mark,51.*zoom),Vector2(mark,75.*zoom),Plate.PAPER,2.*zoom)
	draw_circle(Vector2(mark,52.*zoom),3.63*zoom,Plate.PAPER)
