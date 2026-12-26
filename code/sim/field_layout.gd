extends RefCounted
# [FICTIONAL] Survey the actual street, field and height data once per
# match. Nothing in this pass consumes a gameplay or vegetation RNG stream.
const Cover=preload("res://code/sim/field_cover.gd")
var region=0
var dice=RandomNumberGenerator.new()
var starts=[]
var protected=[]
var lots=[]
var world
var land
var ground
var wind
var edge
var targets
var totals=[0,0,0]
var spokes=[]
var seams=[]
var clearings:Array[Rect2]=[]


static func survey(game,terrain,yards) -> Array[Rect2]:
	var surveyor=new()
	surveyor.region=int(game.cfg.region)
	surveyor.dice.seed=int(game.cfg.seed)*1981+7181*surveyor.region+805
	surveyor._scan(game,terrain,yards)
	game.ground.rebuild(game.entities)
	return surveyor.clearings


func _scan(game,terrain,yards):
	world=game
	land=terrain
	ground=game.ground
	edge=game.half-8.
	wind=Vector2.from_angle(dice.randf_range(-PI,PI))
	lots.append_array(ground.houses)
	lots.append_array(yards)
	for p in game.starts: protected.append(Vector3(p.x,p.y,51.))
	for s in game.sectors: protected.append(Vector3(s.pos.x,s.pos.y,s.radius+3.))
	protected.append(Vector3(game.orbit.works.x,game.orbit.works.y,19.))
	# Long streets need more opportunities than short spline connectors.
	for line in ground.spokes:
		var a=Vector2(line.x,line.y)
		var b=Vector2(line.z,line.w)
		var axis=a.direction_to(b)
		var n=ceili(a.distance_to(b)/9.)
		for i in n:
			var p=a.lerp(b,(i+dice.randf_range(.05,.95))/n)
			spokes.append(Vector4(p.x,p.y,axis.x,axis.y))
	if region==0: _edges()
	var factor=pow(game.half/400.,1.26)
	# Numbers of independent runs rather than bays. Towns use multiple
	# concrete blocks in a line. Scrub can form shorter, wider islands.
	targets=[[36,52,32],[71,44,26],[32,35,33],[68,41,21],[66,37,27]][region]
	for kind in 3: targets[kind]=roundi(targets[kind]*factor)
	# Reserve the best roadside positions for engineered works. Search
	# empty back country for outcrops, favouring breaks of slope.
	for kind in [Cover.FENCE,Cover.HEDGE,Cover.STONE]:
		var tries=0
		while totals[kind]<targets[kind] and tries<targets[kind]*22:
			tries+=1
			var near_lane=dice.randf()<[[.16,.19,.37],[.12,.21,.79],[1.,.94,.91],[.12,.15,.54],[.11,.13,.76]][region][kind]
			var s=_candidate(near_lane,kind)
			var p=Vector2(s.x,s.y)
			var forward=Vector2(s.z,s.w)
			var n=_length(kind)
			if not _place(p,forward,kind,n): continue
			if kind==Cover.STONE and region!=2:
				if dice.randf()<.51 and totals[kind]<targets[kind]:
					var q=p+forward.rotated(dice.randf_range(-.73,.73))*dice.randf_range(5.2,9.5)
					_place(q,forward.rotated(dice.randf_range(-.46,.46)),kind,1)
			elif totals[kind]<targets[kind] and dice.randf()<[.66,.33,.56,.31,.63][region]:
				# Continue the field boundary beyond a gate. Bends follow a
				# rough seam, but city blocks and snow breaks stay straight.
				var count=_length(kind)
				var length=Cover.size_of(kind,region).x
				var turn=forward if region in [2,4] else forward.rotated(dice.randf_range(-.154,.154))
				var gap=dice.randf_range(3.9,7.3)
				_place(p+forward*(length*n*.5+gap)+turn*(length*count*.5),turn,kind,count)


func _length(kind):
	if kind==Cover.STONE: return dice.randi_range(2,4) if region==2 else 1
	if kind==Cover.FENCE: return dice.randi_range(4,8)
	return dice.randi_range(5,12) if region in [0,2] else dice.randi_range(3,8)


func _candidate(roadside,kind) -> Vector4:
	var p=Vector2(dice.randf_range(-edge,edge),dice.randf_range(-edge,edge))
	var f=Vector2.from_angle(dice.randf_range(-PI,PI))
	if roadside and not spokes.is_empty():
		var s=spokes[dice.randi_range(0,spokes.size()-1)]
		f=Vector2(s.z,s.w)
		if dice.randi()&1: f=-f
		# A sidewalk edge or off-road boundary parallel to the carriageway.
		var near=region==2 and kind==Cover.STONE
		var offset=dice.randf_range(5.72,7.1) if near else dice.randf_range(7.,16.)
		p=Vector2(s.x,s.y)+f.orthogonal()*offset
	elif region==0 and kind!=Cover.STONE and not seams.is_empty():
		var s=seams[dice.randi_range(0,seams.size()-1)]
		p=Vector2(s.x,s.y)
		f=Vector2(s.z,s.w)
	elif kind==Cover.FENCE:
		if region in [3,4]:
			f=wind.orthogonal().rotated(dice.randf_range(-.183,.183))
		elif region==2: f=Vector2.RIGHT.rotated(dice.randi_range(0,3)*PI*.5)
	else:
		var grade=_gradient(p)
		if kind==Cover.STONE:
			# Prefer an exposed shoulder to a flat pasture.
			var q=Vector2(dice.randf_range(-edge,edge),dice.randf_range(-edge,edge))
			var test=_gradient(q)
			if test.length_squared()>grade.length_squared():
				p=q
				grade=test
		if not grade.is_zero_approx():
			f=grade.orthogonal().normalized().rotated(dice.randf_range(-.361,.361))
	return Vector4(p.x,p.y,f.x,f.y)


func _gradient(p):
	return Vector2(land.height(p+Vector2(4,0))-land.height(p-Vector2(4,0)),
		land.height(p+Vector2(0,4))-land.height(p-Vector2(0,4)))


func _edges():
	# Plough transitions in the parcel raster. Stand on the pasture side.
	var xstep=Vector2(4,0)
	var zstep=Vector2(0,4)
	for z in range(-int(edge),int(edge),7):
		for x in range(-int(edge),int(edge),7):
			var p=Vector2(x,z)
			var g=Vector2(land.tillage(p+xstep)-land.tillage(p-xstep),
				land.tillage(p+zstep)-land.tillage(p-zstep))
			if g.length_squared()<.33: continue
			g=g.normalized()
			p-=g*2.451
			seams.append(Vector4(p.x,p.y,g.y,-g.x))


func _place(point,axis,kind,n) -> bool:
	var size=Cover.size_of(kind,region)
	var yaw=-axis.angle()
	var area=Cover.footprint(point,yaw,kind,region,n).grow(.36)
	if area.position.x<-edge or area.position.y<-edge or area.end.x>edge or area.end.y>edge: return false
	for c in protected:
		var center=Vector2(c.x,c.y)
		if center.distance_squared_to(center.clamp(area.position,area.end))<c.z*c.z: return false
	for lot in lots:
		if lot.intersects(area): return false
	if ground.field.overlaps(area.grow(.63)): return false
	for b in ground.borders_in(point,area.size.length()*.5+.72).values():
		if area.intersects(Rect2(b.a,b.b-b.a).abs().grow(.398)): return false
	var path=world.orbit.works
	var width=.5*size.z
	var steps=ceili(n*size.x/1.38)
	var previous=.0
	for i in steps+1:
		var p=point+axis*((float(i)/steps-.5)*n*size.x)
		if land.verge(p)<1.275+width: return false
		if region==0 and land.tillage(p)>.38: return false
		if p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p,path,Vector2.ZERO))<pow(8.+width,2.): return false
		var h=land.height(p)
		if i and absf(h-previous)>(.32 if kind==Cover.FENCE or region==2 else .539): return false
		previous=h
	for item in ground.field.place(ground,point,yaw,kind,region,n):
		clearings.append(item.box)
	totals[kind]+=1
	return true
