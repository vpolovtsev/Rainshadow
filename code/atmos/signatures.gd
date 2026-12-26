extends RefCounted
# [FICTIONAL] Exposure, color and apparent travel are art controls. None
# of these values affect impacts, fire intervals, accuracy or damage.
# Rifle swatches follow the four uniform / carried-mesh indices.
const ROOF=4
const MAIN=5
const HOWITZER=6
const EXHAUST=7
const AIR=8
const TAKEOFF=.119
# Radius at close range, maximum streak length, seconds in the frame,
# hot core tint, brightness. The third column scales the visual clock.
const TRACK=[
	[.009,2.11,.112,Vector3(1.,.28,.064),4.1],
	[.010,1.87,.119,Vector3(1.,.43,.094),3.9],
	[.010,2.26,.113,Vector3(1.,.202,.052),4.4],
	[.011,2.49,.117,Vector3(1.,.35,.061),4.6],
	[.016,3.48,.144,Vector3(1.,.29,.055),5.1],
	[.041,7.62,.172,Vector3(1.,.447,.123),7.9],
	[.038,6.54,.244,Vector3(1.,.57,.28),5.4],
	[.047,5.15,.119,Vector3(1.,.376,.113),5.1],
	[.022,4.37,.164,Vector3(1.,.35,.072),5.5]]
# Optical footprint, light range and energy, exposure duration, lateral
# lobes, gas envelope. The unit here is the size of the shared volume.
const SMALL=[
	[.048,1.12,.87,.040,4.,.85],
	[.054,1.19,.92,.042,3.,.93],
	[.061,1.27,1.09,.047,2.,1.04],
	[.057,1.23,1.01,.045,5.,.98],
	[.122,1.94,2.38,.058,2.,1.68]]


# [FICTIONAL] The older exhaust volume and the moving light share
# one art clock. z is a chord coordinate, not an integrator.
static func arc(axis:Vector3,chord:Vector3):
	var along=chord.normalized()
	var p=axis.normalized()
	var cosine=p.dot(along)
	return ((p-along*cosine)/maxf(.38,cosine)).limit_length(1.6)*chord.length()


static func advance(time:float):
	var s=maxf(.0,time-TAKEOFF)
	return 21.*s+65.*s*s


static func release(distance:float):
	return TAKEOFF+(sqrt(441.+260.*distance)-21.)/130.


static func course(at:Vector3,bearing:Vector3,end:Vector3):
	var chord=end-at
	if not chord.is_finite() or chord.length()<1.5 or chord.dot(bearing)<.0: return bearing*54.
	return chord


static func frame(heading:Vector3) -> Basis:
	return Basis.looking_at(heading,Vector3.FORWARD if absf(heading.y)>.995 else Vector3.UP)
