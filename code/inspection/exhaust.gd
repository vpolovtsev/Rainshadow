extends "res://code/inspection/motors.gd"
# [FICTIONAL] Leave the live pick, load, marks, damage and Sandbox
# transport connected. View changes never seed the exhaust.
const Pick=preload("res://code/sandbox_pick.gd")
const After=preload("res://code/aftermath.gd")
var cost=false
var film=false
var frost=false


func _look(e,along:float,h:float,r:float,angle:float,pitch:float):
	rig._district_view(e.pos-forward*along,h,r,yaw+angle,pitch)
	await rig.draw(7)


func _counts(tag:String):
	var rolls=gas.rolls
	rig.record("%s nozzles %d / detached %d / close %d / veil %d / shadows %d"%[
		tag,gas.count,gas.released.size(),rolls.core.visible_instance_count,
		rolls.veil.visible_instance_count,rolls.shadow.visible_instance_count])


func _measure(label:String):
	_counts(label)
	await rig.measure_layers(label,[gas.mesh,gas.rolls.veil,gas.rolls.core,gas.rolls.shadow],[0,1,7,15])


# Compare effects at a single world time. Never substitute the reference
# shutter in normal play or use the timing mask during a moving take.
func _pair(tag:String):
	_counts(tag)
	var keep={}
	for layer in game.atmos.effects.get_children():
		if layer is MultiMeshInstance3D and layer.multimesh in [gas.mesh,gas.rolls.core,gas.rolls.veil,gas.rolls.shadow]:
			keep[layer]=layer.layers
			layer.layers=0
	var stamp=gas.serial
	await rig.draw(10)
	await rig.shot(tag+"-off")
	for layer in keep: layer.layers=keep[layer]
	await rig.draw(10)
	await rig.shot(tag+"-on")
	rig.check(keep.size()==4 and gas.serial==stamp,"Unchanged sampling time "+tag)


func _turbine():
	var e=await _place(20)
	if not e: return
	# A second real vehicle provides detail to resolve through the air.
	# Keep the road between them free for the tank to drive away.
	lab.role=9
	lab.force=0
	var prop=false
	for across in [-8.21,-10.7,-13.1,-15.37,-17.41]:
		var p=e.pos+Vector2.RIGHT.rotated(-yaw)*across-forward*(5.61-.075*across)
		if lab.blocked(sim,p,yaw): continue
		if not lab.place(sim,p,yaw):
			prop=true
			break
	rig.check(prop,"Park a second vehicle beyond the grille")
	await _look(e,5.92,1.125,7.846,1.629,.045)
	await _wait(30)
	if film:
		await rig.take("mirage",85,3,-.19)
		await _look(e,4.58,1.371,8.33,.478,.181)
		await _moving(e,20,true)
		await rig.take("wash",102,2,.496,Vector2.ZERO,e)
		return
	var at=gas.state.get(e.id)
	rig.check(at and at.ports[0].white>.7 if frost else at and at.ports[0].alpha<.031,
		"Cold condensation" if frost else "Heat dominates the warm idle")
	if cost:
		await _measure("wash")
		return
	gas.material.set_shader_parameter(&"heat_gain",.0)
	await rig.draw(10)
	await rig.shot("air")
	gas.material.set_shader_parameter(&"heat_gain",1.)
	await rig.draw(10)
	await rig.shot("heat")
	await _look(e,4.082,1.132,3.874,.233,.131)
	await rig.shot("metal")
	for side in [-1.,1.]:
		var panel=game.nodes[e.id].body.to_global(Vector3(1.569*side,1.516,3.834))
		_aim(panel,2.048,.573*side,.116)
		await rig.draw(9)
		await rig.shot("guard" if side>.0 else "reflector")
	await _look(e,4.5,1.172,7.644,.614,.177)
	await _pair("idle")
	await _moving(e,20)
	await _look(e,4.14,1.46,8.554,.751,.203)
	await _pair("wash")


# Find the nearest eligible painted triangle to the fitting, not the
# running gear or a mark on another part. Use the player's click path.
func _strike(e,k:int,style:int):
	var root=game.nodes[e.id]
	var port=Outlets.for_body(k)[0][0]
	var pixel=game.camera.unproject_position(root.body.to_global(port))
	var best=Vector2.INF
	var range_m=INF
	var skin=Vector3.INF
	for j in 97:
		var aim=pixel+Vector2.RIGHT.rotated(j*2.399963)*sqrt(float(j))*.026*rig.size.y
		if not Rect2(Vector2.ZERO,rig.size).has_point(aim): continue
		var hit=Pick.mark(game,aim,game.camera.ground_at(aim),false)
		if hit.id!=e.id or not hit.skin.is_finite() or hit.get("group",-1)>0: continue
		if hit.has("running") or hit.has("tyre"): continue
		var d=hit.skin.distance_to(port)
		if d<range_m:
			range_m=d
			best=aim
			skin=hit.skin
			if d<.241: break
	rig.record("Paint %d style %d at %s on %s, distance %.4f"%[k,style,best,skin,range_m])
	rig.check(best.is_finite() and range_m<1.163,"Live picker can reach the outlet surround")
	if not best.is_finite(): return false
	var hits=lab.shots
	game.ids.clear()
	game.action("lab_impact",style)
	game.sandbox_click(best,true,false)
	game.reset_tool()
	rig.check(lab.shots==hits+1 and lab.frozen,"Click registers once while held")
	if style==2: return e.hp<=.0
	await rig.draw(3)
	return true


func _twins():
	var e=await _place(21)
	if not e: return
	await _look(e,2.64,1.42,7.224,1.289,.171)
	await _wait(8)
	var node=game.nodes[e.id]
	if not film and not cost: await rig.shot("before")
	rig.check(node.outlet!=null and node.mount!=null,"Hull and smoke fittings ready")
	if not node.outlet or not node.mount: return
	if not await _strike(e,21,1): return
	if film:
		await rig.take("first",67,1,-.46)
	else:
		await _wait(28)
		if not cost: await _pair("first")
	var state=gas.state[e.id]
	rig.record("Two outlets %s"%[state.ports])
	rig.check(e.hp>e.max_hp*.54 and state.ports[0].stress>.179 and state.ports[1].stress<.009 and
		not gas.owns_damage(e.id),"A local strike changes only the adjacent exhaust")
	if not rig.logic_only:
		var mark=node.outlet.get_instance_shader_parameter(&"strike0")
		var other=node.mount.parts[0].get_instance_shader_parameter(&"strike0")
		rig.check(mark!=null and mark==other and mark.w>.0,"Stationary fitting shares the live mark")
	if not cost and not film:
		await _look(e,2.81,1.39,6.48,-1.159,.181)
		await rig.shot("opposite")
	await _look(e,2.643,1.37,7.42,1.237,.16)
	if not await _strike(e,21,1): return
	var stamp=gas.serial
	await rig.draw(5)
	rig.check(stamp==gas.serial,"No replay while inspecting damage")
	if film:
		await rig.take("second",88,1,-.354)
	else:
		await _wait(37)
	rig.check(gas.owns_damage(e.id) and state.leak and state.leak.last.distance_to(After.contact(node))<.086,
		"A live second hit attaches the fire to the visible mark")
	if cost:
		await _measure("local")
		return
	if not film:
		await _pair("second")
		await _look(e,1.761,2.153,13.1,1.027,.273)
		await rig.shot("surviving")
	await _look(e,1.977,1.71,14.124,1.288,.177)
	var start=e.pos
	await _moving(e,21,true)
	if film:
		await rig.take("carry",127,2,-.417,Vector2.ZERO,e)
	else:
		await _wait(63)
		await _look(e,2.714,1.707,14.67,1.385,.149)
		await _pair("carry")
	rig.check(e.pos.distance_to(start)>.916 and state.leak and
		state.leak.last.distance_to(After.contact(node))<.094,"Attached smoke moves with a surviving vehicle")
	game.set_hour(19.012 if not frost else 22.19)
	await _look(e,2.493,1.364,9.31,1.188,.164)
	if not film:
		await _wait(7)
		rig.check(gas.shining>0,"The moving fire lights nearby surfaces")
		gas.illuminate=false
		await rig.draw(10)
		await rig.shot("unlit")
		gas.illuminate=true
		await rig.draw(10)
		await rig.shot("late")
	await _look(e,1.343,2.046,17.517,1.174,.253)
	if not await _strike(e,21,2): return
	if film:
		await rig.take("ruin",93,2,-.361)
	else:
		await _wait(23)
		await rig.shot("ruin")
	rig.check(not gas.shining,"The live fire light ends on destruction")
	rig.check(not gas.state.has(e.id) and not gas.owns_damage(e.id),"Only loose curls and the wreck remain")


func _column():
	var side=Vector2.RIGHT.rotated(-yaw)
	var roles=[21,23,22,32,141,31]
	var spots=[]
	var center=Vector2.ZERO
	for lane in [56.,-71.,115.,-123.,146.,-162.]:
		for gap in [66.,119.,151.,183.,215.]:
			spots.clear()
			for j in 6:
				lab.role=roles[j]/10
				lab.force=roles[j]%10
				var p=sim.starts[0]+side*(lane+(j%3-1)*10.4+2.74*int(j/3))+forward*(gap-int(j/3)*15.65)
				if lab.blocked(sim,p,yaw) or not sim.ground.open(p+forward*9.,true): break
				spots.append(p)
			if spots.size()==6: break
		if spots.size()==6: break
	rig.check(spots.size()==6,"Room for a moving company")
	if spots.size()!=6: return
	var fleet=[]
	for j in 6:
		lab.role=roles[j]/10
		lab.force=roles[j]%10
		var problem=lab.place(sim,spots[j],yaw)
		rig.check(not problem,"Convoy %d %s"%[j,problem])
		if problem: return
		center+=spots[j]/6.
		fleet.append(sim.entities[lab.last])
	rig._district_view(center,1.723,37.9,yaw+.293,.283)
	await _wait(8)
	for e in fleet:
		var err=sim.order([e.id],"move",e.pos+forward*19.)
		rig.check(not err,"Individual route %d %s"%[e.id,err])
	if film:
		await rig.take("convoy",113,2,-.286,Vector2.ZERO,fleet[4])
	else:
		await _wait(31)
	var engines=0
	for e in fleet:
		if gas.state.has(e.id) and e.vel.length()>.26: engines+=1
	rig.check(engines>=4,"Four or more moving engines in view")
	if cost:
		await _measure("column")
		rig._district_view(center,1.61,82.04,yaw+.653,.437)
		await rig.draw(9)
		await _measure("staff")
	elif not film:
		await _pair("convoy")
		await _look(fleet[4],2.17,2.18,15.7,1.335,.179)
		await rig.shot("tower")


func _exit():
	var e=await _place(20)
	if not e: return
	await _look(e,-.932,1.642,13.626,1.187,.251)
	await _wait(9)
	game.ids.assign([e.id])
	game._update_ui()
	await rig.key(KEY_Z,false,true)
	rig.check(sim.smoke.charges.size()==3 and e.order=="move","Screen and retreat from the live controls")
	if film:
		await rig.take("retreat",116,2,.472,Vector2.ZERO,e)
	else:
		await _wait(9)
		await rig.shot("cups")
		await _wait(38)
		await _look(e,-1.722,1.838,22.27,1.988,.209)
		await rig.shot("retreat")
	game.ids.clear()


func run(owner):
	rig=owner
	game=rig.game
	var saved=game.cfg.duplicate()
	cost="--time-exhaust" in rig.args
	film="--motion" in rig.args
	frost="--frost" in rig.args
	if cost: game._settings({limit=0})
	if "--cinematic" in rig.args: game._settings({quality=2})
	game.cfg.seed=17091
	game.cfg.start_seed=0
	game.cfg.region=4 if frost else 3
	game.cfg.weather=3 if frost else 1
	game.cfg.light=1
	game.cfg.day_minutes=0
	await game._load_field(false,true)
	sim=game.sim
	lab=sim.sandbox
	gas=game.atmos.effects.motors
	yaw=sim.home_yaw
	forward=Vector2.UP.rotated(-yaw)
	lab.hold(true)
	var nv=game.gfx.night_vision
	if nv: await rig.key(KEY_F7)
	game.set_hour(15.347)
	await rig.key(KEY_V)
	game.hidden=true
	game._update_ui()
	await _turbine()
	await _twins()
	game.set_hour(16.218)
	await _column()
	if not cost: await _exit()
	if game.gfx.night_vision!=nv: await rig.key(KEY_F7)
	game.cfg=saved
	await game._load_field(true)
	await rig.draw(6)
	rig.check(game.mode=="brief" and game.sim.time==.0,"Clean field after engine tests")
