extends "res://code/desk/ink.gd"
# [FICTIONAL] Territory cells and amber contacts show the match state.

signal aim(position_on_field:Vector2)

# Odd grid keeps a sample on each central road even on the widest field.
const SURVEY = 161
const CELLS = 38
const UNKNOWN = -2
const DARK = Color("091619")
const ALLY = Color("abccf1")
const VEIL = Color("03101a66")
const CLEAR = Color("03101a00")

var _sim
var _clock:float
var _state:Dictionary
var _row:int
var _relief:Image
var _sheet:ImageTexture
var _north_row:PackedFloat32Array
var _coverage:Image
var _shade:ImageTexture
var _territory:ImageTexture
var _version = -1
var show_pockets=false
var _next_scan:int
var _sectors:Array[Dictionary] = []
var _dragging = false
var _selection:Dictionary = {}
var _hover = -1
var report = ""
var secured = 0

func _ready() -> void:
	set_process(false)
	mouse_filter = MOUSE_FILTER_STOP
	mouse_force_pass_scroll_events = false
	mouse_default_cursor_shape = CURSOR_CROSS
	clip_contents = true
	texture_filter = TEXTURE_FILTER_LINEAR
	mouse_exited.connect(_clear_hover)
	visibility_changed.connect(_stop_drag)

func _stop_drag() -> void:
	_dragging = false
	mouse_default_cursor_shape = CURSOR_CROSS

func release_field() -> void:
	set_process(false)
	_sim = null
	_state = {}
	_sheet = null
	_shade = null
	_territory = null
	_version = -1
	_relief = null
	_coverage = null
	_sectors.clear()
	_clear_hover()

func _new_sheet(sim) -> void:
	release_field()
	_sim = sim
	_north_row.resize(SURVEY)
	_row = 0
	_next_scan = 0
	_relief = Image.create_empty(SURVEY,SURVEY,false,Image.FORMAT_RGB8)
	_coverage = Image.create_empty(CELLS,CELLS,false,Image.FORMAT_RGBA8)
	set_process(true)
	for sector in sim.sectors:
		_sectors.append({team=UNKNOWN,live=false,progress=0.0,contested=false})

# Static land survey, sampled directly from this seed. Amortize the work while
# the live tracks are already usable. Never bake a contact into the sheet.
func _process(delta:float) -> void:
	if not is_visible_in_tree():
		return
	_survey(_state.terrain,clampi(ceili(delta*SURVEY),2,5))
	if _row == SURVEY:
		set_process(false)
		queue_redraw()

func _survey(terrain, rows:int) -> void:
	var pitch = 2.0*_sim.half/SURVEY
	for y in range(_row,mini(SURVEY,_row+rows)):
		var west = 0.0
		for x in SURVEY:
			var p = Vector2((x+0.5)*pitch-_sim.half,(y+0.5)*pitch-_sim.half)
			var z:float = terrain.height(p)
			var north = _north_row[x] if y > 0 else z
			if x == 0:
				west = z
			var slope = (2.0*z-north-west)/pitch
			var tone = clampf(0.46+0.013*z+1.6*slope,0.0,1.0)
			var ink = Color("25393c").lerp(Color("51675d"),tone)
			if floori(z/2.5) != floori(north/2.5) or floori(z/2.5) != floori(west/2.5):
				ink = ink.lerp(Color("8da99e"),0.37)
			_relief.set_pixel(x,y,ink.lerp(Color("ab9e80"),0.75*terrain.road(p)))
			_north_row[x] = z
			west = z
		_row += 1
	if _row == SURVEY:
		_sheet = ImageTexture.create_from_image(_relief)
		_relief = null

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
		var area = Image.create_empty(n,n,false,Image.FORMAT_RGBA8)
		var cells = front.friendly
		for i in cells.size():
			if cells[i]==0: continue
			var edge = i<n or i>=n*(n-1) or i%n==0 or i%n==n-1
			if not edge: edge = not cells[i-1] or not cells[i+1] or not cells[i-n] or not cells[i+n]
			area.set_pixel(i%n,i/n,Color("82f2bfed") if edge else Color("58e2b23d"))
		if show_pockets:
			for i in front.unpaid():
				var x=i%n
				var y=i/n
				area.set_pixel(x,y,Color("f6ad4de9") if (x+y)%3 else Color("f6ad4d83"))
		if not _territory: _territory = ImageTexture.create_from_image(area)
		else: _territory.update(area)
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
		_new_sheet(state.sim)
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
	_track_hover(get_local_mouse_position())
	queue_redraw()

func _field(p:Vector2) -> Vector2:
	return ((p/size).clamp(Vector2.ZERO,Vector2.ONE)*2.0-Vector2.ONE)*_sim.half

func _chart(p:Vector2) -> Vector2:
	return (p/_sim.half+Vector2.ONE)*0.5*size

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
		if p.distance_squared_to(_chart(sector.pos)) > pow(10.0*density,2):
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
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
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
	if _sheet:
		draw_texture_rect(_sheet,box,false)
	else:
		draw_rect(box,INSET)
	if _shade:
		draw_texture_rect(_shade,box,false)
	if _territory: draw_texture_rect(_territory,box,false)
	for n in range(1,8):
		var tick = size.x*n/8.0
		var ink = Color(MUTED,0.34 if n == 4 else 0.17)
		draw_line(Vector2(tick,0),Vector2(tick,size.y),ink,1.0)
		draw_line(Vector2(0,tick),Vector2(size.x,tick),ink,1.0)
	_draw_window()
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

func _draw_track(e) -> void:
	var p = _chart(e.pos)
	var selected = _selection.has(e.id)
	var r = density*(3.4 if e.building and e.kind == 0 else (2.5 if e.building else 2.0))
	var ink = MINT if e.owner == 0 else ALLY
	if e.team != 0:
		var mark = PackedVector2Array([p+Vector2(0,-r*1.7),p+Vector2(r*1.5,r),p+Vector2(-r*1.5,r)])
		draw_colored_polygon(mark,ALERT)
	elif e.building:
		var box = Rect2(p-Vector2.ONE*r,Vector2.ONE*2*r)
		draw_rect(box.grow(density),DARK)
		draw_rect(box,ink,e.owner == 0,-1.0 if e.owner == 0 else density)
	else:
		draw_circle(p,r+0.7*density,DARK)
		draw_circle(p,r,ink,e.owner == 0,-1.0 if e.owner == 0 else density,true)
	if selected:
		draw_arc(p,r+2.5*density,0,TAU,18,WHITE,1.3*density,true)

func _draw_sector(i:int) -> void:
	var seen = _sectors[i]
	var p = _chart(_sim.sectors[i].pos)
	var ink = MINT if seen.team == 0 else (ALERT if seen.team > 0 else WHITE)
	if not seen.live:
		ink = Color(ink,0.65)
	var r = (6.5 if i == 0 else 5.0)*density
	var mark = PackedVector2Array([p+Vector2.UP*r,p+Vector2.RIGHT*r,p+Vector2.DOWN*r,p+Vector2.LEFT*r])
	draw_colored_polygon(mark,DARK)
	mark.append(mark[0])
	draw_polyline(mark,ink,1.25*density,true)
	if seen.team == 0 and seen.live:
		draw_circle(p,2.0*density,ink)
	elif seen.team > 0 and seen.live:
		draw_line(p-Vector2.ONE*0.34*r,p+Vector2.ONE*0.34*r,ink,1.5*density,true)
	if i == 0 or i == _hover:
		draw_arc(p,r+2*density,0,TAU,24,WHITE,density,true)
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
