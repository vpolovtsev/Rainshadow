extends RefCounted
# [FICTIONAL] Hands and body follow two optical performances fitted to the
# course. The worker's path, released cloth and arm constraints share the
# fortification clock. There is no change to room occupation or progress.
const TAPE=preload("res://assets/units/people/porter.tres")
const TURN=Transform3D(Basis(Vector3.UP,PI),Vector3.ZERO)
var step:PackedVector4Array
var gloves:PackedVector4Array
var seat:PackedVector4Array=TAPE.get_meta(&"seat")
var time=.0
var phase=.0
var bend=.0
var fold=Vector4.ZERO
var dock=.0
var grip=1.
var sag=.0

func fit(actor):
	var inside=actor.carriage==0
	step=TAPE.get_meta(&"inside" if inside else &"outside")
	gloves=TAPE.get_meta(&"inside_hands" if inside else &"outside_hands")
	actor.short_walk=true
	actor.step_scale*=.89 if inside else .91

func _at(data:PackedVector4Array,tracks:int,k:int,t:float) -> Vector4:
	var frames=data.size()/tracks-1
	var pos=t*frames
	var row=mini(floori(pos),frames-1)
	var j=row*tracks+k
	return data[j].lerp(data[j+tracks],pos-row)

func pose(t:float):
	time=t
	# Meet the wall before the bag drops. A different rate on the way
	# back leaves time for the open hands to clear the top course.
	phase=(.38*smoothstep(-.207,.012,t) if t<.012 else .38+.62*smoothstep(.012,.193,t))
	bend=smoothstep(-.237,-.12,t)*(1.-smoothstep(.124,.201,t))
	fold=_at(seat,8,7,phase)
	dock=smoothstep(-.184,-.022,t)
	grip=1.-smoothstep(.024,.113,t)
	sag=1.-smoothstep(-.092,-.023,t)

func body(actor):
	# Support tracks use the field contact clock. Sample the independent
	# upper-body correction even when the last heel has already landed.
	if time<.0:
		actor.sample(step,actor.cycle,actor.gait,1. if actor.stepping else .0)
	if bend>.0:
		for k in 7:
			actor.frames[k]=actor.frames[k].lerp(_at(seat,8,k,phase),bend)

func _chest(actor):
	return actor.rig.get_bone_global_pose(actor.bones[2])

func _end(actor):
	return actor.rig.global_transform.affine_inverse()*actor.gear.station.global_transform*TURN

# On the low side of a sloping wall let both knees give a little. Bound the
# height of the pelvis by the two arm spans in uniform skeleton space.
func dip(actor):
	if dock<=.0 or grip<=.0 or not actor.gear.station: return .0
	var chest=_chest(actor)
	var goal=_end(actor)
	var gear=actor.gear
	var extra=.0
	for i in 2:
		var arm=gear.sockets[i]
		var d=chest*arm[0]-goal*gear.SEAMS[gear.style][i]
		var span=arm[3]+arm[4]-.022
		var drop=sqrt(maxf(.019,span*span-d.x*d.x-d.z*d.z))
		extra=maxf(extra,d.y-drop)
	return minf(.22,extra)*dock*grip

func carry(actor):
	var gear=actor.gear
	gear.model.visible=gear.handling
	if grip<=.0: return
	var chest=_chest(actor)
	var goal=_end(actor) if gear.station else Transform3D.IDENTITY
	var hold=chest.affine_inverse()*goal
	if dock<1.:
		var walk=actor.gait*(1.-bend)
		var shift=_at(gloves,2,0,actor.cycle)*walk
		var roll=_at(gloves,2,1,actor.cycle).x*walk
		var pitch=.027+actor.push*.25+.064*fold.x
		var angle=Vector3(pitch,-shift.w*.49-fold.z*.49*bend,-roll*.58-fold.w*.69*bend)
		var hips=actor.rig.get_bone_pose_position(actor.bones[0])
		var hand=hips+Vector3(.38*shift.x,.196+shift.y,-.438+.72*shift.z)
		hand.z-=.092*bend*fold.y
		hand.y+=.096*bend*fold.y
		# Apply the finished course dimensions to both poses. Scaling
		# with the wearer would change the sack width during placement.
		var person=actor.rig.global_transform
		var station=gear.station.global_transform*TURN if gear.station else person
		var facing=person.basis.orthonormalized()*Basis.from_euler(angle)
		var free=Transform3D(facing.scaled_local(station.basis.get_scale()),person*hand)
		var fitted=free.interpolate_with(station,dock)
		fitted.origin.y+=.213*dock*(1.-dock)
		hold=(person*chest).affine_inverse()*fitted
		# The scan has unequal seams. A shorter arm can need the bag
		# slightly closer while the shoulders counter-rotate on a stride.
		# Translate one shared load through the overlap of both reach
		# spheres. Never stretch a forearm or move a wrist off its seam.
		for pass_index in 2:
			for i in 2:
				var arm=gear.sockets[i]
				var delta=hold*gear.SEAMS[gear.style][i]-arm[0]
				var length=delta.length()
				var limit=arm[3]+arm[4]-.018
				if length>limit:
					hold.origin-=delta*((length-limit)/length)
	gear.model.transform=hold*TURN
	# The narrower pieces span less unsupported cloth between hands.
	var span=gear.station.global_basis.x.length() if gear.station else 1.
	gear.model.set_instance_shader_parameter(&"sag",sag*minf(1.,span*span))
	gear._support(actor,hold,time)
