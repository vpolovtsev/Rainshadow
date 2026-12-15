extends Node3D
# [FICTIONAL] One delivery from a low stack to an elevated cradle.
# Everything follows the building's own progress. This actor has no
# simulation ID, sight, income, selection, footprint or map reservation.
const Props=preload("res://code/fieldwork.gd")
const Hand=preload("res://code/hamlet/deck_hand.gd")
const GROUND=.469
const CLEAR=3.233
const LAND=2.992
const SEATED=.635
const OUT=-1.061
const BEAM=4.236
const X=2.875
const FRONT=2.275
var parts=[]
var bay
var gate
var head
var rail
var bundle
var jaws=[]
var falls=[]
var crew
var guide=Hand.new()
var age=-1.
var held=true
var last_clock=-1.
var upper=[]
var lower=[]

func _piece(key:String):
	var part=Props.attach(self,key,154.)
	parts.append(part)
	return part

func setup(people,e,wall):
	position=Vector3(X,.0,wall-FRONT)
	bay=_piece("loading_bay")
	gate=_piece("swing_gate")
	gate.position=Vector3(-1.311,.0,1.421)
	rail=_piece("traveller")
	bundle=_piece("cladding")
	head=_piece("lifting_bar")
	for i in 2:
		jaws.append(_piece("cheek"))
		falls.append(_piece("drop_line"))
		upper.append(Vector3.ZERO)
		lower.append(Vector3.ZERO)
	crew=people.spawn({id=e.id+1724,kind=0,design=-4,faction=e.faction,yaw=e.yaw,count=1,spec={count=1}})
	add_child(crew)
	guide.actor=crew.members[0]

func grade(terrain):
	var p=global_position
	p.y=terrain.height(Vector2(p.x,p.z))
	global_position=p

func _line(i:int,start:Vector3,end:Vector3):
	# [FICTIONAL] Endpoints are real points on two moving meshes. Only
	# extend the local length axis so thickness stays the same near the top.
	var d=end-start
	var b=Basis(Quaternion(Vector3.UP,d.normalized()))
	b.y=d
	falls[i].transform=Transform3D(b,start)
	lower[i]=start
	upper[i]=end

func _move(p:float):
	age=p
	bay.set_instance_shader_parameter(&"work",p)
	gate.set_instance_shader_parameter(&"work",p)
	var current=Hand.access(p)
	gate.rotation.y=1.613*(1.-smoothstep(9.195,10.95,current))
	var lifting=smoothstep(.226,.467,p)
	var carry=smoothstep(.449,.567,p)
	var returning=smoothstep(.739,.829,p)
	var released=smoothstep(.689,.753,p)
	var lower_to_seat=smoothstep(.575,SEATED,p)
	var close=smoothstep(.646,.68,p)
	var lift=lerpf(GROUND,CLEAR,lifting)
	var top=lerpf(lift,LAND,lower_to_seat)
	var travel=lerpf(OUT,.0,carry-returning)
	rail.position=Vector3(.0,BEAM,travel)
	# [FICTIONAL] The load lags the carriage. Slight overshoot dies away
	# as the receiver takes hold. A second, lighter swing follows release.
	var sway=sin(TAU*carry)*.057-sin(TAU*returning)*.025
	var spin=sin(PI*carry)*.031-sin(PI*returning)*.019
	var drift=sin(lifting*9.71)*sin(lifting*PI)*.064
	var tilt=Vector3(.17*sway+.22*drift,spin+drift,-.13*drift)
	var axes=Basis.from_euler(tilt)
	var center=Vector3(drift,lerpf(top,3.273,released),travel-sway)
	head.transform=Transform3D(axes,center)
	held=p<SEATED
	bundle.transform=head.transform if held else Transform3D(Basis.IDENTITY,Vector3(.0,LAND,.0))
	for i in 2:
		var s=2.*i-1.
		var open=Transform3D(Basis(Vector3.UP,PI if i else .0),Vector3(.0,.0,s*(.226+.094*close)))
		jaws[i].transform=head.transform*open
		_line(i,head.transform*Vector3(s*.061,.51,.0),rail.position+Vector3(s*.071,-.279,.0))
	for part in parts:
		if part in [bay,gate]: continue
		part.visible=p>=.196 and p<(.838 if part==bundle else .842)

func advance(p:float,clock:float,distance:float):
	var show_parts=distance<176.
	if visible!=show_parts: visible=show_parts
	if not visible: return
	if age!=p: _move(p)
	var show_crew=distance<152.
	if crew.visible!=show_crew: crew.visible=show_crew
	if not show_crew: return
	var interval=.0 if distance<43. else (.047 if distance<81. else .093)
	if not guide.actor.waiting:
		if clock==last_clock and guide.phase==p: return
		if clock>last_clock and clock-last_clock<interval: return
	guide.perform(p,clock,bundle.transform)
	last_clock=clock
