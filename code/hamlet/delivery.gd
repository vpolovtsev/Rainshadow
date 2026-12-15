extends Node3D
# [FICTIONAL] The visible occupants carry two actual course meshes. This
# presentation borrows the room progress, never advances it or spawns units.
const Props=preload("res://code/fieldwork.gd")
const Load=preload("res://code/people/load.gd")
var crew
var faction:int
var stands=[]
var last=0.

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

func pose(pieces,terrain,t:float,dt:float,clock:float,distance:float):
	var elapsed=dt
	if t>=last: elapsed=maxf(dt,minf(.135,(t-last)*6.))
	for i in crew.members.size():
		var actor=crew.members[i]
		var block=pieces[i*2]
		var finish=Props.HANDOFF[i]
		var seat=Props.seats[i]
		var joint=stands[i]
		# The visual wall settles over .03 of a job. Match that small drop
		# while the hands are still on either side of the returning load.
		seat.y+=.21*pow(1.-smoothstep(finish,finish+.03,t),2.)
		joint.global_transform=block.global_transform*Transform3D(Basis.IDENTITY,seat)
		var phase=clampf((t-.038*i)/(finish-.205-.038*i),0.,1.)
		var carried=smoothstep(0.,1.,phase)
		var withdrawn=smoothstep(finish+.092,1.,t)
		var face=block.rotation.y+PI
		var approach=Vector2(sin(face),cos(face))
		var from=Vector2(joint.position.x,joint.position.z)
		var distance_out=.502+(1.-carried)*(2.47-.28*i)+withdrawn*1.23
		var goal=from+approach*distance_out
		var effort=sin(PI*phase)*1.47+sin(PI*withdrawn)*1.36
		actor.gear.handling=t<finish
		actor.gear.lean=smoothstep(finish-.153,finish-.023,t)-smoothstep(finish+.032,finish+.117,t)
		actor.gear.crouch=actor.gear.lean*(.64+.36*smoothstep(finish-.005,finish+.027,t))
		if t>finish+.059: face+=PI
		if t<last: actor.waiting=true
		actor.advance(goal,face,effort,terrain,elapsed,clock,distance)
	last=t
