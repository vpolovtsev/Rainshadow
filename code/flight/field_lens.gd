extends RefCounted
# [FICTIONAL] Pick a position before the impact, while there is still
# room to see the ground. Never cut a tree or move a wreck for the lens.
const Trees=preload("res://code/growth/crowns.gd")
const RADIUS=53.
var blocks=PackedVector4Array()
var roots={}


func _surroundings(game,p:Vector2):
	roots.clear()
	blocks.clear()
	var growth=Trees.new()
	growth.stands=game.growth.stands
	var seen={}
	for x in [-1.,1.]:
		for z in [-1.,1.]:
			growth._fit(p+Vector2(x,z)*18.5)
			for index in growth.crowns.size():
				var crown=growth.crowns[index]
				if seen.has(crown): continue
				seen[crown]=true
				roots[crown]=growth.roots[index]
				blocks.append(crown)
	for item in game.hamlet.furniture.items.values():
		if item.height<2. or item.down or item.spot.distance_squared_to(p)>RADIUS*RADIUS: continue
		blocks.append(Vector4(item.spot.x,item.spot.y,item.home.origin.y+item.height,.57))
	for lot in game.hamlet._lots:
		var node=lot.node
		if node.global_position.distance_squared_to(Vector3(p.x,node.global_position.y,p.y))>RADIUS*RADIUS: continue
		var box:AABB=node.global_transform*node.mesh.get_aabb()
		var c=box.get_center()
		blocks.append(Vector4(c.x,c.z,box.end.y,Vector2(box.size.x,box.size.z).length()*.5))


func _price(aim:Vector2,eye:Vector2,bottom:float,top:float,half:float,low=false) -> float:
	var delta=eye-aim
	var span=maxf(.01,delta.length_squared())
	var total=.0
	for b in blocks:
		var q=Vector2(b.x,b.y)-aim
		var phase=q.dot(delta)/span
		if phase<.0 or phase>1.17: continue
		var t=minf(phase,1.)
		var allowance=half*(1.-t)
		if lerpf(bottom,top,t)-allowance*.38>b.z+.63: continue
		var radius=b.w
		if low and roots.has(b):
			var under=lerpf(roots[b],b.z,.197)
			if lerpf(bottom,top,t)+minf(.428,allowance*.22)<under:
				radius=maxf(.236,b.w*.188)
		var white=allowance+radius+.682
		var gap=(q-delta*t).length_squared()
		if gap>white*white: continue
		total+=.22+.59*(1.-sqrt(gap)/white)
		if gap<(radius+.623)**2: total+=4.32+2.42*t
	return total


func find(v,loss,base:float,tripod:bool,piece:int)->float:
	var angle=base+v.theta
	var p=loss.drop.stop
	var span=31.729 if tripod else 35.18*cos(v.game.camera.elevation)
	var elevation=maxf(.58,2.379+11.63*v.game.camera.elevation) if tripod else 35.18*sin(v.game.camera.elevation)
	var change=loss.drop.speed(loss.drop.duration).limit_length(13.)*.51
	var target=v.game.terrain.height(p)+1.295
	var half=7.45
	if loss.finished and not tripod:
		p=Vector2(loss.body.point.x,loss.body.point.z)
		target=loss.body.point.y
		change=Vector2.ZERO
	if piece>=0:
		var body=loss.scatter.parts[piece].body
		p=Vector2(body.point.x,body.point.z)
		target=body.point.y
		change=Vector2.ZERO
		var reach=maxf(2.67,body.distance*2.93)*1.281
		half=reach*.226
	_surroundings(v.game,p)
	if piece>=0:
		var hull=loss.body.frame()
		for z in [-4.,-2.,.0,2.,4.]:
			var q=hull*Vector3(.0,.0,z)
			blocks.append(Vector4(q.x,q.z,q.y+1.85,1.36))
		for i in loss.scatter.parts.size():
			if i==piece: continue
			var loose=loss.scatter.parts[i].body
			var core=loose.point
			var r=minf(1.61,loose.distance*.447)
			blocks.append(Vector4(core.x,core.z,core.y+r,r))
	var best=INF
	var correction=.0
	var initial=v.game.camera.elevation
	var choice=initial
	var pitches=[initial]
	if piece>=0 and initial>.17: pitches.append_array([.17,.067])
	for pitch in pitches:
		# [FICTIONAL] A missing wing often comes down under the canopy.
		# Test the sightline below the crown as well as between trunks.
		if piece>=0:
			var reach=half/.226
			span=reach*cos(pitch)
			elevation=reach*sin(pitch)
		for i in 25:
			var offset=ceilf(i*.5)*TAU/25.*(1. if i%2 else -1.)
			var price=absf(offset)*.64+absf(pitch-initial)*3.28
			if price>=best: continue
			var ray=Vector2(sin(angle+offset),cos(angle+offset))*span
			var eye=p+ray
			var floor_y=v.game.terrain.height(eye)
			var height=floor_y+elevation if tripod else maxf(floor_y+.39,target+elevation)
			price+=_price(p,eye,target,height,half,piece>=0)
			if not change.is_zero_approx():
				price+=_price(p+change,eye if tripod else eye+change,target,height,half*.739)
				price+=_price(p-change,eye if tripod else eye-change,target+5.,height if tripod else height+5.,half*.812)
			if price<best:
				correction=offset
				best=price
				choice=pitch
	if piece>=0: v.game.camera.elevation=choice
	return base+correction
