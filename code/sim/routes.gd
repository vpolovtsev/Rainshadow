extends RefCounted
# [FICTIONAL] A shared plan for the road shader, movement, vegetation, chart
# and settlement builder. All coordinates below are authored map proportions.
# Every branch starts on an actual point of the network. Each base keeps the
# last straight approach so that the gate bend matches the flattened yard.
var paving=PackedVector4Array()
var course={}
var _serial=0
var lanes:Array[PackedVector2Array]=[]
var villages=PackedVector3Array()
var _rng=RandomNumberGenerator.new()
var _extent=400.
var _zone=0
var _flip=1.
var _roads={}
const STEP=48.

func layout(size:float,starts:Array,region:int,seed_value:int):
	_extent=size
	_zone=region
	_rng.seed=int(seed_value)*2971+region*521+17
	_flip=-1. if _rng.randi()&1 else 1.
	paving.clear()
	course.clear()
	_serial=0
	lanes.clear()
	villages.clear()
	_roads.clear()
	match region:
		0: _village()
		1: _forest()
		2: _city()
		3: _desert()
		4: _tundra()
	# Join the outposts to the closest existing paved street. Do not
	# introduce a spurious crossroads through the middle of every biome.
	for base in starts: _gate(base)
	# Only the few nearby lengths are needed to determine a speed bonus.
	for road in paving:
		var a=Vector2(road.x,road.y)
		var b=Vector2(road.z,road.w)
		var lo=Vector2i(((a.min(b)-Vector2.ONE*4.)/STEP).floor())
		var hi=Vector2i(((a.max(b)+Vector2.ONE*4.)/STEP).floor())
		for z in range(lo.y,hi.y+1):
			for x in range(lo.x,hi.x+1):
				var key=Vector2i(x,z)
				if not _roads.has(key): _roads[key]=PackedVector4Array()
				_roads[key].append(road)

func near(p:Vector2) -> PackedVector4Array:
	return _roads.get(Vector2i((p/STEP).floor()),PackedVector4Array())

func _nearest(p:Vector2) -> Vector2:
	var distance=INF
	var closest=Vector2.ZERO
	for edge in paving:
		var a=Vector2(edge.x,edge.y)
		var b=Vector2(edge.z,edge.w)
		var point=Geometry2D.get_closest_point_to_segment(p,a,b)
		var d=p.distance_squared_to(point)
		if d<distance:
			distance=d
			closest=point
	return closest

# A tangent through each junction keeps turnoffs attached. Short lengths
# and the final apron stay straight. City blocks keep their square corners.
func _sweep(points,gate=false) -> PackedVector2Array:
	if points.size()<3 or _zone==2: return PackedVector2Array(points)
	var result=PackedVector2Array([points[0]])
	for i in range(1,points.size()):
		var a:Vector2=points[i-1]
		var b:Vector2=points[i]
		var length=a.distance_to(b)
		if length<.5: continue
		var forward=a.direction_to(b)
		var back=points[i-2].direction_to(a) if i>1 else forward
		var next=b.direction_to(points[i+1]) if i+1<points.size() else forward
		if gate and i==points.size()-1: back=forward
		if gate and i==points.size()-2: next=forward.lerp(next,.75).normalized()
		var amount=[.36,.41,.0,.21,.23][_zone]
		var left=a+(.78*forward+.22*back if back.dot(forward)<-.1 else (forward+back).normalized())*length*amount
		var right=b-(.78*forward+.22*next if next.dot(forward)<-.1 else (forward+next).normalized())*length*amount
		var count=clampi(roundi(length/21.),1,5) if back.dot(forward)<.999 or next.dot(forward)<.999 else 1
		for k in range(1,count+1):
			var t=float(k)/count
			var u=1.-t
			result.append(a*u*u*u+left*(3.*t*u*u)+right*(3.*t*t*u)+b*t*t*t)
	return result

func _pave(corners,gate=false):
	var points=_sweep(corners,gate)
	var offset=.0
	_serial+=1
	for i in range(1,points.size()):
		var a=points[i-1]
		var b=points[i]
		var key=Vector4(a.x,a.y,b.x,b.y)
		if a.distance_squared_to(b)<.01 or course.has(key): continue
		paving.append(key)
		course[key]=Vector2(offset,_serial)
		offset+=a.distance_to(b)

func _gate(home:Vector2):
	var direction=home.normalized()
	var link=home-direction*62.
	var toe=direction*(_extent+105.)/maxf(absf(direction.x),absf(direction.y))
	if _zone==2 and _nearest(home).distance_squared_to(home)<.01 and _nearest(link).distance_squared_to(link)<.01:
		return
	var join=_nearest(link)
	var bends=[join]
	if join.distance_to(link)>95.:
		if _zone==2:
			var corner=Vector2(link.x,join.y) if absf(join.x-link.x)>absf(join.y-link.y) else Vector2(join.x,link.y)
			bends.append(corner)
		else:
			var normal=join.direction_to(link).orthogonal()
			var swing=_rng.randf_range(-.18,.18)*join.distance_to(link)
			var elbow=join.lerp(link,.52)+normal*swing
			bends.append(join.lerp(elbow,.78))
			bends.append(elbow.lerp(link,.23))
	bends.append(link)
	bends.append(toe)
	_pave(bends,true)

func _lane(points):
	var result=PackedVector2Array()
	var edge=Vector2.ONE*(_extent-9.)
	for p in points:
		var next=p.clamp(-edge,edge)
		if not result.is_empty() and next.distance_squared_to(result[-1])<.25: continue
		result.append(next)
	if result.size()>1:
		if _zone in [0,1]: result=_sweep(result)
		lanes.append(result)

func _cluster(center:Vector2,radius:float):
	villages.append(Vector3(center.x,center.y,radius))

# Lower probability away from hamlets and roadside clearings. Cities fill
# block faces. The tundra preserves gaps between the two groups of houses.
func occupation(p:Vector2) -> float:
	if _zone==2: return 1.
	var weight=.0
	for v in villages:
		var d=p.distance_to(Vector2(v.x,v.y))
		weight=maxf(weight,1.-smoothstep(v.z*.54,v.z*1.34,d))
	return lerpf([.26,.09,1.,.12,.075][_zone],1.,weight)

func _village():
	# A winding high street flanks a green and two outlying farm groups.
	for side in [-1.,1.]:
		var along=Vector2.RIGHT*side
		var across=Vector2.DOWN*_flip*side
		var hamlet=along*_rng.randf_range(97.,138.)+across*_rng.randf_range(12.,39.)
		var start=hamlet*.53
		var end=along*(_extent*.46)+across*_rng.randf_range(-10.,12.)
		_pave([Vector2.ZERO,start,hamlet,end])
		var gate=hamlet+across*_rng.randf_range(74.,102.)
		var chapel=start+across*68.-along*27.
		_lane([start,chapel,gate-along*24.,gate,gate+along*42.-across*28.,end])
		var bend=gate+across*73.+along*_rng.randf_range(-52.,21.)
		_lane([gate,bend,bend+across*47.-along*27.,bend+across*106.-along*19.])
		var field=hamlet-across*_rng.randf_range(83.,133.)+along*21.
		_lane([hamlet,field+across*39.,field,field+along*68.-across*23.,field+along*123.])
		_lane([field,field-along*75.-across*21.,field-along*137.-across*69.])
		_cluster(hamlet.lerp(chapel,.5),107.)
		_cluster(field,69.)
		_cluster(bend,49.)

func _forest():
	# The two traverses have side tracks that fork and end at clearings.
	for side in [-1.,1.]:
		var along=Vector2.RIGHT*side
		var across=Vector2.DOWN*_flip*side
		var fork=along*96.+across*_rng.randf_range(48.,79.)
		var elbow=along*147.+across*_rng.randf_range(32.,65.)
		var end=along*(_extent*.45)
		_pave([Vector2.ZERO,along*55.+across*17.,fork,elbow,end])
		var rise=fork+across*87.+along*_rng.randf_range(-45.,25.)
		var clearing=rise+across*64.+along*53.
		_lane([fork,rise,clearing,clearing+along*74.-across*28.,clearing+along*124.-across*15.])
		_lane([rise,rise-along*66.+across*41.,rise-along*131.+across*27.,rise-along*186.+across*95.])
		_lane([clearing,clearing+across*54.-along*21.,clearing+across*102.+along*39.])
		var camp=along*_rng.randf_range(152.,199.)-across*_rng.randf_range(86.,130.)
		var outcrop=camp+along*83.-across*33.
		_lane([end,end-across*57.-along*39.,camp,outcrop,outcrop+along*52.+across*46.])
		_lane([camp,camp-along*54.-across*41.,camp-along*96.-across*47.])
		_cluster(clearing,63.)
		_cluster(camp,75.)
		_cluster(fork,64.)

func _city():
	# Continuous avenues define a few large blocks. Local mews terminate on
	# different sides of a block. Outer streets stop short of the last block.
	var xs=[0.]
	var zs=[0.]
	for side in [-1.,1.]:
		var x=.0
		var z=.0
		for i in 3:
			x+=side*_rng.randf_range(64.,81.)
			z+=side*_rng.randf_range(68.,86.)
			xs.append(x)
			zs.append(z)
	xs.sort()
	zs.sort()
	_pave([Vector2(-_extent-100.,0.),Vector2(_extent+100.,0.)])
	_pave([Vector2(0.,-_extent-100.),Vector2(0.,_extent+100.)])
	for i in 7:
		if i==3: continue
		var inset=1 if i==0 or i==6 else 0
		var first=Vector2(xs[i],zs[inset])
		var last=Vector2(xs[i],zs[6-inset])
		if i in [1,5]: _pave([first,last])
		else: _lane([first,last])
		var left=Vector2(xs[inset],zs[i])
		var right=Vector2(xs[6-inset],zs[i])
		if i in [1,5]: _pave([left,right])
		else: _lane([left,right])
	# Extra half-block courts give dwellings a service side.
	for i in [0,2,3,5]:
		var across=1 if _rng.randi()&1 else 4
		var elbow=Vector2(lerpf(xs[i],xs[i+1],.5),lerpf(zs[across],zs[across+1],.5))
		var end=Vector2(xs[i+1] if i<3 else xs[i],elbow.y)
		_lane([Vector2(elbow.x,zs[across]),elbow,end])

func _desert():
	# Two offset, blocky courtyard districts sit beside the through road.
	# Dust tracks continue out of each settlement with long gaps in between.
	for side in [-1.,1.]:
		var u=Vector2.RIGHT*side
		var v=Vector2.DOWN*side*_flip
		var main=u*_rng.randf_range(87.,119.)-v*_rng.randf_range(18.,39.)
		var end=u*(_extent*.46)+v*_rng.randf_range(-10.,14.)
		_pave([Vector2.ZERO,main,end])
		var court=main+v*_rng.randf_range(93.,119.)-u*_rng.randf_range(10.,35.)
		var width=_rng.randf_range(59.,78.)
		var depth=_rng.randf_range(60.,79.)
		var a=court-u*width*.52
		var b=court+u*width*.48
		var d=a+v*depth
		var c=b+v*depth
		_lane([main,main+v*43.,b-v*21.,b,a,d,c,b])
		var alcove=b+u*_rng.randf_range(69.,88.)
		var far=alcove+v*depth*.55
		_lane([b,alcove,far,c-v*depth*.45])
		_lane([far,far+v*55.,far+u*74.+v*95.,far+u*151.+v*88.])
		var split=main-v*108.+u*37.
		_lane([main,split,split-v*83.+u*24.,split-v*126.+u*97.])
		_lane([split,split-u*81.-v*7.,split-u*132.+v*58.])
		_cluster(court+v*34.+u*18.,111.)
		_cluster(split,53.)

func _tundra():
	# An exposed causeway with short perpendicular service rows, paired
	# loops and a dead-end spur leading past the last occupied parcel.
	for side in [-1.,1.]:
		var u=Vector2.RIGHT*side
		var v=Vector2.DOWN*_flip*side
		var dock=u*_rng.randf_range(57.,82.)+v*_rng.randf_range(54.,77.)
		var terminal=dock+v*_rng.randf_range(108.,147.)
		_pave([Vector2.ZERO,dock,terminal,terminal+v*66.-u*59.])
		for i in 3:
			var cross=dock.lerp(terminal,float(i)*.5)
			var reach=_rng.randf_range(91.,147.) if i!=1 else _rng.randf_range(58.,75.)
			_lane([cross,cross+u*reach])
			if i!=1: _lane([cross,cross-u*_rng.randf_range(61.,85.)])
		var loop=dock+u*86.
		_lane([loop,terminal+u*86.])
		var pad=terminal+u*86.
		_lane([pad,pad+v*61.,pad+u*67.+v*97.,pad+u*129.+v*88.])
		_cluster(dock+u*28.,77.)
		_cluster(terminal+u*61.,88.)
		_cluster(terminal-u*49.,52.)
