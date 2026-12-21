extends RefCounted
# [FICTIONAL] Carry the actual pose, momentum, rotor phase and paint into
# a ground contact. The low point and the impulse decide which sections go.
const Path=preload("res://code/flight/flight_path.gd")
const Body=preload("res://code/flight/impact_body.gd")
const Split=preload("res://code/flight/split.gd")
const Scatter=preload("res://code/flight/breakaway.gd")
const Rotor=preload("res://code/flight/rotor.gd")
const DT=Body.DT
signal trail(where:Vector3,motion:Vector3,power:float)
signal burning(source:Dictionary)
signal struck(where:Vector3,slide:Vector2,normal:Vector3,force:float)
signal drag(where:Vector3,slide:Vector2,amount:float)
signal sheared(where:Vector3,motion:Vector3,size:float)
var path=Path.new()
var body=Body.new()
var split=Split.new()
var scatter=Scatter.new()
var dice=RandomNumberGenerator.new()
var frame=0
var contact=0
var accumulated=.0
var finished=false
var quiet=false
var study=false
var air
var field
var drop
var spot=Vector3.ZERO
var unit_id=0
var starting=.0
var beat=.0
var load_factor=.0
var rotor_speed=.0
var tail_speed=.0
var style=0
var force=.0
var next_trail=0
var next_drag=0
var hearth={}
var seat=Vector3.ZERO
var alight=false
var tail_released=false
var finalised=false


func start(root,e,plane,flight,cadence:float,silent:bool,view:bool):
	air=root
	field=plane
	drop=flight
	study=view
	quiet=silent
	style=e.faction
	unit_id=e.id
	dice.seed=drop.seed_value
	path.start(air,drop,dice)
	spot=air.get_meta("surface_wear").local
	if not spot.is_finite(): spot=Vector3.ZERO
	air.retired=true
	air.body.transform=Transform3D.IDENTITY
	air.global_transform=path.origin
	split.request(air,e.kind,style)
	split.stain(.712)
	if air.jet:
		air.jet.initial=air.jet.demand
		air.jet.wear()
	var centre=Vector3(.0,.064,-.689) if air.rotary else Vector3(.0,.0,.31)
	body.fit(split.samples[0],centre)
	body.probe=split.envelope()
	body.friction=.814 if air.rotary else .677
	body.restitution=.194 if air.rotary else .118
	body.damping=.107
	body.clearance=.013
	path.align(body,field,not study)
	path.sample(body,field,.0)
	starting=air.spool
	load_factor=air.lift
	beat=cadence*TAU
	if air.rotary:
		rotor_speed=beat*starting/Rotor.COUNT[style].x
		tail_speed=beat*starting*1.18/Rotor.COUNT[style].y
	if quiet:
		# An already discovered wreck must not broadcast an old impact.
		frame=4*drop.steps-1
		advance(17.)
	return self


func _loose(i:int):
	if not split.contains(i): return
	var where=air.to_global(split.joints[i-1])
	scatter.panel(air,split,body,i,dice)
	if i==3: tail_released=true
	body.probe=split.envelope()
	if not quiet: sheared.emit(where,body.velocity_at(where),1.13 if i==3 else .693)


func _first():
	contact=frame
	if air.jet: split.open(air)
	air.vacate()
	var n=body.last_normal
	var local=n*body.basis
	var v=body.velocity_at(body.touch)
	force=clampf(maxf(.0,-v.dot(n))*.057+.017*v.length(),.035,2.23)
	var slide=Vector2(body.speed.x,body.speed.z)
	var point=body.touch
	# A side that arrives first takes more of the initial impulse. A low
	# hovering loss can leave all the joints together.
	var scale=1. if air.rotary else .963
	var release=[]
	for i in range(1,4):
		var joint=split.joints[i-1]
		var clearance=INF
		for p in split.samples[i]:
			clearance=minf(clearance,(body.frame()*p-point).dot(n))
		var rate=-body.velocity_at(air.to_global(joint)).dot(n)
		var prior=1.-smoothstep(.61,3.8,spot.distance_to(joint))
		var near=1.-smoothstep(.0,2.372,clearance)
		# The opposite wing does not receive the entire contact load.
		# A previous hit, a low edge and a fast closing joint all matter.
		var strain=(.223*force+clampf(rate*.012,.0,.573))*(.743+.257*near)
		strain+=prior*.452+near*.627
		if i==3: strain+=.179*absf(drop.turn)
		var threshold=dice.randf_range(.757,1.197)/scale
		if force>.263 and strain>threshold: release.append(i)
	for i in release: _loose(i)
	var depth=(.722 if air.rotary else .464)*clampf(force,.0,1.25)
	split.crush(local,depth)
	body.probe=split.envelope()
	split.stain(.827)
	seat=Vector3(clampf(spot.x,-.69,.69),.228,clampf(spot.z,-2.73,2.58))
	if not quiet: struck.emit(point,slide,n,force)


func _blades(rotor,spin:float,carrier):
	if spin<.602 and carrier.speed.length_squared()+carrier.spin.length_squared()*rotor.tip*rotor.tip<7.64: return
	var tf=rotor.global_transform
	if tf.origin.y-field.height(Vector2(tf.origin.x,tf.origin.z))>rotor.tip+1.: return
	var count=Rotor.COUNT[style][int(rotor.aft)]
	for i in count:
		if rotor.broken(i): continue
		var direction=rotor.axis_of(i)
		var reach=rotor.reach(i)
		var height=Vector3.UP*rotor.flex.x*reach
		var tip=tf*(direction*reach+height)
		var xy=Vector2(tip.x,tip.z)
		var clearance=tip.y-field.height(xy)
		if clearance>.072: continue
		scatter.blade(air,rotor,i,carrier,spin,dice)
		if rotor.aft: tail_speed*=.682
		else: rotor_speed*=.803
		if not quiet: sheared.emit(tip,carrier.velocity_at(tip),.52 if rotor.aft else .89)


func _spin():
	var previous=rotor_speed
	rotor_speed*=exp(-DT*(1.86+.73*force if contact else .217))
	tail_speed*=exp(-DT*(2.51 if tail_released or contact else .241))
	air.phase.x=wrapf(air.phase.x+DT*(previous+rotor_speed)*.5,.0,TAU)
	air.phase.y=wrapf(air.phase.y+DT*tail_speed,.0,TAU)
	air.spool=rotor_speed*Rotor.COUNT[style].x/beat
	air.lift=load_factor*exp(-frame*DT*1.14)
	air.tilt=air.tilt.lerp(Vector3.ZERO,.035)
	air.crown.basis=Basis.from_euler(air.tilt)*Basis(Vector3.RIGHT,Rotor.RAKE[style])*Basis(Vector3.UP,air.phase.x)
	air.fin.rotation.x=air.phase.y
	air.main.sweep(air.sweep*rotor_speed,air.spool,air.lift,Vector2.ZERO)
	var tail_drive=tail_speed*Rotor.COUNT[style].y/(beat*1.18)
	air.tail.sweep(air.sweep*tail_speed,tail_drive,.0,Vector2.ZERO)
	_blades(air.main,rotor_speed,body)
	_blades(air.tail,tail_speed,scatter.tail_body if tail_released else body)
	if contact:
		air.main.support(field)
		air.tail.support(field)


func _scrape():
	if body.sleeping: return
	body.step(field)
	if (force>.217 or body.speed.length_squared()>12.46) and body.contact_speed>lerpf(5.15,2.61,smoothstep(.097,.712,force)):
		var local=body.frame().affine_inverse()*body.touch
		if local.z>split.joints[2].z: _loose(3)
		elif local.x<split.joints[0].x: _loose(1)
		elif local.x>split.joints[1].x: _loose(2)
	if not quiet and body.on_ground and body.tangent.length()>.571 and frame>=next_drag:
		next_drag=frame+5
		drag.emit(body.touch,body.tangent,clampf(body.tangent.length()*.081,.0,1.))


func _burn():
	var t=(frame-contact)*DT
	var hot=smoothstep(.0,2.481,t)
	if not finalised:
		split.stain(.827+.173*hot)
		if force>.582: split.hot(seat,hot)
		finalised=hot>=1.
	if quiet or force<=.582: return
	var p=air.to_global(seat)
	var low=field.height(Vector2(p.x,p.z))+.429
	p.y=maxf(low,p.y+.291)
	hearth.point=p
	if not alight:
		if frame>=next_trail:
			next_trail=frame+7
			trail.emit(p,body.speed,.851)
		if body.sleeping or (t>.297 and body.speed.length()<5.4) or t>1.17:
			burning.emit(hearth)
			alight=true


func _step():
	frame+=1
	scatter.step(field,quiet)
	if not contact:
		var t=mini(frame,4*drop.steps)*DT
		if air.jet:
			air.jet.clock+=DT
			air.jet.drift(t,drop.steps*DT*4.-t,starting)
		path.sample(body,field,t)
		air.global_transform=body.frame()
		if frame>=4*drop.steps: _first()
		elif not quiet and frame>=next_trail:
			next_trail=frame+3
			trail.emit(air.to_global(spot),body.speed,clampf(t*2.24,.2,1.))
	else:
		_scrape()
		air.global_transform=body.frame()
		_burn()
	if air.rotary: _spin()
	if finalised and body.sleeping and scatter.finished and maxf(rotor_speed,tail_speed)<.037:
		if air.rotary:
			air.main.sweep(.0,.0,.0,Vector2.ZERO)
			air.tail.sweep(.0,.0,.0,Vector2.ZERO)
			air.spool=.0
		split.stain(1.)
		finished=true


func advance(dt:float):
	if dt<=.0 or finished: return
	accumulated+=dt
	var n=floori((accumulated+.000001)/DT)
	accumulated-=float(n)*DT
	if not study and not quiet and not contact:
		# Match contact publication exactly even across a multi-tick frame.
		if drop.index==drop.steps: n=maxi(n,4*drop.steps-frame)
		else: n=mini(n,maxi(0,4*drop.index+3-frame))
	for i in n:
		_step()
		if finished: break


func settle(ground):
	field=ground
	if body.sleeping:
		body.refit(field)
		air.global_transform=body.frame()
	scatter.settle(field)
	if alight: _burn()
	if air.rotary and contact:
		air.main.support(field)
		air.tail.support(field)
	if not body.sleeping or not scatter.finished: finished=false
