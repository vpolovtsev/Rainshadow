extends RefCounted
# [FICTIONAL] Local sandbox tools. The three presets deliberately remove a
# fraction of a game health bar. They never look up weapon or sensor ratings.
const Book = preload("res://code/book.gd")
const Ground = preload("res://code/sim/ground.gd")
const IMPACTS = ["Light", "Heavy", "Ruin"]
const LOSS = [.15, .44, 1.]
const CUT = [1.15, 4., 8.]
# [FICTIONAL] One frame advances the 30 Hz game and presentation by
# one tick regardless of the monitor, current playback rate or lens.
const RATES=[.25,.5,.8,1.,2.,4.]
const RATE_NAMES=["0.25×","0.5×","0.8×","1×","2×","4×"]
const LIVE_RATE=3
var frozen=false
var queued=0
var last_shot=-1
var last_point=Vector2.INF
var last_contact=Vector3.INF
var lens=0
var return_to={}
var force = 0
enum {UNITS,STRUCTURES,SCENERY,STREETS,YARDS,COVER}
var props
var category=UNITS:
	set(value):
		category=value
		if props: props.show_sets(value==STREETS,value==YARDS,value==COVER)
var structures:bool:
	get: return category==STRUCTURES
	set(on): category=STRUCTURES if on else UNITS
var scenery:bool:
	get: return category==SCENERY or category==STREETS or category==YARDS or category==COVER
var building_up = false
var role = 2
var site = 0
var impact = 1
var shots = 0
var placed = 0
var lanes=[]
var last = 0
var folded = false

func _init(faction:int,region:int=0):
	props=preload("res://code/hamlet/scenery.gd").new(region)
	force = faction

static func stopwatch(frame:int) -> String:
	var milliseconds=roundi(frame*1000./30.)
	return "%02d:%02d.%03d"%[milliseconds/60000,(milliseconds/1000)%60,milliseconds%1000]

func hold(value:bool):
	frozen=value
	queued=0

func step_once():
	frozen=true
	queued+=1

func consume_step() -> bool:
	if not frozen or queued<=0: return false
	queued-=1
	return true

func title() -> String:
	if scenery: return props.caption(props.chosen())
	return Book.BUILDINGS[site].name if structures else Book.title(role, force)

func footprint(pos:Vector2, yaw:float) -> Rect2:
	if scenery: return props.footprint(pos,yaw)
	if structures: return Ground.footprint(site,pos,yaw)
	var r = maxf(1.4,Book.unit(role,force).radius * 3.)
	return Rect2(pos-Vector2.ONE*r,Vector2.ONE*2.*r)

func blocked(game,pos:Vector2,yaw:float) -> String:
	if not pos.is_finite(): return "Choose a point on the field"
	var box = footprint(pos,yaw).grow(.35)
	var edge = Vector2.ONE * (game.half-3.)
	if not Rect2(-edge,edge*2.).encloses(box): return "Outside the field"
	var air = category==UNITS and Book.unit(role,force).air
	if not air:
		for wall in game.ground.houses:
			if box.intersects(wall): return "Site obstructed"
	for e in game.entities.values():
		if e.air!=air or e.room or e.hp<=0.: continue
		if e.building:
			if box.intersects(e.get("breached",e.box)): return "Site obstructed"
		elif box.grow(maxf(1.35,e.radius)).has_point(e.pos):
			return "Move formations clear"
	return props.issue(game.ground,footprint(pos,yaw)) if scenery else ""

func place(game,pos:Vector2,yaw:float) -> String:
	var problem = blocked(game,pos,yaw)
	if not problem.is_empty(): return problem
	if scenery:
		props.place(game,footprint(pos,yaw),yaw)
		last=0
		placed+=1
		return ""
	# All models are player controlled, including the other factions.
	var owner = game.players[0].duplicate()
	owner.faction = force
	var item = game.create(owner,site if structures else role,structures,pos,yaw)
	last = item.id
	placed += 1
	if structures:
		if building_up and item.spec.time>0:
			item.progress = .0
			item.hp = item.max_hp * .2
		game.ground.add(item)
	game.events.append({type="build" if structures else "spawn",pos=pos,id=last,owner=0})
	return ""

# Any visible location can receive an effect. A selected actor contributes
# a visual cue only. Ground, scenery, formation and cover edits are persistent.
func fire(game,p:Vector2,target_id:int=0,source_id:int=0,contact=Vector3.INF,lot:int=0,grade=.0) -> String:
	if not p.is_finite() or maxf(absf(p.x),absf(p.y))>game.half:
		return "Choose a point on the field"
	var target = game.entities.get(target_id)
	if target_id and (not target or target.hp<=.0): return "Already destroyed"
	var origin = game.entities.get(source_id)
	if origin and not origin.building and origin.id!=target_id and origin.hp>0.:
		game.events.append({type="test_trace",id=source_id,pos=p,contact=contact,target=target_id})
	shots += 1
	last_shot=game.tick
	last_point=target.pos if target else p
	last_contact=contact
	lens=0
	return_to={}
	var heading=origin.pos.direction_to(p) if origin and origin.id!=target_id else Vector2.ZERO
	var drift=Vector3(heading.x,0.,heading.y)
	if target:
		game.damage(target,target.max_hp*LOSS[impact],contact-Vector3.UP*grade,drift)
		var hit = {type="hit",pos=p,id=target_id}
		if contact.is_finite(): hit.contact=contact
		game.events.append(hit)
	else:
		game.blast(p,CUT[impact],"ground",null,impact==0 and not lot,contact,lot,drift)
		if not lot and contact.is_finite(): game.events.append({type="hit",pos=p,id=0,contact=contact})
	return ""
