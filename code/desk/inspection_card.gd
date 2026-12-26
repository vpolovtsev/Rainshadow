extends "res://code/desk/ink.gd"
# [FICTIONAL] A live Sandbox card for the selected model or hovered design.
# Never spend a canister on the hover target. Both keys use the same
# selection and command path as Z and Shift + Z on the battlefield.

signal action(key:String,value:Variant)

const Plate=preload("res://code/menu/plate.gd")
const Book=preload("res://code/book.gd")
const Notes=preload("res://code/desk/panel.gd")
const WIDTH=394

var buttons=[]
var preview=false
var force=0
var design=0
var site=false
var count=0
var hp=.0
var max_hp=.0
var offer={}
var spec={}
var _screen=Vector2.ZERO


func _ready():
	visible=false
	for leave in [false,true]:
		var key=Plate.DeckButton.new()
		key.caption="Fall back" if leave else "Smoke"
		key.tone=Plate.BUTTON
		key.hint="Shift Z" if leave else "Z"
		key.focus_mode=FOCUS_NONE
		key.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		key.pressed.connect(action.emit.bind("smoke",leave))
		buttons.append(key)
		add_child(key)


func reflow(screen:Vector2,scale_by:float):
	_screen=screen
	density=scale_by
	var height=190 if not offer.is_empty() and offer.total else 124
	size=point(WIDTH,height)
	position=(screen-size-point(18,18)).round()
	for i in buttons.size():
		var key=buttons[i]
		key.unit=density
		var box=pixels(Rect2(13+i*186,139,182,39))
		key.position=box.position
		key.size=box.size
		key.queue_redraw()
	queue_redraw()


func refresh(state:Dictionary,hovered:int):
	var lab=state.sim.sandbox
	preview=hovered>=0 and not lab.scenery
	var e=state.sim.entities.get(state.ids[0]) if not state.ids.is_empty() else null
	visible=not lab.folded and (preview or (e!=null and e.hp>0. and state.tool=="select"))
	if not visible: return
	if preview:
		design=hovered
		site=lab.structures
		force=lab.force
		spec=Book.BUILDINGS[design] if site else Book.unit(design,force)
		hp=spec.hp
		max_hp=hp
		count=0
		offer={}
	else:
		site=e.building
		design=e.kind if site else e.design
		force=e.faction
		spec=e.spec
		hp=e.hp
		max_hp=e.max_hp
		count=state.ids.size()
		offer=state.sim.smoke.choice(state.sim,state.ids)
	var equipped=not offer.is_empty() and offer.total>0
	mouse_filter=Control.MOUSE_FILTER_STOP if equipped else Control.MOUSE_FILTER_IGNORE
	for i in buttons.size():
		var key=buttons[i]
		key.visible=equipped
		if not equipped: continue
		key.set_choice(i==0 and offer.active>0,offer.ready==0)
		key.focus_mode=FOCUS_NONE
		var help="Screen and withdraw all ready formations" if i==1 else "Screen all ready tanks and sections"
		if offer.ready==0: help="Reloading" if offer.eligible else "Finish entering or leave the building first"
		key.tooltip_text=help
	reflow(_screen,density)


func _draw():
	var equipped=not offer.is_empty() and offer.total>0
	plate(0,0,WIDTH,190 if equipped else 124,Art.HEADER)
	picture(13,12,150,96,design,force,site)
	meter(14,109,148,hp/maxf(max_hp,1.),health(hp/maxf(max_hp,1.)))
	Art.badge(self,pixels(Rect2(12,11,32,32)),force)
	var nameplate=Book.BUILDINGS[design].name if site else Book.title(design,force)
	var role="STRUCTURE" if site else Book.UNITS[design].name.to_upper()
	var category=Book.FACTIONS[force].to_upper()+"   /   "+role
	data(category,175,21,205,fit(MONO,category,205,12),AMBER)
	heading(nameplate.to_upper(),175,43,205,22)
	var note=Notes.STRUCTURE[design] if site else Notes.PURPOSE[design]
	if count>1: note="%d selected   /   Lead formation"%count
	label(note,175,65,205,fit(SANS,note,205,15),MUTED)
	var status="%d / %d HP"%[ceili(hp),max_hp]
	if preview: status="%d HP    %d Cr"%[max_hp,spec.cost] if spec.has("cost") else "%d HP"%max_hp
	data(status,175,88,205,13,MINT)
	if not equipped:
		var ratings="BASE   /   STARTING SITE"
		if site and spec.has("time"): ratings="BUILD   %d s"%spec.time
		elif not site: ratings="SIGHT %s   RANGE %s"%[Book.points(spec.sight),Book.points(spec.reach)]
		data(ratings,175,107,205,fit(MONO,ratings,205,12),WHITE)
		return
	var ready="%d / %d ready"%[offer.ready,offer.total]
	if offer.ready==0:
		ready=("Reloading   %d s"%offer.wait) if offer.eligible else "Sheltered"
	icon("smoke",185,111,20,AMBER)
	data(ready,202,110,180,13,AMBER)
	if not offer.ready and offer.eligible: meter(176,122,201,offer.progress,AMBER,3.)
	else: rule(14,128,366)
