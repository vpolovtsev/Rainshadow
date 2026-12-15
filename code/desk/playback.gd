extends Control
# [FICTIONAL] The clock shows actual sandbox simulation ticks. Camera and
# desk motion can still run while a frame is held. Hide it with the tools.
const Plate=preload("res://code/menu/plate.gd")
const Lab=preload("res://code/sim/sandbox.gd")
const BOX=Vector2(568.,86.)
signal action(key:String,value:Variant)
var unit=1.
var game
var last_tick=-1
var fps=""
var hold
var step
var lens
var speeds=[]

func _button(label:String,hint:String,command:String,value,help:String):
	var button=Plate.DeckButton.new()
	button.caption=label
	button.hint=hint
	button.tone=Plate.CHOICE
	button.focus_mode=Control.FOCUS_NONE
	button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	button.tooltip_text=help
	button.pressed.connect(func(): action.emit(command,value))
	add_child(button)
	return button

func _ready():
	mouse_filter=Control.MOUSE_FILTER_STOP
	hold=_button("Freeze","K","lab_freeze",null,"Freeze the field or resume at the selected speed")
	lens=_button("Inspect","C","lab_lens",null,"Frame the last impact, see the surroundings, then restore your view")
	lens.hide()
	step=_button("+1 frame",".","lab_frame",null,"Advance one 30 Hz game tick and hold the new frame")
	for i in Lab.RATES.size():
		speeds.append(_button(Lab.RATE_NAMES[i],"","lab_rate",i,"Play at "+Lab.RATE_NAMES[i]+" speed"))
	reflow(get_viewport().get_visible_rect().size,1.)

func _box(button,x:float,w:float):
	button.unit=unit
	button.position=(Vector2(x,39.)*unit).round()
	button.size=(Vector2(w,36.)*unit).round()
	button.queue_redraw()

func reflow(display:Vector2,scale_by:float):
	unit=scale_by
	size=(BOX*unit).round()
	position=Vector2(display.x-size.x-18.*unit,14.*unit).round()
	lens.unit=unit
	lens.position=(Vector2(441.,5.)*unit).round()
	lens.size=(Vector2(118.,30.)*unit).round()
	_box(hold,11.,104.)
	_box(step,119.,108.)
	for i in speeds.size(): _box(speeds[i],235.+54.*i,52.)
	queue_redraw()

func refresh(state:Dictionary):
	game=state.sim
	fps="%d FPS"%roundi(state.fps) if state.gfx.fps else ""
	var paused=game.sandbox.frozen
	lens.visible=game.sandbox.shots>0
	lens.caption=["Inspect","Wide","Return"][game.sandbox.lens]
	lens.set_choice(game.sandbox.lens!=0)
	hold.caption="Play" if paused else "Freeze"
	hold.set_choice(paused)
	for i in speeds.size(): speeds[i].set_choice(state.speed==i)
	queue_redraw()

func _process(_dt):
	if not is_visible_in_tree() or not game or not game.sandbox: return
	if game.tick!=last_tick: queue_redraw()

func _write(content:String,left:float,width:float,ink:Color,point:int=14,align=HORIZONTAL_ALIGNMENT_LEFT):
	var px=roundi(point*unit)
	var baseline=roundf(21.*unit+(Plate.MONO.get_ascent(px)-Plate.MONO.get_descent(px))*.5)
	draw_string(Plate.MONO,Vector2(roundf(left*unit),baseline),content,align,roundi(unit*width),px,ink)

func _draw():
	if not game or not game.sandbox: return
	var lab=game.sandbox
	last_tick=game.tick
	var edge=maxf(1.,roundf(unit))
	var ink=Plate.AMBER if lab.frozen else Plate.MINT
	draw_rect(Rect2(Vector2.ZERO,size),Color(Plate.INK,.944))
	draw_rect(Rect2(Vector2.ZERO,size).grow(-.5*edge),Plate.RAIL,false,edge)
	draw_circle(Vector2(18.,21.)*unit,3.75*unit,ink)
	_write("FROZEN" if lab.frozen else "LIVE",31,67,ink)
	_write(Lab.stopwatch(last_tick),104,117,Plate.PAPER,17)
	var elapsed=last_tick-lab.last_shot
	var text="FRAME %d"%last_tick if lab.last_shot<0 else "SHOT %d / FRAME +%d"%[lab.shots,elapsed]
	if text.length()>22: text="FRAME +%d"%elapsed
	if not lens.visible:
		_write("J / L  SPEED" if fps.is_empty() else fps,438,116,Plate.SECONDARY,13,HORIZONTAL_ALIGNMENT_RIGHT)
	elif not fps.is_empty():
		text="+%d  /  %s"%[elapsed,fps]
	_write(text,235,202,Plate.SECONDARY)
