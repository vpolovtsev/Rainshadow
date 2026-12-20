extends Node3D
# [FICTIONAL] The visible occupants carry two actual course meshes. This
# presentation borrows the room progress, never advances it or spawns units.
const Props=preload("res://code/fieldwork.gd")
const Load=preload("res://code/people/load.gd")
var crew
var faction:int
var stands=[]
signal contact(point:Vector3,take:String,level:float)
var footfalls={}
var passage
var occupant=0
var last=-1.
const TOUCH=.019

# [FICTIONAL] Slow the load over the wall, let it fall the last hand's
# breadth and spread briefly on contact. The last two values fix the
# pressed base and width centre in the row's local coordinates.
static func settle(age:float,pivot:Vector3) -> Vector4:
	var descent=smoothstep(-.028,.0,age)
	var fall=clampf(age/TOUCH,.0,1.)
	var gap=.091*(1.-descent)+.119*(1.-fall*fall)
	var squeeze=smoothstep(TOUCH,TOUCH+.008,age)*(1.-smoothstep(TOUCH+.008,.065,age))
	return Vector4(gap,.096*squeeze,pivot.y-.107,pivot.z)

func setup(people,id:int,house:int,size:int):
	faction=house
	crew=people.spawn({id=abs(id)+5203,faction=faction,kind=0,design=Load.PORTER,yaw=0.,count=size,spec={count=size}})
	add_child(crew)
	for actor in crew.members:
		var rest=Node3D.new()
		add_child(rest)
		stands.append(rest)
		actor.gear.station=rest
		actor.scan=0.

func _exit_tree():
	if passage: passage.stop()

func go_inside(room,site,terrain):
	# Enter with these same bodies, heights, locks and empty hands.
	var state={id=room.id,door=room.threshold,count=crew.members.size()}
	for actor in crew.members:
		actor.gear.handling=false
		actor.gear.job.pose(1.)
		actor.gear.model.visible=false
	passage=preload("res://code/hamlet/passage.gd").new()
	var apron=2.91 if room.facility in [0,1] else 1.93
	if room.bay: apron=3.986 if room.facility in [2,3] else 3.012
	passage.begin(room,crew,state,site,terrain,true,-1.,apron)

func pose(pieces,terrain,t:float,dt:float,clock:float,distance:float):
	var elapsed=dt
	if last>=.0 and t>=last: elapsed=maxf(dt,minf(.135,(t-last)*6.))
	for i in crew.members.size():
		var actor=crew.members[i]
		var block=pieces[i*2]
		var finish=Props.HANDOFF[i]
		var seat=Props.seats[i]
		var joint=stands[i]
		# Give the wrist IK and the wall vertices the same displacement.
		var press=settle(t-finish,seat)
		block.set_instance_shader_parameter(&"press",press)
		seat.y+=press.x-press.y*(seat.y-press.z)
		joint.global_transform=block.global_transform*Transform3D(Basis.IDENTITY,seat)
		# A short run-in, a loaded walk and one decelerating step. The
		# workers split towards opposite ends after their palms clear.
		var phase=clampf((t-.016*i)/(finish-.159-.016*i),0.,1.)
		var speed=minf(1.,minf(phase/.146,(1.-phase)/.183))
		var carried=phase-.073
		if phase<.146: carried=.5*phase*phase/.146
		elif phase>.817: carried=.8355-.5*(1.-phase)*(1.-phase)/.183
		var hand=t-finish
		var withdraw=smoothstep(.141,.413,hand)
		var turn=smoothstep(.081,.221,hand)
		var side=1. if i==0 else -1.
		var face=block.rotation.y+PI
		var approach=Vector2(sin(face),cos(face))
		var from=Vector2(joint.position.x,joint.position.z)
		var distance_out=.564+(1.-carried/.8355)*(2.52-.33*i)
		var goal=from+approach*distance_out
		# Come away from the stack before turning back towards the porch.
		var span=Vector2(side,.0).rotated(-block.rotation.y)
		goal+=approach*(.172*smoothstep(.148,.255,hand))+span*(1.48*withdraw)
		var effort=.914*speed+sin(PI*withdraw)*1.09
		actor.gear.handling=t<finish
		actor.gear.job.pose(hand)
		face=lerp_angle(face,block.rotation.y-side*PI*.5,turn)
		if t<last: actor.waiting=true
		# Skip cold arrivals and catch-up after fog, a camera cut or a
		# replay. Paused viewers may ask for the same pose many times.
		if last>=.0 and t>last and t-last<.092 and distance<47. and dt>.0:
			if last<finish+TOUCH and t>=finish+TOUCH:
				contact.emit(joint.global_position,"sack",-10.6)
			if last<finish+.049 and t>=finish+.049:
				contact.emit(joint.global_position,"sacking",-18.4)
		actor.advance(goal,face,effort,terrain,elapsed,clock,distance)
	last=t
