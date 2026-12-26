extends Control
# [FICTIONAL] Placement, movement and selection previews use game geometry.

const Book = preload("res://code/book.gd")
const Mono = preload("res://ui/mono.ttf")
const MINT = Color("9dd8ca")
const WHEAT = Color("f2ba71")
const HOSTILE = Color("ff9474")
const FRIEND = Color("a3c4e1")
const INK = Color(.013,.034,.038,.76)
var scene
var camera
var terrain
var picking = false
var origin = Vector2.ZERO
var pointer = Vector2.ZERO
var order_at = Vector2.ZERO
var order_life = 0.
var point = Vector2.ZERO
var scale_px = 1.0
var preview_yaw = 0.0
var preview
var _over_ui=false
var pen:float
var _centres = {}
var _bounds = {}
var _observed = {}
var labels=false
var callouts=preload("res://code/desk/callouts.gd").new()

func setup(app):
	scene = app
	if not callouts.get_parent(): add_child(callouts)
	labels=false
	callouts.clear()
	preview=null
	camera = app.camera
	terrain = app.terrain
	_observed.clear()
	picking = false
	order_life = 0.
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pointer = get_local_mouse_position()

func _input(event):
	# Use the same viewport coordinates as the build and select clicks.
	if event is InputEventMouse:
		pointer = event.position

func _project(p:Vector3) -> Vector2:
	return camera.unproject_position(p)

func _ground(p:Vector2, lift:float = .14) -> Vector2:
	var vertex = Vector3(p.x,terrain.height(p)+lift,p.y)
	if camera.is_position_behind(vertex): return Vector2(-1e5,-1e5)
	return _project(vertex)

func _measure():
	_bounds.clear()
	_centres.clear()
	var visible_field = Rect2(Vector2.ZERO, size).grow(200.)
	var k = size.y*.5/tan(deg_to_rad(camera.fov*.5))
	for id in scene.nodes:
		var root = scene.nodes[id]
		if not root.visible or not scene.sim.entities.has(id): continue
		var e = scene.sim.entities[id]
		var man = not e.building and e.kind <= 1 and (not e.room or e.dug_in)
		var loc = root.global_position
		if not man and camera.is_position_behind(loc): continue
		var dist = maxf(.1,loc.distance_to(camera.global_position))
		var eye = 1.65 if e.building else [1.,1.,1.45,1.85,.14,.1,.1,.8,1.,1.45][e.kind]
		var p = _project(loc+Vector3.UP*eye)
		if e.room and not e.dug_in:
			var roof = scene.sim.quarters.rooms[e.room].height
			p = _project(loc+Vector3.UP*roof)-Vector2(0,21.*scale_px)
			_bounds[id] = Rect2(p-Vector2(39,11)*scale_px,Vector2(78,22)*scale_px)
			_centres[id] = [p]
			continue
		if not man and not visible_field.has_point(p): continue
		var extent = Book.BUILDINGS[e.kind].size.length()*.316 if e.building else [.78,.78,2.75,2.98,1.55,.67,.34,5.,3.9,2.36][e.kind]
		var half = clampf(k*extent/dist,9.*scale_px,.37*size.y)
		var radii = Vector2(half,half*.81)
		var members = []
		var rect = Rect2(p-radii,radii*2.)
		if man:
			for child in root.get_children():
				if not child is Node3D or not child.visible or not child.has_meta("member"): continue
				if camera.is_position_behind(child.global_position): continue
				var body = _project(child.global_position+Vector3.UP*(1.35 if e.dug_in else .95))
				members.append(body)
				var part = Rect2(body-Vector2(half*.69,half*1.29),Vector2(half*1.38,half*2.58))
				rect = part if members.size()==1 else rect.merge(part)
			if members.is_empty() or not visible_field.intersects(rect): continue
		_bounds[id] = rect
		_centres[id] = members if members.size() else [p]

func pick(at:Vector2) -> int:
	_measure()
	var tag=callouts.pick(at) if labels else 0
	if tag and _bounds.has(tag) and scene.sim.entities[tag].visible: return tag
	var nearest = INF
	var best = 0
	for id in _bounds:
		var r = _bounds[id]
		if not r.grow(4.*scale_px).has_point(at): continue
		for center in _centres[id]:
			var dist = center.distance_to(at)
			# Allow selecting the actual section at the lip, above its foundation.
			if scene.sim.entities[id].dug_in: dist*=.53
			if dist < nearest:
				nearest = dist
				best = id
	return best

func cover_at(at:Vector2):
	if scene.ids.size()!=1: return null
	var unit=scene.sim.entities.get(scene.ids[0])
	if not unit or unit.building or unit.kind>=2 or unit.owner!=0: return null
	var ground=scene.sim.ground
	if ground.field.records.is_empty(): return null
	var p=camera.ground_at(at)
	var eye=camera.project_ray_origin(at)
	var limit=camera.far
	if p.is_finite(): limit=eye.distance_to(Vector3(p.x,terrain.height(p),p.y))+.07
	var found=ground.field.pick(terrain,eye,camera.project_ray_normal(at),limit)
	if not found or not scene.sim.visible_at(found.item.spot): return null
	found.at=ground.field.approach(ground,found.item,unit.pos)
	if not found.at.is_finite(): return null
	return found


func room_at(at:Vector2,ground_point:Vector2) -> int:
	if labels:
		var tag=callouts.pick(at)
		var e=scene.sim.entities.get(tag)
		if e and e.building and e.team==0 and scene.sim.quarters.rooms.has(tag): return tag
	# Test the pitched pick ray against each oriented above-ground shell.
	# The terrain intersection caps the ray so a ridge cannot be clicked through.
	var origin = camera.project_ray_origin(at)
	var ray = camera.project_ray_normal(at)
	var best = camera.far
	if ground_point.is_finite():
		best = origin.distance_to(Vector3(ground_point.x,terrain.height(ground_point),ground_point.y))+.1
	var result = 0
	for room in scene.sim.quarters.rooms.values():
		if room.team>0: continue
		var center = room.box.get_center()
		if center.distance_squared_to(Vector2(origin.x,origin.z))>pow(best+room.span.length(),2.): continue
		var foot = Vector3(center.x,terrain.height(center),center.y)
		var space = AABB(Vector3(-.5*room.span.x,0.,-.5*room.span.y),Vector3(room.span.x,room.height,room.span.y))
		var hit = space.intersects_ray((origin-foot).rotated(Vector3.UP,-room.yaw),ray.rotated(Vector3.UP,-room.yaw))
		if hit==null: continue
		var dist = hit.distance_to((origin-foot).rotated(Vector3.UP,-room.yaw))
		if dist<best and (room.team==0 or scene.sim.visible_at(center)):
			result = room.id
			best = dist
	return result

func box(a:Vector2,b:Vector2) -> Array:
	_measure()
	var area = Rect2(a,b-a).abs()
	var result = []
	for id in _centres:
		var e = scene.sim.entities[id]
		if e.building or e.owner != 0: continue
		for p in _centres[id]:
			if area.has_point(p):
				result.append(id)
				break
	return result

func visible_kind(kind:int) -> Array:
	_measure()
	var result = []
	for id in _bounds:
		var e = scene.sim.entities[id]
		if e.owner == 0 and not e.building and e.design == kind and _bounds[id].intersects(Rect2(Vector2.ZERO,size)):
			result.append(id)
	return result

func show_order(pos):
	order_at = pos
	order_life = 1.

func tick(dt):
	visible = scene.mode == "play" and not scene.hidden
	if not visible:
		if callouts.visible: callouts.clear()
		if preview: preview.hide()
		return
	order_life = maxf(0.,order_life-dt*1.38)
	scale_px = clampf(size.x/1620.,.9,2.4)
	pen = maxf(1.34,scale_px*1.28)
	_measure()
	if labels and not scene.sim.sandbox:
		callouts.collect(self,scene.desk._panel)
	elif callouts.visible: callouts.clear()
	if scene.tool != "select": point = camera.ground_at(pointer)
	_over_ui=scene.tool in ["place","build"] and get_viewport().gui_get_hovered_control()!=null
	if scene.tool in ["place","build"] and point.is_finite() and not _over_ui:
		if not preview:
			preview=preload("res://code/desk/preview.gd").new()
			scene.world.add_child(preview)
		var ok=false
		if scene.tool=="build": ok=scene.sim.can_build(scene.blueprint,point,preview_yaw)
		else: ok=scene.sim.sandbox.blocked(scene.sim,point,preview_yaw).is_empty()
		preview.project(scene,point,preview_yaw,ok)
	elif preview: preview.hide()
	queue_redraw()

func _tag(p, text:String, color:Color):
	var px = roundi(12*scale_px)
	var m = Mono.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px)
	var at = Vector2(round(p.x-m.x*.5),round(p.y))
	draw_rect(Rect2(at.x-5*scale_px,at.y-px-2*scale_px,m.x+10*scale_px,px+6*scale_px),INK)
	draw_string(Mono,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func _brackets(rect, color):
	var arm = clampf(minf(rect.size.x,rect.size.y)*.28,4.,11.*scale_px)
	var mid = rect.get_center()
	for dx in [-1,1]:
		for dy in [-1,1]:
			var a = mid + .5*rect.size*Vector2(dx,dy)
			var line = PackedVector2Array([a-Vector2(dx*arm,0),a,a-Vector2(0,dy*arm)])
			draw_polyline(line, INK, pen+1.9, true)
			draw_polyline(line, color, pen, true)

func _sector(s,central:bool):
	var at = _ground(s.pos,.27)
	if not Rect2(Vector2.ZERO,size).grow(50.).has_point(at): return
	var observed = central or s.team==0 or scene.sim.visible_at(s.pos)
	if observed: _observed[s.name] = s.team
	var owner = _observed.get(s.name,-1)
	var c = MINT if owner==0 else HOSTILE if owner>0 else Color("d9d7c5")
	if not observed: c.a = .54
	elif s.contested: c = WHEAT
	var r = 11.*scale_px
	draw_circle(at,r,INK)
	draw_arc(at,r,0.,TAU,32,Color(c,.6),pen,true)
	if observed and s.progress > 0.:
		draw_arc(at,r+2*scale_px,-PI*.5,-PI*.5+TAU*clampf(s.progress,0.,1.),42,c,pen*1.4,true)
	var p = PackedVector2Array([at+Vector2.LEFT*r*.55,at+Vector2.UP*r*.55,at+Vector2.RIGHT*r*.55,at+Vector2.DOWN*r*.55,at+Vector2.LEFT*r*.55])
	draw_polyline(p,c,pen,true)
	if camera.span < 290. or pointer.distance_to(at) < 31.*scale_px:
		var status = "  /  ?" if not observed else "  /  CONTEST" if s.contested else "  +" if s.active else ""
		_tag(at-Vector2(0,r+9*scale_px),s.name.to_upper()+status,c)
	if camera.span < 155.:
		var prev = Vector2.ZERO
		for j in 49:
			var cur = _ground(s.pos + Vector2.RIGHT.rotated(j*TAU/48.)*s.radius)
			if j%2 and (cur-prev).length_squared()<size.x*size.x*.05:
				draw_line(prev,cur,Color(INK,.53),pen+1.9*scale_px,true)
				draw_line(prev,cur,Color(c,.76),pen,true)
			prev = cur

func _ghost():
	if scene.blueprint<0 or not point.is_finite() or _over_ui: return
	var shape = Book.BUILDINGS[scene.blueprint]
	var corners = PackedVector2Array()
	var allowed = preview and preview.allowed
	var color = MINT if allowed else HOSTILE
	for s in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
		var p = _ground(point+(.5*shape.size*s).rotated(-preview_yaw))
		if p.x< -5000: return
		corners.append(p)
	draw_colored_polygon(corners, Color(color,.183))
	corners.append(corners[0])
	draw_polyline(corners,color,2.*pen,true)
	draw_line(pointer,(corners[0]+corners[1])*.5,color,pen,true)
	_tag(pointer+Vector2(0,32*scale_px),"%s  /  %s"%[shape.name.to_upper(),str(shape.cost)+" CR" if allowed else "BLOCKED"],color)

func _sandbox_ghost():
	if not point.is_finite() or _over_ui: return
	var lab=scene.sim.sandbox
	var allowed=preview and preview.allowed
	var color=MINT if allowed else HOSTILE
	var box=lab.footprint(point,preview_yaw)
	var corners=PackedVector2Array()
	for s in [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,1)]:
		var p=_ground(box.position+s*box.size)
		if p.x< -5000: return
		corners.append(p)
	draw_colored_polygon(corners,Color(color,.14))
	corners.append(corners[0])
	draw_polyline(corners,color,pen*1.55,true)
	var nose=_ground(point+Vector2.UP.rotated(-preview_yaw)*maxf(2.,.56*box.size.length()))
	draw_line(pointer,nose,color,pen*1.8,true)
	draw_circle(nose,3.*pen,color)
	_tag(pointer+Vector2(0,31.*scale_px),lab.title().to_upper() if allowed else "BLOCKED",color)

func _sandbox_cross():
	var lab=scene.sim.sandbox
	var color=WHEAT
	var label=lab.IMPACTS[lab.impact].to_upper()
	for axis in [Vector2.UP,Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT]:
		draw_line(pointer+axis*5.*scale_px,pointer+axis*15.*scale_px,color,pen*1.4,true)
	draw_circle(pointer,1.75*pen,color)
	_tag(pointer+Vector2(0,30.*scale_px),label,color)

func _draw():
	if scene==null or not visible or not scene.sim: return
	if not scene.sim.sandbox:
		for i in scene.sim.sectors.size(): _sector(scene.sim.sectors[i],i==0)
	for contact in scene.sim.intel.hints.values():
		var center = _ground(contact.pos,1.6)
		if not Rect2(Vector2.ZERO,size).has_point(center): continue
		draw_circle(center,9.*scale_px,INK)
		draw_arc(center,8.*scale_px,-PI*.5,-PI*.5+maxf(.005,contact.amount)*TAU,28,WHEAT,pen*1.5,true)
		if pointer.distance_to(center)<30.*scale_px:
			_tag(center-Vector2.UP*24.*scale_px,"CONTACT   %d%%"%roundi(contact.amount*100.),WHEAT)
	var wide = camera.span>160.
	for id in _bounds:
		if not scene.sim.entities.has(id): continue
		var e = scene.sim.entities[id]
		var r = _bounds[id]
		var c = MINT if e.owner==0 else FRIEND if e.team==0 else HOSTILE
		var selected = id in scene.ids
		var hovering = r.has_point(pointer) and get_viewport().gui_get_hovered_control()==null
		if labels and callouts.marks.has(id):
			if selected or hovering or callouts.marks[id].hover: _brackets(r.grow(3.*scale_px),c)
			continue
		if e.dug_in:
			if selected or hovering or wide:
				_tag(Vector2(r.get_center().x,r.position.y-26.*scale_px),"FORTIFIED" if e.fortified else "DUG IN",c)
		elif e.room:
			_tag(r.get_center()+Vector2.DOWN*4.*scale_px,"FORTIFIED" if e.fortified else "GARRISON",c)
			if selected: _brackets(r.grow(3.*scale_px),c)
			continue
		if e.team!=0 and hovering:
			_tag(r.get_center()-Vector2(0,.5*r.size.y+25*scale_px),Book.BUILDINGS[e.kind].name if e.building else Book.title(e.design,e.faction),c)
		if selected or hovering:
			_brackets(r.grow(3*scale_px), c if selected else Color(c,.69))
			if selected or (hovering and e.team != 0):
				var length = minf(52.*scale_px,r.size.x)
				var hp = Rect2(r.get_center().x-length*.5,r.position.y-10*scale_px,length,3*scale_px)
				draw_rect(hp.grow(1.),INK)
				hp.size.x *= clampf(e.hp/e.max_hp,0.,1.)
				draw_rect(hp, c if e.hp>.25*e.max_hp else HOSTILE)
				if not e.linked and not e.building: _tag(r.get_center()+Vector2(0,.5*r.size.y+20*scale_px),"LINK",WHEAT)
		elif wide or e.team != 0:
			var center = r.get_center()
			var radius = clampf(scale_px*4.,3.,12.)
			if e.building:
				draw_rect(Rect2(center-Vector2.ONE*radius,Vector2.ONE*radius*2),INK)
				draw_rect(Rect2(center-Vector2.ONE*radius,Vector2.ONE*radius*2),c,false,pen)
			else:
				draw_circle(center,radius+pen,INK)
				draw_circle(center,radius,c,false,pen,true)
	if picking and origin.distance_to(pointer)>4.:
		var rect = Rect2(origin,pointer-origin).abs()
		draw_rect(rect,Color(MINT,.061))
		draw_rect(rect,MINT,false,pen)
	if order_life>0.:
		var point_px = _ground(order_at)
		draw_arc(point_px,scale_px*(8.+16.*(1.-order_life)),0.,TAU,40,Color(WHEAT,order_life),pen*2,true)
		draw_circle(point_px,pen*2,Color(WHEAT,order_life))
	if scene.tool=="place": _sandbox_ghost()
	elif scene.tool=="fire": _sandbox_cross()
	elif scene.tool == "build": _ghost()
	elif scene.tool == "garrison":
		var key = room_at(pointer,point)
		var room = scene.sim.quarters.rooms.get(key)
		var caption = "CHOOSE A BUILDING OR TRENCH"
		if room:
			var ready = key<0 or scene.sim.entities[key].progress>=1.
			caption = ("ASSIGNED" if room.occupant or room.reserved else "GARRISON") if ready else "UNDER CONSTRUCTION"
		var tone = MINT if caption=="GARRISON" else WHEAT
		draw_arc(pointer,12.*scale_px,0.,TAU,30,tone,pen,true)
		_tag(pointer+Vector2(0,35*scale_px),caption,tone)
	elif scene.tool != "select":
		draw_arc(pointer,12.*scale_px,0.,TAU,30,WHEAT,pen,true)
		_tag(pointer+Vector2(0,35*scale_px),scene.tool.to_upper(),WHEAT)
	elif not picking and not get_viewport().gui_get_hovered_control() and scene.ids.size()==1:
		var found=cover_at(pointer)
		if found:
			var pt=_ground(found.at)
			var face=pt.direction_to(_ground(found.item.spot))
			var label=scene.sim.ground.field.LABELS[found.item.region][found.item.kind]
			draw_arc(pt,7.*scale_px,0.,TAU,26,MINT,pen,true)
			for side in [-1.,1.]:
				draw_line(pt+face*10.*scale_px,pt+(face*5.+side*face.orthogonal()*6.)*scale_px,MINT,pen,true)
			_tag(pointer+Vector2(0.,36.*scale_px),"TAKE COVER   /   "+label.to_upper(),MINT)
