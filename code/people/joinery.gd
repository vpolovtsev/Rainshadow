extends RefCounted
# [FICTIONAL] Game-only timber and bench gestures. Palm frames measured
# on the skinned gloves. All positions below use the prop's local axes.
const CYCLE=8.35
const PICKUP=.77
const RELEASE=4.865
const STRIKES=[.464,1.007,1.477,2.137,2.626,3.139,4.391,4.994,5.547,6.583,7.094,7.604]
const HEIGHTS=[.021,.013,.006,.0017]
const HEAD=Vector3(.0,.231,-.075)
const SURFACE=.944
const AXIS=.114
const BRACE=Vector3(.0,.914,AXIS)
const PALMS=[
	Vector3(-.213,.058,.127),
	Vector3(.219,.058,.127),
	Vector3(-.128200,.132591,.113792),
	Vector3(.024804,-.047773,.068867)
]
# Keep the average contact patch fixed as the body width changes.
# The whole carried piece must keep its size at each transfer.
const PATCH=[
	Vector3(-.213,.0,.031),Vector3(.219,.0,.031),
	Vector3(-.082,.026,.06),Vector3(.011,.012,.0)
]
const FRAMES=[
	Quaternion(.357366,.422332,.637681,.535992),
	Quaternion(.359773,-.427654,-.634711,.533682),
	Quaternion(-.040234,-.591567,.294054,.749641),
	Quaternion(.629265,.365190,-.089039,.680246)
]

var shape=-1
var fold=.0
var slide=.0
var hands=.0
var shift=.0
var stroke=.0
var rebound=.0
var travel=.0
var weight=.0
var stop=0
var mark=Vector3.ZERO
var heads=Vector4.ZERO
var lead=.0
var reaching=[.0,.0]

# Match the four pressed heads in pipeline/fieldwork.py. A short rest
# separates groups of three, with a different arc on the first stroke.
static func fixing(which:int) -> float:
	return .134+.064*which

func pace(seconds:float):
	var time=fposmod(seconds,CYCLE)
	var i=0
	while i<STRIKES.size() and STRIKES[i]<=time: i+=1
	var prev=posmod(i-1,STRIKES.size())
	var next=i%STRIKES.size()
	var a=STRIKES[prev]-(CYCLE if i==0 else 0.)
	var b=STRIKES[next]+(CYCLE if i==STRIKES.size() else 0.)
	var span=b-a
	var age=time-a
	var left=b-time
	var cycle=age/span
	var move=prev/3!=next/3
	var change=smoothstep(.24,.686,cycle)
	stop=(prev if cycle<.52 else next)/3
	var at=lerpf(fixing(prev/3),fixing(next/3),change)
	for j in 4:
		var done=clampi(i-3*j,0,3)
		heads[j]=HEIGHTS[done]
		if done>0:
			# Sink only while the working face is seated.
			var since=time-STRIKES[3*j+done-1]
			if since<.052: heads[j]=lerpf(HEIGHTS[done-1],HEIGHTS[done],smoothstep(.0,.052,since))
	var height=lerpf(heads[prev/3],heads[next/3],change)
	if move and prev==11:
		# Finish driving the last pin before the hand moves on. The next
		# row appears on wrap, when the hammer is clear of the bench.
		height=lerpf(heads.w if i>0 else HEIGHTS[3],HEIGHTS[0],change)
	var up=smoothstep(.052,minf(span*.615,.492),age)
	var down=smoothstep(.0,minf(span*.386,.256),left)
	rebound=smoothstep(.052,.091,age)*(1.-smoothstep(.091,.167,age))
	shift=sin(PI*change) if move else .0
	stroke=clampf(up*down+.116*rebound,.0,1.)
	travel=stroke*(.837+.127*cos(next*1.73)+.136*float(next%3==0))
	weight=smoothstep(.0,.166,age)*(1.-smoothstep(.02,.194,left))
	lead=sin(seconds*1.436)
	mark=Vector3(at,SURFACE+height,AXIS)

# Share a single physical clock with the bench surface and both arms.
# Aim the gaze ahead of the lift and follow its return more slowly.
func _look(actor,goal:Vector3,amount:float):
	var rig=actor.rig
	var head=rig.get_bone_global_pose(actor.bones[4])
	var eyes=rig.get_bone_global_pose(actor.bones[2])*goal
	var toward=(head.basis.inverse()*(eyes-head.origin)).normalized()
	var arc=Quaternion(Vector3.FORWARD,toward)
	var bend=amount*minf(.87,.72/maxf(.01,arc.get_angle()))
	for j in [3,4]:
		var bone=actor.bones[j]
		var change=Quaternion.IDENTITY.slerp(arc,bend*(.416 if j==3 else .584))
		rig.set_bone_pose_rotation(bone,rig.get_bone_pose_rotation(bone)*change)

func _hand(actor,side:int,grip:int,frame:Transform3D,bias:float,blend:float=1.):
	if blend<=.0: return
	var rig:Skeleton3D=actor.rig
	var gear=actor.gear
	var upper=6+side*3
	var old=[]
	if blend<.99999:
		for n in 3: old.append(rig.get_bone_pose_rotation(actor.bones[upper+n]))
	var axes=frame.basis.orthonormalized()
	var p=frame*PATCH[grip]+axes*(PALMS[grip]-PATCH[grip])
	reaching[side]=gear.sockets[side][0].distance_to(p)
	var q=gear._reach(actor,side,p,bias,.0)
	var attitude=axes.get_rotation_quaternion()
	var rotation=(q.inverse()*attitude*FRAMES[grip]).normalized()
	if grip<2:
		# Pronation belongs along the forearm. Keep the cuff round by
		# unrolling the hand's axial rotation onto the lower arm.
		var axis=gear.sockets[side][2].normalized()
		var axial=axis*axis.dot(Vector3(rotation.x,rotation.y,rotation.z))
		var roll=Quaternion(axial.x,axial.y,axial.z,rotation.w)
		if roll.length_squared()>.00001:
			roll=roll.normalized()
			var elbow=actor.bones[upper+1]
			rig.set_bone_pose_rotation(elbow,rig.get_bone_pose_rotation(elbow)*roll)
			rotation=roll.inverse()*rotation
	rig.set_bone_pose_rotation(actor.bones[upper+2],rotation)
	for n in old.size():
		var bone=actor.bones[upper+n]
		rig.set_bone_pose_rotation(bone,old[n].slerp(rig.get_bone_pose_rotation(bone),blend))

func carry(actor,rise:float,walk:float,lag:Vector3):
	var gear=actor.gear
	gear.model.visible=gear.handling
	var target=smoothstep(.18,.98,hands)
	if shape>=0 and fold!=target:
		fold=target
		actor.body.set_blend_shape_value(shape,fold)
	if hands<=.001 and not gear.handling: return
	var lean=gear.lean
	var pitch=.032+actor.push*.21+.023*walk
	var lateral=-.092+.052*walk+.35*actor.sway
	var pose=Basis.from_euler(Vector3(pitch,lateral,.043+.024*rise+.18*actor.sway))
	var board=Transform3D(pose,Vector3(.007*walk,-.041+rise*.014,-.371)+lag*.37)
	if gear.station and (lean>.0 or not gear.handling):
		var chest=actor.rig.global_transform*actor.rig.get_bone_global_pose(actor.bones[2])
		var rest=chest.affine_inverse()*gear.station.global_transform.rotated_local(Vector3.UP,PI)
		if gear.handling:
			board=rest if lean>=.999999 else board.interpolate_with(rest,lean)
			board.origin.y+=.146*lean*(1.-lean)
		else:
			# Open the grip behind the plank before sliding the fingers
			# under it. Reverse the motion once it rests on the bench.
			board=rest.translated_local(Vector3(.0,.0,.128*slide))
	# The rack and bench share a world orientation. Restore it on the
	# held mesh too so the knot pattern stays on the same end at release.
	gear.model.transform=board.rotated_local(Vector3.UP,PI)
	_hand(actor,0,0,board,.57,hands)
	_hand(actor,1,1,board,.59,hands)
	_look(actor,board.origin+Vector3(.03,0.,-.115),(.12+.67*lean)*hands)

# Keep the knees soft over the planted feet. Tall workers and uphill
# stances need more bend to get both palms within reach of the work.
func dip(actor) -> float:
	var chest=actor.rig.global_transform*actor.rig.get_bone_global_pose(actor.bones[2])
	var deck=actor.gear.station.global_transform.affine_inverse()*chest
	var shoulder=deck*actor.gear.sockets[0][0]
	var hand=BRACE+PALMS[2]
	var depth=clampf((shoulder.z-hand.z)/actor.build.z,.07,.405)
	var high=hand.y+sqrt(maxf(.0,.456*.456-depth*depth))*actor.build.y
	var over=(shoulder.y-high)/actor.build.y
	return clampf((over+sqrt(over*over+.000254))*.5,.0,.23)

func bench(actor):
	var gear=actor.gear
	if not gear.station: return
	var rig=actor.rig
	var chest=rig.global_transform*rig.get_bone_global_pose(actor.bones[2])
	var table=chest.affine_inverse()*gear.station.global_transform
	var deck=table.affine_inverse()
	var centre=deck.origin
	# Carry the elbow outside the bib. Swivel around the pin to bring
	# the grip around the right hip, even on the innermost fixing.
	var yaw=asin(clampf((centre.x+.342*actor.build.x-mark.x)/HEAD.y,-.46,.903))
	var seated=Basis.from_euler(Vector3(-PI*.5,yaw,.0))
	var rotation=Basis.from_euler(Vector3(-PI*.5+travel*1.39,yaw+.046*stroke,.047*lead*stroke))
	var raised=Vector3(.012+.009*lead,.158+.015*weight,-.013)*travel
	var tool=Transform3D(rotation,mark-seated*HEAD+raised)
	var shoulder=deck*gear.sockets[0][0]
	var support=clampf(shoulder.x-PALMS[2].x+.041+.009*lead,-.217,-.041)
	var brace=Transform3D(Basis.IDENTITY,BRACE+Vector3(support,.044*shift,.016*shift))
	gear.model.transform=table*tool
	gear.station.set_instance_shader_parameter(&"seating",heads)
	_hand(actor,1,3,gear.model.transform,.762+.12*stroke)
	_hand(actor,0,2,table*brace,.56)
	_look(actor,table*(mark+Vector3(.012,.115*stroke,.0)),.836)
