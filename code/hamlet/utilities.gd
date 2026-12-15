extends RefCounted
# [FICTIONAL] A separate pass after garden walls and gates. Setting out
# services never draws from the parcel, road, or planting random streams.
const POLES=["linewood","linewood","linecast","linecast","linetwin"]
const LAMPS=["lantern","light","dual","light","light"]
const MARKS=["waystone","guide","bollard","guide","stake"]
const INTERVAL=[56.,31.,37.,47.,28.]
var pending=[]
var roads=[]
var _rng=RandomNumberGenerator.new()
var _used:Array[Rect2]=[]

func signpost(point:Vector2,yaw:float,key:String):
	pending.append({point=point,yaw=yaw,key=key})

func road(a:Vector2,b:Vector2,serial:int):
	# Curves come in short chords. Keep stationing and the last hanging
	# end across each chord of a continuous lane. A tight turn starts a
	# fresh run so a span never cuts across the inside of a whole corner.
	var end=roads.back() if not roads.is_empty() else null
	var direction=a.direction_to(b)
	if not end or end.serial!=serial or a.distance_squared_to(end.tail)>.01 or end.axis.dot(direction)<.51:
		end={serial=serial,main=serial>0,parts=[],distance=.0}
		roads.append(end)
	end.parts.append(Vector4(a.x,a.y,direction.x,direction.y))
	end.tail=b
	end.axis=direction
	end.distance+=a.distance_to(b)

func _station(roadway,s:float):
	var parts=roadway.parts
	for i in parts.size():
		var edge=parts[i]
		var p=Vector2(edge.x,edge.y)
		var q=roadway.tail if i==parts.size()-1 else Vector2(parts[i+1].x,parts[i+1].y)
		var length=p.distance_to(q)
		if s<=length:
			var along=Vector2(edge.z,edge.w)
			return {p=p+along*s,axis=along}
		s-=length
	return {p=roadway.tail,axis=roadway.axis}

func _space(street,point:Vector2,half:Vector2) -> bool:
	var box=Rect2(point-half,half*2.)
	if street._region==2 and street._land.city:
		var plan=street._land.city
		if plan.ramp(point)>.012: return false
		if half.x>.57 or half.y>.57:
			for q in [point+half,point-half,point+Vector2(half.x,-half.y),point+Vector2(-half.x,half.y)]:
				if plan.ramp(q)>.012: return false
	if not street._free(box) or street._land.verge(point)<.52: return false
	for used in _used:
		if box.intersects(used): return false
	return true

func _plant(street,key:String,p:Vector2,yaw:float,reach:float,half:Vector2):
	_used.append(Rect2(p-half,half*2.))
	var grade=street._land.height(p)
	return street._village.furnish(key,p,yaw,grade,reach)

func _slots(street,roadway,lines:bool):
	var region=street._region
	var distance=roadway.distance
	var pace=27.7 if lines else (26.4 if region==2 else 41.7)
	var margin=minf(7.86,distance*.172)
	var available=distance-2.*margin
	var bays=maxi(1,roundi(available/pace))
	var first=0 if lines else 1
	if lines and (available<11. or (region==2 and not roadway.main and _rng.randf()<.69)): return
	var previous
	for n in range(first,bays+1):
		var at=margin+available*(n+(.0 if lines else -.5))/bays
		var sample=_station(roadway,at)
		var center=sample.p
		var population=street._game.ground.roads.occupation(center)
		if not lines and population<.28: continue
		if not roadway.main and population<.22: continue
		# A few metres' travel along a verge can move a pole from the
		# middle of a driveway onto a perfectly clear strip of grass.
		for offset in [.0,2.17,-1.86,4.01,-3.896]:
			if (at+offset)<2. or (at+offset)>distance-2.: continue
			var anchor=_station(roadway,at+offset)
			var normal=anchor.axis.orthogonal()*(1. if lines else -1.)
			var yaw=atan2(normal.x,normal.y)+(PI*.5 if lines else .0)
			var p=anchor.p+normal*((3.5 if roadway.main else 2.7)+(1.26 if lines else 1.11))
			var gap=Vector2.ONE*((.89 if region==4 else .544) if lines else .533)
			if not _space(street,p,gap): continue
			if lines:
				if previous and previous.point.distance_to(p)<9.: continue
				if region==4:
					var end=normal*.565
					if absf(street._land.height(p+end)-street._land.height(p-end))>.26: continue
				if previous and previous.point.distance_to(p)>38.5: previous=null
				var current={point=p,yaw=yaw,id=0}
				if previous and _clear_span(street,previous.point,p):
					var key=POLES[region]
					if not previous.id:
						var post=_plant(street,key,previous.point,previous.yaw,338.,gap)
						previous.id=post.get_meta(&"street_fitting")
					var post=_plant(street,key,p,yaw,338.,gap)
					current.id=post.get_meta(&"street_fitting")
					street._village.furniture.join_posts(street._village,previous.id,current.id)
				previous=current
			else:
				_plant(street,LAMPS[region],p,yaw,304.,gap)
			break

func _clear_span(street,a:Vector2,b:Vector2):
	for house in street._village.obstacles:
		if street._village.furniture._crosses(house.grow(1.32),a,b): return false
	return true

func _markers(street,roadway):
	var region=street._region
	var run=roadway.distance
	var length=INTERVAL[region]*(1. if roadway.main else 1.46)
	if run<12.: return
	var cursor=_rng.randf_range(.17,.71)*length
	# Mount the reflectors along the road tangent. Cast rails and the
	# bollard groups follow the edge of the pavement at each corner.
	while cursor<run-4.:
		var sample=_station(roadway,cursor)
		var center=sample.p
		var direction=sample.axis
		cursor+=length*_rng.randf_range(.89,1.18)
		var side=1. if _rng.randf()<.5 else -1.
		var count=2 if region in [1,4] or _rng.randf()<.236 else 1
		var gap=(3.5 if roadway.main else 2.7)+_rng.randf_range(.69,1.082)
		for i in count:
			var normal=Vector2(direction.y,-direction.x)*side
			var point=center+normal*gap
			side=-side
			if not _space(street,point,Vector2.ONE*.43): continue
			var yaw=atan2(normal.x,normal.y)
			if region==2:
				if _rng.randf()<.42:
					var box=direction.abs()*1.056+Vector2.ONE*.19
					if not _space(street,point,box): continue
					var step=direction*.769
					if absf(street._land.height(point+step)-street._land.height(point-step))>.157: continue
					_plant(street,"rail",point,yaw,138.,box)
				else:
					for j in range(-1,2):
						var center_post=point+direction*j*1.347
						if _space(street,center_post,Vector2.ONE*.495):
							_plant(street,"bollard",center_post,yaw,129.,Vector2.ONE*.495)
			else:
				var tag=MARKS[region]
				if region==3 and _rng.randf()<.395: tag="waystone"
				_plant(street,tag,point,yaw+PI*.5+_rng.randf_range(-.061,.061),175.,Vector2.ONE*.43)

func finish(street):
	_rng.seed=int(street._game.cfg.seed)*5953+547
	for line in roads: _slots(street,line,true)
	for line in roads: _slots(street,line,false)
	for entry in pending:
		var gap=Vector2.ONE*.87
		if _space(street,entry.point,gap):
			_plant(street,entry.key,entry.point,entry.yaw,304.,gap)
	for line in roads: _markers(street,line)
