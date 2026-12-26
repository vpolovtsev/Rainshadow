extends RefCounted
# [FICTIONAL] Shared local XZ pattern for the cut, revetments, entry
# walk and section poses. Keep the shape in relief.gdshaderinc and
# pipeline/grade/surface.hpp in step with this portable sampler.
const REACH=6.08
const DEPTH=1.163
const STAGES=5


static func bend(x:float) -> float:
	return -.086+.219*smoothstep(-2.91,-1.42,x)-.191*smoothstep(.948,2.71,x)


static func profile(q:Vector2) -> Vector2:
	var along=absf(q.x)
	var z=q.y-bend(q.x)
	var across=absf(z)
	var ends=1.-smoothstep(3.18,5.16,along)
	if ends<=.0 or across>=2.193: return Vector2.ZERO
	var bulge=.117*(1.-smoothstep(.341,1.306,along))
	var line=across-bulge
	var floor_cut=1.-smoothstep(.509,1.161,line)
	var lip=smoothstep(.78,1.25,line)*(1.-smoothstep(1.297,2.07,line))
	var lift=.239+.042*sin(q.x*4.77+q.y*1.23)+.034*sin(q.x*7.93-q.y*2.04)
	if z>.0: lift*=.761
	# A shallow step rises from the irregular drainage channel.
	var deep=DEPTH-.309*(1.-smoothstep(-.304,-.094,z))
	var pit=lift*lip-deep*floor_cut
	var rough=ends*(.187*floor_cut+.94*lip)
	return Vector2(pit*ends,rough)


static func record(center:Vector2,yaw:float,strength:float):
	# A positive z remains the inverse radius of a blast. Negative
	# records store the angle of a cut, with w its added share.
	return Vector4(center.x,center.y,-1.-fposmod(yaw,TAU),strength)


static func offset(change:Vector4,point:Vector2):
	return (point-Vector2(change.x,change.y)).rotated(-change.z-1.)


static func station(i:int,total:int):
	var places=[.0,-2.471,2.551] if total<=3 else [.0,-1.403,1.388,-2.921,2.899]
	var x=places[mini(i,places.size()-1)]
	return Vector2(x,bend(x)-[.278,.287,.262,.256,.312][i%5])
