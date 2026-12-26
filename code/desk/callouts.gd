extends "res://code/desk/ink.gd"
# [FICTIONAL] Optional identification marks. Work from this frame's visible
# projected subjects only, with no retained last-known enemy information.

const Manifest=preload("res://code/desk/manifest.gd")
const ALLY=Color("a9cef6")
const UNITS=["section","ground","ground_unit","dispatch","drone","drone","drone","air","air","radio",
	"eyes","build","medic","ground_unit","dispatch","repair"]
const SITES=["fortify","section","works","air","shield","shield","ground","build","ground_unit"]
const LIMIT=48
const HIDE=Color("081419ed")
var marks={}
var _occupied:Array[Rect2]=[]
var _field:Rect2
var _stamp
var _available=false
var _priority=[[],[],[],[]]


func _ready():
	mouse_filter=MOUSE_FILTER_IGNORE
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)


func pick(at:Vector2):
	if _available:
		for id in marks:
			if marks[id].box.has_point(at): return id
	return 0


func clear():
	_stamp=null
	_available=false
	marks.clear()
	_occupied.clear()
	hide()


func collect(reticle,desk):
	# All distances are in screen pixels. Pack the nearest clear slot and
	# leave an ordinary field pip if a mark cannot fit without overlap.
	_available=not desk.expanded and not reticle.scene.hidden
	visible=_available
	marks.clear()
	if not _available: return
	_stamp=reticle.scene.sim
	density=desk.density
	var dims=reticle.size
	_field=Rect2(point(8,76),dims-point(16,302))
	_occupied.clear()
	_occupied.append(desk._map.get_rect().grow(34.*density))
	if desk.ledger.visible: _occupied.append(desk.ledger.get_rect().grow(4.*density))
	if desk.watch.hurt: _occupied.append(pixels(Rect2(9.,74.,290.,59.)))
	if not reticle.scene.message.is_empty(): _occupied.append(Rect2(Vector2(dims.x*.5-235.*density,74.*density),point(470,34)))
	for list in _priority: list.clear()
	for id in reticle._bounds:
		var e=_stamp.entities.get(id)
		if not e or e.hp<=.0 or (e.team!=0 and not e.visible): continue
		var r=reticle._bounds[id]
		if not _field.has_point(r.get_center()): continue
		var level=0 if id in reticle.scene.ids else (1 if e.team!=0 or _stamp.tick-e.get("alert_tick",-121)<=120 else (2 if not e.building else 3))
		_priority[level].append(id)
	for list in _priority:
		for id in list:
			if marks.size()>=LIMIT: break
			_add(reticle,id,desk.watch.groups.get(id,0))
	queue_redraw()


func _vacant(box:Rect2):
	if not _field.encloses(box): return false
	for used in _occupied:
		if used.intersects(box): return false
	return true


func _add(r,id,group):
	var e=_stamp.entities[id]
	var bounds=r._bounds[id]
	var center=bounds.get_center()
	var hero=id in r.scene.ids
	var role=Manifest.name_of(e)
	if e.room: role+="  ·  "+("Dug in" if e.dug_in else "Inside")
	var suffix=""
	if e.building:
		if e.progress<1.: suffix="%d%%"%floori(e.progress*100.)
		elif e.owner==0 and not e.queue.is_empty(): suffix="×%d"%e.queue.size()
	elif e.kind<2: suffix=str(e.count)
	if group: role="%d    %s"%[group,role]
	var sx=32. if suffix!="" else 0.
	var label_width=ceilf(DISPLAY.get_string_size(role,HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(15.*density)).x/density)
	var width=clampf(label_width+sx+38.,78.,184.)
	var dims=point(width,29.)
	var overhead=clampf(bounds.size.y*.5/density,9.,56.)*density
	var base=center-dims*.5
	var slot=Rect2()
	for offset in [Vector2(0,-1),Vector2(0,1),Vector2(1,-1),Vector2(-1,-1),Vector2(1,1),Vector2(-1,1),Vector2(0,-2),Vector2(0,2)]:
		var step=Vector2(offset.x*(dims.x*.61+13.*density),signf(offset.y)*(overhead+23.*density+(absf(offset.y)-1.)*34.*density))
		slot=Rect2((base+step).round(),dims)
		if _vacant(slot): break
		slot=Rect2()
	if not slot.has_area(): return
	_occupied.append(slot.grow(3.*density))
	var hue=(MINT if e.owner==0 else ALLY) if e.team==0 else ALERT
	var mark=SITES[e.kind] if e.building else UNITS[e.design]
	if e.room: mark="shield"
	var at=center+center.direction_to(slot.get_center())*minf(overhead,12.*density)
	marks[id]={box=slot,at=at,hero=hero,mark=mark,text=role,suffix=suffix,hue=hue,
		beacon=e.owner==0 and _stamp.tick-e.get("alert_tick",-121)<=120,
		ratio=e.hp/maxf(e.max_hp,1.),hover=slot.has_point(r.pointer)}


func _draw():
	if not _available: return
	for m in marks.values():
		var end=m.box.get_center()
		var shade=Color(m.hue,.97 if m.hero or m.hover else .68)
		draw_line(m.at,end,Color(HIDE,.86),2.66*density,true)
		draw_line(m.at,end,shade,1.06*density,true)
		draw_circle(m.at,density*2.04,shade,true,-1.,true)
	for m in marks.values():
		var x=m.box.position.x/density
		var y=m.box.position.y/density
		var w=m.box.size.x/density
		var hue=ALERT if m.beacon else m.hue
		var c=AMBER if m.hero else hue
		fill(x,y,w,29,HIDE)
		if m.hero or m.hover:
			fill(x,y,w,24,Color(c,.13))
			rule(x,y,w,c)
		fill(x,y,2.,24.,c)
		icon(m.mark,x+14,y+12,17,hue)
		var extra=32 if m.suffix!="" else 0
		heading(m.text,x+27,y+11,w-32-extra,15,WHITE)
		if extra:
			fill(x+w-33,y+3,30,18,Color(hue,.173))
			heading(m.suffix,x+w-33,y+11,30,14,hue,HORIZONTAL_ALIGNMENT_CENTER)
		meter(x+1,y+25,w-2,m.ratio,hue if m.ratio>.32 else ALERT,3.)
