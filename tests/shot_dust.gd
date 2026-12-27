extends SceneTree
# [FICTIONAL] Clock, budget, source and visibility probes. Frame checks
# in the display replays cover the shader, materials and contact shadows.
const Soil=preload("res://code/atmos/soil.gd")
const Spray=preload("res://code/atmos/spray.gd")
const Motors=preload("res://code/atmos/motors.gd")
const Streaks=preload("res://code/atmos/streaks.gd")
const Style=preload("res://code/atmos/signatures.gd")
const Vents=preload("res://code/column/vents.gd")
const Column=preload("res://code/column.gd")
var failures=0


class Surface extends RefCounted:
	var rain
	var paved=false
	func height(p): return .052*p.x-.03*p.y
	func soft_ground(_p): return .0 if paved else 1.


class Pool extends RefCounted:
	func depth_at(_p): return .084


class Stage extends Node3D:
	var sim={cfg={region=3,seed=17091},entities={}}
	var terrain=Surface.new()
	var quality=2
	var climate=1
	var now=.0


class Model extends Node3D:
	var body=Node3D.new()


func expect(ok,what):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",what)


func _initialize():
	call_deferred("exercise")


func _shots(stage,camera):
	var grains=Spray.new()
	stage.add_child(grains)
	var clouds=Soil.new()
	clouds.bind(stage)
	var soil=stage.terrain
	var aim=Vector3.FORWARD
	var p=Vector2.ZERO
	var eye=camera.global_position
	expect(Soil.finish(soil,p,3,1)==3 and Soil.finish(soil,p,1,4)==3 and Soil.finish(soil,p,2,0)==1,"Local snow and rain")
	var strength=Soil.yield_at(soil,p,0,3)
	expect(strength>Soil.yield_at(soil,p,0,1) and strength>4.*Soil.yield_at(soil,p,1,3),"Dry soil throws more than mud")
	soil.paved=true
	expect(strength>6.*Soil.yield_at(soil,p,0,3),"Road reduces airborne silt")
	soil.paved=false
	soil.rain=Pool.new()
	expect(Soil.finish(soil,p,2,2)==2,"Standing water has its own splash")
	soil.rain=null
	clouds.report(Vector3.UP*12.,aim,Style.MAIN,.0,eye,grains)
	clouds.report(Vector3.UP*2.37,aim,1,.0,eye,grains)
	expect(clouds.active.is_empty(),"No ground wave under elevated or indoor fire")
	clouds.report(Vector3.UP*1.32,aim,2,.0,eye,grains)
	expect(clouds.active.size()==1 and clouds.active[0].span<1.33,"Short scuff under a low small arm")
	clouds.clear()
	clouds.report(Vector3.UP*2.346,aim,Style.MAIN,1.,eye,grains)
	expect(clouds.active.size()>=7 and clouds.shoulders==1 and grains.serial>=8,"Low expanding shoulders with real geometry for grains")
	clouds.draw(1.,camera)
	expect(not clouds.last_deep and not clouds.sheets.visible_instance_count,"Release waits for the presentation clock")
	clouds.draw(1.44,camera)
	var last=clouds.active.back().position
	var first=clouds.active.front().transform
	expect(clouds.last_deep>4 and clouds.active.front().origin.distance_to(clouds.active.front().position)>2.5,
		"Lateral wave passes a sampled midpoint")
	clouds.draw(1.44,camera)
	expect(last==clouds.active.back().position and first==clouds.active.front().transform,"No rolling on hold")
	clouds.level(0)
	clouds.draw(1.44,camera)
	expect(not clouds.last_deep and clouds.sheets.visible_instance_count>0,"Fast fallback on the same clock")
	clouds.level(2)
	clouds.draw(8.,camera)
	expect(clouds.active.is_empty() and not clouds.last_deep and not clouds.sheets.visible_instance_count,"Rolls retire")
	var target={building=false,air=true,room=0,kind=0}
	var hit={type="hit"}
	expect(not clouds.strike(hit,Vector3.ZERO,target,8.,eye,grains),"No dust on a flying model")
	target.air=false
	target.room=4
	expect(not clouds.strike(hit,Vector3.ZERO,target,8.,eye,grains),"No dust on a garrisoned model")
	target.room=0
	expect(not clouds.strike(hit,Vector3.UP*2.7,target,8.,eye,grains),"No dust from a high hit")
	expect(not clouds.strike({type="blast",quiet=true,radius=3.},Vector3.ZERO,null,8.,eye,grains),"Discovery does not replay a blast")
	var trace=Streaks.new()
	var ticket=trace.reserve(45,hit)
	var start=Vector3(.0,1.47,11.)
	trace.launch(stage,start,start.direction_to(Vector3.ZERO),Vector3.ZERO,Style.ROOF,ticket)
	expect(trace.draw(.0).is_empty() and not hit.has("grit"),"No impact on a frozen trace")
	trace.draw(.005)
	var due=trace.draw(.3)
	expect(due.size()==1 and hit.get("grit",Vector3.ZERO).y==Style.ROOF and hit.grit.z<-.91 and trace.draw(.52).is_empty(),
		"Only a delivered shot supplies the dust signature")
	clouds.strike(hit,Vector3.ZERO,target,8.,eye,grains)
	expect(clouds.strikes==1 and clouds.active.size()==2,"One two-part contact")
	for i in 80: clouds.running(Vector3.ZERO,Vector3.RIGHT,8.,.96,true,8.)
	expect(clouds.wakes==42 and clouds.active.size()<clouds.LIMIT/2,"Wake reserve leaves room for impacts")
	for i in 75: clouds.strike({type="blast",radius=4.},Vector3.ZERO,null,8.1,eye,grains)
	clouds.draw(8.54,camera)
	expect(clouds.active.size()==clouds.LIMIT and clouds.last_deep==clouds.DEEP and clouds.wakes==0,"Saturating impacts stay bounded")
	clouds.clear()
	expect(clouds.wakes==0 and clouds.active.is_empty() and clouds.serial==0,"Course change clears rolls")


func _ports(stage,camera):
	var gas=Motors.new()
	gas.bind(stage)
	var model=Model.new()
	stage.add_child(model)
	model.add_child(model.body)
	model.body.rotation=Vector3(.146,.737,-.091)
	model.body.position=Vector3(2.,1.,3.)
	var units=0
	var total=0
	for role in [2,3,9,13,14,15]:
		for side in 4:
			var k=10*role+side
			var vents=Vents.for_body(k)
			if vents.is_empty(): continue
			var paint=Color(Column.COATS[90+side if role==15 else k][0])
			var metal=Vents.new().form(k,paint)
			var bare=k in [30,143]
			expect((bare and not metal) or (metal and metal.get_surface_count()==1), "Body fittings %d"%k)
			var e={design=role,id=k,faction=side,vel=Vector2.ZERO}
			gas.begin()
			gas.drive(e,model,.0,false,5.)
			e.vel=Vector2(2.4,1.6)
			gas.begin()
			gas.drive(e,model,.17,false,6.)
			if gas.count==vents.size() and gas.state[k].load>.81: units+=1
			for j in vents.size():
				var origin=model.body.to_global(vents[j][0])
				var file=gas.released[gas.released.size()-vents.size()+j]
				if origin.distance_to(file.origin)<.81 and origin.distance_to(file.origin)>.02: total+=1
	expect(units==24 and total==25,"All outlets follow the suspended shell, including the pair")
	expect(Vents.new().form(20,Color("9f906f"),true).get_surface_count()==1,"Upper smoke fittings")
	gas.clear()
	var e={id=51,vel=Vector2.ZERO,visible=true,hp=91.,building=false,design=2,kind=2,faction=2}
	stage.sim.entities[e.id]=e
	var nodes={e.id:model}
	gas.begin()
	gas.draw(stage,nodes,camera)
	expect(gas.count==1 and not gas.serial,"Held idle source without replaying a start")
	stage.now=.37
	e.vel=Vector2(3.,.0)
	gas.begin()
	gas.draw(stage,nodes,camera)
	var old=gas.released.back().origin
	var pulses=gas.serial
	expect(pulses>1 and pulses<=5 and gas.released.front().start<gas.released.back().start,
		"A long frame covers the visible interval with distinct births")
	model.body.position+=Vector3.BACK*2.
	gas.begin()
	gas.draw(stage,nodes,camera)
	expect(gas.serial==pulses and gas.released.back().origin==old,"Detached plume stays in the field")
	e.visible=false
	gas.begin()
	gas.draw(stage,nodes,camera)
	expect(not gas.count and gas.state.is_empty() and gas.released.size()==pulses,"Hidden motor stops adding exhaust")
	stage.now=5.
	gas.begin()
	gas.draw(stage,nodes,camera)
	expect(gas.released.is_empty(),"Visible remnant expires")
	for i in 500:
		gas.puff(Vector3.ZERO,5.,1.,2.,.3,.5,Vector3.UP)
		gas.jet(Vector3.ZERO,Vector3.BACK,.35,.234,.8,.41,.24)
	expect(gas.released.size()==gas.CAP and gas.count==gas.ACTIVE,"Large groups cannot exceed either pool")
	gas.clear()
	expect(not gas.count and gas.released.is_empty() and gas.state.is_empty(),"No persistent motor on a new field")


func exercise():
	var stage=Stage.new()
	root.add_child(stage)
	var camera=Camera3D.new()
	stage.add_child(camera)
	camera.position=Vector3(4.,4.,11.)
	camera.look_at(Vector3.ZERO)
	_shots(stage,camera)
	_ports(stage,camera)
	stage.free()
	print("END failures=",failures)
	quit(failures)
