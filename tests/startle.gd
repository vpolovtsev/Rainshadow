extends SceneTree
# [FICTIONAL] Exercise the production skeleton, chest-space contacts,
# planted feet and an independent duplicate without the presentation cue.
const People=preload("res://code/people.gd")
const Book=preload("res://code/book.gd")
const Startle=preload("res://code/people/startle.gd")
var failures=0
var max_slide=.0
var max_contact=.0
var high=.0
var tilt=.0
var low=.0
var bound=.0
var skew=.0
var released=true
var frozen=true
var distance=true
var response=true
var steps=true
var identical=true

func _initialize(): call_deferred("exercise")
func height(p): return .064*p.x-.038*p.y
func expect(actual,label):
	if not actual: failures+=1
	print("PASS " if actual else "FAIL ",label)

func _head(a):
	return a.rig.get_bone_global_pose(a.bones[4])

func _walk(actor,t:float,age:float,speed:float,dt:float):
	var dest=Vector2(-1.4,3.2-speed*t)
	actor.advance(dest,.0,speed,self,dt,age+t,2.)

func _one(people,f:int,design:int,speed:float,slot:int,rate:int):
	var e={id=79+f*19,kind=int(design==1),design=design,spec=Book.unit(design,f),count=3,yaw=.0,faction=f}
	var reacted=people.spawn(e)
	var control=people.spawn(e)
	root.add_child(reacted)
	root.add_child(control)
	var actor=reacted.members[slot]
	var neutral=control.members[slot]
	var dt=1./float(rate)
	var start=18.6+f*.79
	for i in range(-rate,1):
		_walk(actor,i*dt,start,speed,dt)
		_walk(neutral,i*dt,start,speed,dt)
	var marker=actor.location+Vector2(-4.2,.79)
	distance=distance and not Startle.cue(actor,marker+Vector2(60.,0.),start,16.,1.)
	var did=Startle.cue(actor,marker,start,16.,1.)
	if not did:
		expect(false,"Trigger in a standing or moving group")
		reacted.free()
		control.free()
		return
	var shot=actor.startle
	var instant=actor.body.get_instance_shader_parameter(&"startle_time")
	identical=identical and instant.is_equal_approx(Vector3(shot.start,shot.rate,shot.strength))
	identical=identical and not Startle.cue(actor,marker,start+.041,16.,1.) and shot==actor.startle
	var drop=.0
	var rise=.0
	var peak_head=.0
	var peak_body=.0
	var when_head=.0
	var when_body=.0
	var residual=.0
	var previous=_head(actor)
	for i in range(1,rate*3+1):
		var t=i*dt
		_walk(actor,t,start,speed,dt)
		_walk(neutral,t,start,speed,dt)
		var h=_head(actor)
		var twin=_head(neutral)
		var d=twin.origin.y-h.origin.y
		var dip=neutral.hip_height-actor.hip_height
		drop=maxf(drop,d)
		bound=maxf(bound,absf(h.origin.y-previous.origin.y))
		tilt=maxf(tilt,rad_to_deg(h.basis.get_rotation_quaternion().angle_to(twin.basis.get_rotation_quaternion())))
		previous=h
		var hand=actor.rig.get_bone_pose_position(actor.bones[6])-actor.gear.sockets[0][0]
		rise=maxf(rise,hand.y)
		if hand.y>peak_head:
			peak_head=hand.y
			when_head=t
		if dip>peak_body:
			peak_body=dip
			when_body=t
		var a=actor.left.foot.distance_to(neutral.left.foot)
		var b=actor.right.foot.distance_to(neutral.right.foot)
		max_slide=maxf(max_slide,maxf(a,b))
		steps=steps and h.is_finite() and actor.location==neutral.location and actor.heading==neutral.heading and actor.cycle==neutral.cycle
		if actor.gear.kit.begins_with("carry"):
			var root_pose=actor.rig.get_bone_global_pose(actor.bones[2])*actor.gear.model.transform
			for side in 2:
				var wrist=actor.rig.get_bone_global_pose(actor.bones[8+3*side]).origin
				max_contact=maxf(max_contact,wrist.distance_to(root_pose*actor.gear.cuffs[side]))
		if i==roundi(.233*rate):
			var leg=actor.left.foot
			var live=actor.startle
			var saved=live.shift
			_walk(actor,t,start,speed,.0)
			frozen=frozen and h==_head(actor) and leg==actor.left.foot and live==actor.startle and live.shift==saved
		residual=h.origin.distance_to(twin.origin)
	high=maxf(high,rise)
	low=maxf(low,drop)
	skew=maxf(skew,residual)
	response=response and when_body>when_head and rise>.019 and drop>.052
	released=released and actor.startle==null and actor.body.get_instance_shader_parameter(&"startle_time").z==0. and residual<.0005
	Startle.cue(actor,actor.location+Vector2.LEFT,start+3.1,16.,1.)
	_walk(actor,3.35,start,speed,dt)
	reacted.hide()
	released=released and not actor.startle and actor.waiting and actor.rig.get_bone_pose_position(actor.bones[6])==actor.gear.sockets[0][0]
	reacted.free()
	control.free()

# [FICTIONAL] A recovery has one optional stepping foot. It must defer
# to the ordinary stride if the player gives a move during that step.
const Recover=preload("res://code/people/recover.gd")
var signals=true
var tracking=true
var growing=true
var interrupted=0
var planted=0
var rise_toe=.0
var grip=.0
var leg_drift=.0
var footprint_peak=.0
var taken={}


func _catch(people,j:int,speed:float,move:bool):
	var f=j%4
	var e={id=511+j*7,kind=0,design=0,spec=Book.unit(0,f),count=5,yaw=.0,faction=f}
	var section=people.spawn(e)
	root.add_child(section)
	var actor=section.members[j%5]
	var rate=60 if j%3==0 else 30
	var dt=1./float(rate)
	var clock=13.72
	for k in range(-rate,1): _walk(actor,k*dt,clock,speed,dt)
	var cue=Recover.react(actor,clock,Vector3.FORWARD,.82,j+147,j)
	if not cue:
		expect(false,"trigger recovery")
		section.free()
		return
	var boot=cue.recovery_boot
	var finger=actor.body.get_instance_shader_parameter(&"startle_time")
	signals=signals and finger.is_equal_approx(Vector3(cue.start,cue.rate,cue.strength))
	signals=signals and not Recover.react(actor,clock+.15,Vector3.RIGHT,.95,1)
	taken[cue.take+int(cue.reflected)*15]=true
	var stable=actor.right if boot==actor.left else actor.left
	var stand=stable.foot
	var when=-1.
	var lifted=false
	var landed=false
	var path=Vector2(-1.4,3.2)
	var pace=speed
	for i in range(1,rate*3+1):
		var t=i*dt
		if move and boot and when<.0 and not boot.bearing:
			pace=2.52
			when=t
		path.y-=pace*dt
		actor.advance(path,.0,pace,self,dt,clock+t,1.)
		tracking=tracking and _head(actor).is_finite() and actor.location.distance_to(path)<.48
		if boot and cue.recovery_boot and actor.startle:
			leg_drift=maxf(leg_drift,stable.foot.distance_to(stand))
			rise_toe=maxf(rise_toe,boot.clearance)
			footprint_peak=maxf(footprint_peak,boot.foot.distance_to(cue.footprint))
			if not boot.bearing: lifted=true
			if lifted and boot.bearing: landed=true
			growing=growing and stable.bearing
		if not boot: tracking=tracking and speed>.0 and not cue.recovery_boot
		if i==roundi(.267*rate):
			var pose=_head(actor)
			var foot=actor.left.foot
			actor.advance(path,.0,pace,self,.0,clock+t,1.)
			signals=signals and pose==_head(actor) and foot==actor.left.foot
		var item=actor.rig.get_bone_global_pose(actor.bones[2])*actor.gear.model.transform
		for side in 2:
			var wrist=actor.rig.get_bone_global_pose(actor.bones[8+3*side]).origin
			grip=maxf(grip,wrist.distance_to(item*actor.gear.cuffs[side]))
	if boot and not move and landed and actor.left.bearing and actor.right.bearing: planted+=1
	if when>=.0 and not cue.recovery_boot and actor.stepping: interrupted+=1
	signals=signals and not actor.startle and actor.body.get_instance_shader_parameter(&"startle_time").z==.0
	signals=signals and Recover.react(actor,clock+3.07,Vector3(1.,.0,.25),.91,3)!=null
	section.free()


func exercise():
	var people=People.new()
	for f in 4:
		_one(people,f,0,.0,f%3,30)
		_one(people,f,0,1.18,(f+1)%3,60)
		_one(people,f,1,2.87,1,30)
		_one(people,f,10,.0,0,30)
		_one(people,f,12,.0,1,30)
	for j in 30:
		_catch(people,j,.0,false)
		_catch(people,j,1.34 if j%2 else 2.83,false)
		if j<15: _catch(people,j,.0,true)
	print("Steps ",planted," interrupted ",interrupted," drift ",leg_drift," lift ",rise_toe,
			" shift ",footprint_peak," grip ",grip)
	expect(taken.size()==30 and signals,"measure all thirty mirrored reactions, held clock and blink reset")
	expect(growing and leg_drift<.0001 and rise_toe>.01 and footprint_peak>.06 and planted>20,
			"recovery keeps one foot down and regathers the lifted boot")
	expect(tracking and interrupted>=10,"an order can interrupt a step and a runner keeps the stride")
	expect(grip<.009,"both wrists stay at the grips")
	expect(distance and identical,"Gate distant and repeated cues and share one blink timestamp")
	expect(response and high<.059 and low<.45,"Early shoulder lift %.4f followed by a head drop of up to %.4f"%[high,low])
	expect(max_slide<.0001 and steps,"Original contacts and travel through a held pose, walk and faster gait %.6f"%max_slide)
	expect(max_contact<.008,"Hands follow the chest-space points within %.5f"%max_contact)
	expect(frozen,"A held cue leaves the actual bone transforms alone")
	expect(released,"Clear the overlay on recovery or hiding. Final head difference %.6f"%skew)
	print("Peak head rotation vs regular pose %.4f and height change per frame %.5f"%[tilt,bound])
	print("END failures=",failures)
	quit(int(failures>0))
