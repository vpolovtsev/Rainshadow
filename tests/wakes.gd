extends SceneTree
# [FICTIONAL] Test the distance accumulators with real MultiMesh submissions.
const Wake=preload("res://code/atmos/ground_wake.gd")
var failures=0


class Rain:
	func depth_at(_p): return .084


class Surface:
	var rain
	var ruts=preload("res://code/terrain/ruts.gd").new()
	func height(p:Vector2): return -.04*p.y+.017*p.x
	func soft_ground(p:Vector2): return .0 if p.x<.0 else 1.


class Stage extends Node3D:
	var sim={cfg={region=3,seed=17091}}
	var terrain=Surface.new()
	var quality=2
	var climate=1


class Ride extends Node3D:
	var path=Vector2.ZERO
	var imprint_width=.53
	var belts=true
	func front_contact(side:int): return to_global(Vector3(1.43*side,.0,-2.52))
	func rear_contact(side:int): return to_global(Vector3(1.43*side,.0,2.52))


func expect(ok,what):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",what)


func _initialize(): call_deferred("exercise")


func _vehicle(stage,wake,camera):
	var ride=Ride.new()
	stage.add_child(ride)
	var state={}
	wake.wheel(ride,state,.0,12.)
	for i in range(1,31):
		ride.path+=Vector2.ONE*.196
		ride.position.z-=.196
		wake.wheel(ride,state,i/30.,12.)
	expect(wake.issued[Wake.SHOE]>=8 and wake.issued[Wake.TRAIL]>=3,"compact and suspended layers on the observed path")
	var sides=true
	for c in wake.active:
		if c.origin.x<.0 or c.cold: sides=false
	expect(sides,"only the off-road belt releases heavy dust")
	var count=wake.serial
	for i in range(1,22): wake.wheel(ride,state,1.+i/30.,12.)
	ride.position.x+=58.
	ride.path+=Vector2.ONE*58.
	wake.wheel(ride,state,1.75,12.)
	expect(wake.serial==count,"stationary contact and a jump do not draw a trail")
	for i in range(1,8):
		ride.position.z+=.2
		ride.path-=Vector2.ONE*.2
		wake.wheel(ride,state,1.75+i/30.,12.)
	expect(wake.serial>count and wake.active[-1].origin.z>ride.position.z,"reverse motion lifts the opposite end")
	wake.draw(2.,camera)
	var issued=wake.serial
	var first=wake.visible[0]
	var pos=first.position
	var turn=first.data
	wake.draw(2.,camera)
	expect(first.position==pos and first.data==turn and wake.serial==issued and wake.columns.visible_instance_count>0,
		"a held clock preserves phase, location and population")
	wake.draw(2.21,camera)
	expect(first.position!=pos or first not in wake.active,"loose dust leaves the contact patch")
	wake.draw(15.,camera)
	expect(wake.active.is_empty() and wake.veil.visible_instance_count==0 and wake.columns.visible_instance_count==0 and
		wake.shadows.visible_instance_count==0,"retire all three draw layers")
	ride.free()


func _run_pass(stage,wake,steps:int):
	wake.clear()
	var state={}
	var ride=Ride.new()
	stage.add_child(ride)
	ride.position.x=6.
	for i in range(steps+1):
		var stamp=1.721*float(i)/steps
		ride.path=Vector2.ONE*stamp*8.093
		ride.position.z=-ride.path.x
		wake.wheel(ride,state,stamp,11.)
	var slots=[[],[]]
	var valid=true
	for c in wake.active:
		var side=0 if c.origin.x<6. else 1
		slots[side].append(Vector4(c.origin.x,c.origin.z,c.start,c.mode))
		if c.mode==Wake.TRAIL:
			var ground_z=-8.093*(c.start-.082)+2.52
			valid=valid and absf(ground_z-c.origin.z)<.001
		valid=valid and absf(c.origin.x-6.)>1.43
	expect(valid and slots[0].size()==slots[1].size() and slots[0].size()>31,"Matched left and right contact curves at %d updates"%steps)
	ride.free()
	return slots


func _frequency(stage,wake,camera):
	var slow=_run_pass(stage,wake,8)
	var fast=_run_pass(stage,wake,137)
	var same=true
	for j in 2:
		same=same and slow[j].size()==fast[j].size()
		for i in mini(slow[j].size(),fast[j].size()):
			same=same and slow[j][i].distance_to(fast[j][i])<.001
	expect(same,"The same meters release in the same places and at the same times across a 17-fold cadence change")
	var n=wake.active.size()
	wake.draw(1.72,camera)
	var active=wake.active.size()
	var present=wake.columns.visible_instance_count
	camera.rotation.y=PI
	wake.draw(1.72,camera)
	expect(active<=n and present>0 and wake.active.size()==active and wake.visible.is_empty() and
		not wake.shadows.visible_instance_count,"Looking away frees draw slots and retains cloud ages")
	camera.rotation.y=.0
	wake.draw(1.72,camera)
	expect(wake.columns.visible_instance_count==present,"The same rolls appear on looking back")
	wake.clear()
	var ride=Ride.new()
	stage.add_child(ride)
	ride.position.x=7.
	var state={}
	for i in 8:
		ride.path=Vector2(.0,i*.316)
		wake.wheel(ride,state,i*.047,9.)
	var right=true
	for c in wake.active:
		right=right and c.origin.x>8.43
	expect(right and wake.active.size()>=4,"A one-sided pivot lifts only the moving track")
	ride.free()


func _pressure(wake,camera):
	var push=preload("res://code/atmos/pulse.gd")
	wake.clear()
	wake.tread(Vector2(3.,.0),.0,5.,1.)
	if wake.active.is_empty():
		expect(false,"A loose boot cloud for a blast")
		return
	var c=wake.active[0]
	wake.draw(.11,camera)
	var p=c.position
	var at=p-Vector3.RIGHT*1.22
	expect(push.push(wake.active,.11,at,1.1,1.47)==0 and not c.pulse,"Outside the burst the original trajectory remains")
	expect(push.push(wake.active,.11,at,6.1,1.47)==1 and c.pulse.offset(.11)==Vector3.ZERO,"The wind passes the cloud without an instantaneous jump")
	wake.draw(.23,camera)
	var center=c.position
	var intensity=c.data.b
	var shape=c.size
	var impulse=c.pulse
	c.pulse=null
	wake.draw(.23,camera)
	expect((center-c.position).x>.256 and intensity<c.data.b and shape.x>c.size.x,"Air motion widens and thins the travelling dust")
	c.pulse=impulse
	wake.draw(.23,camera)
	expect(c.position==center and c.data.b==intensity,"A second view cannot push the particles twice")
	# From inside, through the transition zone and on to a high
	# camera, release a single optical depth. No angle refreshes it.
	var old=camera.transform
	var exact=true
	var blended=0
	var far=0
	for j in 62:
		camera.position=center+Vector3(.0,.78,.63)*(.025+j*.271)
		camera.look_at(center)
		wake.draw(.23,camera)
		var low=wake.veil.visible_instance_count
		var high=wake.columns.visible_instance_count
		if low and high: blended+=1
		if low and not high: far+=1
		exact=exact and (low or high) and c.position==center and c.data.b==intensity and c.deep>=.0 and c.deep<=1.
	expect(exact and blended>0 and far>8,"Inspect a single displaced cloud from inside it to the far layer")
	camera.transform=old
	wake.clear()


func _compaction(stage,wake):
	wake.clear()
	var p=Vector2(5.,2.)
	var bare=wake.release(p)
	var lane=stage.terrain.ruts
	lane.lay(p-Vector2.DOWN,p+Vector2.DOWN,.55,.0,.91,true)
	lane.publish()
	var compact=wake.release(p)
	var lip=wake.release(p+Vector2.RIGHT*.323)
	expect(compact<.36*bare and lip>bare,"Less material down a rut and more in its pushed-up shoulder")
	wake.climate=3
	var hard=wake.release(p)
	var powder=wake.release(p+Vector2.RIGHT)
	var icy=wake.release(-p)
	expect(hard<.16*powder and icy<.08*powder and powder>.57,"Marked snow and hard lanes shed less than open powder")
	lane.erase(p,2.)
	expect(is_equal_approx(wake.release(p),powder),"Disturbed ground removes the old compression")
	wake.climate=1


func _weather(stage,wake,camera):
	wake.clear()
	var state={}
	var hub=Vector3(15.,4.,.0)
	wake.rotor(hub,7.,1.,1.,25.,state,.0,20.)
	wake.rotor(hub,7.,.0,1.,2.,state,.03,20.)
	expect(wake.active.is_empty(),"high pass or parked blades cannot lift a bank")
	for i in 55: wake.rotor(hub,7.,.933,.87,3.,state,.067*i,24.)
	var open=true
	for c in wake.active:
		if Vector2(c.origin.x-15.,c.origin.z).length()<3.9: open=false
	wake.draw(3.648,camera)
	expect(open and wake.issued[Wake.ROTOR]>20 and wake.shadows.visible_instance_count>0,"hover over loose soil leaves the patch under the hub clear")
	wake.clear()
	wake.climate=2
	var boot=Vector2(7.,1.)
	wake.tread(boot,1.,12.,1.)
	wake.climate=1
	stage.terrain.rain=Rain.new()
	wake.tread(boot,1.,12.,1.)
	expect(wake.active.is_empty(),"rain and standing water suppress dry dust")
	stage.terrain.rain=null
	wake.climate=3
	wake.tread(boot,1.,12.,1.)
	expect(wake.active.size()==1 and wake.active.front().cold,"a boot releases cold powder")
	for i in 8:
		var id={}
		for j in 120:
			wake.rotor(hub+Vector3.RIGHT*i,7.,1.,.944,2.,id,j*.073,29.)
	wake.draw(7.63,camera)
	expect(wake.active.size()<=Wake.LIMIT and wake.columns.visible_instance_count<=Wake.DEEP[2] and
		wake.shadows.visible_instance_count<=Wake.SHADOW[2],"independent bounds survive a busy landing field")
	wake.level(0)
	expect(wake.active.is_empty() and not wake.shadows.visible_instance_count and not wake.serial,"Fast clears the close layers")


func exercise():
	var stage=Stage.new()
	root.add_child(stage)
	var camera=Camera3D.new()
	camera.position=Vector3(2.,4.,10.)
	stage.add_child(camera)
	var wake=Wake.new()
	wake.bind(stage)
	_vehicle(stage,wake,camera)
	_frequency(stage,wake,camera)
	_pressure(wake,camera)
	_compaction(stage,wake)
	_weather(stage,wake,camera)
	stage.free()
	print("END failures=",failures)
	quit(1 if failures else 0)
