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
	slots=EXTRAS.duplicate()
	for item in Streets.COLLECTIONS[region]:
		if not slots.has(item): slots.append(item)
	choice=maxi(0,slots.find(previous))

static func atlas(item:String) -> int:
	var i=EXTRAS.find(item)
	return i if i>=0 else EXTRAS.size()+CIVIC.find(item)

static func caption(item:String) -> String:
	var i=EXTRAS.find(item)
	return NAMES[i] if i>=0 else HOUSES[CIVIC.find(item)]

func chosen() -> String:
	return slots[choice]

func footprint(point:Vector2,yaw:float) -> Rect2:
	var key=chosen()
	var dimensions:Vector2
	if key=="wall" or key=="hedge":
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
	if _spans(ground,rect.grow(.16)): return "Move clear of standing cover"
	var key=chosen()
	if key in ["wall","hedge"]: return ""
	if street._foundation(rect)==INF: return "Find flatter ground"
	return ""

func place(game,rect:Rect2,yaw:float):
	var key=chosen()
	var center=rect.get_center()
	var front=Vector2.UP.rotated(-yaw).round()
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
