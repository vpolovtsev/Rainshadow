extends "res://code/inspection/motors.gd"
# [FICTIONAL] An isolated firing-line fixture. Route both ends of an
# encounter through the ordinary event queue and mounted performer.
const Contact=preload("res://code/sim/encounters.gd")
var earth
var film=false


func _aim_at(p:Vector2,height:float,span:float,angle:float,pitch:float):
	rig._district_view(p,height,span,yaw+angle,pitch)
	await rig.draw(6)


func _scene(k:int,title:String):
	var shooter=await _place(k)
	if not shooter: return
	var p=shooter.pos
	var light=k/10 in [0,13]
	var dest=p+forward*(15.4 if light else 27.6)
	var view=p+forward*(1.63 if light else 5.4)
	var victim
	if light:
		lab.role=0
		lab.force=2
		var issue=lab.place(sim,dest,yaw+PI)
		rig.check(issue.is_empty(),"Fit the other section "+title+" "+issue)
		if issue: return
		victim=sim.entities[lab.last]
	await _aim_at(view,1.167,13.61 if light else 24.77,1.386,.186)
	await _wait(23)
	var fx=game.atmos
	var last=earth.strikes
	var first=earth.shoulders
	var target=dest if not light else victim.pos
	var near=title=="steel"
	var small=title=="snap"
	if film:
		if small: await _aim_at(target,.561,6.076,-1.036,.215)
		elif near: await _aim_at(target,1.721,22.61,-.829,.262)
		else: await _aim_at(view,1.613,27.482,2.09,.164)
	Contact._pressure(sim,shooter,target,victim)
	game._events()
	rig.check(fx.streaks.arrivals.size()==1,"A single delayed impact "+title)
	if film:
		await rig.take(title,74 if light else 115,1 if light else 2,.151)
		rig.check(earth.strikes==last+1,"Unbroken contact "+title)
		return
	lab.hold(false)
	for i in 131:
		await rig.draw()
		if not fx.traces.is_empty(): break
	lab.hold(true)
	if fx.traces.is_empty():
		rig.check(false,"Trace in flight "+title)
		return
	var tr=fx.traces[0]
	rig.check(earth.strikes==last and earth.shoulders==first+(0 if light else 1),
		"Only the firing end is active before arrival "+title)
	await rig.shot(title+"-flash")
	await _wait(2)
	await rig.shot(title+"-push")
	for i in 35:
		if earth.strikes>last: break
		await _wait(1)
	rig.record("Delivery %s strikes %d pending %d end error %.9f"%[title,earth.strikes-last,
		fx.streaks.arrivals.size(),tr.head.distance_to(tr.finish)])
	rig.check(earth.strikes==last+1 and fx.streaks.arrivals.is_empty() and tr.head==tr.finish,
		"The strike reaches terrain once "+title)
	await _wait(4)
	rig.record("Earth %s rolls %d close %d grains %d"%[title,earth.active.size(),earth.last_deep,fx.effects.ejecta.serial])
	await rig.shot(title+"-roll")
	await _aim_at(target,.826 if light else 1.74,9.41 if light else 21.77,-1.285,.224)
	await rig.shot(title+"-contact")
	var parked=earth.active.back().position if earth.active else Vector3.INF
	var count=earth.serial
	await rig.draw(6)
	rig.check(parked.is_finite() and earth.active.back().position==parked and earth.serial==count,
		"Orbit on a held frame never issues a second impact "+title)
	await _wait(18)
	await rig.shot(title+"-strike")
	await _aim_at(view,1.42,15.7 if light else 29.87,1.913,.279)
	await rig.shot(title+"-wash")
	await _wait(28)
	await rig.shot(title+"-carry")
	if not light:
		await _aim_at(p.lerp(target,.436),1.831,61.,.891,.742)
		await rig.shot(title+"-command")
		if k==20:
			var tier=game.gfx.quality
			game._settings({quality=0})
			await rig.draw(5)
			await rig.shot(title+"-fast")
			rig.check(earth.last_deep==0 and earth.sheets.visible_instance_count>0,"Fast keeps rolled soil")
			game._settings({quality=tier})
			await rig.draw(5)
	await _wait(23)
	rig.check(earth.strikes==last+1 and earth.active.size()<=earth.LIMIT,"No repeat "+title)


func run(owner):
	rig=owner
	game=rig.game
	film="--motion" in rig.args
	var cfg=game.cfg.duplicate()
	game.cfg.seed=17091
	game.cfg.start_seed=0
	game.cfg.region=4 if "--frost" in rig.args else (2 if "--wet" in rig.args else 3)
	game.cfg.weather=3 if "--frost" in rig.args else (2 if "--wet" in rig.args else 1)
	game.cfg.light=1
	game.cfg.day_minutes=0
	await game._load_field(false,true)
	sim=game.sim
	lab=sim.sandbox
	earth=game.atmos.effects.soil
	yaw=sim.home_yaw
	forward=Vector2.UP.rotated(-yaw)
	lab.hold(true)
	game.set_hour(15.142)
	await rig.key(KEY_V)
	game.hidden=true
	game._update_ui()
	await _scene(20,"main")
	if film: await _scene(22,"steel")
	await _scene(0,"snap")
	if not film: await _scene(132,"patrol")
	await _scene(30,"battery")
	game.action("lab_rate",5)
	await rig.draw(74)
	lab.hold(true)
	await rig.draw(4)
	rig.check(earth.active.is_empty() and not earth.columns.visible_instance_count and
		not earth.sheets.visible_instance_count,"Both layers clear")
	game.cfg=cfg
	await game._load_field(true)
	await rig.draw(4)
