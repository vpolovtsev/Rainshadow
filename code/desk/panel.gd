extends "res://code/desk/ink.gd"
# [FICTIONAL] Display prices, upgrade effects and point ratings from the game.

signal action(key:String, value:Variant)

const Cards = preload("res://code/desk/cards.gd")
const Book = preload("res://code/book.gd")
const Crest = preload("res://ui/desk/crest.svg")
const Chart = preload("res://code/desk/chart.gd")
const Keypad = preload("res://code/desk/keypad.gd")
const WIDTH = 374
const MARGIN = 14
const MAP_SIDE = 200
const RIGHT = HORIZONTAL_ALIGNMENT_RIGHT
const CENTER = HORIZONTAL_ALIGNMENT_CENTER
const CARDINAL = ["N","NE","E","SE","S","SW","W","NW"]
const ROLES = ["section","section","ground_unit","ground_unit","drone","drone","drone","air","air","signal"]
const QUEUE_LABELS = ["Rifle","Support","Tank","Artillery","Recon","Loiter","FPV","Wing","Heli","Signal","Scout","Eng.","Medic","Patrol","Rocket","Repair"]
const PURPOSE = ["Occupies ground", "Support team", "Durable ground presence", "Area pressure", "Extended observation", "Single use", "Single use", "Rapid response", "Close support", "Local signal influence","Wider territorial presence","Faster builds and fortification","Heals surviving members","Fast ground presence","Area pressure","Restores nearby vehicles"]
const STRUCTURE = ["Protect this command house to stay in play.","Trains foot sections.","Produces ground vehicles.","Produces aircraft and drones.","Provides shelter and sector presence.","Provides cover for sections.","Single-use field hazard.","Soft obstacle.","Hard obstacle."]
const PHASE = {idle="Standby",fabricating="Fabrication",ready="Awaiting dispatch",transit="In transit",blocked="Lane blocked",interrupted="Interrupted",launch="Launch",active="In service"}

var palette = false
var _keys = Keypad.new()
var _map = Chart.new()
var ledger=preload("res://code/desk/income.gd").new()
var _s:Dictionary
var _lead:int
var _tool:String
var _w:float
var _h:float
var _card_top:float
var _credits:int
var _ink:Color
var _catalogue = {}

func _ready() -> void:
	Cards.prepare()
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter = MOUSE_FILTER_IGNORE
	for k in Book.UNITS.size():
		var producer = Book.UNITS[k].producer
		if not _catalogue.has(producer):
			_catalogue[producer] = []
		_catalogue[producer].append(k)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_map)
	add_child(_keys)
	add_child(ledger)
	ledger.closed.connect(close_income)
	ledger.locate.connect(func(p): action.emit("center",p))
	_map.aim.connect(func(p): action.emit("center",p))
	_map.mouse_entered.connect(queue_redraw)
	_map.mouse_exited.connect(queue_redraw)
	_keys.action.connect(_command)
	resized.connect(_layout)
	_layout()

func _layout() -> void:
	if size.x <= 0 or size.y <= 0:
		return
	density = clampf(minf(size.x/1440.0,size.y/810.0),1,2.5)
	density = minf(density,minf(size.x/1280.0,size.y/720.0))
	_w = size.x/density
	_h = size.y/density
	ledger.density=density
	ledger.position=point(MARGIN,109.)
	ledger.size=(ledger.DIM*density).round()
	_map.density = density
	_map.position = point(MARGIN+8,_h-MARGIN-8-MAP_SIDE)
	_map.size = point(MAP_SIDE,MAP_SIDE)
	queue_redraw()

func dismiss() -> void:
	close_income()
	palette = false
	_keys.reset()

func clear_field() -> void:
	if _s.is_empty():
		return
	close_income()
	_map.release_field()
	_s = {}
	_lead = 0

func close_palette() -> void:
	palette = false
	queue_redraw()

func close_income():
	ledger.reset()
	_map.show_income(false)
	queue_redraw()

func toggle_income():
	if ledger.visible:
		close_income()
	elif not _s.is_empty():
		ledger.show()
		ledger.refresh(_s.sim)
		_map.show_income(true)
		queue_redraw()

func _command(key:String, value:Variant) -> void:
	if key=="income":
		toggle_income()
	elif key == "palette":
		palette = not palette
		if _s.orbit:
			action.emit("orbit",null)
	else:
		if key in ["build","orbit","hq","order"]:
			palette = false
		action.emit(key,value)
	queue_redraw()

func refresh(state:Dictionary) -> void:
	var lead = 0 if state.ids.is_empty() else state.ids[0]
	if lead != _lead or _tool != state.tool or state.orbit or (palette and state.blueprint != _s.blueprint):
		palette = false
	_lead = lead
	_tool = state.tool
	if ledger.visible and ledger.sim!=state.sim: close_income()
	_s = state
	if ledger.visible: ledger.refresh(_s.sim)
	_credits = floori(_s.sim.players[0].credits)
	_map.refresh(_s)
	queue_redraw()

# Register exactly the painted bounds, not the backing panel. Disabled keys
# remain inspectable so a player can see what they need to do next.
func _key(x:float, y:float, w:float, h:float, command:String, arg:Variant, help:String, active:bool=false, enabled:bool=true) -> void:
	var over = _keys.offer(pixels(Rect2(x,y,w,h)),command,arg,enabled,help)
	var surface = KEY if enabled else INSET
	var edge = EDGE if enabled else RULE
	_ink = WHITE if enabled else MUTED
	if active:
		surface = Color("3a3022")
		edge = AMBER
		_ink = AMBER
	if over and enabled:
		surface = Color("31524e") if _keys.pushing(command,arg) else Color("284043")
		edge = MINT
		_ink = MINT
	fill(x,y,w,h,surface)
	rule(x,y,w,edge)
	if active or over:
		fill(x,y,2,h,edge)

func _keycap(text:String, x:float, cy:float, w:float=18) -> void:
	fill(x,cy-9,w,18,Color("081317bb"))
	data(text,x,cy,w,12,_ink,CENTER)

func _button(x:float, y:float, w:float, h:float, command:String, arg:Variant, name_text:String, mark:String, shortcut:String, help:String, active:bool=false) -> void:
	_key(x,y,w,h,command,arg,help,active)
	icon(mark,x+16,y+h/2,17,_ink)
	label(name_text,x+30,y+h/2,w-54,15,_ink)
	if shortcut != "":
		_keycap(shortcut,x+w-24,y+h/2)

func _draw() -> void:
	if _s.is_empty():
		return
	_keys.begin()
	_resources()
	_clocks()
	_heading()
	_frame()
	_commands()
	if _s.message != "":
		_strip(_s.message,_w/2,75,AMBER)
	elif _s.tool=="garrison":
		_strip("Choose an intact house or friendly building    /    Esc to cancel",_w/2,75,MINT)
	elif _s.tool in ["advance","ground"] and not palette and not _s.orbit:
		_strip("Choose destination    /    Esc to cancel" if _s.tool == "advance" else "Choose location    /    Esc to cancel",_w/2,75,MINT)
	if _map.report != "":
		_strip(_map.report,MARGIN+108,_h-MARGIN-276,WHITE)
	elif get_viewport().gui_get_hovered_control() == _map:
		_legend(MARGIN,_h-MARGIN-276)
	if _keys.hint != "":
		var area = _keys.anchor
		var upper_y = 107 if _s.gfx.fps else 75
		_strip(_keys.hint,area.get_center().x/density,upper_y if area.position.y < 80*density else _card_top-36,MINT)

func _strip(text:String, cx:float, y:float, color:Color) -> void:
	var sz = roundi(14*density)
	var w = minf(_w-2*MARGIN,ceilf(SANS.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x/density)+30)
	var x = clampf(cx-w/2,MARGIN,_w-MARGIN-w)
	fill(x,y,w,28,GRAPHITE)
	fill(x,y,2,28,color)
	label(text,x+8,y+14,w-16,14,color,false,CENTER)

func _resources() -> void:
	var x = MARGIN
	var y = MARGIN
	plate(x,y,408,52)
	draw_texture_rect(Crest,pixels(Rect2(x+12,y+13,34,26)),false,MINT)
	label(Book.FACTIONS[_s.cfg.faction],x+57,y+17,73,17)
	data(Book.REGIONS[_s.cfg.region].to_upper(),x+57,y+36,73)
	stem(x+132,y+9,34)
	var hover=_keys.offer(pixels(Rect2(x+135,y+1,272,50)),"income",null,true,"Territory income    /    I")
	if hover or ledger.visible: fill(x+136,y+1,270,50,Color("203638"))
	if ledger.visible: rule(x+136,y+50,270,MINT)
	var tip=-2 if ledger.visible else 2
	draw_polyline(PackedVector2Array([point(x+390,y+14-tip),point(x+395,y+14+tip),point(x+400,y+14-tip)]),MINT if hover or ledger.visible else MUTED,1.38*density,true)
	data("CREDITS",x+148,y+15,82)
	var wallet = str(_credits)
	if _credits>=1000000000: wallet = "%.2fB"%(_credits/1e9)
	elif _credits>=1000000: wallet = "%.2fM"%(_credits/1e6)
	data(wallet,x+147,y+35,81,17 if wallet.length()>6 else 19,WHITE)
	data("INCOME",x+231,y+15,76)
	var income = _s.sim.players[0].income
	var earned = "+%.1f/s"%income if income<999.95 else "+%d/s"%roundi(income)
	data(earned,x+230,y+35,80,15 if earned.length()>8 else 16,MINT)
	stem(x+313,y+9,34)
	data("LAND HA",x+328,y+15,62)
	data("%.2f" % _s.sim.players[0].hectares,x+328,y+35,75,17,WHITE)

func _clocks() -> void:
	var x = _w-MARGIN-408
	var y = MARGIN
	var t = floori(_s.sim.time)
	var readout=preload("res://code/sky_clock.gd").stamp(_s.hour)
	plate(x,y,408,52)
	data("LOCAL",x+13,y+15,66)
	data(readout,x+13,y+35,66,16,WHITE)
	stem(x+80,y+9,34)
	data("ELAPSED",x+94,y+15,82)
	data("%02d:%02d" % [t/60,t%60],x+94,y+35,82,16,WHITE)
	stem(x+169,y+9,34)
	var rate = _s.speed
	_key(x+180,y+9,30,34,"speed",rate-1,"Slower simulation",false,rate>0)
	icon("minus",x+195,y+26,16,_ink)
	data(str(Book.SPEEDS[rate]).trim_suffix(".0")+"×",x+211,y+26,53,17,WHITE,CENTER)
	_key(x+265,y+9,30,34,"speed",rate+1,"Faster simulation",false,rate<Book.SPEEDS.size()-1)
	icon("plus",x+280,y+26,16,_ink)
	_key(x+306,y+9,42,34,"manual",null,"Field manual    /    F1")
	icon("guide",x+327,y+26,19,_ink)
	_key(x+353,y+9,46,34,"pause",null,"Pause and settings    /    P")
	fill(x+369,y+19,4,14,_ink)
	fill(x+379,y+19,4,14,_ink)
	if _s.gfx.fps:
		fill(_w-MARGIN-84,y+56,84,25,GRAPHITE)
		data("%d FPS" % roundi(_s.fps),_w-MARGIN-84,y+68,84,13,MINT,CENTER)

func _heading() -> void:
	var cx = _w*0.5
	var y = MARGIN
	var bearing = fposmod(-rad_to_deg(_s.yaw),360.0)
	var step = floori(bearing/5)
	fill(cx-132,y,264,38,Color("0c171bdc"))
	rule(cx-132,y,264,EDGE)
	for i in range(step-9,step+11):
		var x = cx+(i*5-bearing)*3.6
		if absf(x-cx)>126 or absf(x-cx)<44:
			continue
		var degree = posmod(i*5,360)
		stem(x,y+2,10 if i%3 == 0 else 5,MUTED)
		if i%3 == 0 and absf(x-cx) >= 53 and absf(x-cx) <= 118:
			var cardinal = degree%45 == 0
			data(CARDINAL[degree/45] if cardinal else "%03d" % degree,x-16,y+24,32,12,WHITE if cardinal else MUTED,CENTER)
	fill(cx-40,y+1,80,36,INSET)
	rule(cx-40,y,80,AMBER)
	var quadrant = CARDINAL[roundi(bearing/45.0)%8]
	data("%s %03d°" % [quadrant,roundi(bearing)%360],cx-40,y+18,80,16,WHITE,CENTER)
	draw_colored_polygon(PackedVector2Array([point(cx-5,y+34),point(cx+5,y+34),point(cx,y+40)]),AMBER)

func _frame() -> void:
	var x = MARGIN
	var y = _h-MARGIN-240
	plate(x,y,216,240)
	data("N",x+11,y+16,12,13,WHITE)
	draw_colored_polygon(PackedVector2Array([point(x+28,y+9),point(x+24,y+21),point(x+32,y+21)]),MINT)
	data("FIELD CHART",x+42,y+16,91)
	var ruler = MAP_SIDE*50.0/_s.sim.half
	rule(x+163-ruler,y+19,ruler,MUTED)
	stem(x+163-ruler,y+13,7,MUTED)
	stem(x+163,y+13,7,MUTED)
	data("100 m",x+171,y+16,40)
	for i in range(1,8):
		var p = MAP_SIDE*i/8.0
		stem(x+8+p,y+233,4,EDGE)
		rule(x+3,y+32+p,4,EDGE)
		rule(x+209,y+32+p,4,EDGE)

func _legend(x:float, y:float) -> void:
	fill(x,y,293,28,GRAPHITE)
	label("Drag to pan",x+11,y+14,81,14,MINT)
	stem(x+95,y+6,16)
	draw_circle(point(x+110,y+14),3*density,MINT)
	label("Own",x+119,y+14,37,14)
	draw_circle(point(x+168,y+14),3*density,Chart.ALLY,false,1.3*density,true)
	label("Ally",x+177,y+14,35,14)
	draw_colored_polygon(PackedVector2Array([point(x+220,y+10),point(x+216,y+18),point(x+224,y+18)]),ALERT)
	label("Rival",x+230,y+14,55,14)

func _commands() -> void:
	var x = _w-MARGIN-WIDTH
	var y = _h-MARGIN-40
	_button(x,y,106,40,"hq",null,"Base","home","H","Frame the command house")
	_button(x+111,y,137,40,"palette",null,"Construct","build","","Choose a structure or fieldwork",palette or _s.tool == "build")
	var dy = -2 if palette else 2
	draw_polyline(PackedVector2Array([point(x+224,y+20+dy),point(x+229,y+20-dy),point(x+234,y+20+dy)]),_ink,1.4*density,true)
	_button(x+253,y,121,40,"orbit",null,"Orbital","orbit","L","Spaceport and orbital projects",_s.orbit)
	var o = _s.sim.orbit
	if o.team == 0 and o.phase != "idle":
		var alert = o.phase in ["ready","blocked","interrupted"]
		fill(x+253,y+37,121*(1.0 if alert else o.progress),3,AMBER if alert else MINT)
	var bottom = y-6
	if palette:
		_construction(x,bottom)
	elif _s.orbit:
		_orbital(x,bottom)
	elif _s.tool == "build" and _s.blueprint > 0:
		_placement(x,bottom)
	else:
		var e = _s.sim.entities.get(_lead)
		if e == null:
			_objective(x,bottom)
		elif e.building:
			_structure(x,bottom,e)
		else:
			_formation(x,bottom,e)
		if o.team == 0 and o.phase in ["ready","blocked","interrupted"]:
			_card_top -= 33
			_key(x,_card_top,WIDTH,29,"orbit",null,"Review orbital operations",true)
			data("ORBITAL   /   "+PHASE[o.phase].to_upper(),x+12,_card_top+14,322,12,AMBER)
			_keycap("L",x+WIDTH-25,_card_top+14)

func _objective(x:float, bottom:float) -> void:
	_card_top = bottom-102
	var y = _card_top
	plate(x,y,WIDTH,102)
	icon("flag",x+25,y+21,18,MINT)
	data("FIELD OBJECTIVE",x+43,y+21,200,12,MINT)
	var sides = _s.cfg.players/2
	var mode = "%d FFA" % _s.cfg.players if _s.cfg.ffa else "%d v %d" % [sides,sides]
	data(mode,x+260,y+21,100,12,MUTED,RIGHT)
	label("Eliminate rival command houses",x+15,y+49,345,19)
	label("Expand the front. %.2f Cr/s per team hectare."%Book.rate,x+15,y+78,345,15,MUTED)

func _identity(x:float, y:float, e, symbol:String, title:String, detail:String, status:String, right:String, accent:Color) -> void:
	fill(x+13,y+10,72,45,INSET)
	if symbol=="group":
		icon(symbol,x+49,y+32,25,MINT)
	else:
		Cards.draw(self,pixels(Rect2(x+13,y+10,72,45)),e.design,e.faction,e.building)
	rule(x+13,y+10,10,MINT)
	rule(x+75,y+54,10,MINT)
	var pt = 18 if SANS.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x<=162 else 16
	label(title,x+95,y+20,164,pt)
	data(detail,x+95,y+42,173,12)
	data(status,x+260,y+20,100,12,accent,RIGHT)
	data(right,x+269,y+42,91,12,MUTED,RIGHT)
	var health = e.hp/e.max_hp
	var hp_label = "%d / %d HP" % [ceili(e.hp),ceili(e.max_hp)]
	var hp_width = 147 if hp_label.length()>15 else 123
	meter(x+14,y+62,343-hp_width,health,ALERT if health < 0.3 else (AMBER if health < 0.6 else MINT))
	data(hp_label,x+360-hp_width,y+64,hp_width,13,WHITE,RIGHT)

func _formation(x:float, bottom:float, e) -> void:
	var refits = e.kind < 2
	var charges=_s.sim.smoke.choice(_s.sim,_s.ids)
	var height = (205 if refits else 153)+(38 if charges.total else 0)
	var y = bottom-height
	_card_top = y
	plate(x,y,WIDTH,height)
	var title = Book.title(e.design,e.faction)
	var detail = e.spec.name.to_upper()
	if refits:
		detail = "%d / %d MEMBERS" % [e.count,e.spec.count]
	elif detail == title.to_upper():
		detail = "AIR" if Book.UNITS[e.kind].air else "GROUND"
	var linked = "LINKED" if e.linked else "NO LINK"
	var all_linked = e.linked
	if _s.ids.size() > 1:
		var total = 0
		for id in _s.ids:
			var member = _s.sim.entities.get(id)
			if member and member.linked:
				total += 1
		linked = "%d/%d LINKED" % [total,_s.ids.size()]
		all_linked = total == _s.ids.size()
		detail = "LEAD "+title.to_upper()
		title = "%d formations" % _s.ids.size()
	var grouped = _s.ids.size() > 1
	var activity = "HOLDING" if e.order == "stop" else e.order.to_upper()
	if e.entering: activity = "ENTERING"
	if e.room: activity = "FORTIFIED" if e.fortified else ("DUG IN" if e.dug_in else "GARRISON")
	if not grouped and not e.room and e.kind<2:
		var field=_s.sim.ground.field
		var item=field.nearest(e.pos)
		if item:
			var factor=Book.rules[field.FIELDS[item.kind]]
			detail="%s   /   %d%% FROM COVERED SIDE"%[field.LABELS[item.region][item.kind].to_upper(),roundi(100.*(1.-factor))]
	if e.dug_in and not grouped: detail="TRENCH   /   %d%% DAMAGE REDUCTION"%roundi(100.*(1.-e.cover))
	_identity(x,y,e,"group" if grouped else ROLES[e.kind],title,detail,linked,activity,MINT if all_linked else AMBER)
	if refits:
		_refit(x+12,y+81,"kit",e.kit,Book.rules.kit_price,"Kit","+%d%% vitality and +%d%% strength"%[Book.rules.kit_health_bonus,Book.rules.kit_strength_bonus])
		_refit(x+190,y+81,"radio",e.radio,Book.rules.radio_price,"Radio","+%d%% sight and continuous link"%Book.rules.radio_view_bonus)
		_button(x+12,y+120,172,33,"garrison",null,"Leave" if e.room else "Garrison","home","G","Send the lead section to a vacant building or trench" if not e.room else "Bring the section back outside",_s.tool=="garrison")
		if e.room:
			var room = _s.sim.quarters.rooms[e.room]
			var action_label = "Fortified" if room.progress>=1. else ("Working  %d%%"%floori(room.progress*100) if room.working else "Fortify   %d Cr"%Book.rules.fortification_price)
			_key(x+190,y+120,172,33,"fortify",null,"Improve shelter and hold a wider perimeter",false,room.progress==0. and not room.working and _credits>=Book.rules.fortification_price)
			label(action_label,x+201,y+136,150,15,_ink)
			meter(x+191,y+151,170,room.progress,MINT)
		else:
			data("ONE SECTION / SITE",x+196,y+136,164,12,MUTED)
	else:
		var rating = e.spec
		var info = Book.ratings(rating)
		if e.has("last_hit") and _s.sim.tick-e.last_hit.tick<100:
			info = "%s    /    %s    /    −%.1f HP"%[e.last_hit.zone.to_upper(),e.last_hit.outcome.to_upper(),e.last_hit.amount]
		data(info,x+14,y+90,346,12,MUTED)
	var by = bottom-45
	if charges.total:
		var status="Ready" if charges.total==1 else "%d/%d"%[charges.ready,charges.total]
		if not charges.ready: status=("%d s"%charges.wait) if charges.eligible else "Inside"
		var can=charges.ready>0
		var hint="Deploy from all ready tanks and sections. Blocks sight for both sides."
		_key(x+12,by-38,172,33,"smoke",false,hint,false,can)
		icon("smoke",x+28,by-22,18,_ink)
		label("Smoke",x+43,by-22,61,15,_ink)
		data(status,x+100,by-22,49,12,MINT if can else _ink,RIGHT)
		_keycap("Z",x+160,by-22)
		_key(x+190,by-38,172,33,"smoke",true,"Deploy smoke and pull back the ready formations",false,can)
		label("Fall back",x+202,by-22,84,15,_ink)
		_keycap("Shift Z",x+290,by-22,65)
		if not can and charges.eligible: meter(x+13,by-8,170,charges.progress,AMBER,3.)
	_button(x+12,by,124,34,"order","advance","Advance","advance","A","Advance to a destination",_s.tool == "advance")
	_button(x+141,by,124,34,"order","ground","Location","ground","F","Issue a location order",_s.tool == "ground")
	_button(x+270,by,92,34,"order","stop","Stop","stop","X","Stop selected formations")

func _refit(x:float, y:float, kind:String, installed:bool, cost:int, title:String, benefit:String) -> void:
	var enabled = not installed and _credits >= cost
	var help = "Lead section    /    "+benefit
	if _credits < cost and not installed:
		help = "Insufficient credits    /    "+benefit
	_key(x,y,172,33,"upgrade",kind,help,false,enabled)
	icon(kind if kind == "kit" else "signal",x+15,y+16,17,_ink)
	label(title,x+30,y+16,59,15,_ink)
	data("FITTED" if installed else "%d Cr" % cost,x+89,y+16,73,13,MINT if installed else _ink,RIGHT)

func _structure(x:float, bottom:float, e) -> void:
	var spec = Book.BUILDINGS[e.kind]
	var producer = e.kind in [1,2,3]
	var built = e.progress >= 1.0
	var height = 204 if producer and built else (113 if built else 126)
	var room = _s.sim.quarters.rooms.get(e.id)
	var occupied = room and room.occupant!=0 and _s.sim.entities[room.occupant].owner==0
	if occupied: height += 38
	var y = bottom-height
	_card_top = y
	plate(x,y,WIDTH,height)
	if occupied: _button(x+12,bottom-42,350,32,"inspect_unit",room.occupant,"Select garrison","section","","Inspect the section inside")
	var state = "READY" if built else "BUILDING"
	if producer and built and not e.queue.is_empty():
		state = "EXIT BLOCKED" if e.produced >= 1.0 else "IN PRODUCTION"
	_identity(x,y,e,"works" if producer else "home",spec.name,"PRODUCTION" if producer else "STRUCTURE",state,"#%03d" % e.id,MINT if built and e.produced < 1.0 else AMBER)
	if not built:
		data("CONSTRUCTION",x+14,y+88,132)
		data("%d%%   /   %d s" % [floori(e.progress*100),ceili((1-e.progress)*spec.time)],x+177,y+88,183,13,AMBER,RIGHT)
		meter(x+14,y+104,346,e.progress,AMBER)
	elif producer:
		_queue(x,y,e)
	else:
		label(STRUCTURE[e.kind],x+14,y+91,346,15,MUTED)
	if producer:
		_production(x-345,bottom,e)

func _queue(x:float, y:float, e) -> void:
	var n = e.queue.size()
	rule(x+14,y+79,346)
	data("QUEUE %d/5" % n,x+14,y+96,78)
	if n > 0:
		var k = e.queue[0]
		label(Book.title(k,e.faction),x+100,y+96,165,15)
		var blocked = e.produced >= 1.0
		var eta = ceili((1.0-e.produced)*Book.unit(k,e.faction).time)
		data("HELD" if blocked else "%d s" % eta,x+270,y+96,90,14,AMBER if blocked else MINT,RIGHT)
		meter(x+14,y+111,346,e.produced,AMBER if blocked else MINT)
	else:
		label("Choose a formation to produce",x+100,y+96,258,15,MUTED)
		rule(x+14,y+112,346)
	for i in 5:
		var sx = x+14+70*i
		fill(sx,y+122,66,42,INSET)
		if i < n:
			Cards.draw(self,pixels(Rect2(sx,y+122,66,42)),e.queue[i],e.faction)
			if i==0: fill(sx,y+162,66,2,MINT)
		else:
			data("%02d" % (i+1),sx,y+143,66,12,MUTED,CENTER)
	label("Right-click the field to set a rally point.",x+14,y+184,346,14,MUTED)

func _production(x:float, bottom:float, e) -> void:
	var rows = _catalogue[e.kind].size()
	var y = bottom-40-rows*54
	_card_top = minf(_card_top,y)
	plate(x,y,338,bottom-y)
	data("TRAIN" if e.kind==1 else "PRODUCE",x+13,y+17,145,12,MINT)
	data("TIME",x+224,y+17,44,12,MUTED,RIGHT)
	data("CR",x+276,y+17,44,12,MUTED,RIGHT)
	var by = y+32
	for k in _catalogue[e.kind]:
		var u = Book.unit(k,e.faction)
		var reason = ""
		if e.progress < 1:
			reason = "Finish construction first"
		elif e.queue.size() >= 5:
			reason = "Production queue full"
		elif _credits < u.cost:
			reason = "Insufficient credits"
		var help = "%s    /    %s    /    %d HP" % [u.name,PURPOSE[k],u.hp]
		_key(x+9,by,320,51,"train",k,help if reason == "" else reason,false,reason == "")
		Cards.draw(self,pixels(Rect2(x+14,by+4,69,43)),k,e.faction,false,reason=="")
		var title = Book.title(k,e.faction)
		label(title,x+93,by+16,137,15,_ink)
		var detail = PURPOSE[k] if k>=10 or title==u.name else u.name
		label(detail,x+93,by+35,182,13,MUTED)
		data("%ds" % u.time,x+227,by+16,41,13,_ink,RIGHT)
		data(str(u.cost),x+273,by+16,47,14,AMBER if u.cost>_credits else _ink,RIGHT)
		by += 54

func _titlebar(x:float, y:float, title:String, command:String) -> void:
	data(title,x+14,y+20,300,13,MINT)
	_key(x+333,y+7,30,26,command,null,"Close")
	icon("close",x+348,y+20,16,_ink)

func _construction(x:float, bottom:float) -> void:
	const ROW = 91
	const HEIGHT = 75+4*ROW
	var y = bottom-HEIGHT
	_card_top = y
	plate(x,y,WIDTH,HEIGHT)
	_titlebar(x,y,"CONSTRUCTION","palette")
	for k in range(1,Book.BUILDINGS.size()):
		var spec = Book.BUILDINGS[k]
		var bx = x+11+((k-1)%2)*178
		var by = y+40+((k-1)/2)*ROW
		var shortcut = "B" if k == 4 else ("T" if k == 5 else "")
		var funded = _credits >= spec.cost
		_key(bx,by,174,ROW-4,"build",k,STRUCTURE[k] if funded else "Insufficient credits",_s.blueprint == k,funded)
		Cards.draw(self,pixels(Rect2(bx+6,by+25,89,56)),k,0,true,funded)
		data("%d Cr" % spec.cost,bx+97,by+43,69,13,_ink if funded else AMBER,RIGHT)
		data("%d s" % spec.time,bx+97,by+64,69,12,MUTED,RIGHT)
		label(spec.name,bx+7,by+13,138,15,_ink)
		if shortcut != "":
			_keycap(shortcut,bx+146,by+13)
	label("Choose a blueprint, then place it on the field.",x+13,bottom-17,347,14,MUTED)

func _placement(x:float, bottom:float) -> void:
	var y = bottom-107
	_card_top = y
	var spec = Book.BUILDINGS[_s.blueprint]
	plate(x,y,WIDTH,107)
	Cards.draw(self,pixels(Rect2(x+12,y+8,78,49)),_s.blueprint,0,true)
	data("PLACEMENT",x+100,y+18,154,12,AMBER)
	_key(x+280,y+9,82,27,"order","select","Cancel placement")
	label("Cancel",x+280,y+22,82,14,_ink,false,CENTER)
	label(spec.name,x+100,y+45,117,17)
	data("%d Cr / %d s" % [spec.cost,spec.time],x+220,y+45,140,13,WHITE,RIGHT)
	rule(x+14,y+67,346)
	data("R Rotate   Shift Repeat   Esc Cancel",x+14,y+85,347,13,MUTED)

func _orbital(x:float, bottom:float) -> void:
	var y = bottom-252
	_card_top = y
	var orbit = _s.sim.orbit
	var port = _s.sim.sectors[0]
	var phase = orbit.phase
	var own = orbit.team == 0
	var control = port.team == 0 and port.active
	var holder = "Neutral" if port.team < 0 else ("Friendly" if port.team == 0 else "Rival")
	var name_text = ["Survey","Relay"][orbit.kind] if orbit.kind >= 0 else "Spaceport"
	var alert = phase in ["ready","blocked","interrupted"] or not control
	plate(x,y,WIDTH,252)
	_titlebar(x,y,"ORBITAL OPERATIONS","orbit")
	label(name_text,x+14,y+56,137,20)
	data(PHASE[phase].to_upper(),x+155,y+57,205,13,AMBER if alert else MINT,RIGHT)
	meter(x+14,y+75,346,orbit.progress,AMBER if alert else MINT)
	var report = "Port: "+("Contested" if port.contested else holder)
	if phase == "interrupted":
		report = "Regain uncontested port control to resume."
	elif phase != "idle":
		report += "    /    "+("Team" if own else "Rival")+" project    /    %d%%" % roundi(100*orbit.progress)
	else:
		report += "    /    "+("Choose a team benefit" if control else "Secure the central sector")
	label(report,x+14,y+95,350,14,WHITE)
	var reason = ""
	if not control:
		reason = "Hold the uncontested spaceport first"
	elif phase not in ["idle","active"]:
		reason = "A project has already been commissioned"
	_orbit_choice(x+12,y+115,"survey","Survey",Book.rules.survey_price,"+%d%% team vision"%Book.rules.survey_view_bonus,reason)
	_orbit_choice(x+190,y+115,"relay","Relay",Book.rules.relay_price,"Continuous team link",reason)
	var can_dispatch = own and control and phase == "ready"
	var can_repair = own and control and phase == "blocked" and _credits >= Book.rules.repair_price
	_key(x+12,y+170,172,32,"orbital","dispatch","Send freight to the port" if can_dispatch else "Requires a ready team project",can_dispatch,can_dispatch)
	icon("dispatch",x+31,y+186,16,_ink)
	label("Dispatch",x+46,y+186,120,15,_ink)
	_key(x+190,y+170,172,32,"orbital","repair","Repair the blocked freight lane" if can_repair else "Requires a blocked lane and %d credits"%Book.rules.repair_price,can_repair,can_repair)
	label("Repair lane",x+202,y+186,89,15,_ink)
	data("%d Cr"%Book.rules.repair_price,x+277,y+186,75,13,_ink,RIGHT)
	_key(x+12,y+209,172,32,"center",Vector2.ZERO,"Frame the spaceport")
	label("Locate port",x+12,y+225,172,15,_ink,false,CENTER)
	_key(x+190,y+209,172,32,"center",orbit.works,"Frame the fabrication works")
	label("Locate works",x+190,y+225,172,15,_ink,false,CENTER)

func _orbit_choice(x:float, y:float, cmd:String, title:String, cost:int, benefit:String, reason:String) -> void:
	var active = _s.sim.orbit.phase == "active" and _s.sim.orbit.team == 0
	var fitted = active and _s.sim.orbit.kind == (0 if cmd == "survey" else 1)
	if fitted:
		reason = "Already in service"
	elif reason == "" and _credits < cost:
		reason = "Insufficient credits"
	var help = "Replace current benefit    /    "+benefit if active else benefit
	_key(x,y,172,48,"orbital",cmd,help if reason == "" else reason,fitted,reason == "")
	label(title,x+10,y+14,72,16,_ink)
	data("%d Cr" % cost,x+85,y+14,77,13,_ink if _credits >= cost else AMBER,RIGHT)
	label(benefit,x+10,y+33,153,14,MUTED)
