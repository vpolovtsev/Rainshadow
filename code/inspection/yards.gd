extends RefCounted
# [FICTIONAL] Yard camera cards. One Clear lens for all five landscapes,
# plus a Sandbox check of each placement and the debris clock.
const SkyClock=preload("res://code/sky_clock.gd")
const Survey=preload("res://code/inspection/scenery.gd")
const VIEWS=[
	[
		["parishes",63.6,-34,2,118,0.812,0.799,9.71],
		["vegetables",72.07,11.37,0.58,17.12,0.31,0.65,14.6],
		["leaf",74.06,13.31,0.307,3.82,2.88,0.382,8.021],
		["row",-8.91,66.951,0.51,11.9,1.84,0.315,9.6],
		["farm",62,-50.89,0.41,24.3,1.94,0.481,9.64],
		["hay",60.1,-52.1,1.11,6.78,-1.024,0.259,14.9],
		["wrap",13.44,-68.86,0.96,8.79,-0.91,0.329,10.23]
	],
	[
		["logging",-56.3,115,1.46,30.1,1.332,0.647,10.53],
		["rind",-52.917,115.13,1.04,7.39,1.18,0.339,9.43],
		["ends",-59.17,62.17,0.793,6.01,0.236,0.25,13.45],
		["reel",-58.5,114.63,0.45,4.96,-1.026,0.329,9.86],
		["west",-62,102,1.3,82,0.483,0.895,8.95]
	],
	[
		["wards",-38.12,48,3.1,109,0.689,0.878,15.51],
		["bays",16.32,59.16,1,23.42,0.479,0.593,10.4],
		["bay",16.32,59.16,0.64,12.96,-0.531,0.262,8.46],
		["stalls",-61.773,44.58,0.87,17.21,-1.968,0.439,14.74],
		["paint",-60.4,59.16,0.41,11.03,0.38,0.84,12.74],
		["goods",-38.24,13.11,0.84,11,1.856,0.49,15.31],
		["bins",-37.24,14.57,0.67,6.12,-1.919,0.364,15.34],
		["stack",-37.227,11.572,0.73,5.76,-0.921,0.287,14.16]
	],
	[
		["desert",64.3,14.58,1.67,115.5,1.267,0.904,8.87],
		["yard",-64.35,-21.49,0.75,21.34,2.42,0.63,9.14],
		["patio",50.48,61.13,0.99,16.09,-2.46,0.513,16.26],
		["shade",-61.64,-22.5,1.29,8.3,-1.032,0.103,16.71],
		["edge",64.07,-1.32,1.67,5.8,-2.05,0.056,15.34],
		["vine",60.93,-2.82,0.53,3.15,-1.12,0.344,14.83]
	],
	[
		["winter",94.48,-98.29,1.1,42.78,-2.314,0.749,12.82],
		["sheds",27.79,-61.25,1.456,16.68,-2.281,0.316,9.13],
		["shed",27.79,-61.25,1.19,7.57,1.97,0.183,8.94],
		["rack",-35.65,43.335,1.131,7.16,-1.038,0.218,16.25],
		["hut",92.51,-100.23,1.05,9.82,-0.5,0.194,14.34],
		["both",94.5,-98.3,1.38,17.9,-0.791,0.42,13.74]
	]
]
var rig
var game
var movie=false
var lab

func _place_eye(at:Vector2,y:float,dist:float,bearing:float,tilt:float,hour:float):
	var current=SkyClock.hour(game.sim.cfg,game.sim.time)
	game._sandbox_tool("lab_hour",hour-current)
	rig._district_view(at,y,dist,bearing,tilt)
	await rig.draw(12)

func _district(region:int,short:bool):
	game.cfg.region=region
	game.cfg.light=1
	game.cfg.weather=1
	game.cfg.day_minutes=0
	await game._load_field(false,true)
	game.hidden=true
	await rig.draw(6)
	lab=game.sim.sandbox
	lab.hold(true)
	var before=game.sim.tick
	var yards=game.hamlet.yards
	rig.record("District %s plots %d items %d obstacles %d"%[game.Book.REGIONS[region],yards.plots.size(),yards.items.size(),game.sim.ground.stock.size()])
	rig.check(yards.plots.size()>10 and yards.items.size()>=yards.plots.size() and
		yards.clearings.size()==yards.plots.size(),"Regional garden survey")
	for card in VIEWS[region]:
		await _place_eye(Vector2(card[1],card[2]),card[3],card[4],card[5],card[6],card[7])
		await rig.shot(card[0])
		var eye=game.camera.global_transform
		rig.record("%s eye %s forward %s"%[card[0],eye.origin,-eye.basis.z])
		if short: break
	rig.check(game.sim.tick==before,"Held clock for all comparisons")

func _let_run(tag:String,n:int):
	var start=game.sim.tick
	lab.hold(false)
	if movie: await rig._clip(tag,n)
	else: await rig.draw(n)
	lab.hold(true)
	await rig.draw(2)
	rig.check(game.sim.tick-start==n,tag+" advances "+str(game.sim.tick-start)+" of "+str(n))

func _strike(item,where:Vector3,tag:String):
	var click=game.camera.unproject_position(item.node.global_transform*where)
	var ray=preload("res://code/sandbox_pick.gd").mark(game,click,game.camera.ground_at(click),false)
	rig.check(ray.contact.is_finite() and item.box.grow(.08).has_point(ray.pos),tag+" picks an actual surface")
	var tick=game.sim.tick
	var n=lab.shots
	var intact=item.standing
	var before=game.terrain.earth_revision
	await rig._frozen_click(click)
	var pieces=game.hamlet.toppled.moving
	var changed=item.standing!=intact and not pieces.is_empty()
	rig.check(changed and lab.shots==n+1 and game.terrain.earth_revision>before and game.sim.tick==tick,tag+" cuts the lot and its ground on one frozen frame")
	if not changed: return
	await rig.shot(tag+"-cut")
	var part=pieces[0]
	var start=part.node.transform
	await _let_run(tag,12)
	var pose=part.node.transform
	await rig.shot(tag+"-flight")
	rig.check(pose==part.node.transform and pose!=start and lab.frozen,tag+" holds in flight")
	await _let_run(tag+"-rest",81)
	rig.check(pieces.is_empty() and part.node.transform.is_finite(),tag+" seats all fragments")
	await rig.shot(tag+"-after")

func _controls():
	await rig.choose("Sandbox")
	await rig._field_ready("play")
	if game.gfx.night_vision: await rig.key(KEY_F7)
	var town=game.hamlet
	lab=game.sim.sandbox
	var ui=game.desk.lab_tools
	await rig.key(KEY_K)
	var first=game.sim.tick
	await rig._lab_key("Streets")
	await rig._lab_key("Twin lamps")
	await rig._lab_key("Yards")
	var survey=Survey.new()
	survey.ui=ui
	survey.lab=lab
	survey.sim=game.sim
	survey.game=game
	var atlas={}
	for key in lab.props.slots: atlas[lab.props.atlas(key)]=true
	rig.check(lab.category==lab.YARDS and survey._table() and atlas.size()==12 and lab.props.yards and ui.street_guide.visible and not ui.regions[0].visible,"Twelve yard cards in the fifth tab")
	await rig._lab_key("Hay bales")
	await rig._lab_key("Streets")
	rig.check(lab.title()=="Twin lamps","Switch back to the last street detail")
	await rig._lab_key("Yards")
	rig.check(lab.title()=="Hay bales","Keep the selected yard card")
	await rig._lab_key("Hay bales")
	await rig.key(KEY_R)
	var p=survey._site()
	rig.check(p.is_finite(),"Found an open stock area "+str(p))
	if not p.is_finite(): return
	await _place_eye(p-Vector2(1.8,0.),1.2,21.,-.038,.571,10.19)
	var pos=rig.project(p)
	rig.point(pos)
	await rig.draw(5)
	var preview=game.reticle.preview
	rig.check(preview and preview.allowed and preview.is_visible_in_tree() and preview.current=="bales","Rotated preview follows the ground")
	await rig.shot("selection")
	var placed=lab.placed
	await rig.click(pos)
	if lab.placed!=placed+1:
		rig.check(false,"Cannot place bales "+game.message)
		return
	var stack=town.yards.items.back()
	rig.check(stack.key=="bales" and stack.box.size.y>stack.box.size.x and game.sim.ground.stock.has(stack.id) and game.sim.tick==first,"Reserve the stack on the held frame")
	await rig._lab_key("Light")
	await rig.key(KEY_F3)
	await _place_eye(stack.spot,1.012,10.6,stack.yaw-PI+.393,.294,10.19)
	await rig.shot("rolls")
	await _strike(stack,Vector3(-.613,1.697,-.538),"roll")
	rig.check(stack.standing>0 and game.sim.ground.stock.has(stack.id),"Partial cut leaves an occupied section")
	if stack.standing:
		await rig.key(KEY_F3)
		await rig._lab_key("Heavy")
		await rig.key(KEY_F3)
		var surviving=0
		while (stack.standing&(1<<surviving))==0: surviving+=1
		await _strike(stack,stack.slices[surviving].bounds.get_center(),"scatter")
	rig.check(not stack.standing and not game.sim.ground.stock.has(stack.id) and game.sim.ground.open(stack.spot),"Second cut reopens the grid")
	await rig.key(KEY_F3)

func _field_cut(region:int,key:String,p:Vector2,aim:Vector3,dist:float,turn:float,tilt:float,h:float,tag:String):
	game.cfg.region=region
	game.cfg.weather=1
	game.cfg.light=1
	game.cfg.day_minutes=0
	await game._load_field(false,true)
	game.hidden=false
	await rig.draw(6)
	lab=game.sim.sandbox
	lab.hold(true)
	# Keep the original landmark as a framing preference. A new road
	# layout can move that parking lot to the next block. Require a live
	# object of the right design before testing picking and breakage.
	var subject
	var best=INF
	for obj in game.hamlet.yards.items:
		if obj.key!=key or not obj.standing or not is_instance_valid(obj.node): continue
		var score=obj.spot.distance_squared_to(p)
		if score<best:
			best=score
			subject=obj
	rig.check(subject!=null and subject.key==key and subject.box.has_point(subject.spot),tag+" found in a live generated neighbourhood")
	if not subject: return
	rig.record("Inspect "+key+" at "+str(subject.spot)+" with yaw "+str(subject.yaw))
	await rig._lab_key("Heavy")
	await rig.key(KEY_F3)
	var where=subject.spot
	if tag=="parking": where+=Vector2(.0,1.998)
	await _place_eye(where,h,dist,turn,tilt,14.5)
	await rig.shot(tag+"-before")
	await _strike(subject,aim,tag)
	rig.check(not is_instance_valid(subject.node) and not subject.standing,tag+" clears all parts")
	await rig.key(KEY_F3)

func _actions():
	await _controls()
	await _field_cut(3,"canopy",Vector2(-61.638,-22.502),Vector3(.31,2.454,.15),15.57,-1.012,.467,1.12,"trellis")
	await _field_cut(2,"stops",Vector2(16.323,55.838),Vector3(.02,.177,.02),18.22,.178,.708,.76,"parking")

func _measure():
	var meter=preload("res://code/inspection/corners.gd").new()
	meter.rig=rig
	meter.game=game
	await rig.choose("Sandbox")
	await rig._field_ready("play")
	await rig.key(KEY_F5)
	await rig._option("limit",0)
	await rig.choose("Done")
	await rig.draw(23)
	var index=0
	for region in [0,1,2,3,4]:
		game.cfg.region=region
		game.cfg.weather=1
		game.cfg.day_minutes=0
		await game._load_field(false,true)
		game.hidden=false
		await rig.draw(6)
		meter.lab=game.sim.sandbox
		meter.landscape=game.terrain
		await rig._lab_key("Heavy")
		await rig.key(KEY_F3)
		rig.check(Engine.max_fps==0 and not meter.lab.frozen,"Uncapped "+game.Book.REGIONS[region])
		var places=[["bales","greens","silage"],["rounds","shelter"],["stops","skids"],["canopy","canopy"],["store","reels"]]
		for key in places[region]:
			var target
			var best=INF
			for item in game.hamlet.yards.items:
				if item.key!=key: continue
				var score=item.spot.length()+(141. if item.alternate else 0.)
				if score<best:
					best=score
					target=item
			if not target: continue
			var spot=target.spot
			await _place_eye(spot,.45,17.87,target.yaw+.54,.846,14.12)
			await rig.draw(67)
			rig.record("Stock "+key+" at "+str(spot)+" over "+str(target.slices.size())+" parts")
			await meter._measure_cut(spot,index)
			rig.check(target.standing==0,"Cleared "+key)
			index+=1
	rig.check(index>=10,"Tested "+str(index)+" live edits")

func run(inspection):
	rig=inspection
	game=rig.game
	var original=game.cfg.duplicate()
	var lens=game.gfx.optics
	var vision=game.gfx.night_vision
	var limit=game.gfx.limit
	game._settings({night_vision=false,optics=0})
	movie="--motion" in rig.args
	if "--time-yards" in rig.args:
		await _measure()
	else: await _actions()
	if not movie and "--time-yards" not in rig.args:
		for region in 5:
			await _district(region,"--short" in rig.args)
	game._settings({night_vision=vision,optics=lens,limit=limit})
	game.cfg=original
	await game._load_field(true)
	await rig.draw(5)
	rig.check(game.mode=="brief" and game.sim.time==.0 and game.gfx.optics==lens,"Restore deployment after yard views")
