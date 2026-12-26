extends RefCounted
# [FICTIONAL] Visual response to the existing cover and hold states.
# The absolute track, stride clock and stance belong to the field actor.
const Takes=preload("res://assets/units/people/posture.tres")
var down=0.
var shoulder=0.
var action=0.
var curves=Vector4.ZERO
var gaze=.0
var cycle=0
var clip:PackedVector4Array
var lowering:PackedVector4Array
var rising:PackedVector4Array
var low=false
var bank=false
var rim=.0
var shelter=.0
var settle_depth=.0
var alert=false
var linger=.0
var carry=false
var rate=1.
var stays=1.
var side=1.
var delay=.0
var bend=1.
var previous=-1.
var react_at=-100.
var shoulder_delta=[Vector3.ZERO,Vector3.ZERO]
var displaced=false
var caution=.0
var leaning=.0

func fit(actor):
	clip=Takes.get_meta(&"short" if actor.carriage%2==0 else &"long")
	lowering=Takes.get_meta(&"lower")
	rising=Takes.get_meta(&"rise")
	delay=.007+actor.carriage*.049+.091*(.5+.5*sin(actor.offset_time))
	bend=.91+.115*cos(1.55*actor.offset_time)
	rate=1.+.173*sin(2.48*actor.offset_time)
	stays=.206+.309*(.5+.5*cos(1.21*actor.offset_time))
	cycle=actor.carriage&1
	side=-1. if actor.lead_hand else 1.
	carry=actor.gear.kit.begins_with("carry")

func _curve(data:PackedVector4Array,off:int):
	var n=data.size()/2-1
	var t=down*float(n)
	var i=mini(n-1,floori(t))
	var j=i*2+off
	return data[j].lerp(data[j+2],t-float(i))

func reset(actor):
	focus=Vector3.INF
	follow=Quaternion.IDENTITY
	rebound=1.
	jolt=.0
	react_at=-100.
	low=false
	bank=false
	rim=.0
	shelter=.0
	settle_depth=.0
	alert=false
	down=.0
	action=.0
	caution=.0
	shoulder=.0
	leaning=.0
	curves=Vector4.ZERO
	gaze=.0
	linger=.0
	if displaced: shoulders(actor)
	if carry: actor.gear.cuffs[0]=actor.gear.palm

func signal_cover(clock:float):
	var age=clock-react_at
	return age>=.0 and age<2.82+stays*2.

func update(actor,dt:float,first:bool):
	if first:
		curves=Vector4.ZERO
		gaze=.0
		down=.0
		shoulder=.0
		action=.0
		linger=.0
		caution=.0
		leaning=.0
		previous=-1.
	response=1.-exp(-dt*23.)
	if first or caution==.0: follow=Quaternion.IDENTITY
	if rebound<.50:
		rebound+=dt
		var r=rebound
		jolt=(smoothstep(.0,.045,r)-smoothstep(.045,.226,r))-.17*(smoothstep(.102,.197,r)-smoothstep(.206,.394,r))
	if actor.stepping and previous-actor.cycle>.5: cycle=1-cycle
	previous=actor.cycle
	# [FICTIONAL] Stagger the last transfer of weight onto the heels.
	# A low screen calls for a deeper stance than a tall flowering hedge.
	# Let the same leg solver raise the head and stock for a shot.
	var rest=.0
	if rim>.0:
		var extra=1.-smoothstep(1.03,1.68,rim)
		rest=(.106+.19*extra)*clampf(1.+.13*sin(actor.offset_time*1.361),.87,1.13)
	rest*=1.-smoothstep(.05,.79,actor.gait)
	shelter=rest if first else move_toward(shelter,rest,dt*.73*rate)
	if not low and not alert and down==.0 and shoulder==.0 and action==.0:
		settle_depth=.0
		return
	if low or alert: linger=stays
	else: linger=maxf(.0,linger-dt)
	var want=low or alert or linger>.0
	if first:
		down=1. if want else .0
		action=1. if alert else .0
		shoulder=1. if want and carry else .0
		leaning=1. if want else .0
	else:
		# Index the rise in reverse. Crossfade on reversals instead of
		# jumping to a different hip position midway through a descent.
		leaning=move_toward(leaning,1. if want else .0,dt*4.3)
		down=move_toward(down,1. if want else .0,dt*rate/(.84 if want else .927))
		action=move_toward(action,1. if alert else .0,dt*rate*(2.13 if alert else 1.42))
		shoulder=move_toward(shoulder,1. if want and carry else .0,dt*rate*(1.49 if want else 1.31))
	var pace=1.-.82*actor.gait_mix
	# [FICTIONAL] Straighten the knees as the head comes up over the lip.
	if bank: pace*=1.-.862*lift()
	settle_depth=shelter*smoothstep(.09,.978,down)*(1.-smoothstep(.0,.912,action))
	curves=_curve(rising,0).lerp(_curve(lowering,0),leaning)*pace
	gaze=lerpf(_curve(rising,1).x,_curve(lowering,1).x,leaning)*pace
	caution=smoothstep(.0,1.,shoulder)*(1.-.65*actor.gait_mix)
	# Preserve the original distance clock when moving between postures.
	# A runner remains upright enough to take a full-length stride.

func shoulders(actor):
	if caution<=.0 and not displaced: return
	displaced=caution>.0
	# Give the nearer sleeve more reach and seat the load against the
	# opposite shoulder. A reaction can raise both at the same time.
	for i in 2:
		var addition=Vector3(.024,.017,-.067) if i==0 else Vector3(.002,.027,-.017)
		shoulder_delta[i]=addition*caution
		var origin=actor.gear.sockets[i][0]+shoulder_delta[i]
		if actor.startle: origin+=actor.startle.raised[i]
		actor.rig.set_bone_pose_position(actor.bones[6+3*i],origin)

func lift() -> float:
	return smoothstep(.0,1.,action)

func walk(actor):
	if down<=.0 or actor.gait<=.0: return
	# Keep the captured left/right timing in both halves. A blend back to
	# the normal stride has the very same heel-down and release windows.
	var weight=actor.gait*(1.-actor.gait_mix)
	var phase=.5*(actor.cycle+float(cycle))
	actor.sample(clip,phase,weight*curves.x,weight*curves.y if actor.stepping else .0)

func body(actor,pelvis:Quaternion,spine:Quaternion,chest:Quaternion,neck:Quaternion,head:Quaternion):
	# A walking hip has already moved onto the measured track. Keep the
	# separate chest and head timing while the body settles onto two feet.
	var y=actor.gait*(1.-actor.gait_mix)*curves.x
	var hip=-.242*(curves.z-y)-.31*settle_depth
	var ribs=-.41*(curves.w-y)-.44*settle_depth
	var look=-.115*(gaze-y)
	var twist=-caution*(.462+.272*lift())
	var lean=-.062*caution
	pelvis*=Quaternion(Vector3.RIGHT,hip)
	spine*=Quaternion(Vector3.RIGHT,(ribs-hip)*.52)*Quaternion(Vector3.UP,twist*.43)
	chest*=Quaternion(Vector3.RIGHT,(ribs-hip)*.48)*Quaternion(Vector3.UP,twist*.57)
	chest*=Quaternion(Vector3.BACK,lean)
	var offset=Quaternion(Vector3.UP,-twist)*Quaternion(Vector3.RIGHT,look-ribs)
	offset*=Quaternion(Vector3.BACK,-lean*.75)
	neck=Quaternion.IDENTITY.slerp(offset,.48)*neck
	head=Quaternion.IDENTITY.slerp(offset,.52)*head
	return [pelvis,spine,chest,neck,head]

func shift(actor):
	var y=actor.gait*(1.-actor.gait_mix)*curves.x
	# The actor sits back into the stance. Both soles remain independent.
	return Vector3(-side*.017*(1.-actor.gait)*curves.y,-.166*bend*(curves.x-y)-settle_depth,
		.115*(curves.y-y)+.363*settle_depth)

# Centre of the shoulder pad on the four art models, in their own frames.
const BACK=[Vector3(.429,-.036,.001),Vector3(.472,.014,.002),
	Vector3(.392,-.045,.008),Vector3(.438,-.039,.0)]
const SLIDE=[Vector3(.078,.005,.0),Vector3(.063,.002,.0),
	Vector3(.044,.0,.0),Vector3(.086,.002,.0)]
var seat=Vector3.ZERO

func hands(actor,base:Transform3D,lag:Vector3):
	# Fit the load in the moving rib cage. A change of height turns it
	# into the shoulder while both gloves stay registered to the prop.
	var kit=actor.gear
	var shoulder_side=BACK[kit.costume]
	var ready=lift()
	# Slide the palm along each grip as the load comes into the shoulder.
	# The second hand stays on the same patch for the whole action.
	kit.cuffs[0]=kit.palm+SLIDE[kit.costume]*smoothstep(.0,.76,caution)
	var motion=actor.gait
	var u=caution
	var seated=Vector3(.204-.052*ready,.183+.087*ready,-.14+.032*ready)+lag*Vector3(.21,.34,.18)
	# The upright bank pose cancels most of the low chest pitch. Match
	# it at the shoulder before making a fine correction to the point.
	var tilt=lerpf(.108,-.143 if bank else -.492,ready)+.056*motion+lag.y*.36
	var along=-.745-.031*ready+.04*actor.sway
	var pivot=Basis(Vector3.UP,along)*Basis(Vector3.BACK,tilt)
	pivot*=Basis(Vector3.RIGHT,-.099+lag.x+.091*ready)
	if focus.is_finite() or follow!=Quaternion.IDENTITY:
		pivot=direct(actor,pivot,seated)
	if jolt!=.0:
		pivot*=Basis(Vector3.BACK,-.091*jolt)
		seated+=pivot.x*(.027*jolt)
	var lifted=Transform3D(pivot,seated-pivot*shoulder_side)
	var hold=base.interpolate_with(lifted,u)
	# Clear the front pouch as the stock comes in. Give more room on
	# the narrower bullpup, whose rear edge is behind the gripping hand.
	hold.origin+=Vector3(.061,.038,-.143)*(u*(1.-u)*4.)
	seat=seated
	return hold

# [FICTIONAL] Settle the head behind the raised load. The neck has fixed
# length. Turn the head separately so the performer can still look ahead.
const EYE_HEIGHT=[.118,.157,.108,.109]

func settle(actor,prop:Transform3D):
	var weight=smoothstep(.16,.985,action)*smoothstep(.51,1.,caution)
	if weight<=.0: return
	var rig=actor.rig
	var neck=actor.bones[3]
	var head=actor.bones[4]
	var qn:Quaternion=rig.get_bone_pose_rotation(neck)
	var qh:Quaternion=rig.get_bone_pose_rotation(head)
	var full=qn*qh
	var forward=prop.basis*Basis(Vector3.UP,PI*.5)*Basis(Vector3.BACK,-.153)
	var eye=Vector3(BACK[actor.gear.costume].x-.202,EYE_HEIGHT[actor.gear.costume],.064)
	var orientation=full.slerp(forward.get_rotation_quaternion(),.81*weight)
	var local=orientation*(actor.rest_head*actor.EYE_LINE)
	var center=prop*eye-local-rig.get_bone_pose_position(neck)
	var link=qn*rig.get_bone_pose_position(head)
	var aim=Quaternion(link.normalized(),center.normalized())
	var tilt=Quaternion.IDENTITY.slerp(aim,weight*minf(.96,.895/maxf(.001,aim.get_angle())))
	var pitch=tilt*qn
	rig.set_bone_pose_rotation(neck,pitch)
	rig.set_bone_pose_rotation(head,pitch.inverse()*orientation)

# Positions on the four exterior meshes, measured from the costume bake.
const ENDS=[Vector3(-.523,.010,.001),Vector3(-.346,.030,.002),
	Vector3(-.529,-.001,.008),Vector3(-.568,.004,-.001)]
var focus=Vector3.INF
var follow=Quaternion.IDENTITY
var response=.0
var rebound=1.
var jolt=.0

func frame(actor):
	return actor.rig.global_transform*actor.rig.get_bone_global_pose(actor.bones[2])*actor.gear.model.transform

func direct(actor,basis:Basis,at:Vector3):
	# Stabilise the lifted prop against chest roll. A reach or a turn
	# wider than this belongs to the body and its gathering steps.
	var delta=Quaternion.IDENTITY
	if focus.is_finite():
		var chest=actor.rig.global_transform*actor.rig.get_bone_global_pose(actor.bones[2])
		var here=chest.affine_inverse()*focus
		var toward=(here-at).normalized()
		var lead=-basis.x
		# Fade the correction during a reversal. At the antipode there
		# are infinitely many possible arcs, and no preferred arm path.
		var face=smoothstep(.33,.85,lead.dot(toward))
		if face>.0:
			var correction=Quaternion(lead,toward)
			var d=correction.get_angle()
			var weight=minf(.91,.235/maxf(.001,d))*caution*lift()*face
			delta=Quaternion.IDENTITY.slerp(correction,weight)
	follow=follow.slerp(delta,response).normalized()
	if absf(follow.w)>.9999999: follow=Quaternion.IDENTITY
	return Basis(follow)*basis
