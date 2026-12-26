extends RefCounted
# [FICTIONAL] A blast pushes loose material that was already in the air.
# Age the displaced material on the field clock. An orbit, a fixed frame
# and multiple draw calls must all recover the same position.
var start:float
var carry:Vector3
var travel:Vector3
var widening:float


func weight(now:float):
	return 1.-exp(-maxf(.0,now-start)*6.16)


func offset(now:float):
	return carry+travel*weight(now)


func expansion(now:float):
	return 1.+weight(now)*widening


# Material at the mouth of a pipe, the charge, the screen used by
# visibility and the vehicle are deliberately outside these lists.
static func push(pool,now:float,at:Vector3,radius:float,gain:float,axis=Vector3.ZERO):
	var affected=0
	for c in pool:
		if c.start>=now or c.start+c.span<=now or c.size.is_zero_approx(): continue
		var delta=c.position-at
		var d=delta.length()
		if d>=radius: continue
		var edge=1.-smoothstep(.0,radius,d)
		var along=Vector3(delta.x,.0,delta.z).normalized()
		if along.is_zero_approx(): along=Vector3.RIGHT.rotated(Vector3.UP,float(c.key)*2.39996)
		var spread=1.+.27*axis.dot(along)
		var power=edge*spread*gain
		if power<.053: continue
		var lift=.308+.211*maxf(.0,sin(c.key*2.162+.377))
		var drift=(along+.247*axis+Vector3.UP*lift).normalized()
		var pulse=new()
		pulse.start=now+minf(.126,d*.0117)
		if c.pulse: pulse.carry=c.pulse.offset(now).limit_length(4.97)
		pulse.travel=drift*minf(3.779,power)
		pulse.widening=minf(.449,.156*power)
		c.pulse=pulse
		affected+=1
	return affected
