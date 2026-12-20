extends "res://code/inspection/scrap.gd"
# [FICTIONAL] Follow three ordinary Sandbox edits. All subjects use the
# current city survey, the player's camera, damage menu and pause controls.
const CUTS=[
	{tag="axle",role=9,force=2,frame=11.74,eye=1.26,side=1.282,tilt=.267,station=2},
	{tag="wheel",role=13,force=0,frame=8.3,eye=1.014,side=1.964,tilt=.211,station=0},
	{tag="van",role=15,force=3,frame=10.35,eye=1.03,side=1.43,tilt=.31,station=1}]
var timed=false

func _look(plot:Dictionary,to:Vector3,frame:float,tilt:float):
	var q=Basis(Vector3.UP,plot.yaw)*to
	var c=plot.at+Vector2(q.x,q.z)
	rig._district_view(c,to.y,frame,plot.view,tilt)
	await rig.draw(14)

func _still(tag:String):
	var eye=game.camera.global_transform
	rig.record("%s eye %s forward %s"%[tag,eye.origin,-eye.basis.z])
	await rig.shot(tag)

# Pick the same point on the visible face as the reference shot even
# when the lettering starts at a different angle on every wheel.
func _aim(part,i:int) -> Vector2:
	var wheel=part.carriage.global_transform*part._hub_transform(part.hubs[i])
	var face=wheel.basis.x.normalized()
	var up=part.carriage.global_basis.y
	var aim=wheel.origin+wheel.basis.x*.443+(up*.213+face.cross(up)*.732)*part.hubs[i].w
	return game.camera.unproject_position(aim)

# [FICTIONAL] Use the same pixel against the complete lists and the
# Sandbox index. Include nearby and overhead clicks, before and after a cut.
func _compare_pointer(label:String,n:int):
	var town=game.hamlet
	var db=town.pointer
	var extent=game.camera.get_viewport().get_visible_rect().size
	var rand=RandomNumberGenerator.new()
	rand.seed=348318
	var hits=0
	var missed=0
	var costs=[[],[]]
	for i in n:
		var at=Vector2(rand.randf(),rand.randf())*extent
		var floor_point=game.camera.ground_at(at)
		var samples=[{},{}]
		for k in 2:
			var fast=(i+k)%2
			town.pointer=db if fast else null
			var t=Time.get_ticks_usec()
			samples[fast]=Pick.mark(game,at,floor_point,false)
			costs[fast].append(Time.get_ticks_usec()-t)
		town.pointer=db
		if samples[0].contact.is_finite(): hits+=1
		if samples[0]!=samples[1]:
			if missed<2: rig.record("Different picks %s %s"%[samples[0],samples[1]])
			missed+=1
	var aligned=town._lots.size()==town.obstacles.size()
	for i in town._lots.size(): aligned=aligned and town._lots[i].area==town.obstacles[i]
	var count=town._lots.size()+town.borders.size()+town.furniture.items.size()+town.yards.items.size()
	for series in costs: series.sort()
	rig.record("POINTER %s   hits %d / %d   objects %d   full %d / %d   nearby %d / %d us"%[
		label,hits,n,count,costs[0][n/2],costs[0][floori(.95*n)],costs[1][n/2],costs[1][floori(.95*n)]])
	rig.check(db!=null and aligned and db.addresses.size()==count and missed==0,"All candidate sets agree "+label)

func _shoot(part,id:int,i:int,power:int):
	var pt=_aim(part,i)
	var seen=Pick.mark(game,pt,game.camera.ground_at(pt),false)
	var ok=seen.id==id and seen.get("tyre",-1)==i
	rig.check(ok,"Wheel %d on %d is visible at %s from %s, picked %s / %s"%[i,id,str(pt),str(game.camera.global_position),str(seen.id),str(seen.get("tyre",-1))])
	if not ok: return false
	lab.impact=power
	var tick=game.sim.tick
	await rig._frozen_click(pt)
	rig.check(lab.frozen and game.sim.tick==tick,"Hold the edited wheel exactly on the current frame")
	return true

func _turn(tag:String,n:int):
	lab.hold(false)
	if movie: await rig._clip(tag,n)
	else: await rig.draw(n)
	lab.hold(true)
	await rig.draw(3)

func _case(scene):
	lab.force=scene.force
	lab.role=scene.role
	var plot=_road(scene)
	var tag=scene.tag
	rig.check(not plot.is_empty(),"Separated test road for "+tag)
	if plot.is_empty(): return
	used.append(plot.at)
	var problem=lab.place(game.sim,plot.at,plot.yaw)
	rig.check(problem.is_empty(),"Spawn "+tag+" "+str(plot)+" "+problem)
	if not problem.is_empty(): return
	lab.hold(false)
	await rig.draw(13)
	lab.hold(true)
	var id=lab.last
	var root=game.nodes[id]
	var side=signf(sin(plot.view-plot.yaw))
	var i=scene.station+(root.hubs.size()/2 if side>0 else 0)
	var hub=root.hubs[i]
	var center=Vector3(side*1.34,hub.y+.093,hub.z)
	await _look(plot,center,3.52,.166)
	if not movie or tag=="axle": await _still(tag+"-first")
	if rig.logic_only and not movie: _compare_pointer(tag,80)
	await _turn(tag+"-approach",10)
	if not await _shoot(root,id,i,1): return
	await _turn(tag+"-low",24)
	rig.check(root.punctures[i]>.89 and root.punctures.count(.0)==root.hubs.size()-1,tag+" single soft tyre")
	if not movie: await _still(tag+"-low")
	await _look(plot,Vector3(side*1.49,scene.eye,.47*hub.z),scene.frame,scene.tilt)
	if not movie: await _still(tag+"-wide")
	await _turn(tag+"-wide",12)
	if not await _shoot(root,id,i,2): return
	if not movie: await _still(tag+"-cut")
	rig.check(root.wrecked and root.tyres.wheel==i and root.tyres.stamp==.0,tag+" shed the selected tyre in the held pose")
	if not root.wrecked: return
	await _turn(tag+"-lift",12)
	var stopped=root.tyres.centerline.duplicate()
	await rig.draw(3)
	rig.check(stopped==root.tyres.centerline and root.tyres.stamp>.35,tag+" hold in flight")
	if not movie: await _still(tag+"-lift")
	await _turn(tag+"-bounce",17)
	if not movie: await _still(tag+"-bounce")
	await _turn(tag+"-land",54)
	if not movie: await _still(tag+"-land")
	await rig.draw(4)
	lab.hold(false)
	await rig.draw(72)
	lab.hold(true)
	await rig.draw(4)
	rig.check(root.tyres.settled and root.scatter.finished and not game.sim.entities.has(id),tag+" retired")
	if not movie:
		await _still(tag+"-late")
		await _look(plot,Vector3(side*1.456,.512,hub.z),4.46,.193)
		await _still(tag+"-rim")
		var near_index=posmod(scene.station-1,root.hubs.size()/2)
		await _look(plot,Vector3(side*1.494,.415,root.hubs[near_index].z),4.81,.342)
		await _still(tag+"-strip")

func _dish():
	lab.force=1
	lab.role=9
	var plot=_road({side=1.41,frame=6.2})
	rig.check(not plot.is_empty(),"A fourth street for the hub test")
	if plot.is_empty(): return
	var problem=lab.place(game.sim,plot.at,plot.yaw)
	rig.check(problem.is_empty(),"Fourth subject "+problem)
	if not problem.is_empty(): return
	lab.hold(false)
	await rig.draw(13)
	lab.hold(true)
	var id=lab.last
	var unit=game.nodes[id]
	var side=signf(sin(plot.view-plot.yaw))
	var i=unit.hubs.size()/2 if side>0 else 0
	var hub=unit.hubs[i]
	await _look(plot,Vector3(side*1.19,hub.y+.06,hub.z),2.92,.187)
	var wheel=unit.carriage.global_transform*unit._hub_transform(hub)
	var screen=game.camera.unproject_position(wheel*Vector3(.487,.031,.027))
	var pick=Pick.mark(game,screen,game.camera.ground_at(screen),false)
	if pick.id!=id or pick.get("tyre",-1)!=i or not pick.dish.is_finite():
		rig.check(false,"Select the dish")
		return
	var tick=game.sim.tick
	lab.impact=0
	await rig._frozen_click(screen)
	var chip=unit.chips[i]
	rig.check(chip.w>.0 and pick.dish.is_equal_approx(Vector3(chip.x,chip.y,chip.z)) and game.sim.tick==tick,"The hub takes a mark while paused")
	await _turn("dish",22)
	rig.check(lab.shots==7 and unit.chips.count(Vector4.ZERO)==unit.hubs.size()-1 and unit.last_tyre<0 and unit.punctures.count(.0)==unit.hubs.size(),"The mark follows the metal and holds pressure")
	await _still("dish")

func _pipelines() -> Vector3i:
	return Vector3i(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION))

func _measure(scene):
	lab.force=scene.force
	lab.role=scene.role
	var plot=_road(scene)
	var tag=scene.tag
	rig.check(not plot.is_empty(),tag+" seeded road for real-time playback")
	if plot.is_empty(): return
	used.append(plot.at)
	var problem=lab.place(game.sim,plot.at,plot.yaw)
	rig.check(problem.is_empty(),tag+" spawns rolling subject")
	if not problem.is_empty(): return
	lab.hold(false)
	await rig.draw(16)
	var id=lab.last
	var root=game.nodes[id]
	var side=signf(sin(plot.view-plot.yaw))
	var i=scene.station+(root.hubs.size()/2 if side>0 else 0)
	var hub=root.hubs[i]
	await _look(plot,Vector3(side*1.49,scene.eye,.47*hub.z),scene.frame,scene.tilt)
	await rig.draw(69)
	var pixel=_aim(root,i)
	var count=lab.shots
	var tick=game.sim.tick
	var times=PackedFloat64Array()
	times.resize(190)
	var send=.0
	var prior=_pipelines()
	var trace
	if "--trace-impact" in rig.args and not rig.logic_only:
		trace=preload("res://code/inspection/impact_cost.gd").new()
		trace.bind(rig,prior)
	var stamp=Time.get_ticks_usec()
	for f in times.size():
		if f==32:
			var prior_input=Time.get_ticks_usec()
			if trace:
				trace.tap.append(stamp)
				trace.tap.append(prior_input)
			_tap(pixel,2,trace)
			send=(Time.get_ticks_usec()-prior_input)*.001
		await rig.draw()
		var now=Time.get_ticks_usec()
		times[f]=(now-stamp)*.001
		if trace: trace.sample(f-32,stamp,now,_pipelines())
		stamp=now
	if trace: trace.finish(rig,tag)
	rig.check(root.wrecked and lab.shots==count+1 and game.sim.tick>tick,tag+" one real-time release")
	var baseline=times.slice(4,32)
	var burst=Array(times.slice(32,50))
	var moving=times.slice(50)
	baseline.sort()
	moving.sort()
	rig.record("Pipelines %s surface, draw, specialization %s"%[tag,str(_pipelines()-prior)])
	rig.record("HIT %s at %s input %.2f / median before %.2f / first %.2f / peak %.2f at %d / next 140 median %.2f p95 %.2f maximum %.2f"%[
		tag,plot.at,send,baseline[14],burst[0],burst.max(),burst.find(burst.max()),moving[70],moving[133],moving[-1]])

# [FICTIONAL] Keep the view attached to the actual shoulder under the
# cursor, including the instant the hub and the rubber part company.
func _watch(s,tag:String,n:int):
	var start=s.stream
	if movie: await rig._clip(tag,n)
	else: await rig.draw(n)
	rig.check(absf(s.stream-start-n/30.)<.003,tag+" follows viewer time")
	if not movie: await rig.shot(tag)

func _study():
	await rig.choose("Unit viewer")
	if game.mode!="study":
		rig.check(false,"Open workshop")
		return
	var s=game.studies
	await rig.click(s.roles[14].get_global_rect().get_center())
	await rig.key(KEY_2)
	await rig.key(KEY_SPACE)
	var t=s.stream
	var unit=s.model
	var uid=unit.get_instance_id()
	var whole=Vector3(s.theta,s.zoom,game.camera.elevation)
	await rig.click(s.tyre_key.get_global_rect().get_center())
	var i=s.tyre_view
	var n=unit.hubs.size()
	rig.check(i==0 and s.tyre_key.caption=="Whole" and s.stream==t,"Tyre lens starts at the front left wheel on a held frame")
	await rig.shot("study-deck")
	await rig.key(KEY_R)
	rig.check(s.tyre_view==(i+1)%n and s.stream==t,"R swaps stations at the same instant")
	await rig.key(KEY_W)
	rig.check(s.tyre_view<0 and s.windscreen,"Glass releases the tyre lens")
	await rig.key(KEY_Y)
	await rig.key(KEY_L)
	rig.check(s.tyre_view<0 and not s.windscreen and s.lamp_view==1,"Lights release the tyre lens")
	await rig.key(KEY_Y)
	rig.check(s.tyre_view==i and not s.lamp_view and s.stream==t,"Return to the same front wheel")
	await rig.key(KEY_Y)
	rig.check(s.tyre_view<0 and whole.is_equal_approx(Vector3(s.theta,s.zoom,game.camera.elevation)),"The whole camera pose survives all three lenses")
	await rig.key(KEY_Y)
	await rig.key(KEY_F3)
	await rig.key(KEY_SPACE)
	await _watch(s,"study-roll",24)
	await rig.key(KEY_D)
	await _watch(s,"study-nick",14)
	var pressure=unit.punctures[i]
	await rig.key(KEY_D)
	await _watch(s,"study-flat",17)
	rig.check(unit.last_tyre==i and unit.punctures[i]>pressure and unit.punctures.count(.0)==n-1,"Two successive edits lower one wheel at speed")
	await rig.key(KEY_D)
	await _watch(s,"study-shoulder",14)
	await rig.key(KEY_D)
	await _watch(s,"study-fall",16)
	var rubber=unit.tyres
	var body=rubber.hoop
	rig.check(s.wrecked and rubber.wheel==i and s.tyre_view==i and s._tyre_mark()==rubber.to_global(body.centre),"Keep the same shoulder through release")
	await _watch(s,"study-lean",21)
	await _watch(s,"study-stop",44)
	await rig.draw(72)
	await rig.key(KEY_SPACE)
	var stop=rubber.centerline.duplicate()
	rig.check(rubber.settled,"Loose wheel comes to rest")
	await rig.shot("study-rest")
	await rig.key(KEY_R)
	await rig.draw(7)
	rig.check(not rubber.settled and rubber.stamp==.0 and rubber.centerline!=stop,"Replay can rewind a frozen wheel")
	await rig.key(KEY_SPACE)
	await rig.draw(130)
	rig.check(rubber.settled and rubber.centerline==stop,"Replay recovers every resting point")
	await rig.key(KEY_C)
	rig.check(s.cabin and s.tyre_view<0,"Cab leaves the wheel view")
	await rig.key(KEY_Y)
	rig.check(not s.cabin and s.tyre_view==i,"A wreck can reopen the tyre lens")
	await rig.key(KEY_D)
	rig.check(not s.wrecked and s.tyre_view==i and s.model.get_instance_id()!=uid and s.model.tyres==null,"Reset returns to fresh rubber")
	await rig.key(KEY_F3)
	await rig.click(s.roles[2].get_global_rect().get_center())
	await rig.key(KEY_Y)
	rig.check(s.tyre_view==s.model.hubs.size()/2-2 and not s.tyre_key.visible and
		s.tracked_keys[0].visible and s.tracked_keys[0].caption=="Whole" and s.model.tyres==null,
		"The track guide replaces the pneumatic tyre lens and its controls")
	await rig.key(KEY_Y)
	rig.check(s.tyre_view<0 and s.tracked_keys[0].caption=="Tracks","The track lens returns to the full tank")
	await rig.key(KEY_ESCAPE)
	await rig.draw(6)

func run(review):
	rig=review
	game=rig.game
	movie="--motion" in rig.args
	var original=game.cfg.duplicate()
	timed="--time-tyres" in rig.args
	if timed:
		await rig.choose("Sandbox")
		await rig._field_ready("play")
		await rig.key(KEY_F5)
		await rig._option("limit",0)
		await rig.choose("Done")
		await rig.draw(23)
	game.cfg.region=2
	game.cfg.weather=1
	game.cfg.light=1
	game.cfg.day_minutes=0
	await game._load_field(false,true)
	game.hidden=true
	lab=game.sim.sandbox
	game.action("lab_rate",3)
	await rig.draw(10)
	await rig.key(KEY_F)
	if timed:
		rig.check(Engine.max_fps==0,"Uncapped live Sandbox")
		for scene in CUTS: await _measure(scene)
	else:
		for scene in CUTS: await _case(scene)
		rig.check(lab.shots==6 and lab.placed==3,"Three sets of edits")
		if not movie: await _dish()
		if rig.logic_only and not movie:
			for layout in [[112.,.392],[224.,1.374],[415.,.831]]:
				rig._district_view(Vector2.ZERO,3.,layout[0],1.307,layout[1])
				await rig.draw(5)
				_compare_pointer(str(layout[0]),192)
	game.cfg=original
	await game._load_field(true)
	await rig.draw(5)
	if not timed: await _study()
