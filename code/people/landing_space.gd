extends RefCounted
# [FICTIONAL] Pick an end direction for the fall before its first frame.
# The moving limbs still follow the actual take and fit today's terrain.
# Keep nearby vests, heads and packs from choosing the same patch of soil.
const Support=preload("res://code/people/fall_support.gd")
const Trench=preload("res://code/terrain/trench.gd")
const PINS=[0,2,4,5,10,17,11,18]
const SIZE=[.221,.282,.213,.255,.142,.142,.123,.123]
const CORE=4
const MAX_NEAR=10


static func footprint(frames:Array):
	var pins=PackedVector2Array()
	for k in PINS:
		var p:Vector3=frames[k].origin
		pins.append(Vector2(p.x,p.z))
	return pins


# Use the take's final root and joint transforms before posing anyone.
# The approximate fore/aft drift matches discovery. The actual fall
# integrates its own damping, pitch and contacts every step.
static func prediction(fall,mirror:bool,angle:float):
	var last=fall.last*fall.CHANNELS
	var spin=fall.twist+angle
	if fall.channel: spin=spin*.55+fall.turn
	var swivel=Basis(Vector3.UP,spin)
	var t:Vector4=fall.data[last]
	var tr=fall.support.origin
	var point=tr*(swivel*Vector3(-t.x if mirror else t.x,t.y,t.z))+fall.motion*.177
	var at=Vector2(point.x,point.z)
	if fall.channel:
		var q=(at-fall.channel.at).rotated(fall.channel.yaw)
		var z=Trench.bend(q.x)
		q.y=z+clampf(q.y-z,-.037,.165)
		at=fall.channel.at+q.rotated(-fall.channel.yaw)
	if fall.threshold:
		var step=fall.threshold
		at+=step.outward*maxf(.467-(at-step.door).dot(step.outward),.0)
	var frames:Array[Transform3D]=[]
	frames.resize(Support.WIDTH)
	for k in Support.WIDTH:
		if k in [6,7,8,12,13,14,15,19]: continue
		var u:Vector4=fall.data[last+1+(Support.OTHER[k] if mirror else k)]
		var rot=Quaternion(u.x,-u.y if mirror else u.y,-u.z if mirror else u.z,u.w)
		if not k:
			frames[0]=Transform3D(tr.basis*swivel*Basis(rot.normalized()),Vector3(at.x,point.y,at.y))
		else:
			frames[k]=frames[fall.support.parents[k]]*Transform3D(Basis(rot.normalized()),fall.rest[k])
	return footprint(frames)


# A soft penalty gives precedence to the upper body. Arms, cloth and
# straps can still touch. Never shove a settled neighbour or change the
# unit's position, orders, damage, collision, or random stream.
static func _cost(pins:PackedVector2Array,offset:Vector2,others):
	var error=.0
	var force=Vector2.ZERO
	var weight=.0
	for other in others:
		for i in PINS.size():
			var point=pins[i]+offset
			for j in PINS.size():
				var delta=point-other[j]
				var reach=SIZE[i]+SIZE[j]
				var distance=delta.length_squared()
				if distance>=reach*reach: continue
				var scale=1. if i<CORE and j<CORE else (.222 if i<CORE or j<CORE else .089)
				var gap=reach-sqrt(distance)
				error+=gap*gap*scale
				force+=delta.normalized()*gap*scale
				weight+=scale
	var v=force/maxf(weight,.01)
	return Vector3(v.x,v.y,error)


static func plan(fall,entries:Array):
	var others=[]
	var anchor=fall.center()
	for i in range(entries.size()-1,-1,-1):
		var last=entries[i]
		if anchor.distance_squared_to(last.center())>17.64: continue
		if last.final_pose or last.regrade: others.append(footprint(last.support.frame))
		else:
			if last.landing.is_empty(): last.landing=prediction(last,last.flipped,last.bearing)
			others.append(last.landing)
		if others.size()>=MAX_NEAR: break
	if others.is_empty(): return
	var best=INF
	var original=fall.bearing
	var side=fall.flipped
	var peak=.344 if not fall.channel else .219
	for reflect in [false,true]:
		for angle in ([.0] if fall.channel else [.0,.365,-.365,.65,-.65]):
			var penalty=(.0021 if reflect else .0)+angle*angle*.011
			if penalty>=best: continue
			var pins=prediction(fall,side!=reflect,original+angle)
			var shift=Vector2.ZERO
			for attempt in 4:
				var move=_cost(pins,shift,others)
				var score=penalty+move.z+.047*shift.length_squared()
				if score<best:
					best=score
					fall.flipped=side!=reflect
					fall.bearing=original+angle
					fall.space=Vector3(shift.x,.0,shift.y)
					fall.landing=pins.duplicate()
					for k in pins.size(): fall.landing[k]+=shift
					if score<=.000012: return
				if move.z<.000042: break
				var next=(shift+Vector2(move.x,move.y)*1.11).limit_length(peak)
				if fall.channel: next=next.project(Vector2.RIGHT.rotated(-fall.channel.yaw))
				if fall.threshold and next.dot(fall.threshold.outward)<.0: next=next.project(fall.threshold.right)
				if shift.distance_squared_to(next)<.000014: break
				shift=next
