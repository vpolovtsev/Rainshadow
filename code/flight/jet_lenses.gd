extends RefCounted
# [FICTIONAL] Fixed-wing lens positions. Changes in focal length leave the
# camera on its mount. Do not freeze the pilot or the wing to pose a shot.
const LABELS=["","PORT SIDE","STARBOARD","PILOT","VISOR","GRIPS","HUD","EXHAUST","TAIL","GROUND","TOWER"]
const LONG=[16.89,18.62,22.79,20.53]


static func label(style:int,index:int):
	if style==3:
		if index==1: return "FRONT SEAT"
		if index==2: return "REAR SEAT"
		if index==4: return "OBSERVER"
	return LABELS[index]


static func lens(v,cam):
	var point=v.aviation
	var craft=v.model
	if point>=9:
		station(v,cam,point==10)
		return
	if craft.pilots.is_empty(): return
	var style=v.faction
	var second=point in [2,4] and craft.pilots.size()>1
	var crew=craft.pilots[1 if second else 0]
	var mark=crew.hips+Vector3(.0,.598,-.102)*crew.size
	var range_m=4.64
	var base=2.068 if point==2 else -1.917
	var width=2.361
	var gain=1.111
	var el=.184+cam.elevation
	var turn=v.theta
	var zoom=v.zoom
	if point>=7:
		var exit:Vector4=craft.jet.engine
		if point==7:
			mark=Vector3(.0,exit.y,exit.w-.414)
			base=-.239 if style==3 else -.451
			el+=-.467 if style==3 else -.087
			width=[3.629,3.781,5.476,4.962][style]
			range_m=6.793
		else:
			mark=Vector3(-[1.544,1.266,2.752,1.043][style],.122,[5.416,4.794,6.797,6.692][style])
			base=-.689
			el+=.367
			width=[7.63,8.498,9.911,8.662][style]
			range_m=11.6
		gain=1.
	elif point>=3:
		el=v.seat_turn.y
		turn=v.seat_turn.x
		zoom=v.seat_zoom
		if point==5:
			var centre=Vector3(.024,.197,-.381) if style==0 else Vector3(-.017,.177,-.389)
			mark=crew.hips+centre*crew.size
			base=-.13
			range_m=(.482 if style==0 else .438)*crew.size
			width=(1.314 if style==0 else 1.063)*crew.size
			el+=1.419 if style==0 else 1.39
		elif point==6:
			# Just ahead of the visor. A fixed mount keeps the lower
			# edge of the display in view as the pilot turns to the side.
			var z=[-.605,-.658,-.608,-.636][style]
			var up=[.674,.681,.687,.641][style]
			mark=crew.hips+Vector3(.0,up-.004,z)*crew.size
			base=.0
			range_m=(-z-.254)*crew.size
			width=.815*crew.size
			el+=.017
		else:
			var side=-1. if point==3 else 1.
			mark=crew.hips+Vector3(.0,.784,-.061)*crew.size
			base=side*(2.549 if not second else 2.626)
			range_m=(.362 if second else .414)*crew.size
			el+=-.132
			width=(.986 if point==4 else 1.069)*crew.size
		gain=[1.39,1.483,1.412,1.418][style]
	var theta=base+turn
	if not v.clean: mark-=Vector3(cos(theta),.0,-sin(theta))*width*.103
	var offset=Vector3(sin(theta)*cos(el),sin(el),cos(theta)*cos(el))
	cam.mounted(craft.body.global_transform,mark+range_m*offset,mark,width*zoom,gain)


# Scout once at each height. Use the real lot roofs and the crowns of
# standing trees. A fixed observer stays put even as the jet banks or the
# viewer pauses. Explicit orbit input is relative to that chosen spot.
static func _tripod(v,cam,raised:bool):
	var jet=v.model.jet
	if jet.observers.has(raised): return jet.observers[raised]
	if jet.observers.is_empty():
		cam.blocks(v.game.hamlet,v.game.port.obstacles)
		cam.treetops.stands=v.game.growth.stands
	var preferred=1.173 if v.lifting else -2.386
	var points=PackedVector3Array()
	var pad=Vector2.ZERO if v.lifting else v._start
	for i in 32:
		var a=i*TAU/32.
		var point:Vector2
		var h:float
		if v.lifting:
			point=jet.course.route(a)
			h=jet.course.height(a)
		else:
			point=pad+(v._forward*sin(a)+v._right*(1.-cos(a)))*v.TURNS[v.shell]
			h=v.game.terrain.height(point)+v.game.company.ALTITUDE[v.shell]
		points.append(Vector3(point.x,h-4.8,point.y))
	var best=INF
	var angle=preferred
	for i in 28:
		var trial=preferred+((i+1)/2)*(.221 if i%2 else -.221)
		var ray=cos(trial)*v._right+sin(trial)*v._forward
		var p=pad+ray*(43.631 if raised else 33.851)
		var feet=v.game.terrain.height(p)
		var eye=Vector3(p.x,feet+(11.37 if raised else 1.49),p.y)
		var penalty=absf(trial-preferred)*.024
		for mark in points:
			var q=Vector2(mark.x,mark.z)
			var gap=cam.treetops.clearance(q,p,mark.y,eye.y)
			gap=maxf(gap,cam._clearance(mark,eye,.98))
			# Avoid an exact zenith crossing where the pan would reverse.
			penalty+=minf(19.,gap)+2.1*(1.-smoothstep(7.,16.,p.distance_to(q)))
			if penalty>=best: break
		if penalty<best:
			best=penalty
			angle=trial
			if best<.051: break
	jet.observers[raised]=angle
	return angle


static func station(v,cam,raised:bool):
	var pad=Vector2.ZERO if v.lifting else v._start
	var angle=_tripod(v,cam,raised)+v.theta
	var side=cos(angle)*v._right+sin(angle)*v._forward
	var p=pad+side*(43.631 if raised else 33.851)
	var level=(12.27 if raised else 1.764)+maxf(-1.24,10.24*cam.elevation)
	var eye=Vector3(p.x,v.game.terrain.height(p)+level,p.y)
	var mark=v.model.body.to_global(Vector3(.0,.298,.041))
	var axis=eye.direction_to(mark)
	var right=axis.cross(Vector3.UP).normalized()
	var metres=mark.distance_to(eye)
	var near=1.-smoothstep(43.,101.,metres)
	var width=(LONG[v.faction]*(1.238+1.03*near)+clampf(.169*(metres-37.),.0,23.))*v.zoom
	var t=v.stream
	# Small hand correction and a little space in front of the nose.
	var lead=-v.model.body.global_basis.z
	mark+=lead.slide(axis)*(.02*width)
	mark+=right*width*(.00181*sin(t*2.49)+.00132*sin(t*5.74+.303)-(.104 if not v.clean else .0))
	mark+=axis.cross(right)*width*(.00242*sin(t*1.319+.741)+.00127*sin(t*4.69))
	cam.mounted(Transform3D.IDENTITY,eye,mark,width,.991)
