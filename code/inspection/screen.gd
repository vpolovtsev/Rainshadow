extends RefCounted
# [FICTIONAL] Display checks for the ordinary Sandbox commands and clocks.
var rig
var game
var sim
var lab
var art
var yaw:float
var a:Vector2
var b:Vector2


func _view(p:Vector2,h:float,d:float,azimuth:float,pitch:float,name=""):
	rig._district_view(p,h,d,yaw+azimuth,pitch)
	await rig.draw(8)
	if name: await rig.shot(name)


func _step(n:int,speed=3):
	game.action("lab_rate",speed)
	await rig.draw(n)
	lab.hold(true)
	await rig.draw(2)


func _issue(p:Vector2,design:int,force:int):
	lab.structures=false
	lab.force=force
	lab.role=design
	var trouble=lab.place(sim,p,yaw)
	rig.check(trouble.is_empty(),"Place smoke carrier "+trouble)
	if trouble: return
	await rig.draw(3)
	game.ids.assign([lab.last])
	game._update_ui()
	await _step(12)
	return sim.entities.get(lab.last)


func _place(design:int,sign_value:float):
	lab.role=design
	var home=sim.starts[0]
	for slot in [Vector2(22,-23),Vector2(29,-37),Vector2(32,-16),Vector2(51,-36),Vector2(44,-63)]:
		slot.x*=sign_value
		var p=home+slot.rotated(-sim.home_yaw)
		if lab.blocked(sim,p,yaw): continue
		if not sim.ground.open(p+Vector2.UP.rotated(-yaw)*6.): continue
		return p
	return home+Vector2(sign_value*29,-23).rotated(-sim.home_yaw)


func _section():
	var team=await _issue(a,0,0)
	if not team: return
	await _view(a,1.26,8.19,2.399,.17)
	await rig.key(KEY_Z)
	rig.check(sim.smoke.charges.size()==1,"Z issued from a held frame")
	if not sim.smoke.charges: return
	var item=sim.smoke.charges[0]
	await _step(10)
	var group=game.nodes[team.id]
	var prop=art.playing.get(item.key)
	rig.check(group.tosser!=null and prop and prop.charge.visible and not prop.released,"One canister follows one raised hand")
	if prop and group.tosser:
		var p=prop.charge.global_position
		var target=Vector2(p.x,p.z)
		await _view(target,p.y-game.terrain.height(target)-.28,3.58,2.32,.141,"cast")
		rig.record("Cast "+str(p)+" age "+str(item.age))
		var old=prop.charge.global_transform
		await rig.draw(6)
		rig.check(prop.charge.global_transform==old,"A held throw never moves")
	await _step(10)
	await _view(a.lerp(item.pos,.317),1.81,9.34,1.365,.114,"air")
	var team_point=team.pos
	await _step(20)
	await _view(item.pos,.567,5.17,-1.151,.371,"fuse")
	await _step(17)
	await _view(item.pos,1.52,15.75,1.23,.233,"vent")
	await _step(35)
	await _view(a.lerp(item.pos,.497),2.18,24.83,.51,.195,"bank")
	await _view(a.lerp(item.pos,.497),2.18,24.83,2.72,.195,"across")
	rig.check(item.opacity>.96 and item.range2>18. and team.pos==team_point and prop and (prop.cloud.visible or prop.coalesced) and prop.contact,"Stay in place with a live bank on the ground")
	var stamp=item.center
	await rig.key(KEY_Z)
	rig.check(sim.smoke.charges.size()==1 and item.center==stamp,"A second request during the reload cannot repeat or age the cloud")
	await _step(45,5)
	await _view(item.center,2.49,28.31,.861,.167,"drift")
	rig.check(item.center.distance_to(stamp)>.2,"Upper folds drift away from the canister")
	await _step(34,5)
	await rig.shot("thin")
	await _step(28,5)
	await rig.shot("clear")
	rig.check(sim.smoke.charges.is_empty() and art.playing.is_empty(),"The final visible charge retires with the game rule")


func _armor():
	var tank=await _issue(b,2,0)
	if not tank: return
	await _view(b,1.67,18.38,2.49,.362)
	await rig.key(KEY_Z,false,true)
	rig.check(sim.smoke.charges.size()==3 and tank.order=="move","Shift Z issues screen and withdrawal")
	if sim.smoke.charges.size()!=3: return
	await _step(6)
	rig.record("Egress %s to %s yaw %.3f clear %s waypoints %s"%[
		b,tank.dest,tank.yaw,sim.ground.clear_path(b,tank.dest,true),tank.path])
	rig.check(tank.get("backing",false),"A clear rear withdrawal starts in reverse")
	await rig.shot("triple")
	var at=sim.smoke.charges[0].pos
	await _step(15)
	await _view(b.lerp(at,.527),1.29,25.761,2.78,.495,"arcs")
	await _step(18)
	await rig.shot("burst")
	await _step(25)
	await _view(b.lerp(at,.43),2.,39.49,2.839,.294,"wall")
	if game.lighting.level>0 and (game.lighting.rays.enabled or game.lighting.shade.enabled):
		rig.check(game.lighting.veil.enabled and game.lighting.reveal.enabled,
			"Smoke hides the surface lighting pass")
	var ages=[]
	for item in sim.smoke.charges: ages.append(item.age)
	await _view(at,1.86,34.52,-.44,.157,"leaving")
	for i in 3:
		var charge=sim.smoke.charges[i]
		rig.check(charge.age==ages[i] and (art.playing[charge.key].cloud.visible or art.playing[charge.key].coalesced),"Rotate without replaying bank %d"%i)
	await _step(50)
	await _view(b,1.14,64.32,.764,.879,"overview")
	var moved=tank.pos.distance_to(b)
	rig.check(tank.vel.dot(Vector2.UP.rotated(-tank.yaw))<-.35,"Signed velocity along the moving tracks")
	rig.check(moved>1.6 and sim.smoke.obscures(tank.pos,at+Vector2.UP.rotated(-yaw)*26.),"Movement continues behind smoke")
	var mount=game.nodes[tank.id].mount
	var drift=angle_difference(tank.cast_yaw,tank.yaw+mount.yaw)
	rig.check(absf(drift)<.127 and absf(mount.yaw)>.284,"The turret holds its bearing above a turning hull")
	await _view(tank.pos,1.23,19.85,1.135,.23,"break")
	await _step(36,4)
	await _view(at,2.42,39.36,1.778,.269,"trailing")
	var prior=game.gfx.quality
	game._settings({quality=0})
	await _view(at,2.42,39.36,1.778,.269,"fast")
	rig.check(art.playing.size()==3 and art.details==0,"Fast graphics retain the screen")
	game._settings({quality=prior})


func _film():
	var foot=await _issue(a,0,0)
	if not foot: return
	await _view(a,1.146,7.271,1.876,.096)
	await rig.key(KEY_Z)
	if not sim.smoke.charges:
		rig.check(false,"Foot screen in motion")
		return
	var point=sim.smoke.charges[0].pos
	await rig.take("throw",56,1,-.122,(point-a)*.211)
	await _view(point,.913,9.69,1.318,.241)
	await rig.take("cap",71,1,.157)
	await _view(a.lerp(point,.585),2.541,27.067,1.057,.169)
	await rig.take("bank",81,3,.381)
	await _view(a.lerp(point,.612),2.389,32.388,2.49,.272)
	await rig.take("clear",89,5,.192)
	rig.check(sim.smoke.charges.is_empty() and art.playing.is_empty(),"Complete first screen")
	var tank=await _issue(b,2,0)
	if not tank: return
	await _view(b,1.638,25.613,2.28,.279)
	await rig.key(KEY_Z,false,true)
	rig.check(sim.smoke.charges.size()==3 and tank.order=="move","Three airborne canisters")
	await rig.take("release",74,1,-.346)
	var travel=tank.dest-b
	await _view(b.lerp(tank.pos,.47),1.53,41.63,1.094,.289)
	await rig.take("withdraw",109,3,-.235,travel*.428)
	rig.check(tank.pos.distance_to(b)>1.96,"Tank has cleared its original spot")
	await _view(b+travel*.433,1.137,62.196,.694,.618)
	await rig.take("haze",87,5,.257,travel*.062)
	rig.check(sim.smoke.charges.is_empty(),"Last bank clears without a cut")


func run(owner):
	rig=owner
	game=rig.game
	var saved=game.cfg.duplicate()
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
	lab.hold(true)
	game.set_hour(15.37)
	await rig.key(KEY_V)
	game.hidden=true
	game._update_ui()
	yaw=sim.home_yaw
	a=_place(0,-1.)
	b=_place(2,1.)
	rig.record("Open patches %s and %s yaw %f"%[a,b,yaw])
	if "--motion" in rig.args:
		await _film()
	else:
		await _section()
		await _armor()
	game.cfg=saved
	await game._load_field(true)
	await rig.draw(6)
