extends SceneTree
# [FICTIONAL] Mouth registration, twist, release, cooling and wear.
# All motion is expressed in the illustration's local coordinates.
const Stream=preload("res://code/atmos/motors.gd")
const Vents=preload("res://code/column/vents.gd")
const Rolls=preload("res://code/atmos/exhaust_rolls.gd")
const Damage=preload("res://code/aftermath.gd")
var failures=0


class Stage extends Node3D:
	var sim={cfg={region=3,seed=17091},entities={}}
	var climate=1
	var quality=1
	var now=.0


class Pose extends Node3D:
	var body=Node3D.new()
	var upper=Node3D.new()
	var mount={parts=[body,upper]}


var field=Stage.new()
var model=Pose.new()
var eye=Camera3D.new()
var gas=Stream.new()
var unit={id=7,kind=2,design=2,faction=1,hp=100.,max_hp=100.,vel=Vector2(3.,.0),building=false,visible=true}


func expect(ok,condition):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",condition)


func _initialize():
	call_deferred("exercise")


func _tick(t:float):
	field.now=t
	gas.begin()
	gas.draw(field,{7:model},eye)


func _run(n:int):
	gas.clear()
	gas.rng.seed=7
	for j in n+1:
		var t=.32*j/n
		model.position=Vector3.RIGHT*t*3.
		_tick(t)
	return gas.released.duplicate()


func _timing():
	var a=_run(1)
	var b=_run(8)
	var good=a.size()==b.size() and a.size()>=4
	for i in mini(a.size(),b.size()):
		good=good and is_equal_approx(a[i].start,b[i].start)
		good=good and a[i].origin.distance_to(b[i].origin)<.00004
		good=good and a[i].position.distance_to(b[i].position)<.00004
	expect(good,"Same turns and birth positions in a long frame and eight short ones")
	expect(b[0].origin.x>b[1].origin.x+3. and b[0].start==b[1].start,"Two ports, one clock")
	var prev=gas.serial
	model.position=Vector3(-12.,.0,2.)
	_tick(.37)
	expect(gas.serial==prev and gas.released.front().origin==a[0].origin,"No bridge across a new pose")
	_tick(.42)
	expect(gas.serial>prev and gas.released.back().origin.x< -10.,"New pose owns new curls")
	prev=gas.serial
	_tick(1.2)
	expect(gas.serial==prev,"A dropped beat does not refill an old path")
	_tick(1.4)
	prev=gas.serial
	for j in 6: _tick(1.4)
	expect(gas.serial==prev,"Hold freezes the pulse clock")
	var detached=gas.released.back()
	var parked=detached.origin
	var port=gas.state[7].ports.front().point
	unit.vel=Vector2(-3.,.0)
	model.position.x-=.81
	_tick(1.67)
	var nozzle=gas.state[7].ports.front()
	expect(gas.serial>prev and is_equal_approx(nozzle.point.x,port.x-.81) and nozzle.bias.x>.0
		and detached.origin==parked,"Reversing out of a hold changes the wake, never the released position")
	model.position=Vector3.ZERO


func _damage():
	var port=Vents.for_body(21)[0][0]
	var marks={local=port,group=0,shell=model.body,marks=[Vector4(port.x,port.y,port.z,.23),null,null,null],
		groups=PackedInt32Array([0,-1,-1,-1])}
	model.set_meta(&"surface_wear",marks)
	gas.clear()
	unit.vel=Vector2.ZERO
	unit.hp=56.
	_tick(2.)
	var state=gas.state[7]
	expect(state.ports[0].stress>.45 and state.ports[1].stress==.0 and gas.count==2,
		"One fixed mark darkens only the adjacent outlet")
	marks.groups[0]=1
	marks.group=1
	unit.hp=12.
	_tick(2.06)
	var first=state.leak.last
	expect(state.ports[0].stress==.0 and gas.owns_damage(7) and gas.count==3,
		"The upper carries its own stream without staining the engine")
	expect(gas.released.back().fire>.43 and gas.released.back().origin.distance_to(first)<.4,
		"Recent severe contact supplies the hot core")
	expect(gas.shining==1 and gas.lamps[0].visible and gas.lamps[0].global_position.distance_to(first)<.68,
		"Localized light on the struck surface")
	var bulb=gas.lamps[0].global_position
	_tick(2.06)
	expect(bulb==gas.lamps[0].global_position,"The firelight clock stops with the field")
	model.upper.rotation.y=.51
	_tick(2.22)
	expect(state.leak.last.distance_to(first)>.8 and state.leak.last.distance_to(Damage.contact(model))<.061,
		"Upper rotates away from the registered shell")
	expect(gas.lamps[0].global_position.distance_to(bulb)>.7,"Firelight follows the upper")
	var n=gas.serial
	marks.local=Vector3(-2.,1.,-.3)
	_tick(2.22)
	expect(state.leak.last.distance_to(first)>3. and gas.serial==n,
		"A second panel has no connecting stroke on hold")
	_tick(2.35)
	expect(gas.released.back().origin.distance_to(state.leak.last)<.51,"The leak restarts on the new panel")
	gas.begin()
	for j in gas.ACTIVE: gas.jet(Vector3.ZERO,Vector3.UP,.12,.82,.3,.1,.4)
	gas.draw(field,{7:model},eye)
	expect(not gas.owns_damage(7) and gas.count==gas.ACTIVE,"A full nozzle pool leaves the general smoulder enabled")
	_tick(2.4)
	unit.hp=100.
	_tick(2.5)
	expect(not gas.shining and not gas.lamps[0].visible,"No residual light after repair")
	expect(not gas.owns_damage(7) and not state.leak and gas.count==2,"Repair stops the source")
	unit.hp=12.
	_tick(2.6)
	gas.level(0)
	_tick(2.7)
	expect(not gas.owns_damage(7) and gas.fog.visible_instance_count>0 and not gas.rolls.core.visible_instance_count,
		"Fast draws cooling sheets and keeps the distant path for damage")
	gas.level(1)
	_tick(2.81)
	expect(gas.owns_damage(7) and gas.rolls.core.visible_instance_count>0 and not gas.fog.visible_instance_count,
		"High resumes the original field")
	var hot=gas.released.back()
	model.hide()
	_tick(2.9)
	expect(not gas.owns_damage(7) and not gas.state.has(7) and gas.released.has(hot),
		"Hidden vehicle stops emitting, old plume remains")
	model.show()
	_tick(3.)
	unit.hp=.0
	_tick(3.1)
	expect(not gas.count and not gas.state.has(7) and not gas.owns_damage(7),"Wreck has no live exhaust")
	_tick(12.)
	expect(gas.released.is_empty() and not gas.rolls.core.visible_instance_count and
		not gas.rolls.veil.visible_instance_count and not gas.rolls.shadow.visible_instance_count,
		"Last curl clears all meshes")
	unit.hp=100.
	model.remove_meta(&"surface_wear")


func _cold():
	gas.clear()
	unit.faction=0
	_tick(13.)
	_tick(13.27)
	expect(gas.count==1 and gas.released.is_empty(),"A healthy warm turbine idles on heat")
	field.climate=3
	_tick(13.57)
	var c=gas.released.back()
	Rolls.place(c,.01)
	var early=c.data
	Rolls.place(c,.31)
	expect(c.vapor>.9 and c.data.a>early.a and c.data.b>early.b,
		"Cold vapor develops downstream")
	var low=c.position.y
	var width=c.size.x
	Rolls.place(c,c.span*.85)
	expect(c.position.y>low and c.size.x>width and c.data.b<.071,"Rolls rise, spread and thin")
	field.climate=1
	gas.clear()
	unit.visible=false
	gas.puff(Vector3.UP,13.985,4.,1.,1.73,.16,Vector3.UP*.7,.21,.0,.82)
	var fire=gas.released.back()
	for j in 440:
		gas.puff(Vector3(sin(j)*.724,1.,cos(j)*.42),14.+j*.0008,2.,1.3,
			float(j%47)/35.+.06,.3,Vector3.UP*.3)
	expect(gas.released.has(fire),"Light engine pulses do not erase a fresh burn in a crowd")
	for q in [1,2]:
		gas.level(q)
		_tick(14.64)
		var pool=gas.rolls
		expect(gas.released.size()==gas.CAP and pool.core.visible_instance_count>0 and
			pool.core.visible_instance_count<=Rolls.DEEP[q] and pool.shadow.visible_instance_count<=Rolls.CAST[q] and
			pool.veil.visible_instance_count>110,"Bounded close, veil and projected shade %d"%q)
	eye.rotate_y(PI)
	_tick(14.64)
	expect(not gas.rolls.core.visible_instance_count and not gas.rolls.veil.visible_instance_count and
		not gas.rolls.shadow.visible_instance_count,"Offscreen batches retire even on hold")
	gas.clear()


func _convoy():
	unit.visible=true
	unit.faction=2
	model.set_meta(&"surface_wear",{local=Vector3.LEFT,group=-1,shell=model.body,
		marks=[Vector4(-1.,.0,.0,.134)],groups=PackedInt32Array([-1])})
	var fleet={}
	for i in 82:
		var e=unit.duplicate()
		e.id=16777217+i
		if i==81: e.hp=12.
		field.sim.entities[e.id]=e
		fleet[e.id]=model
	gas.begin()
	gas.draw(field,fleet,eye)
	expect(gas.owns_damage(16777298) and gas.count==gas.ACTIVE and gas.state.size()==82,
		"A late damaged model gets a nozzle in front of undamaged peers")
	for e in field.sim.entities.values(): e.hp=9.
	for tier in [1,2,0,1]:
		gas.level(tier)
		gas.begin()
		gas.draw(field,fleet,eye)
		var lights=0
		for lamp in gas.lamps:
			if lamp.visible: lights+=1
		expect(lights==gas.LIGHTS[tier] and gas.shining==lights,"Local light budget %d"%tier)
	model.remove_meta(&"surface_wear")
	gas.clear()


func _depth():
	var film=preload("res://code/atmos/billows.gd")
	for count in [0,1,2,23,24,26,64,192,224,268,620,1024]:
		var a:Array=[]
		for j in count:
			var c=film.Cloud.new()
			c.key=100000+count-j
			c.distance=2. if j%3==2 else sin(j*31.237)*413.
			a.append(c)
		var b=a.duplicate()
		b.sort_custom(film._order)
		film.depth_sort(a)
		expect(a==b,"Ordering with repeats and signed distances %d"%count)


func exercise():
	root.add_child(field)
	field.add_child(eye)
	field.add_child(model)
	model.add_child(model.body)
	model.body.add_child(model.upper)
	model.body.rotation=Vector3(.051,-.18,-.042)
	field.sim.entities[unit.id]=unit
	eye.position=Vector3(3.,3.4,9.)
	eye.look_at(Vector3.UP*1.36)
	gas.bind(field)
	_depth()
	_timing()
	_damage()
	_cold()
	_convoy()
	field.free()
	print("END failures=",failures)
	quit(failures)
