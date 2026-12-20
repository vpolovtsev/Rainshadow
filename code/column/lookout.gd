extends "res://code/column/occupant.gd"
# [FICTIONAL] A roof observer shares the moving station's yaw. The
# hands hold its fixed side rails while the top casting pitches.
# Entries follow cupolas.py. No figures sit on the remote station.
const SOCKETS={
	# roof and turn centre, hip above the roof, distance behind centre, grip
	130:[Vector3(0.,2.476,.079),.172,.285,Vector3(.188,.483,-.114)],
	132:[Vector3(0.,2.268,.284),.094,.292,Vector3(.168,.464,-.047)],
	133:[Vector3(0.,2.524,-.071),.139,.253,Vector3(.193,.493,-.12)]}
const ENTER=73.
const LEAVE=83.
var hips:Vector3
var holds=[]
var focus=.0

func fit(car):
	name="Observer"
	var plan=car.seat
	var fitout=SOCKETS[plan.cab]
	position=fitout[0]
	hips=Vector3(.0,fitout[1],fitout[2])
	suit(car.unit_id,plan,true,hips)
	for i in 2:
		var sign_x=-1. if i==0 else 1.
		var grip=fitout[3]*Vector3(sign_x,1.,1.)
		grips[i]=grip
		var frame=_grasp(sign_x)
		var inset=frame[1]
		if i==0 and plan.faction==0: inset+=Vector3(-.003,.0,.002)
		# Register the padded palm to the cylinder, including the thick
		# seam on the left glove. The upright rail has no wheel tilt.
		var axis=Vector3(1.,.0,-sign_x*.21)
		var turn=.103 if i==0 else -.089
		var cant=Basis(axis.normalized(),turn*axis.length())
		var pad=Vector3(-.006,.0,.01)
		if i==0: pad=Vector3(-.0285,.0,.003) if plan.faction==0 else Vector3(-.019,.0,.006)
		holds.append([grip+(pad-cant*inset)*size,(cant*frame[0]).get_rotation_quaternion()])

func _grasp(side:float):
	var index=Vector3(side*.8033,-.4642,-.3731).normalized()
	var across=Vector3(-side*.4213,.0,-.9069)
	var inside=Vector3(-side*.421,-.886,.196)
	var fan=(.88*across-.48*inside).slide(index).normalized()
	var hand=Basis(index,fan,index.cross(fan))
	var path=Vector3(-side*.231,.571,-1.).normalized()
	var thumb=Vector3.UP.slide(path).normalized()
	var frame=Basis(thumb,-side*.258)*Basis(path,thumb,path.cross(thumb))*hand.transposed()
	var palm=Vector3(-side*.421,.0,-.907)*.48+inside*.88
	var offset=index*(.0739 if side>0. else .0718)+fan*.006+palm*.041
	return [frame,frame*offset]

func advance(car,clock:float,distance:float):
	if clock==previous_clock: return
	if distance>37. and previous_clock>=.0 and absf(clock-previous_clock)<.05: return
	var step=.33 if previous_clock<0. else absf(clock-previous_clock)
	previous_clock=clock
	var mount=car.mount
	sample(phase+clock)
	var turn=clampf(mount.speed*.039,-.143,.143)
	var kick=mount.recoil
	var road=clampf(car.sway.x,-.074,.074)
	var roll=clampf(car.sway.z,-.08,.08)
	var attention=1.-smoothstep(.18,1.033,mount.elapsed)
	if mount.pending: attention=1.
	if mount.demo:
		var mark=fposmod(mount.phase,8.)
		# Enter the first and second glances while the bed is still
		# turning. Actual field cues can arrive at any phase.
		if mark<1.49: attention=maxf(attention,smoothstep(.887,1.412,mark))
		elif mark<5.39: attention=maxf(attention,smoothstep(4.72,5.33,mark))
	focus=move_toward(focus,attention,step*3.226)
	var scan=1.-.906*focus
	var settle=gaze.w*.018-.031*focus
	person.position=hips-sockets[0]*size+Vector3(.0,settle,.196*kick)
	var lean=-.099-.101*focus-.414*road+kick*.493
	var back=Quaternion.from_euler(Vector3(lean*.594+waist.y*.54,waist.x*handed*scan,waist.z*handed*.626-.34*roll))
	var chest=Quaternion.from_euler(Vector3(lean+spine.y*.63,turn*.231+spine.x*handed*scan,spine.z*handed*.646-.511*roll))
	var survey=Quaternion.from_euler(Vector3(-.062+gaze.y*scan+mount.pitch*focus*.5-road*.554,
		turn+gaze.x*handed*scan,gaze.z*handed*scan-.765*roll+.071*focus))
	pose_spine(back,chest,survey)
	var local=person.transform.affine_inverse()
	for i in 2:
		var left=i==0
		var side=-1. if left else 1.
		var weight=waist.w if left==(handed>0.) else spine.w
		var bend=Vector3(side*(.484+.126*weight),-.807,.077)
		var arm=bones[&"LArm" if left else &"RArm"]
		misses[i]=_chain(arm,local*holds[i][0],bend,chest,holds[i][1])*size
		var foot=hips+Vector3(.164*side,-.845,-.213-.102*side)
		var leg=bones[&"LHip" if left else &"RHip"]
		_chain(leg,local*foot,Vector3(.123*side,.238,-1.),Quaternion.IDENTITY,Quaternion.IDENTITY)

func leave():
	hide()
	queue_free()
