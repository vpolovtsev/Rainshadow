extends RefCounted
# [FICTIONAL] Moving field objects meet the same street and yard layout
# as the route planner. Shapes are local game footprints, independent of
# the camera. Records contain no visual nodes or live unit references.
const Sheet=preload("res://code/sim/folding.gd")
const CELL=12.
const BODY_PAD=.061
# Half width, half length, distance from centre to track, tread width.
# The swept volume stops at the body. A barrel or antenna cannot plough
# down a wall. Slightly inset from the rendered tips of the guards.
const PROFILES={
	20:Vector4(1.829,3.753,1.43,.62), 21:Vector4(1.872,3.207,1.48,.62),
	22:Vector4(1.799,3.216,1.39,.61), 23:Vector4(1.821,3.178,1.43,.62),
	30:Vector4(1.68,3.249,1.42,.56), 31:Vector4(1.623,3.175,1.36,.56),
	32:Vector4(1.64,3.337,1.32,.55), 33:Vector4(1.656,3.225,1.38,.54),
	90:Vector4(1.038,2.487,.92,.333), 91:Vector4(1.092,2.739,.97,.339),
	92:Vector4(1.227,3.481,1.15,.335), 93:Vector4(1.057,2.497,.96,.356),
	130:Vector4(1.228,2.891,1.072,.413), 131:Vector4(1.146,2.688,.96,.349),
	132:Vector4(1.171,2.59,.937,.407), 133:Vector4(1.233,3.028,1.062,.383),
}
const DONORS={14:[92,92,92,93],15:[93,92,92,93]}

class Shape:
	var id:int
	var kind:StringName
	var key:int
	var spot:Vector2
	var right:Vector2
	var back:Vector2
	var half:Vector2
	var radius:float
	var cells:Array[Vector2i]=[]
	var group
	var index:int
	var seen=0
	var hit=false
	var sheet
	var name:String

	func meets(p:Vector2,x:Vector2,z:Vector2,width:float,length:float) -> bool:
		var d=spot-p
		var c=absf(x.dot(right))
		var s=absf(x.dot(back))
		return absf(d.dot(x))<=width+half.x*c+half.y*s and absf(d.dot(z))<=length+half.x*s+half.y*c and \
			absf(d.dot(right))<=half.x+width*c+length*s and absf(d.dot(back))<=half.y+width*s+length*c

	func closest(p:Vector2):
		var d=p-spot
		return spot+right*clampf(d.dot(right),-half.x,half.x)+back*clampf(d.dot(back),-half.y,half.y)

var cells={}
var shapes={}
var serial=0
var stamp=0
var dirty=false
var touched=0

func add(kind:StringName,key:int,spot:Vector2,angle:float,half:Vector2,section=0,
		group=null,label:String="")->int:
	serial+=1
	var s=Shape.new()
	s.id=serial
	s.kind=kind
	s.spot=spot
	s.key=key
	s.half=half
	s.group=group
	s.index=section
	s.name=label
	s.radius=half.length()
	s.right=Vector2(cos(angle),-sin(angle))
	s.back=Vector2(-s.right.y,s.right.x)
	var ext=s.right.abs()*half.x+s.back.abs()*half.y
	if kind==&"car": ext+=Vector2.ONE*.93
	var lo=Vector2i(((spot-ext)/CELL).floor())
	var hi=Vector2i(((spot+ext)/CELL).floor())
	for y in range(lo.y,hi.y+1):
		for x in range(lo.x,hi.x+1):
			var k=Vector2i(x,y)
			if not cells.has(k): cells[k]={}
			cells[k][serial]=s
			s.cells.append(k)
	shapes[serial]=s
	return serial

func retire(id:int):
	var shape=shapes.get(id)
	if not shape: return
	for k in shape.cells:
		cells[k].erase(id)
		if cells[k].is_empty(): cells.erase(k)
	shapes.erase(id)

func fence(strip):
	var ids=PackedInt32Array()
	var line:Vector2=strip.axis
	for j in strip.spans.size():
		var a:float=strip.pitch*j
		var b:float=a+strip.pitch
		if strip.opening>.0:
			if j==0: b-=strip.opening
			elif j==1: a+=strip.opening
		var p=strip.a+line*((a+b)*.5)
		var half=Vector2(maxf(.02,(b-a)*.5),.162 if strip.protection<.8 else .116)
		ids.append(add(&"bay",strip.serial,p,-line.angle(),half,j,strip))
	strip.colliders=ids

static func frame(e)->Vector4:
	var k=e.design*10+e.faction
	if e.kind==9 and DONORS.has(e.design): k=DONORS[e.design][e.faction]
	return PROFILES.get(k,PROFILES[90])

func _near(p:Vector2,span:float,tracked:bool)->Array:
	var found=[]
	stamp+=1
	var margin=Vector2.ONE*span
	var lo=Vector2i(((p-margin)/CELL).floor())
	var hi=Vector2i(((p+margin)/CELL).floor())
	for y in range(lo.y,hi.y+1):
		for x in range(lo.x,hi.x+1):
			var bucket=cells.get(Vector2i(x,y))
			if not bucket: continue
			for id in bucket:
				var s:Shape=bucket[id]
				if s.seen==stamp: continue
				s.seen=stamp
				var edge=span+s.radius+(.94 if s.sheet else .0)
				if p.distance_squared_to(s.spot)>edge*edge: continue
				if not tracked and s.kind in [&"car",&"stock"]: continue
				found.append(s)
	return found

# The normal observer delay applies to contacts too. Store the outcome
# at this position only. An unseen car can accumulate several passes
# before the compressed shell is drawn once in its final shape.
func _publish(game,s:Shape,pt:Vector2,motion:Vector2,speed:float,first:bool):
	var event={type="roll",kind=s.kind,key=s.key,index=s.index,pos=pt,origin=s.spot,
		direction=motion,speed=speed,first=first,label=s.name}
	if s.sheet:
		if s.sheet.queued: return
		event.sheet=s.sheet
	if game.visible_at(pt):
		game.events.append(event)
	else:
		if s.sheet: s.sheet.queued=true
		event.quiet=true
		game.unseen_cuts.append(event)

# [FICTIONAL] The taller wild hedges already rooted in the woodland
# survey can also shelter a unit. Use their live feet, so cutting a
# hedge out with a vehicle or an explosion also ends the benefit.
func thicket(p:Vector2,source:Vector2) -> bool:
	if cells.is_empty(): return false
	for s in _near(p,2.13,true):
		if s.kind!=&"plant" or s.index!=0 or s.half.x<.402: continue
		if not source.is_finite(): return true
		if (s.spot-p).dot(source-p)<=.0: continue
		var nearest=Geometry2D.get_closest_point_to_segment(s.spot,source,p)
		if s.spot.distance_squared_to(nearest)<pow(s.half.x*1.42,2.): return true
	return false


func clear_plot(area:Rect2):
	# A replacement building retires the visual pile and the matching
	# support. An old car cannot hold up a vehicle after redevelopment.
	for s in _near(area.get_center(),area.size.length()*.5+.42,true):
		if s.sheet and area.has_point(s.spot+s.sheet.shift): retire(s.id)

func scour(p:Vector2,radius:float):
	# Retire the foot in the live scene even if an observer has not
	# discovered this blast yet. Presentation can safely retire it twice.
	for s in _near(p,radius+.16,true):
		if s.kind==&"post" and p.distance_squared_to(s.spot)<=pow(radius+.15,2.): retire(s.id)
		if s.kind==&"plant" and p.distance_squared_to(s.spot)<=radius*radius: retire(s.id)

func _remove_car(game,s:Shape):
	var plots=game.ground.plots
	for i in range(plots.size()-1,-1,-1):
		if plots[i].id!=s.key: continue
		plots.remove_at(i)
		dirty=true
		return

func _break(game,s:Shape,pt:Vector2,dir:Vector2,speed:float,tracked:bool)->float:
	var loss=.0
	match s.kind:
		&"field":
			if not s.group.active: return .0
			s.group.active=false
			game.ground.field.serial+=1
			loss=.029 if s.group.kind==1 else (.113 if s.group.region==2 else .064)
		&"bay":
			var strip=s.group
			if not strip.spans[s.index]: return .0
			strip.spans[s.index]=0
			strip.intact=strip.spans.has(1)
			loss=.133 if strip.protection<.8 else .031
		&"stock":
			if not game.ground.stock.erase(s.key): return .0
			game.ground.stock_shapes.erase(s.key)
			dirty=true
			loss=.19 if s.name in ["hopper","store","rounds"] else .081
		&"post": loss=.062 if s.name in ["dual","light","linecast","rail"] else .018
		&"plant": loss=clampf(.171+s.half.x*1.38,.218,.59) if s.index not in [0,4] else .009
		&"yard": loss=.0
	_publish(game,s,pt,dir,speed,true)
	return loss*(1. if tracked else 2.45)

func sweep(game,e,start:Vector2,angle:float):
	if cells.is_empty() and not (e.has("beds") or e.has("haul") or e.has("clearance")): return
	var travel:Vector2=e.pos-start
	var turn=angle_difference(angle,e.yaw)
	var dist=travel.length()
	if dist+absf(turn)<.00001: return
	if e.has("beds"): e.erase("beds")
	# Repositioning an actor from outside the playfield leaves no scar.
	if dist>24.: return
	var tracked=e.kind==2 or e.kind==3
	var shape=frame(e)
	var r=Vector2(shape.x,shape.y).length()
	var reach=dist+r*absf(turn)
	if tracked and e.has("travel"):
		# [FICTIONAL] Ease the hanging tube up while approaching a high
		# stack. It is not a second plough in front of the vehicle.
		var room=maxf(.0,e.get("haul",.0)-dist)
		var evade=move_toward(e.get("clearance",.0),.0,dist*.151)
		var front=Vector2(-sin(e.yaw),-cos(e.yaw))
		if e.vel.length_squared()>1.:
			for pile in _near(e.pos+front*(shape.y+5.24),4.6,true):
				var lateral=front.cross(pile.spot-e.pos)
				if pile.kind==&"plant" and pile.index not in [0,4] and absf(lateral)<1.16:
					# The tube is kept clear of tall trunks. This move
					# has no effect on sight or targeting.
					evade=.577 if lateral>=.0 else -.577
					continue
				if pile.kind!=&"stock" or pile.name not in ["bales","silage","rounds","shelter","store","hopper"]: continue
				var offset=pile.spot-e.pos
				if absf(front.cross(offset))<pile.radius+.31:
					room=6.8
					break
		if absf(evade)>.0: e.clearance=evade
		else: e.erase("clearance")
		if room>.0: e.haul=room
		else: e.erase("haul")
	var nearby=_near((start+e.pos)*.5,r+dist*.5+.093,tracked)
	if nearby.is_empty(): return
	# Sample both translation and corner travel while pivoting. Half the
	# largest step is also the overlap allowance on thin posts.
	var n=maxi(1,ceili(reach/.218))
	var pad=minf(BODY_PAD,reach/(n*2.))
	var velocity=e.vel.length()
	var loss=.0
	for obstacle in nearby:
		var s:Shape=obstacle
		var now=0.
		var first=not s.hit
		var location=s.spot
		var push=Vector2.ZERO
		var struck=false
		for i in range(1,n+1):
			var u=float(i)/n
			var center=start+travel*u
			var yaw=angle+turn*u
			var right=Vector2(cos(yaw),-sin(yaw))
			var back=Vector2(-right.y,right.x)
			if not s.meets(center,right,back,shape.x+pad,shape.y+pad): continue
			var pt=s.closest(center)
			var drift=travel+(pt-center).orthogonal()*turn
			var dir=drift.normalized()
			if dir.is_zero_approx(): dir=-back
			if s.kind==&"car":
				if not s.sheet:
					s.sheet=Sheet.new()
					s.sheet.setup(s.spot,-s.right.angle(),s.half,s.name)
				var press=s.sheet.press(center-back*shape.y,-back,shape.z,shape.w,
					2.*shape.y,velocity,dist/n,game.tick)
				if not struck:
					if not e.has("beds"): e.beds=[]
					e.beds.append(s.sheet)
				if press>.0:
					location=pt
					push=dir
					now+=press
				struck=true
			else:
				if s.kind==&"plant" and s.index not in [0,4]:
					# The nearest shoulder loads the trunk obliquely.
					var across=dir.cross(s.spot-center)
					var outward=signf(across) if absf(across)>.14 else (1. if sin(s.spot.x*3.92+s.spot.y)>.0 else -1.)
					dir=dir.rotated(outward*clampf(1.031-.261*absf(across),.46,1.03))
				loss+=_break(game,s,pt,dir,velocity,tracked)
				retire(s.id)
				touched+=1
				break
		if now>.0:
			if first:
				_remove_car(game,s)
				touched+=1
			s.hit=true
			_publish(game,s,location,push,velocity,first)
			loss+=minf(.127,now*1.097)
	if loss>.0: e.vel*=maxf(.43,1.-loss)

func flush(game):
	if dirty:
		game.ground.rebuild(game.entities)
		dirty=false
