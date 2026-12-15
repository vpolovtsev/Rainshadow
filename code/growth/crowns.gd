extends RefCounted
# [FICTIONAL] Camera clearance for tree crowns. Cache only nearby trees.
# The standing batches are the source of truth after a fall or a new road.
const Stands=preload("res://code/growth/stands.gd")
const RANGE=32.
var stands
var revision=-1
var _eye=Vector2.INF
var crowns=PackedVector4Array()
var roots=PackedFloat32Array()

func _fit(p:Vector2):
	revision=stands.revision
	_eye=p
	crowns.clear()
	roots.clear()
	var margin=Vector2.ONE*RANGE
	var a=Vector2i(((p-margin)/Stands.BLOCK).floor())
	var b=Vector2i(((p+margin)/Stands.BLOCK).floor())
	for z in range(a.y,b.y+1):
		for x in range(a.x,b.x+1):
			for kind in [Stands.FIR,Stands.SPRUCE,Stands.LIME,Stands.ALDER,Stands.OAK]:
				var group=stands.blocks.get(Vector3i(x,kind,z))
				if not group: continue
				for pose in group.poses:
					var trunk=Vector2(pose.origin.x,pose.origin.z)
					if trunk.distance_squared_to(p)>RANGE*RANGE: continue
					var tip=pose*Vector3(0.,Stands.HEIGHTS[kind],0.)
					var point=pose.origin.lerp(tip,.62)
					var radius=Stands.RADII[kind]*maxf(pose.basis.x.length(),pose.basis.z.length())
					crowns.append(Vector4(point.x,point.z,tip.y+.38,radius))
					roots.append(pose.origin.y)

func clearance(start:Vector2,end:Vector2,aim:float,eye:float) -> float:
	if not stands: return .0
	if revision!=stands.revision or end.distance_squared_to(_eye)>36.: _fit(end)
	var ray=end-start
	var span=ray.length()
	if span<.025: return .0
	var inverse=1./ray.length_squared()
	var minimum=maxf(.41,1.-17./span)
	var lift=.0
	for i in crowns.size():
		var crown=crowns[i]
		if crown.z<minf(aim,eye): continue
		var at=Vector2(crown.x,crown.y)
		var t=clampf((at-start).dot(ray)*inverse,minimum,1.)
		var gap=at.distance_squared_to(start+ray*t)
		var width=crown.w+.39
		if gap>width*width*1.94: continue
		var bottom=roots[i]
		var center=lerpf(aim,eye,t)
		# Allow low camera passes beneath the branches. Only the
		# central trunk blocks the lens in that band.
		if center<lerpf(bottom,crown.z,.228) and gap>(.196*width)**2: continue
		var ratio=sqrt(gap)/width
		var edge=1.-smoothstep(.82,1.39,ratio)
		var peak=crown.z-(crown.z-bottom)*.24*smoothstep(.48,1.14,ratio)
		var first=maxf(minimum,t-width*.39/span)
		lift=maxf(lift,edge*(peak-lerpf(aim,eye,first))/first)
	return lift
