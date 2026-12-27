extends "res://code/inspection/screen.gd"
# [FICTIONAL] Same commands, observed charges and advancing terrain as
# the Sandbox. Switch draw paths only while the field clock is held.
var film=false
var cost=false
var night=false
var field


func _count(n:int):
	if rig.logic_only: return
	var groups=art.pack.groups
	rig.check(field.ready and groups.size()==1,"A visible launch owns one slab")
	if groups:
		rig.check(groups.front().items.size()==n and field.issued>0,"Visible parcels retained in the integral")
	rig.record("Light groups %d banks %d dispatches %d held %d"%[groups.size(),n,field.issued,field.stable])


func _mode(m:int):
	art.pack.enabled=m>1
	if art.clouds: art.clouds.set_shader_parameter(&"previous_response",m==1)
	field.repeat=m==3
	for prop in art.playing.values():
		prop.cloud.layers=1 if m>0 else 0
		prop.cast.layers=1 if m>0 else 0


func _measure(tag:String):
	_count(3)
	await rig.measure_modes(tag,[0,1,2,3],_mode)
	field.repeat=false
	await rig.draw(11)


func _compare(label:String,n:int):
	_count(n)
	if not rig.logic_only: rig.check(field.issued>5,"The field advances beyond the first puff")
	var clock=rig._frame_clock()
	var count=field.issued
	var held=field.stable
	await rig.draw(10)
	rig.check(clock==rig._frame_clock() and (rig.logic_only or (field.issued==count and field.stable>held)),
		"Hold uses the same extinction field")
	await rig.shot(label+"-current")
	_mode(1)
	await rig.draw(10)
	await rig.shot(label+"-separate")
	_mode(2)
	await rig.draw(11)
	rig.check(clock==rig._frame_clock(),"Only the representation changed")


func _tick(n:int):
	for i in n:
		lab.step_once()
		await rig.draw()
	await rig.draw(3)


func _sun(time:float):
	game.set_hour(time)
	await rig.draw(12)


func _foot():
	var team=await _issue(a,0,0)
	if not team: return
	await _view(a,1.27,10.827,1.294,.111)
	await rig.key(KEY_Z)
	rig.check(sim.smoke.charges.size()==1,"Infantry request")
	if not sim.smoke.charges: return
	var item=sim.smoke.charges[0]
	var at=item.pos
	if film:
		await rig.take("arm",58,1,-.196,(at-a)*.52)
		await _view(at,.873,10.925,1.425,.193)
		await rig.take("vent",93,1,.253)
		await _view(at,1.832,31.361,1.964,.147)
		await rig.take("foot",119,2,.588)
	else:
		await _step(48)
		await _view(at,.611,9.637,1.419,.257,"ignition")
		await _step(17)
		await _view(at,1.738,22.103,1.713,.183,"lift")
		await _step(35)
		await _view(at,1.763,31.364,1.944,.176)
		await _compare("single",1)
		await _view(at,1.673,39.87,-1.472,.244,"single-back")
		await _view(at,1.19,42.58,.381,.997,"single-top")
		await _view(at,1.229,3.946,-1.83,.216,"inside")
	await _step(132,5)
	rig.check(not art.playing and not art.pack.groups,"One complete release")


func _triple():
	var tank=await _issue(b,2,0)
	if not tank: return
	await _view(b,1.678,23.175,2.52,.227)
	await rig.key(KEY_Z,false,true)
	rig.check(sim.smoke.charges.size()==3 and tank.order=="move","Launch and withdraw")
	if sim.smoke.charges.size()!=3: return
	var center=sim.smoke.charges[0].pos
	var front=Vector2.UP.rotated(-yaw)
	var hit=center-front*5.593+front.orthogonal()*2.697
	if cost:
		await _tick(97)
		await _view(center,2.849,33.441,.734,.24)
		await _measure("close")
		await _view(center,1.62,63.48,.877,1.059)
		await _measure("aerial")
		return
	if film:
		await rig.take("disperse",87,1,-.336,(center-b)*.421)
		await _view(center,2.14,39.29,1.827,.264)
		await rig.take("merge",109,2,-.638)
		await _view(center,2.403,63.58,.914,.928)
		await rig.take("high",87,2,-.324)
	else:
		await _step(11)
		await _view(b.lerp(center,.466),2.312,21.849,1.277,.167,"projector")
		var trails=art.streamers
		var count=trails.mesh.visible_instance_count
		rig.check(count>0 and count<=trails.LIMIT,"Visible trails leave the moving cups")
		if count>0:
			var c=trails.visible.front()
			var old=c.pose
			await rig.draw(9)
			rig.check(trails.mesh.visible_instance_count==count and old==trails.visible.front().pose,
				"A paused streamer stays in place")
		await _step(9)
		await _view(b.lerp(center,.582),1.785,28.61,2.911,.18,"cross")
		await _step(16)
		await _view(center,1.22,34.84,2.537,.294,"trio")
		await _step(24)
		await _view(center,1.925,39.58,2.74,.317)
		await _compare("merging",3)
		await _step(37)
		await _view(center,2.849,33.441,.734,.24)
		rig.check(not trails.visible and not trails.mesh.visible_instance_count,"Short trails end before dispersal")
		await _compare("fold",3)
		await _view(center,1.62,63.48,.877,1.059)
		await _compare("high",3)
		var age=rig._frame_clock()
		await _view(center,3.078,49.33,-.735,.251,"shade")
		var issue=field.issued
		await _sun(17.948 if not night else 5.991)
		await rig.shot("rim")
		await _sun(8.761 if not night else 17.945)
		await rig.shot("side")
		await _sun(22.13 if night else 15.37)
		rig.check(rig._frame_clock()==age and (rig.logic_only or field.issued>issue),"Sun update at constant age")
	await _view(hit,2.452,34.812,.921,.239)
	if not film: await rig.shot("still")
	lab.impact=1
	var result=lab.fire(sim,hit)
	rig.check(result.is_empty(),"A field round near the screen "+result)
	await rig.draw(4)
	if film:
		await rig.take("flash",72,0,-.224)
		await _view(center,1.842,45.384,2.11,.338)
		await rig.take("thin",109,5,.614)
	else:
		await _count_light(true)
		await _compare("glow",3)
		if night:
			await rig.key(KEY_F7)
			await rig.draw(12)
			await rig.shot("intensifier")
			await rig.key(KEY_F7)
			await rig.draw(10)
		await _tick(2)
		await rig.shot("burn")
		await _tick(7)
		await _count_light(false)
		await rig.shot("soot")
		await _step(44,4)
		await _view(center,2.174,53.52,.53,.533,"drift")
		await _step(46,5)
		await _view(center,2.174,49.52,.617,.391,"wisps")
		await _step(32,5)
		await rig.shot("empty")
	rig.check(tank.pos.distance_to(b)>1.8 and not art.playing and not art.pack.groups,
		"Reverse ends outside the dispersed smoke")


func _count_light(lit:bool):
	if rig.logic_only: return
	await rig.draw(3)
	var strength=art.pack.records[59] if art.pack.records.size()>=64 else .0
	rig.record("Incident flash %.3f"%strength)
	rig.check(art.pack.records.size()>=80 and art.pack.records[63]>.01,
		"The impact reached a live group")
	rig.check((strength>.0)==lit,"Incident light responds to a nearby shell")


# [FICTIONAL] Six simultaneous Z commands in an ordinary Sandbox field.
# Show the entire formation, then cross the old per-charge distance cut.
func _line():
	lab.structures=false
	lab.role=2
	var front=Vector2.UP.rotated(-yaw)
	var right=front.orthogonal()
	var center=Vector2.ZERO
	var slots=[]
	for across in [31.,-35.,55.,-63.,89.,-103.,117.,-134.]:
		for ahead in [51.,76.,99.,126.,158.,185.]:
			var origin=sim.starts[0]+right*across+front*ahead
			var valid=true
			slots.clear()
			for i in 6:
				var point=origin+right*(20.4*(i%3-1.)+3.3*int(i/3))-front*(27.*int(i/3)+absf(i%3-1.)*4.1)
				if lab.blocked(sim,point,yaw) or not sim.ground.open(point+front*8.):
					valid=false
					break
				slots.append(point)
			if valid:
				center=origin-front*9.
				break
		if slots.size()==6: break
	rig.check(slots.size()==6,"Open ground for six simultaneous volleys")
	if slots.size()!=6: return
	var ids=[]
	for i in slots.size():
		lab.force=i%4
		var reason=lab.place(sim,slots[i],yaw)
		rig.check(reason.is_empty(),"Place launcher %d %s"%[i,reason])
		if reason: return
		ids.append(lab.last)
	game.ids.assign(ids)
	game._update_ui()
	await _view(center,1.67,88.26,.428,.572)
	await _tick(12)
	await rig.key(KEY_Z)
	rig.check(sim.smoke.charges.size()==18,"Six tanks release eighteen canisters on one command")
	if film:
		await rig.take("salvo",91,1,-.65)
		await _view(center,3.13,96.37,2.795,.354)
		await rig.take("cover",112,2,.623)
		return
	await _tick(19)
	await rig.shot("lines")
	await _tick(13)
	await rig.shot("land")
	await _tick(66)
	await _view(center,2.79,104.52,.574,.853,"formation")
	if rig.logic_only:
		await _overflow(center,front,right)
		return
	var joined=0
	var single=0
	for prop in art.playing.values():
		if prop.coalesced and not prop.cloud.visible: joined+=1
		elif not prop.coalesced and prop.cloud.visible: single+=1
	rig.record("Shared %d, independent %d, selected %s"%[joined,single,str(art.pack.retained.keys())])
	rig.check(joined==18 and single==0 and art.pack.groups.size()==6,
		"Every active bank draws once across the distance cut and budget limit")
	await rig.measure_modes("company",[0,1,2,3],_mode)
	field.repeat=false
	await _view(center,2.26,67.28,2.816,.258,"rank")
	await rig.measure_modes("rank",[0,1,2,3],_mode)
	field.repeat=false
	await _view(center,2.56,137.48,PI+.124,.62,"spread")
	rig.check(art.pack.groups.size()==6 and art.pack.groups.all(func(g): return g.items.size()==3),
		"The camera never sheds half a launch")
	game._settings({quality=0})
	await rig.draw(15)
	rig.check(not art.pack.groups and art.playing.size()==18 and
		art.playing.values().all(func(p): return p.cloud.visible and not p.coalesced),
		"Fast mode preserves all eighteen active charges")
	await rig.shot("fast")
	game._settings({quality=1})
	await rig.draw(14)
	rig.check(art.pack.groups.size()==6,"Re-enter High while the same charges still burn")
	await _overflow(center,front,right)


func _overflow(center:Vector2,front:Vector2,right:Vector2):
	var ids=[]
	for row in [-39.,38.,-57.,57.]:
		for column in [.0,-21.,21.,-42.,42.]:
			var point=center+front*row+right*column
			if lab.blocked(sim,point,yaw) or not sim.ground.open(point+front*8.): continue
			var reason=lab.place(sim,point,yaw)
			if reason: continue
			ids.append(lab.last)
			if ids.size()==8: break
		if ids.size()==8: break
	rig.check(ids.size()==8,"Room for a second wave")
	if ids.size()!=8: return
	game.ids.assign(ids)
	game._update_ui()
	await _view(center,2.5,167.04,-.176,1.034)
	await rig.key(KEY_Z)
	await _tick(82)
	await rig.shot("reserve")
	rig.check(sim.smoke.charges.size()==42 and art.playing.size()==42,"All forty-two charges are active")
	if rig.logic_only: return
	var singles=art.playing.values().filter(func(p): return p.cloud.visible and not p.coalesced)
	rig.check(singles.size()==6 and art.pack.groups.size()==field.CAP,"Two surplus launches stay visible beyond the twelve grids")
	await rig.measure_modes("wave",[0,1,2,3],_mode)
	field.repeat=false


func run(owner):
	rig=owner
	game=rig.game
	var saved=game.cfg.duplicate()
	cost="--cost-screen" in rig.args
	film="--motion" in rig.args
	night="--night-screen" in rig.args
	if cost: game._settings({limit=0})
	if "--cinematic" in rig.args: game._settings({quality=2})
	game.cfg.region=3
	game.cfg.seed=17091
	game.cfg.start_seed=0
	game.cfg.weather=1
	game.cfg.light=1
	game.cfg.day_minutes=0
	await game._load_field(false,true)
	sim=game.sim
	lab=sim.sandbox
	art=game.atmos.effects.screens
	field=game.smoke_light
	lab.hold(true)
	var nv=game.gfx.night_vision
	if night and nv: await rig.key(KEY_F7)
	game.set_hour(22.13 if night else 15.37)
	await rig.key(KEY_V)
	game.hidden=true
	game._update_ui()
	yaw=sim.home_yaw
	a=_place(0,-1.)
	b=_place(2,1.)
	if "--line-screen" in rig.args:
		await _line()
	else:
		if not cost: await _foot()
		await _triple()
	if game.gfx.night_vision!=nv: await rig.key(KEY_F7)
	game.cfg=saved
	await game._load_field(true)
	await rig.draw(6)
	rig.check(not game.atmos.effects.screens.playing,"No transfer between maps")
