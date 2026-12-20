extends RefCounted
# [FICTIONAL] A shortcut for setting up a test with normal field objects.
# It leaves the player in control of placement, time and vehicle orders.
const Sandbox=preload("res://code/sim/sandbox.gd")
const LAYOUTS=[
	[["saloon",.141,2.,1],["wall",.0,-5.,0],["light",1.19,-10.,0]],
	[["van",1.797,2.,0],["rail",.82,-5.3,0],["bollard",-1.12,-9.,0]],
	[["wagon",-1.284,2.,0],["bales",.26,-6.2,0],["stake",1.173,-11.,0]],
]
var setup
var app
var sim
var lab
var plan

func _choose(model:String):
	var props=setup.props
	setup.category=setup.STREETS if model in props.STREET else (setup.YARDS if model in props.Yards.KEYS else setup.SCENERY)
	props.choice=props.slots.find(model)
	assert(props.choice>=0)

func _possible(p:Vector2)->bool:
	# Check a corridor including both turning circles, and do all
	# placement checks before changing any part of the field.
	var zone=Rect2(p-Vector2(6.8,23.),Vector2(13.6,41.))
	if not Rect2(Vector2.ONE*(4.-sim.half),Vector2.ONE*(2.*sim.half-8.)).encloses(zone): return false
	for previous in lab.lanes:
		if zone.intersects(previous.area): return false
	for rect in sim.ground.houses:
		if zone.intersects(rect): return false
	for e in sim.entities.values():
		if e.air or e.room: continue
		if zone.grow(5.1).has_point(e.pos): return false
	if not sim.ground.clear_path(p+Vector2(0.,12.),p+Vector2(0.,-18.),true): return false
	if setup.props._spans(sim.ground,zone): return false
	if app.hamlet.furniture.overlaps(zone) or app.hamlet.yards.overlaps(zone): return false
	var nearby=sim.ground.crossing._near(p,25.,true)
	for s in nearby:
		if s.kind==&"plant" and s.index not in [0,4] and zone.has_point(s.spot): return false
	setup.category=setup.UNITS
	if setup.blocked(sim,p+Vector2(.0,12.),.0)!="": return false
	for site in plan:
		_choose(site[0])
		if setup.blocked(sim,p+Vector2(site[1],site[2]),site[3]*PI*.5)!="": return false
	return true

func _find():
	var focus=app.camera.focus
	var best=INF
	var spot=Vector2.INF
	var phase=lab.lanes.size()*1.572
	for i in 381:
		var radius=6.47*sqrt(float(i))
		var p=(focus+Vector2.from_angle(i*2.39996323+phase)*radius).round()
		var grade=absf(app.terrain.height(p+Vector2.DOWN*9.)-app.terrain.height(p+Vector2.UP*11.))
		var cost=radius*.046+minf(4.21,app.terrain.verge(p)*.136)+grade*.47
		if cost>=best or not _possible(p): continue
		best=cost
		spot=p
		if cost<1.89: break
	return spot

func prepare(game)->String:
	app=game
	sim=app.sim
	lab=sim.sandbox
	setup=Sandbox.new(lab.force,sim.cfg.region)
	setup.props.setup(app.hamlet)
	setup.role=3 if lab.role==3 else 2
	plan=LAYOUTS[lab.lanes.size()%LAYOUTS.size()]
	var p=_find()
	if not p.is_finite(): return "Move the camera to an open stretch"
	var start=p+Vector2(.0,12.)
	var end=p+Vector2(.0,-18.)
	var lane={area=Rect2(p-Vector2(6.8,23.),Vector2(13.6,41.)),start=start,end=end,
		center=p,at=p+Vector2(plan[0][1],plan[0][2]),post=0,wall=0,stack=0}
	for site in plan:
		_choose(site[0])
		var at=p+Vector2(site[1],site[2])
		var yaw=site[3]*PI*.5
		var rect=setup.footprint(at,yaw)
		setup.props.place(sim,rect,yaw)
		app.growth.clear_lot(rect)
		if setup.props.streets: lane.post=app.hamlet.furniture._id
		elif setup.props.yards: lane.stack=app.hamlet.yards.items.back().id
		elif site[0]=="wall": lane.wall=app.hamlet.borders.back().strip.serial
		else: lane.car=app.hamlet._lots.back().key
		lab.placed+=1
	setup.category=setup.UNITS
	var result=setup.place(sim,start,.0)
	if result!="": return result
	lab.placed+=1
	lab.last=setup.last
	lane.unit=setup.last
	lab.lanes.append(lane)
	app._obstacles()
	app.reset_tool()
	app.ids.assign([lane.unit])
	app.controls.member=-1
	app.camera.follows=false
	app.camera.frame_at(p+Vector2.DOWN*4.,.94,false)
	app.camera.bearing=-1.955
	app.camera.elevation=.284
	app.camera.range_m=18.7
	app.camera.cut()
	lab.hold(true)
	return sim.order(app.ids,"move",end)
