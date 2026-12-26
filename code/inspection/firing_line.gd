extends "res://code/inspection/road_report.gd"
# [FICTIONAL] Exercise the real encounter -> model -> light event on
# fixed targets. Sandbox holds the scene still between exposures.
const Encounters=preload("res://code/sim/encounters.gd")
const Styles=preload("res://code/atmos/signatures.gd")
const ROLES=[0,13,2,3,14]
const NAMES=["section","car","main","high","rack"]
const LOOK=[2,Styles.ROOF,Styles.MAIN,Styles.HOWITZER,Styles.EXHAUST]


func _stretch():
	# Find a continuous lane wide enough for both subjects. Keep both
	# the camera and the unedited centre of the scene away from houses.
	var longest=.0
	var chosen={}
	var desired=47.
	for line in game.sim.ground.spokes:
		var a=Vector2(line.x,line.y)
		var b=Vector2(line.z,line.w)
		var span=a.distance_to(b)
		if span<7.: continue
		var unit=a.direction_to(b)
		var theta=atan2(-unit.x,-unit.y)
		for u in [.0,.5,1.]:
			var at=a.lerp(b,u)
			var dest=at+unit*desired
			if maxf(at.length(),dest.length())>248.: continue
			if lab.blocked(game.sim,at,theta) or lab.blocked(game.sim,dest,theta+PI): continue
			var high=.0
			var before=game.terrain.height(at)
			var after=game.terrain.height(dest)
			var view=theta+PI*.5
			var score=minf(span,desired)
			for f in 17:
				var k=f/16.
				var p=at.lerp(dest,k)
				high=maxf(high,game.terrain.height(p)-lerpf(before,after,k))
				for wall in game.camera.obstacles:
					if wall.grow(2.22).has_point(p):
						score-=23.
						break
			score-=absf(before-after)*11.+high*14.
			score-=absf(at.length()-151.)*.007
			if score>longest:
				longest=score
				chosen={at=at,end=dest,yaw=theta,view=view}
	return chosen


func _encounter(spot:Dictionary,k:int,target_id:int):
	var sim=game.sim
	var actor=sim.entities[lab.last]
	var target=sim.entities[target_id]
	var tag=NAMES[k]
	var fx=game.atmos
	var open=game.nodes[actor.id]
	rig.check(actor.design==ROLES[k] and target.design==2 and target!=actor,"Opener and mark "+tag)
	var hidden=target.duplicate()
	hidden.visible=false
	hidden.hp=1e6
	Encounters._pressure(sim,actor,spot.end,hidden)
	rig.check(not sim.events.any(func(ev):return ev.type=="discharge"),"Unobserved destination withheld "+tag)
	sim.events.clear()
	var before=sim.tick
	var life=target.hp
	Encounters._pressure(sim,actor,spot.end,target)
	rig.check(sim.events.any(func(ev):return ev.type=="discharge") and target.hp<life and
			target.hp>.0 and fx.traces.is_empty(),"Visible hit recorded before any presentation "+tag)
	game._events()
	rig.check(sim.tick==before and fx.streaks.arrivals.size()==1 and (open.observation.pending.is_valid() if not k else open.mount.pending),
			"Visible actor received cue "+tag)
	lab.hold(false)
	for n in 159:
		await rig.draw()
		if not fx.traces.is_empty(): break
	lab.hold(true)
	rig.check(fx.traces.size()==1,"Single traveling exposure "+tag)
	if fx.traces.is_empty(): return
	var tr=fx.traces[0]
	var source=open.observation.last if not k else open.mount.last
	rig.check(tr.start.distance_to(source)<.001 and tr.style==LOOK[k] and
			tr.finish.distance_to(fx.streaks.arrivals[0].event.get("contact",tr.finish))<.001 and
			Vector2(tr.finish.x,tr.finish.z).distance_to(spot.end)<6.,"Correct source and destination "+tag)
	await rig.draw(8)
	await rig.shot(tag+"-release")
	var first=tr.head
	await _advance([1,2,2,2,16][k])
	if k==4 and fx.effects.burst.lifts.active:
		var rise=fx.effects.burst.lifts.jobs[0]
		var pulse=rise.sheet.get_instance_shader_parameter(&"cue")
		rig.check(rise.lamp.visible and rise.lamp.global_position.distance_to(tr.head)<.02
				and absf(pulse.w-Styles.advance(tr.age))<.02,"Single head, lamp and curling trail on the same path")
	rig.check(tr.node.visible and tr.head.distance_to(first)>1. and fx.streaks.arrivals.size()==1,"Travel in strategy view "+tag)
	await rig.draw(7)
	await rig.shot(tag+"-flight")
	await _advance(18)
	rig.check(fx.traces.is_empty() and fx.effects.burst.count==0 and fx.streaks.arrivals.is_empty(),"The light expires "+tag)
	await rig.shot(tag+"-plume")


func run(test):
	rig=test
	game=test.game
	var before=game.cfg.duplicate()
	game.cfg.region=0
	game.cfg.weather=1
	game.cfg.day_minutes=0
	var spot={}
	for k in ROLES.size():
		await game._load_field(false,true)
		game.hidden=true
		lab=game.sim.sandbox
		game.action("lab_rate",3)
		game.set_hour([16.3,15.1,14.8,17.49,18.11][k])
		if game.gfx.night_vision: await rig.key(KEY_F7)
		await rig.draw(4)
		lab.role=2
		lab.force=1
		if not spot: spot=_stretch()
		rig.check(not spot.is_empty(),"Camera lane %d"%k)
		if not spot: break
		var a=lab.place(game.sim,spot.end,spot.yaw+PI)
		var target_id=lab.last
		lab.role=ROLES[k]
		lab.force=2 if not k else 0
		var b=lab.place(game.sim,spot.at,spot.yaw)
		rig.check(not a and not b,"Fit both subjects %s %s"%[a,b])
		if a or b: break
		rig._district_view(spot.at.lerp(spot.end,.5),1.16,66.,spot.view-.283,.754)
		await _advance(28)
		await _encounter(spot,k,target_id)
	game.cfg=before
	await game._load_field(true)
	await rig.draw(4)
	rig.check(game.mode=="brief","Return from the lane")
