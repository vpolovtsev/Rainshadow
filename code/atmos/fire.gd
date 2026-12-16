extends RefCounted
# [FICTIONAL] A common, replayable source for the bright column, the low
# light on the street and the two sound layers. All times use the field clock.

static func source(at:Vector3,start:float,life:float,preview=false):
	return {point=at,started=start,span=life,tick=0,next=start,
			seed=2309+roundi(at.x*115.+at.z*673.),preview=preview,blend=.0}

static func phase(s) -> float:
	return fposmod(s.seed*.015183,TAU)

static func heat(age:float,fraction:float,weather:int) -> float:
	var value=(1.-smoothstep(.124,.718,fraction))*smoothstep(.0,.163,age)
	return value*.767 if weather==2 else value

static func pulse(age:float,angle:float) -> float:
	return .84+.097*sin(13.03*age+angle)+.061*cos(27.46*age)+.087*sin(4.17*age)

static func drift(angle:float) -> Vector2:
	return Vector2(.394,.126)*(.954+.232*sin(angle))
