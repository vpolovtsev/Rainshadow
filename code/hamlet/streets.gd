extends RefCounted
# [FICTIONAL] Procedural world, surface response and animation use authored game values.

const COLLECTIONS = [
	["chapel","lime","byre","stone","lime","stone","byre","shop","works"],
	["pine","pine","birch","timber","timber","byre","works"],
	["town","estate","estate","flats","town","flats","shop","works"],
	["adobe","adobe","sand","plaza","sand","plaza","works"],
	["lodge","lodge","lodge","tin","tin","works"],
]
const DENSITY = [.86,.68,.958,.88,.72]
const PITCH = [Vector2(15.,22.),Vector2(17.,25.),Vector2(14.,18.),Vector2(14.,18.),Vector2(17.,22.)]
const SETBACK = [Vector2(4.6,7.1),Vector2(5.1,10.5),Vector2(4.1,4.94),Vector2(3.98,5.1),Vector2(5.6,8.9)]
const CARS = ["saloon", "wagon", "van"]
var _rng = RandomNumberGenerator.new()
# Cosmetic choices must not consume the generator that places obstacles.
var _dressing = RandomNumberGenerator.new()
var _land
var _game
var _village
var _region: int
var _parcels: Array[Rect2] = []
var _gardens: Array[Vector4] = []
var _walks: Array[Rect2] = []
var _paint = PackedColorArray()
var _points = PackedVector3Array()
var _normals = PackedVector3Array()
var _uv = PackedVector2Array()
var _material = PackedVector2Array()
var _idx = PackedInt32Array()

func layout(hamlet, simulation, terrain):
	_game = simulation
	_land = terrain
	_village = hamlet
	_region = simulation.cfg.region
	_rng.seed = int(simulation.cfg.seed)*691 + 173
	_dressing.seed = int(simulation.cfg.seed)*6751 + 29
	for line in simulation.ground.spokes:
		_street(Vector2(line.x,line.y),Vector2(line.z,line.w),true)
	for lane in terrain.lanes:
		for i in range(1,lane.size()):
			_street(lane[i-1],lane[i],false)
	# The street ledger is complete before reserving any space for gardens.
	# They can yield to a later driveway, house or parked car, never vice versa.
	_parcels.append_array(_walks)
	for plot in _gardens:
		_enclose(Vector2(plot.x,plot.y),Vector2(plot.z,plot.w))
	_finish()

func _finish():
	var mesh=_take_mesh()
	return _village.street_mesh(mesh) if mesh else null

func _take_mesh():
	if not _idx.is_empty():
		var data = []
		data.resize(Mesh.ARRAY_MAX)
		data[Mesh.ARRAY_VERTEX] = _points
		data[Mesh.ARRAY_NORMAL] = _normals
		data[Mesh.ARRAY_TEX_UV] = _uv
		data[Mesh.ARRAY_TEX_UV2] = _material
		data[Mesh.ARRAY_COLOR] = _paint
		data[Mesh.ARRAY_INDEX] = _idx
		var mesh = ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
		_points = PackedVector3Array()
		_normals = PackedVector3Array()
		_uv = PackedVector2Array()
		_material = PackedVector2Array()
		_paint = PackedColorArray()
		_idx = PackedInt32Array()
		return mesh
	return null

func _pick(options):
	return options[_rng.randi_range(0,options.size()-1)]

func _street(a: Vector2, b: Vector2, main: bool):
	var length = a.distance_to(b)
	if length < 13.0:
		return
	var direction = a.direction_to(b)
	for side in [-1.0,1.0]:
		var normal = Vector2(direction.y,-direction.x)*side
		# Cardinal wall courses let navigation and damage share exact wall planes,
		# even where the lanes themselves turn diagonally between settlements.
		var front: Vector2
		if absf(normal.x) >= absf(normal.y):
			front = Vector2(-signf(normal.x),0)
		else:
			front = Vector2(0,-signf(normal.y))
		var yaw = atan2(-front.x,-front.y)
		var cursor = _rng.randf_range(7.0,12.0)
		var pitch=PITCH[_region]
		var setback=SETBACK[_region]
		var previous = Vector3.INF
		while cursor < length-5.0:
			var anchor = a+direction*cursor
			cursor += _rng.randf_range(pitch.x,pitch.y)
			if _rng.randf() > DENSITY[_region]*_game.ground.roads.occupation(anchor):
				continue
			var key = _pick(COLLECTIONS[_region])
			var size = _village.plot(key)
			var ext = _extent(size,front)
			var offset = (3.5 if main else 2.7)+_rng.randf_range(setback.x,setback.y)+normal.abs().dot(ext)*.5
			var center = anchor + normal*offset
			var rect = Rect2(center-ext*.5,ext)
			var parcel = rect.merge(Rect2(center+front*(size.y*.5+3.6),Vector2.ZERO)).grow(.89)
			if not _free(parcel) or not _verge(rect,4.0):
				continue
			var floor_y = _foundation(rect)
			if floor_y == INF:
				continue
			var obj = _village.furnish(key,center,yaw,floor_y)
			obj.set_instance_shader_parameter("patina",_rng.randf_range(.77,1.08))
			_village.register_lot(obj,rect,front,false)
			_parcels.append(parcel)
			var door = center+front*(size.y*.5)
			var half_width = 1.89 if key=="works" else _rng.randf_range(.55,.84)
			var across = Vector2(-front.y,front.x)
			var gate = door+front*2.9
			var lane = Geometry2D.get_closest_point_to_segment(gate,a,b)
			_drive(door,front,gate,lane,3.5 if main else 2.7,half_width,floor_y)
			_surround(center,front,across,size,half_width,key=="works")
			if _region in [0,1] and _rng.randf() < .4 and size.x>9 and key!="works":
				var site = door+front*2.92
				var h = _land.height(site)
				if absf(_land.height(site-across*4.3)-h)<.29 and absf(_land.height(site+across*4.3)-h)<.29:
					_village.furnish("picket",site,yaw,h,179.)
			if _rng.randf() < .62:
				var side_site = door + front*1.56 + across*size.x*.305
				var prop = "yard0" if key=="works" else ("yard1" if _region==2 else _pick(["yard1","yard2"]))
				# A wet or frozen yard gets bins in place of the washing line.
				if prop=="yard2" and (_region==4 or preload("res://code/book.gd").weather(_game.cfg) in [2,3]): prop="yard1"
				_village.furnish(prop,side_site,yaw,_land.height(side_site),143.)
			_frontage(key,door,front,across,size.x,yaw)
			if _rng.randf() < (.44 if _region==2 else .29):
				_park(center-across*(size.x*.5+2.28)+front*.9,front,yaw)
			if not main and _rng.randf() > .6:
				continue
			# Put services along the verge, not in the lane or opposite the door.
			var pole = anchor + normal*(5.14 if main else 4.33) + direction*5.46
			if not _free(Rect2(pole-Vector2.ONE*.43, Vector2.ONE*.86)) or _land.verge(pole)<.95:
				continue
			var road_yaw = atan2(normal.x,normal.y)
			var ground = _land.height(pole)
			# Consume the same legacy street-sign choice even on the new
			# utility side, to keep all later buildings and cars in place.
			var service = "light" if main or _region==2 else _pick(["sign9","sign12","sign14"])
			if side > 0:
				# A roadside run follows each village, including secondary lanes.
				# Turn the crossarm across the verge; a longitudinal arm would
				# make its two conductors project onto exactly the same line.
				var hanger = Vector3(pole.x,ground+7.89,pole.y)
				_village.furnish("pole",pole,road_yaw+PI*.5,ground)
				var span = hanger.distance_to(previous)
				if span < 78.:
					if span > 38.:
						var mid = Vector2(hanger.x+previous.x,hanger.z+previous.z)*.5
						if _free(Rect2(mid-Vector2.ONE*.5,Vector2.ONE)) and _land.verge(mid)>.96:
							var grade = _land.height(mid)
							_village.furnish("pole",mid,road_yaw+PI*.5,grade)
							var center_post = Vector3(mid.x,grade+7.89,mid.y)
							_span(previous,center_post,normal)
							_span(center_post,hanger,normal)
					else:
						_span(previous,hanger,normal)
				previous = hanger
			else:
				var rot = road_yaw if service=="light" else road_yaw-side*1.12
				_village.furnish(service,pole,rot,ground,304.)

func _frontage(key: String, door: Vector2, front: Vector2, across: Vector2, width: float, yaw: float):
	var choice = _dressing.randf()
	if choice < .21:
		return
	var item = "garden"
	if key=="works":
		item = "yard1"
	elif choice < .43:
		item = "cycle"
	elif _region==3:
		item = "succulents"
	elif _region==4:
		item = "yard0"
	elif choice > .86 and width > 9.25:
		item = "yard2" if _region!=2 else "yard1"
	var reach = _dressing.randf_range(1.24,2.11)
	var p = door+front*reach-across*(width*.298)
	var height = _land.height(p)
	if _land.verge(p) < 1.45 or absf(_land.height(p-across*1.46)-_land.height(p+across*1.46))>.231:
		return
	var turn = _dressing.randf_range(-.131,.131)
	var prop = _village.furnish(item,p,yaw+turn,height,153.)
	if item=="cycle":
		prop.rotation.x = -.119

func _span(a: Vector3,b: Vector3,normal: Vector2):
	for d in [-.86,.86]:
		var off = Vector3(normal.x*d,0.,normal.y*d)
		_cable(a+off,b+off,.019,.032+d*.005)
	var low = Vector3.DOWN*1.18
	_cable(a+low,b+low,.032,.044)

func _extent(size: Vector2, front: Vector2) -> Vector2:
	return size if front.x==0.0 else Vector2(size.y,size.x)

func _free(rect: Rect2) -> bool:
	var center = rect.get_center()
	var limit = _game.half-2.0
	var corner = center.abs()+rect.size*.5
	if maxf(corner.x,corner.y) > limit:
		return false
	for home in _game.starts:
		if rect.grow(40.0).has_point(home):
			return false
	for sector in _game.sectors:
		if sector.pos.distance_to(sector.pos.clamp(rect.position,rect.end)) < sector.radius+1.0:
			return false
	var works = _game.orbit.works
	var lane = Geometry2D.get_closest_point_to_segment(center,works,Vector2.ZERO)
	if center.distance_to(lane) < 8.0 + .5*rect.size.length():
		return false
	for lot in _parcels:
		if rect.intersects(lot):
			return false
	return true

func _verge(rect: Rect2, gap: float) -> bool:
	# A road may pass the middle of an edge, even if both corners look clear.
	var a = rect.position
	var end = rect.end
	for x in [a.x,(a.x+end.x)*.5,end.x]:
		for z in [a.y,(a.y+end.y)*.5,end.y]:
			if _land.verge(Vector2(x,z)) < gap:
				return false
	return true

func _foundation(rect: Rect2) -> float:
	var high = _land.height(rect.get_center())
	var low = high
	for x in [rect.position.x,rect.end.x]:
		for z in [rect.position.y,rect.end.y]:
			var h = _land.height(Vector2(x,z))
			high = maxf(high,h)
			low = minf(low,h)
	return minf(high,low+.27) if high-low<.49 else INF

func _park(p: Vector2, front: Vector2, yaw: float):
	var model = _pick(CARS)
	var ext = _extent(_village.plot(model),front)
	var rect = Rect2(p-ext*.5,ext)
	if not _free(rect.grow(.24)) or not _verge(rect,2.25):
		return
	var h = _land.height(p)
	var rise = _land.height(p+front*1.39)-_land.height(p-front*1.39)
	if absf(rise)>.31:
		return
	var vehicle = _village.furnish(model,p,yaw,h,277.)
	_village.register_lot(vehicle,rect,front,true)
	_parcels.append(rect.grow(.28))

func _edge(p: Vector3,q: Vector3,normal: Vector3,s: float,layer: int,color: Color,link: bool,stride: int = 2,finish: int = 14):
	var i = _points.size()
	_points.append(p)
	_points.append(q)
	_uv.append(Vector2(0,s))
	_uv.append(Vector2(1. if finish==19 else p.distance_to(q)*.5,s))
	for j in 2:
		_paint.append(color)
		_normals.append(normal)
		_material.append(Vector2(layer,finish))
	if link:
		var prev = i-stride
		_idx.append(prev)
		_idx.append(prev+1)
		_idx.append(i+1)
		_idx.append(prev)
		_idx.append(i+1)
		_idx.append(i)

func _grade(p: Vector2, lift: float) -> Vector3:
	return Vector3(p.x,_land.height(p)+lift,p.y)

func _drive(p: Vector2,front: Vector2,gate: Vector2,lane: Vector2,radius: float,width: float,height: float):
	# Pass straight through the gate, then turn to meet the *actual* lane
	# segment at right angles. At a bend the end may be a round segment cap.
	var approach = gate.direction_to(lane)
	var end = lane-approach*radius
	var run = gate.distance_to(end)
	var length = 2.9+run
	_walks.append(Rect2(gate,end-gate).abs().grow(width*1.28+.32))
	# The bisector keeps the two edges joined at the gate without folding
	# the inside edge of a wide garage crossing back over itself.
	var straight = 7
	var turn = ceili(run/.43)
	var bisector = (front+approach)/(1.+front.dot(approach))
	var hard = _region==2 or width>1.
	var layer = 11 if _region==2 else (4 if hard or _dressing.randf()<.37 else 7)
	var tint = Color(.677,.655,.598,0.) if layer==4 else Color(.899,.867,.808,0.)
	var gravel = Color(.793,.756,.677,0.)
	for i in straight+turn+1:
		var t = maxf(0.,float(i-straight)/turn)
		var s = 2.9*i/straight if i<=straight else 2.9+run*t
		var center = p+front*s if i<=straight else gate.lerp(end,t)
		var direction = front.lerp(bisector,s/2.9) if i<=straight else bisector.lerp(approach,t)
		var across = Vector2(-direction.y,direction.x)
		var flare = smoothstep(.57,1.,t)
		var w = width*(1.+.28*flare)
		var wear = .022 if hard else .119
		var a = center+across*(w+wear*sin(i*2.667+p.x))
		var b = center-across*(w+wear*cos(i*2.131+p.y))
		# Sink both ends into the roadside gravel and give the exposed sides
		# a sloping soil shoulder. No vertical cut edge over the drainage dip.
		var left = _grade(a,.054)
		var right = _grade(b,.054)
		var ramp = smoothstep(.51,1.82,s)
		left.y = maxf(left.y,lerpf(height+.142,left.y,ramp))
		right.y = maxf(right.y,lerpf(height+.142,right.y,ramp))
		if i==straight+turn:
			left.y -= .109
			right.y -= .109
		elif length-s<width+1.:
			left.y -= .102*(1.-smoothstep(.01,.49,_land.verge(a)))
			right.y -= .102*(1.-smoothstep(.01,.49,_land.verge(b)))
		var shoulder = (.19 if hard else .33)+.31*flare
		var outer_a = _grade(a+across*shoulder*_dressing.randf_range(.72,1.34),-.047)
		var outer_b = _grade(b-across*shoulder*_dressing.randf_range(.72,1.34),-.047)
		_edge(outer_a,left,Vector3.UP,s*.5,7,gravel,i>0,6,17)
		_edge(left,right,Vector3.UP,s*.5,layer,tint,i>0,6,19)
		_edge(right,outer_b,Vector3.UP,s*.5,7,gravel,i>0,6,17)

func _surround(center: Vector2,front: Vector2,across: Vector2,size: Vector2,walk: float,industrial: bool):
	# Drainage splash and worn soil follow the grade, not the building's
	# level floor. Leave a clear slot between the door and the road.
	var corner = center+front*size.y*.5
	var gap = walk+.23
	_skirt(corner-across*size.x*.5,across,front,size.x*.5-gap,1.53)
	_skirt(corner+across*gap,across,front,size.x*.5-gap,1.53)
	for side in [across,-across,-front]:
		var back = side==-front
		var width = size.x if back else size.y
		var halfway = center+side*(size.y if back else size.x)*.5
		var along = Vector2(-side.y,side.x)
		_skirt(halfway-along*width*.5,along,side,width,.83)
		if industrial or _dressing.randf() > (.89 if back else .39):
			continue
		# The vector's magnitude encodes the usable run of this wall. Stop
		# before the corners, front gates and the access to the back door.
		var span = width*_dressing.randf_range(.56,.87)
		var origin = halfway+along*(width-span)*_dressing.randf_range(-.38,.38)
		_gardens.append(Vector4(origin.x,origin.y,side.x*span,side.y*span))

func _skirt(start: Vector2,along: Vector2,out: Vector2,length: float,depth: float,bed: bool = false):
	var n = ceili(length/.94)
	var tint = Color(.747,.711,.612,0.) if _region!=3 else Color(.936,.873,.726,0.)
	for i in n+1:
		var dist = length*i/n
		var p = start+along*dist
		var spread = depth*_dressing.randf_range(.68,1.19)
		var edge = _grade(p+out*spread,-.044)
		var wall = _grade(p-out*.035,-.047 if bed or i==0 or i==n else .093)
		if bed:
			var crown = _grade(p+out*spread*.46,.086 if i>0 and i<n else -.039)
			_edge(wall,crown,Vector3.UP,dist*.5,7,tint,i>0,4,17)
			_edge(crown,edge,Vector3.UP,dist*.5,7,tint,i>0,4,17)
		else:
			_edge(wall,edge,Vector3.UP,dist*.5,7,tint,i>0,2,17)

func _enclose(origin: Vector2,extent: Vector2):
	# Low garden returns inside the existing clearance. Check all occupied
	# parcels, including the vehicle strip on the opposite side of the lot.
	var span = extent.length()
	var out = extent/span
	var along = Vector2(-out.y,out.x)
	var depth = _dressing.randf_range(1.88,2.43)
	var a = origin-along*span*.5
	var b = a+along*span
	var area = Rect2(a+out*.95-along*.42,b-a+along*.84+out*(depth+.42-.95)).abs()
	if not _free(area) or not _verge(area,1.27):
		return
	_parcels.append(area)
	var stone = _region==3 or _region==2 or _dressing.randf()<.28
	var height = _dressing.randf_range(.43,.68) if stone else _dressing.randf_range(.61,1.01)
	var left = a+out*depth
	var right = b+out*depth
	_finish()
	_border(left,right,height,stone)
	_border(a+out*.49,left,height*.92,stone)
	if _dressing.randf()<.67:
		_border(right,b+out*.61,height*.89,stone)
	# Hand-cultivated earth just inside the boundary, with the remaining
	# side left as native grass. An open corner gives the garden an entrance.
	var offset = _dressing.randf_range(.26,.62)
	_skirt(a+along*offset+out*(depth-1.22),along,out,span-offset-.71,1.07,true)

func _border(start: Vector2,end: Vector2,height: float,stone: bool):
	var strip=border_mesh(start,end,height,stone)
	if strip.mesh: _village.border(_village.street_mesh(strip.mesh),start,end,stone,strip.count)

func border_mesh(start: Vector2,end: Vector2,height: float,stone: bool):
	# Three stitched bands: two shaded returns and a rough planted crown
	# or coping. Keep the runs separately removable when the ground is cut.
	var direction = start.direction_to(end)
	var side = Vector2(direction.y,-direction.x)
	var normal = Vector3(side.x,0.,side.y)
	var length = start.distance_to(end)
	var n = ceili(length/(1.07 if stone else .59))
	var layer = 0 if stone else 6
	var group = 17 if stone else 18
	var tint = Color(.724,.726,.663,0.) if stone else Color(.854,.914,.758,0.)
	var cap = Color(.782,.756,.683,0.) if stone else Color(.988,1.,.881,0.)
	for i in n+3:
		var dist = length*clampi(i-1,0,n)/n
		var p = start+direction*dist
		var width = .133 if stone else _dressing.randf_range(.131,.229)
		var h = height*(1. if stone else _dressing.randf_range(.562,.84))
		# Turn the crown down into the soil, including the short returns.
		if i==0 or i==n+2:
			h = -.12
		var root = _grade(p,0.)
		var l = root-normal*width
		var r = root+normal*width
		var top_l = l+Vector3.UP*h
		var top_r = r+Vector3.UP*(h if stone else h*.884)
		_edge(l-Vector3.UP*.22,top_l,-normal,dist*.5,layer,tint,i>0,6,group)
		_edge(top_l,top_r,Vector3.UP,dist*.5,4 if stone else layer,cap,i>0,6,group)
		_edge(top_r,r-Vector3.UP*.22,normal,dist*.5,layer,tint,i>0,6,group)
	return {mesh=_take_mesh(),count=n}

func _cable(a: Vector3,b: Vector3,radius: float,droop: float):
	var dx = a.direction_to(b)
	var lateral = dx.cross(Vector3.UP).normalized()
	var up = lateral.cross(dx)
	var section = [lateral,up,-lateral,-up]
	var color = Color(.251,.267,.275,0)
	var sag = clampf(a.distance_to(b)*droop,.29,1.52)
	for j in 4:
		var side = section[j]
		var next = section[(j+1)%4]
		var normal = (side+next).normalized()
		for i in 11:
			var t = float(i)*.1
			var p = a.lerp(b,t)-Vector3.UP*(4.*sag*t*(1.-t))
			_edge(p+side*radius,p+next*radius,normal,i,5,color,i>0,2,0)
