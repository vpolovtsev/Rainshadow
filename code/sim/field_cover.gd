extends RefCounted
# [FICTIONAL] A strip is made up of separate footprints. Each contributes
# independently to shelter, observation in fog and the swept vehicle body.
# A rock or concrete block also belongs to the two route grids. No renderer,
# mesh load order, texture quality or camera setting participates in cover.
const Book=preload("res://code/book.gd")
enum { STONE, HEDGE, FENCE }
const BIN=12.
const REACH=[4.43,2.88,2.53]
const FIELDS=["rock_multiplier","hedge_multiplier","fence_multiplier"]
const LABELS=[
	["Fieldstone","Hawthorn","Pasture rail"],
	["Mossy rock","Undergrowth","Split rail"],
	["Road block","Privet","Chain-link"],
	["Sandstone","Thorn scrub","Brush screen"],
	["Glacial rock","Low willow","Snow fence"],
]
# Local X length, height above soil, local Z thickness.
const MASS=[
	Vector3(3.32,1.673,2.21),Vector3(3.91,1.908,2.71),Vector3(1.581,1.092,.454),
	Vector3(4.21,2.083,2.79),Vector3(3.797,1.694,2.75)]
const BRUSH=[
	Vector3(1.51,1.485,1.42),Vector3(1.79,1.73,1.721),Vector3(1.28,1.29,1.12),
	Vector3(1.717,1.051,1.533),Vector3(1.58,.897,1.292)]
const FRAME=[
	Vector3(2.36,1.194,.175),Vector3(2.491,1.16,.369),Vector3(1.977,1.975,.137),
	Vector3(2.09,1.143,.285),Vector3(2.178,1.55,.764)]
const LENGTHS=[1,7,5]
var records=[]
var bins={}
var blocks=[]
var group_count=0
var serial=0

static func size_of(kind:int,region:int):
	return [MASS,BRUSH,FRAME][kind][region]


static func length_of(kind:int,region:int):
	return 3 if kind==STONE and region==2 else LENGTHS[kind]


static func outline(point:Vector2,yaw:float,size:Vector2):
	var along=Vector2.from_angle(-yaw).abs()
	var extent=size.x*along+size.y*Vector2(along.y,along.x)
	return Rect2(point-.5*extent,extent)


static func footprint(point:Vector2,yaw:float,kind:int,region:int,n=0):
	var dim=size_of(kind,region)
	if n<=0: n=length_of(kind,region)
	return outline(point,yaw,Vector2(n*dim.x,dim.z))


func _index(item):
	var zone:Rect2=item.box.grow(REACH[item.kind]+.25)
	var lo=Vector2i((zone.position/BIN).floor())
	var hi=Vector2i((zone.end/BIN).floor())
	for z in range(lo.y,hi.y+1):
		for x in range(lo.x,hi.x+1):
			var key=Vector2i(x,z)
			if not bins.has(key): bins[key]=[]
			bins[key].append(item)


func place(ground,point:Vector2,yaw:float,kind:int,region:int,n=0) -> Array:
	var rows=[]
	group_count+=1
	if n<=0: n=length_of(kind,region)
	var base=size_of(kind,region)
	var axis=Vector2.from_angle(-yaw)
	var rear=Vector2(-axis.y,axis.x)
	var dice=RandomNumberGenerator.new()
	dice.seed=hash([ground.district,region,kind,point,yaw])
	var variation=dice.randi_range(0,4)
	for i in n:
		var spot=point+axis*((i-(n-1)*.5)*base.x)
		var size=base
		if kind==HEDGE:
			var wild=.18 if region!=2 else .039
			size.y*=dice.randf_range(1.-wild,1.+wild)
			spot+=rear*dice.randf_range(-wild,wild)
		elif kind==STONE and region!=2:
			size.y*=dice.randf_range(.91,1.096)
		var half=Vector2(size.x,size.z)*.5
		var box=outline(spot,yaw,half*2.)
		var item={id=records.size(),group=group_count,bay=i,total=n,kind=kind,region=region,angle=yaw,
			spot=spot,axis=axis,rear=rear,half=half,size=size,box=box,active=true,collider=0,
			variant=(variation+i+dice.randi_range(0,1))%5,salt=dice.randi_range(0,999983)}
		if kind==FENCE: item.variant=4 if i+1==n else item.variant%4
		if kind==STONE:
			blocks.append(item)
		else:
			item.collider=ground.crossing.add(&"field",item.id,spot,yaw,half,i,item,LABELS[region][kind])
		_index(item)
		rows.append(item)
		records.append(item)
	serial+=1
	return rows


func around(box:Rect2,include_lost=false) -> Array:
	var taken={}
	var lo=Vector2i((box.position/BIN).floor())
	var hi=Vector2i((box.end/BIN).floor())
	for z in range(lo.y,hi.y+1):
		for x in range(lo.x,hi.x+1):
			for item in bins.get(Vector2i(x,z),[]):
				if (include_lost or item.active) and item.box.intersects(box,true): taken[item.id]=item
	return taken.values()


func overlaps(box:Rect2):
	return not around(box).is_empty()


static func local(item,p:Vector2) -> Vector2:
	var q=p-item.spot
	return Vector2(q.dot(item.axis),q.dot(item.rear))


static func near_sq(item,p:Vector2):
	var q=local(item,p)
	return q.distance_squared_to(q.clamp(-item.half,item.half))


# [FICTIONAL] Intersect the incoming segment, clipped at the two people.
# A nearby fence behind the recipient, a missing bay or an obstacle beyond
# the shooter never contributes. Use a narrower core than the leaf outline.
static func screened(item,q:Vector2,source:Vector2):
	var a=local(item,source)
	var size=item.half
	if item.kind!=STONE or item.region==2:
		var diff=q.y-a.y
		if absf(diff)<.0001: return false
		var t=-a.y/diff
		if t<.0 or t>1.: return false
		return absf(lerpf(a.x,q.x,t))<=size.x
	# The rounded footprint leaves both corners of the bounding rectangle open.
	var contact=Geometry2D.get_closest_point_to_segment(Vector2.ZERO,a/size,q/size)
	return contact.length_squared()<=.917


func nearest(p:Vector2,source=Vector2.INF):
	var pick=null
	var dist=INF
	var score=1.01
	for item in bins.get(Vector2i((p/BIN).floor()),[]):
		if not item.active: continue
		var q=local(item,p)
		var d=q.distance_squared_to(q.clamp(-item.half,item.half))
		if d>REACH[item.kind]*REACH[item.kind]: continue
		var value=Book.rules[FIELDS[item.kind]]
		if value>score or value==score and d>=dist: continue
		if source.is_finite() and not screened(item,q,source): continue
		pick=item
		dist=d
		score=value
	return pick


func protection(p:Vector2,source=Vector2.INF) -> float:
	var item=nearest(p,source)
	return Book.rules[FIELDS[item.kind]] if item else 1.


func remove_plot(ground,box:Rect2):
	var gone=PackedInt32Array()
	for item in around(box):
		if item.kind==STONE: continue
		item.active=false
		ground.crossing.retire(item.collider)
		gone.append(item.id)
	if not gone.is_empty(): serial+=1
	return gone


func impact(ground,where:Vector2,r:float,drift:Vector3):
	var result=[]
	if r<=.0: return result
	for item in around(Rect2(where,Vector2.ZERO).grow(r)):
		if near_sq(item,where)>r*r: continue
		var hard=item.kind==STONE
		# [FICTIONAL] Rock survives. The rim of a large blast can scuff
		# it but cannot remove its pathfinding or cover footprint.
		var dir=where.direction_to(item.spot)
		if not drift.is_zero_approx(): dir=(dir+Vector2(drift.x,drift.z)*.87).normalized()
		if dir.is_zero_approx(): dir=item.rear
		if not hard:
			item.active=false
			ground.crossing.retire(item.collider)
		result.append({key=item.id,pos=where,direction=dir,speed=3.+r*.71,blast=true})
	if not result.is_empty(): serial+=1
	return result

# [FICTIONAL] Probe a bounded camera ray, visiting each local bin once.
# A hill in front of the target wins. Sampling at less than twice the
# narrowest bin apron also catches edge-on wire and diagonal rails.
func pick(terrain,origin:Vector3,ray:Vector3,limit:float):
	var best=limit
	var result=null
	var flat=Vector2(ray.x,ray.z)
	var eye=Vector2(origin.x,origin.z)
	var count=maxi(1,ceili(flat.length()*limit/4.))
	var previous=Vector2i.MAX
	var seen={}
	for i in count+1:
		var travel=limit*i/count
		if travel>best+4. and flat.length_squared()>.98: break
		var key=Vector2i(((eye+flat*travel)/BIN).floor())
		if previous==key: continue
		previous=key
		for item in bins.get(key,[]):
			if not item.active or seen.has(item.id): continue
			seen[item.id]=true
			var dif=item.spot-eye
			var perp=dif.cross(flat)
			if perp*perp>flat.length_squared()*item.half.length_squared(): continue
			var offset=Vector3(-dif.x,origin.y-terrain.height(item.spot),-dif.y)
			var box=AABB(Vector3(-item.half.x,-.16,-item.half.y),item.size+Vector3.UP*.16)
			var a=offset.rotated(Vector3.UP,-item.angle)
			var hit=box.intersects_ray(a,ray.rotated(Vector3.UP,-item.angle))
			if hit==null: continue
			var d=hit.distance_to(a)
			if d>best: continue
			best=d
			result={item=item,point=origin+ray*d,distance=d}
	return result


# [FICTIONAL] Enter from the side the section is already on. Do not
# silently route it around a rock to the far side or onto a blocked cell.
static func approach(ground,item,from:Vector2):
	var side=item.rear if item.rear.dot(from-item.spot)>=.0 else -item.rear
	if item.kind==STONE and item.region!=2:
		side=item.spot.direction_to(from) if item.spot!=from else item.rear
	for bend in ([.0,.21,-.21,.403,-.403] if item.kind==STONE and item.region!=2 else [.0]):
		var normal=side.rotated(bend)
		var tangent=normal.orthogonal()
		var thickness=absf(normal.dot(item.axis))*item.half.x+absf(normal.dot(item.rear))*item.half.y
		for step in 11:
			var offset=(1.418 if item.kind!=STONE else 1.822)+.252*step
			for span in [.0,.467,-.467,.899,-.899]:
				var at=item.spot+normal*(thickness+offset)+tangent*span
				if not ground.open(at): continue
				if near_sq(item,at)>pow(REACH[item.kind]-.15,2.): continue
				if not screened(item,local(item,at),item.spot-normal*10.): continue
				return at
	return Vector2.INF
