extends RefCounted
# [FICTIONAL] The sandbox builds with the same lots, cover spans, wall
# panels and ground records as the generated streets. No preview clones
# are left on the map. The page only chooses the list of available shapes.
const Streets=preload("res://code/hamlet/streets.gd")
const CIVIC=["adobe","byre","stone","timber","tin","flats","pine","plaza","chapel","birch","estate","lime","lodge","sand","shop","town","works"]
const HOUSES=["Courtyard house","Brick byre","Stone house","Timber cottage","Tin shed","Walk-up flats","Pine cabin","Plaza building","Chapel","Birch house","Housing block","Limewashed house","Lodge","Sand house","Corner shop","Town house","Workshop"]
const EXTRAS=["saloon","wagon","van","wall","hedge","picket"]
const NAMES=["Saloon","Estate car","Panel van","Stone wall","Hedge","Garden gate"]
const LINE_SPAN=10.
var village
var page=0
var slots:Array=[]
var choice=0
var street=Streets.new()

const Furniture=preload("res://code/hamlet/furniture.gd")
const STREET=["linewood","linetwin","linecast","lantern","light","dual","stake","guide","waystone","bollard","rail","sign9"]
const POSTS=["Wood poles","Twin poles","Cast poles","Lantern","Streetlight","Twin lamps","Snow stake","Reflector","Waystone","Bollard","Guard rail","Road sign"]
const Yards=preload("res://code/hamlet/yards.gd")
var streets=false
var yards=false
var previous_street=0
var previous_yard=0
var previous_plot=""
var field=false
var previous_cover=0
const Cover=preload("res://code/sim/field_cover.gd")
const FIRST_COVER=47

func show_sets(lines:bool,stock:bool,outside=false):
	if streets==lines and yards==stock and field==outside: return
	if streets: previous_street=choice
	elif yards: previous_yard=choice
	elif field: previous_cover=choice
	else: previous_plot=chosen()
	streets=lines
	yards=stock
	field=outside
	if streets:
		slots=STREET.duplicate()
		choice=previous_street
	elif yards:
		slots=Yards.KEYS.duplicate()
		choice=previous_yard
	elif field:
		select_region(page)
		choice=previous_cover
	else:
		select_region(page)
		choice=maxi(0,slots.find(previous_plot))

func _posts(center:Vector2,yaw:float) -> PackedVector2Array:
	var step=Vector2.DOWN.rotated(-yaw)*Furniture.RUN*.5
	return PackedVector2Array([center-step,center+step])

func _install(key:String,center:Vector2,yaw:float):
	if key in Furniture.HEADS:
		var order=PackedInt32Array()
		for p in _posts(center,yaw):
			var pole=village.furnish(key,p,yaw,street._land.height(p),338.)
			order.append(pole.get_meta(&"street_fitting"))
		village.furniture.join_posts(village,order[0],order[1])
	else:
		village.furnish(key,center,yaw,street._land.height(center),304.)

func _init(region:int):
	select_region(region)

func setup(hamlet):
	village=hamlet
	street._village=village
	street._land=village._terrain
	street._dressing.seed=int(village._sim.cfg.seed)*3049+379

func select_region(region:int):
	var previous="" if slots.is_empty() else slots[choice]
	page=region
	if field:
		slots=["field%d_0"%page,"field%d_1"%page,"field%d_2"%page]
		choice=clampi(choice,0,2)
		return
	slots=EXTRAS.duplicate()
	for item in Streets.COLLECTIONS[region]:
		if not slots.has(item): slots.append(item)
	choice=maxi(0,slots.find(previous))

static func atlas(item:String) -> int:
	if item.begins_with("field"): return FIRST_COVER+int(item[5])*3+int(item[7])
	if item in Yards.KEYS: return EXTRAS.size()+CIVIC.size()+STREET.size()+Yards.KEYS.find(item)
	if item in STREET: return EXTRAS.size()+CIVIC.size()+STREET.find(item)
	var i=EXTRAS.find(item)
	return i if i>=0 else EXTRAS.size()+CIVIC.find(item)

static func caption(item:String) -> String:
	if item.begins_with("field"): return Cover.LABELS[int(item[5])][int(item[7])]
	if item in Yards.KEYS: return Yards.CAPTIONS[Yards.KEYS.find(item)]
	if item in STREET: return POSTS[STREET.find(item)]
	var i=EXTRAS.find(item)
	return NAMES[i] if i>=0 else HOUSES[CIVIC.find(item)]

func chosen() -> String:
	return slots[choice]

func footprint(point:Vector2,yaw:float) -> Rect2:
	if field: return Cover.footprint(point,yaw,choice,page)
	var key=chosen()
	var dimensions:Vector2
	if yards:
		dimensions=village.plot("yards/"+key)
	elif key in Furniture.HEADS:
		dimensions=Vector2(village.plot(key).x,Furniture.RUN+1.25)
	elif key in Furniture.SIGNS:
		dimensions=Vector2(1.62,.41)
	elif key=="wall" or key=="hedge":
		dimensions=Vector2(LINE_SPAN,.48)
	elif key=="picket":
		var bounds=village._model(key).get_aabb()
		dimensions=Vector2(bounds.size.x,maxf(.38,bounds.size.z))
	else:
		dimensions=village.plot(key)
	var forward=Vector2.UP.rotated(-yaw).round()
	var extent=street._extent(dimensions,forward)
	return Rect2(point-extent*.5,extent)

# Use local bins for cover. A gap cut from a row opens that part only.
# Include the gate walk in the reservation while either side is standing.
func _spans(ground,box:Rect2) -> bool:
	var first=Vector2i((box.position/12.).floor())
	var last=Vector2i((box.end/12.).floor())
	for z in range(first.y,last.y+1):
		for x in range(first.x,last.x+1):
			for strip in ground.shelter.get(Vector2i(x,z),[]):
				if not strip.intact: continue
				for i in strip.spans.size():
					if not strip.spans[i]: continue
					var delta:Vector2=strip.axis*strip.pitch
					var edge=Rect2(strip.a+delta*i,delta).abs().grow(.22)
					if edge.intersects(box): return true
	return false

func issue(ground,rect:Rect2) -> String:
	if ground.field.overlaps(rect.grow(.28)): return "Move clear of field cover"
	if _spans(ground,rect.grow(.16)): return "Move clear of standing cover"
	var key=chosen()
	if (yards or streets or field) and village.yards.overlaps(rect.grow(.16)): return "Move clear of yard items"
	if village.furniture.overlaps(rect.grow(.24)): return "Move clear of street fittings"
	if field:
		var axis=Vector2.RIGHT if rect.size.x>rect.size.y else Vector2.DOWN
		var p=rect.get_center()
		var span=rect.size.dot(axis)*.5
		var last=street._land.height(p-axis*span)
		for i in 8:
			var h=street._land.height(p+axis*span*((i+1)*.25-1.))
			if absf(h-last)>.48: return "Find a gentler slope"
			last=h
		return ""
	if key in Furniture.HEADS:
		var step=Vector2.RIGHT if rect.size.x>rect.size.y else Vector2.DOWN
		var p=rect.get_center()
		step*=Furniture.RUN*.5
		if absf(street._land.height(p-step)-street._land.height(p+step))>2.8: return "Find a gentler slope"
		if key=="linetwin":
			var width=step.orthogonal().normalized()*.565
			for foot in [p-step,p+step]:
				if absf(street._land.height(foot+width)-street._land.height(foot-width))>.257:
					return "Find flatter ground"
		return ""
	if key=="rail":
		var step=Vector2.RIGHT if rect.size.x>rect.size.y else Vector2.DOWN
		var p=rect.get_center()
		if absf(street._land.height(p-step*.769)-street._land.height(p+step*.769))>.154: return "Find flatter ground"
	if key in ["wall","hedge"] or streets: return ""
	if street._foundation(rect)==INF: return "Find flatter ground"
	return ""

func place(game,rect:Rect2,yaw:float):
	var key=chosen()
	var center=rect.get_center()
	var front=Vector2.UP.rotated(-yaw).round()
	if field:
		var items=game.ground.field.place(game.ground,center,yaw,choice,page)
		if choice==Cover.STONE: game.ground.rebuild(game.entities)
		village.outdoors.install(items)
		return
	if streets:
		_install(key,center,yaw)
		return
	if yards:
		var item=village.yards.install(village,key,center,yaw)
		if item.id: game.ground.rebuild(game.entities)
		return
	village.yards.clear_plot(village,rect.grow(.12))
	village.furniture.clear_plot(village,rect.grow(.12))
	if key in ["wall","hedge"]:
		var half=Vector2(-front.y,front.x)*LINE_SPAN*.5
		var stone=key=="wall"
		street._border(center-half,center+half,.68 if stone else .94,stone)
	elif key=="picket":
		village.furnish(key,center,yaw,street._land.height(center))
	else:
		var car=key in Streets.CARS
		var height=street._land.height(center) if car else street._foundation(rect)
		if not car:
			village.panels.prime(key)
			village.footing.prime(key)
		var node=village.furnish(key,center,yaw,height,277. if car else .0)
		if not car: node.set_instance_shader_parameter("patina",street._dressing.randf_range(.82,1.08))
		village.register_lot(node,rect,front,car)
		game.ground.rebuild(game.entities)
		village._last_eye=Vector3.INF
		village._last_sun=-INF
