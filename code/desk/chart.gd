extends "res://code/desk/ink.gd"
# [FICTIONAL] Territory cells and amber contacts show the match state.

signal aim(position_on_field:Vector2)

signal order(position_on_field:Vector2)
signal cancel
const Relief=preload("res://code/desk/topography.gdshader")
const CELLS = 48
const UNKNOWN = -2
const DARK = Color("091619")
const ALLY = Color("abccf1")
const VEIL = Color("06151e65")
const CLEAR = Color("03101a00")

var _sim
var _clock:float
var _state:Dictionary
var _sheet=ColorRect.new()
var _material:ShaderMaterial
var _lots:ArrayMesh
var _expanded=false
var _landmarks=0
var _coverage:Image
var _shade:ImageTexture
var _territory:ImageTexture
var _version = -1
var show_pockets=false
var _next_scan:int
var _sectors:Array[Dictionary] = []
var _dragging = false
var _selection:Dictionary = {}
var _pointer=Vector2.INF
var _hover = -1
var highlighted=-1
var _labels=[]
var report = ""
var secured = 0

func _ready() -> void:
	_sheet.show_behind_parent=true
	_sheet.mouse_filter=MOUSE_FILTER_IGNORE
	_sheet.hide()
	add_child(_sheet)
	resized.connect(_scale_map)
	mouse_filter = MOUSE_FILTER_STOP
	mouse_force_pass_scroll_events = false
	mouse_default_cursor_shape = CURSOR_CROSS
	clip_contents = true
	texture_filter = TEXTURE_FILTER_LINEAR
	mouse_exited.connect(_leave_chart)
	visibility_changed.connect(_stop_drag)

func _stop_drag() -> void:
	_dragging = false
	mouse_default_cursor_shape = CURSOR_CROSS

func release_field() -> void:
	_stop_drag()
	_sim = null
	_state = {}
	_sheet.hide()
	_sheet.material=null
	_material=null
	_lots=null
	_landmarks=0
	highlighted=-1
	_labels.clear()
	_shade = null
	_territory = null
	_version = -1
	_coverage = null
	_sectors.clear()
	_clear_hover()

func _scale_map():
	_leave_chart()
	_sheet.size=size
	_layout_names()
	if _material and _sim:
		_material.set_shader_parameter("scale_px",2.*_sim.half/maxf(1.,size.x))
		_material.set_shader_parameter("line_width",density*(1.06 if _expanded else .72))


func _new_sheet(sim,terrain) -> void:
	release_field()
	_sim = sim
	_next_scan = 0
	_coverage = Image.create_empty(CELLS,CELLS,false,Image.FORMAT_RGBA8)
	for sector in sim.sectors:
		_sectors.append({team=UNKNOWN,live=false,progress=0.0,contested=false})
	if terrain and terrain.has_method(&"bind_chart"):
		_material=ShaderMaterial.new()
		_material.shader=Relief
		terrain.bind_chart(_material)
		_material.set_shader_parameter("extent",float(sim.half))
		_sheet.material=_material
		_sheet.show()
		_scale_map()
	_build_lots()


# One static print of the neutral architecture. Keep the survey as
# originally drawn instead of exposing structural changes out of sight.
func _build_lots():
	var points=PackedVector2Array()
	var colors=PackedColorArray()
	var indices=PackedInt32Array()
	for lot in _sim.ground.plots:
		if lot.car: continue
		var mid=lot.box.get_center()
		var step=lot.size*.5
		var color=Color("233338e6")
		for layer in 2:
			var start=points.size()
			var lift=Vector2(1.77,1.94) if layer==0 else Vector2.ZERO
			for corner in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
				var p=mid+(step*corner).rotated(-lot.yaw)+lift
				var uv=(p/_sim.half+Vector2.ONE)*.5
				points.append(uv)
				colors.append(color)
			for i in [0,1,2,2,3,0]: indices.append(start+i)
			color=Color("ab9e88ee") if _sim.cfg.region!=4 else Color("eee5d8ee")
		_landmarks+=1
	if points.is_empty(): return
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points
	arrays[Mesh.ARRAY_COLOR]=colors
	arrays[Mesh.ARRAY_INDEX]=indices
	_lots=ArrayMesh.new()
	_lots.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)


func show_income(enabled:bool):
	if show_pockets==enabled: return
	show_pockets=enabled
	_version=-1
	_next_scan=0

func _scan() -> void:
	var front = _sim.front
	if front.version!=_version:
		_version = front.version
		var n = front.N
		# The two masks come directly from the simulation. Only the
		# painted edge is interpolated. No change to the paid cells.
		var area=Image.create_from_data(n,n,false,Image.FORMAT_R8,front.friendly)
		area.convert(Image.FORMAT_RG8)
		if show_pockets:
			for i in front.unpaid(): area.set_pixel(i%n,i/n,Color(0.,1.,0.))
		if not _territory: _territory = ImageTexture.create_from_image(area)
		else: _territory.update(area)
		if _material: _material.set_shader_parameter("territory",_territory)
	var pitch = 2.0*_sim.half/CELLS
	for y in CELLS:
		for x in CELLS:
			var p = Vector2((x+0.5)*pitch-_sim.half,(y+0.5)*pitch-_sim.half)
			_coverage.set_pixel(x,y,CLEAR if _sim.visible_at(p) else VEIL)
	if _shade == null:
		_shade = ImageTexture.create_from_image(_coverage)
	else:
		_shade.update(_coverage)

func refresh(state:Dictionary) -> void:
	if _sim != state.sim or state.sim.time < _clock:
		_new_sheet(state.sim,state.terrain)
	_state = state
	_clock = _sim.time
	var now = Time.get_ticks_msec()
	if now >= _next_scan:
		_scan()
		_next_scan = now + 250
	_selection.clear()
	for id in state.ids:
		_selection[id] = true
	secured = 0
	for i in _sectors.size():
		var sector = _sim.sectors[i]
		var report_at = _sectors[i]
		# The port is public. Elsewhere retain only a dated ownership mark;
		# never update a hidden capture, contested flag or enemy position.
		report_at.live = i == 0 or sector.team == 0 or _sim.visible_at(sector.pos)
		if report_at.live:
			report_at.team = sector.team
			report_at.progress = sector.progress
			report_at.contested = sector.contested
		if sector.team == 0 and sector.active:
			secured += 1
	_track_hover(_pointer)
	queue_redraw()

func _field(p:Vector2) -> Vector2:
	return ((p/size).clamp(Vector2.ZERO,Vector2.ONE)*2.0-Vector2.ONE)*_sim.half

func _chart(p:Vector2) -> Vector2:
	return (p/_sim.half+Vector2.ONE)*0.5*size

func _leave_chart():
	_pointer=Vector2.INF
	_clear_hover()


func _clear_hover() -> void:
	if _hover >= 0:
		_hover = -1
		report = ""
		queue_redraw()
		get_parent().queue_redraw()

func _track_hover(p:Vector2) -> void:
	if not Rect2(Vector2.ZERO,size).has_point(p):
		_clear_hover()
		return
	for i in _sectors.size():
		var sector = _sim.sectors[i]
		var on_label=_expanded and i<_labels.size() and _labels[i].has_point(p)
		if not on_label and p.distance_squared_to(_chart(sector.pos)) > pow(10.0*density,2):
			continue
		var seen = _sectors[i]
		var status = "Neutral" if seen.team == -1 else ("Friendly" if seen.team == 0 else "Rival")
		if seen.team == UNKNOWN:
			status = "Unobserved"
		elif not seen.live:
			status += "  /  last seen"
		elif seen.contested:
			status += "  /  contested"
		elif seen.progress > 0.0 and seen.progress < 1.0:
			status += "  /  %d%%" % roundi(seen.progress*100)
		var text = "%s    %s" % [sector.name,status]
		if _hover != i or text != report:
			report = text
			_hover = i
			queue_redraw()
			get_parent().queue_redraw()
		return
	_clear_hover()

func _gui_input(event:InputEvent) -> void:
	if not _sim:
		return
	if event is InputEventMouse: _pointer=event.position
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT:
		if event.pressed:
			if _state.tool=="select": order.emit(_field(event.position))
			else: cancel.emit()
		accept_event()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if _state.tool in ["ground","advance"]:
				order.emit(_field(event.position))
				accept_event()
				return
			if _expanded:
				for i in _labels.size():
					if _labels[i].has_point(event.position):
						aim.emit(_sim.sectors[i].pos)
						accept_event()
						return
			_dragging = true
			mouse_default_cursor_shape = CURSOR_DRAG
			aim.emit(_field(event.position))
		else:
			_stop_drag()
		accept_event()
	elif event is InputEventMouseMotion:
		_track_hover(event.position)
		if _dragging:
			if event.button_mask & MOUSE_BUTTON_MASK_LEFT:
				aim.emit(_field(event.position))
			else:
				_stop_drag()
			accept_event()

func _draw() -> void:
	if not _sim:
		return
	var box = Rect2(Vector2.ZERO,size)
	if not _sheet.visible: draw_rect(box,INSET)
	if _lots: draw_mesh(_lots,null,Transform2D.IDENTITY.scaled(size))
	if _shade:
		draw_texture_rect(_shade,box,false)
	for n in range(1,8):
		var tick = size.x*n/8.0
		var ink = Color(MUTED,0.34 if n == 4 else 0.17)
		draw_line(Vector2(tick,0),Vector2(tick,size.y),ink,1.0)
		draw_line(Vector2(0,tick),Vector2(size.x,tick),ink,1.0)
	_fumes()
	_draw_window()
	_waymarks()
	if _expanded: _names()
	for i in _sectors.size():
		_draw_sector(i)
	for hint in _sim.intel.hints.values():
		draw_circle(_chart(hint.pos),2.6*density,AMBER,false,density,true)
	for id in _sim.entities:
		var e = _sim.entities[id]
		if e.team != 0 and not e.visible:
			continue
		_draw_track(e)
	var o = _sim.orbit
	if o.phase in ["transit","blocked","interrupted"]:
		draw_line(_chart(o.works),_chart(Vector2.ZERO),AMBER,density,true)
		draw_circle(_chart(o.pos),3*density,AMBER)
	_draw_heading()

# A ring marks a bank already seen from the player's side. No trail,
# launch point, allegiance or owner is inferred from its current position.
func _fumes():
	for smoke in _sim.smoke.banks:
		if not smoke.seen: continue
		var r=maxf(density*2.23,sqrt(smoke.range2)*size.x/(_sim.half*2.))
		var p=_chart(smoke.center)
		draw_circle(p,r,Color(WHITE,.43*smoke.opacity),true,-1.,true)
		draw_arc(p,r,0.,TAU,16,Color(WHITE,.886*smoke.opacity),density,true)


func _waymarks():
	var limit=0
	for id in _selection:
		var e=_sim.entities.get(id)
		if not e or e.owner!=0: continue
		if e.building and e.kind not in [1,2,3]: continue
		if not e.building and e.order not in ["move","advance","ground"]: continue
		var at=e.rally if e.building else e.dest
		if not at.is_finite(): continue
		var a=_chart(e.pos)
		var end=_chart(at)
		var line=AMBER if not e.building and e.order!="move" else WHITE
		if a.distance_squared_to(end)>36.*density*density:
			draw_dashed_line(a,end,Color(DARK,.91),2.28*density,4.*density)
			draw_dashed_line(a,end,Color(line,.98),1.1*density,4.*density)
		draw_arc(end,3.49*density,0.,TAU,12,line,density,true)
		limit+=1
		if limit>=18: break


func _draw_track(e) -> void:
	var p = _chart(e.pos)
	var selected = _selection.has(e.id)
	var r = density*(4.1 if e.building and e.kind == 0 else (2.7 if e.building else 2.2))
	if _expanded: r*=1.36
	var ink = MINT if e.owner == 0 else ALLY
	if e.team != 0:
		var mark = PackedVector2Array([p+Vector2(0,-r*1.7),p+Vector2(r*1.5,r),p+Vector2(-r*1.5,r)])
		draw_colored_polygon(mark,ALERT)
		mark.append(mark[0])
		draw_polyline(mark,Color("5c302d"),density,true)
	elif e.building:
		var box = Rect2(p-Vector2.ONE*r,Vector2.ONE*2*r)
		draw_rect(box.grow(density),DARK)
		draw_rect(box,ink,e.owner == 0,-1.0 if e.owner == 0 else density)
		if e.kind==0:
			draw_rect(box.grow(2.4*density),WHITE,false,density)
	else:
		draw_circle(p,r+0.7*density,DARK)
		draw_circle(p,r,ink,e.owner == 0,-1.0 if e.owner == 0 else density,true)
	if e.owner==0 and _sim.tick-e.get("alert_tick",-121)<106:
		var t=float((_sim.tick-e.alert_tick)%36)/36.
		draw_arc(p,r+(4.+10.*t)*density,0,TAU,24,Color(ALERT,1.-t),1.81*density,true)
	if selected:
		draw_arc(p,r+2.5*density,0,TAU,18,DARK,3.15*density,true)
		draw_arc(p,r+2.5*density,0,TAU,18,WHITE,1.45*density,true)

# Lay names out against the public location dots once per sheet or resize.
# A formation moving or crossing the vision boundary cannot shift a label.
func _layout_names():
	_labels.clear()
	if not _sim or not _expanded or size.x<=0.: return
	var used=[]
	var rim=Rect2(Vector2.ZERO,size).grow(-4.*density)
	for sector in _sim.sectors:
		var center=_chart(sector.pos)
		used.append(Rect2(center-Vector2.ONE*14.*density,Vector2.ONE*28.*density))
	var px=roundi(14.*density)
	for i in _sim.sectors.size():
		var sector=_sim.sectors[i]
		var tag=sector.name.to_upper()
		var dims=Vector2(DISPLAY.get_string_size(tag,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x+14.*density,19.*density)
		var p=_chart(sector.pos)
		var r=2.+size.x*sector.radius/(2.*_sim.half*density)
		var block=Rect2()
		for offset in [Vector2.UP,Vector2.DOWN,Vector2.RIGHT,Vector2.LEFT,
				Vector2(1,-1),Vector2(-1,1),Vector2(-1,-1),Vector2.ONE]:
			var shift=(Vector2.ONE*maxf(16.,r)*density+dims*.5)*offset
			var trial=Rect2((p+shift-dims*.5).round(),dims)
			if not rim.encloses(trial): continue
			var clear=true
			for box in used:
				if box.intersects(trial):
					clear=false
					break
			if not clear: continue
			block=trial
			used.append(trial.grow(3.*density))
			break
		_labels.append(block)


func _names():
	for i in _sectors.size():
		var s=_sectors[i]
		var site=_sim.sectors[i]
		var p=_chart(site.pos)
		var radius=size.x*site.radius/(2.*_sim.half)
		var bright=_hover==i or highlighted==i
		var tone=MINT if s.team==0 else (ALERT if s.team>0 else WHITE)
		if not s.live: tone=Color(tone,.76)
		if bright: tone=AMBER
		draw_circle(p,radius,Color(tone,.19 if bright else .08),true,-1.,true)
		draw_arc(p,radius,0,TAU,32,Color(DARK,.71),2.32*density,true)
		draw_arc(p,radius,0,TAU,32,Color(tone,.88 if s.live or bright else .49),1.16*density,true)
		if i>=_labels.size() or not _labels[i].has_area(): continue
		var box=_labels[i]
		draw_rect(box,Color("101a1ff2" if bright or s.live else "0a191cb8"))
		var a=box.position/density
		if bright or s.team>=0: fill(a.x,a.y,2.,19,tone)
		title(site.name.to_upper(),a.x,box.get_center().y/density-.4,box.size.x/density,14,tone,HORIZONTAL_ALIGNMENT_CENTER)


func focus_sector(index:int):
	if highlighted==index: return
	highlighted=index
	queue_redraw()


func sector_brief(index:int):
	var seen=_sectors[index]
	if seen.team==UNKNOWN: return ["Unobserved",MUTED]
	var status=["Neutral","Friendly","Rival"][clampi(seen.team+1,0,2)]
	var tone=MINT if seen.team==0 else (ALERT if seen.team>0 else WHITE)
	if not seen.live: return [status+" · Last seen",MUTED]
	if seen.contested: return ["Contested",AMBER]
	if seen.progress>0. and seen.progress<1.: status+=" · %d%%"%roundi(seen.progress*100)
	return [status,tone]


func _draw_sector(i:int) -> void:
	var seen = _sectors[i]
	var p = _chart(_sim.sectors[i].pos)
	var ink = MINT if seen.team == 0 else (ALERT if seen.team > 0 else WHITE)
	if not seen.live:
		ink = Color(ink,0.65)
	var r = (6.5 if i == 0 else 5.0)*density*(1.32 if _expanded else 1.)
	var mark = PackedVector2Array([p+Vector2.UP*r,p+Vector2.RIGHT*r,p+Vector2.DOWN*r,p+Vector2.LEFT*r])
	draw_colored_polygon(mark,DARK)
	mark.append(mark[0])
	draw_polyline(mark,ink,1.25*density,true)
	if seen.team == 0 and seen.live:
		draw_circle(p,2.0*density,ink)
	elif seen.team > 0 and seen.live:
		draw_line(p-Vector2.ONE*0.34*r,p+Vector2.ONE*0.34*r,ink,1.5*density,true)
	if i == 0 or i == _hover or highlighted==i:
		draw_arc(p,r+2*density,0,TAU,24,WHITE,density,true)
	if _expanded and (i==_hover or i==highlighted):
		draw_arc(p,r+7.*density,0,TAU,32,AMBER,2.2*density,true)
	if not seen.live:
		return
	if seen.contested:
		var reach = Vector2.ONE*r
		draw_line(p-reach,p+reach,AMBER,2*density,true)
		draw_line(p+Vector2(-r,r),p+Vector2(r,-r),AMBER,2*density,true)
	elif seen.progress > 0 and seen.progress < 1:
		draw_arc(p,r+3*density,-PI*0.5,-PI*0.5+TAU*seen.progress,24,AMBER,2*density,true)

func _forward() -> Vector2:
	return Vector2(-sin(_state.yaw),-cos(_state.yaw))

func _draw_window() -> void:
	var c = _chart(_state.center)
	var w = size.x*_state.span/(_sim.half*4.0)
	var along = _forward() * w / get_viewport_rect().size.aspect()
	var across = _forward().orthogonal()*w
	var frame = PackedVector2Array([c-along-across,c+along-across,c+along+across,c-along+across])
	draw_colored_polygon(frame,Color(WHITE,0.07))
	frame.append(frame[0])
	draw_polyline(frame,Color(WHITE,0.72),density,true)

func _draw_heading() -> void:
	var c = _chart(_state.center)
	var along = _forward()*density
	var across = along.orthogonal()
	var vane = PackedVector2Array([c-along*3+across*4,c+along*7,c-along*3-across*4])
	draw_polyline(vane,DARK,4*density,true)
	draw_polyline(vane,WHITE,2*density,true)
