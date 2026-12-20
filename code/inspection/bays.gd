extends RefCounted
# [FICTIONAL] Matched daylight lenses across the seventeen street buildings.
# The lots use Sandbox registration, first and second cuts and normal debris.
# Motion retains a 30 Hz running game through both wall losses.
const SITES={
	"estate":[2,4], "shop":[2,2], "lodge":[4,2],
	"flats":[2,3], "town":[2,3], "works":[2,1],
	"birch":[1,2], "timber":[1,1], "pine":[1,1],
	"plaza":[3,2], "sand":[3,2], "adobe":[3,1],
	"tin":[4,1], "chapel":[0,2], "byre":[0,1],
	"lime":[0,2], "stone":[0,1]}
const YAW=PI*.5
var game
var rig
var lab
var sim
var movie=false
var rng=RandomNumberGenerator.new()
var used=[]

func _lot() -> Vector2:
	for i in 2500:
		var p=Vector2(rng.randf_range(-260.,260.),rng.randf_range(-260.,260.))
		if not lab.blocked(sim,p,YAW).is_empty(): continue
		var clear=true
		for q in used:
			if q.distance_to(p)<36.: clear=false
		for rect in sim.ground.houses:
			if rect.grow(13.).has_point(p):
				clear=false
				break
			if p.distance_squared_to(rect.get_center())<52.*52.:
				var near=Geometry2D.get_closest_point_to_segment(rect.get_center(),p,p+Vector2(-29.,.0))
				if rect.grow(4.).has_point(near):
					clear=false
					break
		for start in sim.starts:
			if start.distance_to(p)<42.: clear=false
		if not clear: continue
		for batch in game.growth.stands.blocks.values():
			if Vector2(batch.center.x,batch.center.z).distance_to(p)>89.: continue
			for pose in batch.poses:
				var at=Vector2(pose.origin.x,pose.origin.z)
				var near=Geometry2D.get_closest_point_to_segment(at,p,p+Vector2(-36.,1.))
				if near.distance_to(at)<4.:
					clear=false
					break
			if not clear: break
		if clear:
			used.append(p)
			return p
	return Vector2.INF

func _illumination(tag:String):
	# [FICTIONAL] Hold the time and evaluate the same patch of room under
	# each diffuse lighting option. Use this to isolate shadowing and noise.
	lab.hold(true)
	for opt in [0,2,1]:
		game._settings({bounce=opt,reflections=1})
		game.lighting.present(game)
		await rig.draw(9)
		await rig.shot(tag+"-"+str(opt))
	game._settings({sun_rays=false,bounce=0,reflections=0})
	game.lighting.present(game)
	await rig.draw(9)
	await rig.shot(tag+"-raster")
	game._settings({sun_rays=true,bounce=1,reflections=1})
	game.lighting.present(game)
	lab.hold(false)

func _debris(label:String,p:Vector2,span:float,angle:float,half:bool):
	# Look into the local loss and then the newly open plot.
	# Reposition the same free camera only after the settling interval.
	var center=p+Vector2(-span*(.142 if half else .018),0.)
	rig._district_view(center,.671,maxf(11.,span*1.073),angle+.271,.31 if half else .426)
	await rig.draw(10)
	await rig.shot(label)

func _building(tag:String,index:int):
	var levels=SITES[tag][1]
	lab.props.select_region(SITES[tag][0])
	var id=lab.props.slots.find(tag)
	rig.check(id>=0,"Found "+tag+" in its region")
	if id<0: return
	lab.props.choice=id
	var p=_lot()
	rig.check(p.is_finite(),"Clear lot for "+tag+" at "+str(p))
	if not p.is_finite(): return
	var problem=lab.place(sim,p,YAW)
	rig.check(problem.is_empty(),"Register "+tag+" "+problem)
	if not problem.is_empty(): return
	var lot=game.hamlet._lots.back()
	var block=sim.ground.plots.back()
	var span=game.hamlet.plot(tag).x
	var height=lot.node.position.y-game.terrain.height(p)+levels*1.485+.33
	var angle=-YAW+(.114 if index%2 else -.134)
	var distance=maxf(span*1.33,levels*7.84)
	if movie: distance=maxf(distance,18.)+4.
	rig._district_view(p,height,distance,angle,.109)
	await rig.draw(10)
	if movie: await rig._clip("standing-"+tag,21)
	var size=lot.node.mesh.get_meta("plot")
	var point=lot.node.to_global(Vector3(.24*size.x,1.6,-.471*size.y))
	lab.impact=1 if minf(size.x,size.y)>7.3 else 0
	rig.check(lab.fire(sim,Vector2(point.x,point.z),0,0,point,block.id).is_empty(),"First edit "+tag)
	if movie: await rig._clip("exposed-"+tag,145)
	else: await rig.draw(42)
	rig.check(block.breached and lot.breached and sim.ground.plots.has(block),"Open rooms visible on "+tag)
	if "--deposits" in rig.args:
		await _debris("front-"+tag,p,span,angle,true)
	elif not movie: await rig.shot(tag)
	if "--bays-light" in rig.args: await _illumination(tag)
	lab.impact=2
	rig.check(lab.fire(sim,p,0,0,Vector3.INF,block.id).is_empty(),"Final edit "+tag)
	if movie: await rig._clip("gone-"+tag,132)
	elif "--deposits" in rig.args:
		await rig.draw(51)
		await _debris("full-"+tag,p,span,angle,false)
	else: await rig.draw(3)
	rig.check(not sim.ground.plots.has(block) and not game.hamlet._lots.has(lot) and sim.ground.open(p),"Release remaining panels on "+tag)

func run(review):
	rig=review
	game=rig.game
	movie="--motion" in rig.args
	var original=game.cfg.duplicate()
	game.cfg.region=2
	game.cfg.weather=1
	game.cfg.light=1
	game.cfg.day_minutes=0
	await game._load_field(false,true)
	game.hidden=true
	sim=game.sim
	lab=sim.sandbox
	lab.category=lab.SCENERY
	lab.impact=1
	rng.seed=78331
	game.action("lab_rate",3 if movie else 5)
	await rig.draw(10)
	var count=3 if movie else SITES.size()
	if "--bays-light" in rig.args: count=2
	for i in count: await _building(SITES.keys()[i],i)
	rig.check(lab.shots==count*2 and lab.placed==count,"All building stages")
	game.cfg=original
	await game._load_field(true)
	await rig.draw(5)
