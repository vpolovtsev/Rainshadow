extends RefCounted
# [FICTIONAL] Ordinary Sandbox orders. The live suspension, driver and
# visibility gates stay active. No manually seeded smoke or dust.
const Outlets=preload("res://code/column/vents.gd")
var rig
var game
var sim
var lab
var gas
var yaw:float
var yards=[]
var index=0
var forward:Vector2
var catalogue=false


func _clear_lens(p:Vector2):
	var stands=game.growth.stands
	for x in range(floori((p.x-10.)/stands.BLOCK),floori((p.x+10.)/stands.BLOCK)+1):
		for z in range(floori((p.y-10.)/stands.BLOCK),floori((p.y+10.)/stands.BLOCK)+1):
			for kind in stands.KINDS.size():
				if kind==stands.STONE: continue
				var batch=stands.blocks.get(Vector3i(x,kind,z))
				if not batch: continue
				for pose in batch.poses:
					var point=Vector2(pose.origin.x,pose.origin.z)
					if point.distance_squared_to(p)<89.: return false
	return true


# Keep the orbit behind a small vehicle clear of roofs, parked cars,
# previous moving subjects and terrain cover. Use the live districts.
func _clear_apron(p:Vector2):
	for wall in sim.ground.houses:
		if wall.grow(10.36).has_point(p): return false
	for e in sim.entities.values():
		if not e.air and e.pos.distance_squared_to(p)<121.: return false
	return true


func _lane(role:int,side:int):
	lab.role=role
	lab.force=side
	for j in range(1,24):
		for lane in range(-8,9):
			var p=sim.starts[0]+Vector2(15.*lane,-18.-j*21.).rotated(-yaw)
			if lab.blocked(sim,p,yaw): continue
			var open=true
			for n in 14:
				var t=p+forward*(n-1)*1.896
				if not sim.ground.open(t,true):
					open=false
					break
			if not open: continue
			for old in yards:
				if old.distance_squared_to(p)<16.*16.: open=false
			if open and _clear_lens(p) and (not catalogue or _clear_apron(p)):
				yards.append(p)
				return p
	return Vector2.INF


func _wait(n:int):
	game.action("lab_rate",3)
	await rig.draw(n)
	lab.hold(true)
	await rig.draw(3)


func _place(k:int):
	var p=_lane(k/10,k%10)
	rig.check(p.is_finite(),"Lane for %d"%k)
	if not p.is_finite(): return
	var issue=lab.place(sim,p,yaw)
	rig.check(issue.is_empty(),"Roll out %d %s"%[k,issue])
	if issue: return
	var e=sim.entities[lab.last]
	return e


func _aim(at:Vector3,distance:float,angle:float,tilt:float):
	var h=Vector2(at.x,at.z)
	rig._district_view(h,at.y-game.terrain.height(h),distance,yaw+angle,tilt)


func _moving(e,key:int,film=false):
	var p=e.pos
	var goal=p+forward*19.
	var issue=sim.order([e.id],"move",goal)
	rig.check(issue.is_empty(),"Order %d %s"%[key,issue])
	if film: return
	await _wait(24)
	for attempt in 4:
		if e.vel.length()>.61: break
		await _wait(6)
	var m=gas.state.get(e.id)
	rig.record("Drive %d speed %.2f  rise %.2f  pool %d"%[key,e.vel.length(),m.load if m else -.1,gas.released.size()])
	rig.check(m and m.load>.02 and not gas.released.is_empty() and e.pos.distance_to(p)>.012,
		"Moving with a released plume %d"%key)


func _frame(k:int):
	var e=await _place(k)
	if not e: return
	rig._district_view(e.pos,1.24,12.,yaw,.217)
	await _wait(6)
	var node=game.nodes[e.id]
	var port=Outlets.for_body(k)[0]
	var axis=port[1].normalized()
	var side=signf(port[0].x)
	var angle=side*.641
	if k==20: angle=.386
	if port[3] in ["riser","stack"]: angle=side*1.047
	var lens=6.42 if k<40 or k in [140,141,143] else 4.67
	var tilt=.138 if k<40 else .079
	if port[3] in ["riser","stack"]: tilt=.281
	# Sight across each stream and leave the fitting visible in winter.
	if port[3]=="hood" or k==30: angle=side*2.149
	if port[3]=="elbow": angle=side*2.122
	if port[3]=="tail": angle=side*1.176
	var target=node.body.to_global(port[0]+axis*.184)
	if k in [20,22,30,143]:
		_aim(target,lens,angle,tilt)
		await rig.draw(6)
		await rig.shot("%d-idle"%k)
	await _moving(e,k)
	target=node.body.to_global(port[0]+axis*.251)+Vector3.UP*.22
	_aim(target,lens,angle,tilt)
	await rig.draw(7)
	await rig.shot("%d-load"%k)
	if k in [20,21,22,23,30,31,33,130,140,141,142,143]:
		await _wait(6)
		rig._district_view(e.pos,1.383,15.622 if k<140 else 20.,yaw+angle*.75,.181)
		await rig.draw(6)
		await rig.shot("%d-moving"%k)
	if k==22:
		var mark=gas.serial
		var age=gas.released.back().start if gas.released else .0
		var held=gas.count
		await rig.draw(7)
		rig.check(gas.serial==mark and gas.count==held and age==gas.released.back().start,
			"Holding a moving column never issues extra puffs")
	if catalogue: sim.order([e.id],"stop",e.pos)
	index+=1


func _take(k:int,title:String,angle:float,span:float,n:int):
	var e=await _place(k)
	if not e: return
	var p=e.pos
	var aim=p+forward*(-1.46 if k==22 else (.432 if k==20 else 1.95))
	rig._district_view(aim,1.436 if k!=140 else 2.754,span,yaw+angle,.137 if k==140 else .199)
	await _wait(8)
	await _moving(e,k,true)
	await rig.take(title,n,2,-.18,forward*(4.05 if k!=140 else 6.55))
	rig.check(e.pos.distance_to(p)>.96,"Moving take "+title)


func run(owner):
	rig=owner
	game=rig.game
	var cfg=game.cfg.duplicate()
	game.cfg.seed=17091
	game.cfg.start_seed=0
	game.cfg.region=4 if "--frost" in rig.args else 3
	game.cfg.weather=3 if "--frost" in rig.args else 1
	game.cfg.light=1
	game.cfg.day_minutes=0
	await game._load_field(false,true)
	sim=game.sim
	lab=sim.sandbox
	gas=game.atmos.effects.motors
	yaw=sim.home_yaw
	forward=Vector2.UP.rotated(-yaw)
	game.set_hour(15.32)
	lab.hold(true)
	await rig.key(KEY_V)
	game.hidden=true
	game._update_ui()
	if "--motion" in rig.args:
		await _take(22,"diesel",-1.085,14.54,92)
		await _take(20,"turbine",.656,15.86,96)
		await _take(140,"riser",1.419,16.35,87)
	else:
		catalogue=true
		for role in [2,3,9,13,14,15]:
			for side in 4: await _frame(role*10+side)
		rig.check(index==24 and gas.released.size()<=gas.CAP,"Every ground vehicle tested within the rolling budget")
	game.cfg=cfg
	await game._load_field(true)
	await rig.draw(6)
	rig.check(game.mode=="brief" and game.sim.time==.0,"Return to deployment")
