extends RefCounted
# [FICTIONAL] Small street pieces have individual pivot, weight and rest
# poses. They use the field clock. A later edit can change the ground below.
const Awning=preload("res://code/hamlet/awning.gd")
const Rolls=preload("res://code/hamlet/rolls.gd")
const LIMIT=112
var pieces=[]
var moving=[]
var elapsed=0.
var rolls=0

func _dispose(entry):
	if entry.has("drum"):
		entry.drum.dead=true
		rolls-=1
	moving.erase(entry)
	var node=entry.node
	if is_instance_valid(node):
		node.get_parent().boundary_changed.emit(node.mesh,null)
		node.hide()
		node.queue_free()

func _land(entry,field):
	var p=entry.target
	var step=clampf(entry.radius*.63,.26,.94)
	var dx=Vector2(step,0.)
	var dz=Vector2(0.,step)
	var rise=Vector3(field.height(p-dx)-field.height(p+dx),2.*step,
		field.height(p-dz)-field.height(p+dz)).normalized()
	var incline=Quaternion(Vector3.UP,rise)
	var normal=Quaternion.IDENTITY.slerp(incline,minf(1.,.52/maxf(.001,incline.get_angle())))
	entry.rot=normal*entry.roll
	var basis=Basis(entry.rot)*entry.start.basis
	if entry.timber:
		# Follow the actual length of each beam. Across a rim, the grade
		# at the midpoint alone can leave an entire picket suspended.
		var beam=basis*entry.major
		var reach=Vector2(beam.x,beam.z)
		if reach.length()>.12:
			var delta=field.height(p+reach)-field.height(p-reach)
			var correction=atan2(delta*.5,reach.length())-atan2(beam.y,reach.length())
			entry.rot=Quaternion(beam.cross(Vector3.UP).normalized(),clampf(correction,-.87,.87))*entry.rot
			basis=Basis(entry.rot)*entry.start.basis
		var seat=-INF
		for point in entry.support:
			var v=basis*(point-entry.local)
			seat=maxf(seat,field.height(p+Vector2(v.x,v.z))-v.y)
		entry.finish=Vector3(p.x,seat-.013,p.y)
		return
	# Measure support in the local plane of the slope. A world-space
	# minimum lifts the downhill end of a long leaf clear of the ground.
	var up=normal*Vector3.UP
	var low=INF
	for point in entry.support:
		low=minf(low,(basis*(point-entry.local)).dot(up)/up.y)
	var surface=field.height(p)
	var d=entry.direction*(entry.radius*.72)
	# Drape across shallow dips, sink broad pieces into uneven soil.
	var bed=minf(surface,(field.height(p+d)+field.height(p-d))*.5)
	entry.finish=Vector3(p.x,bed-low*entry.burial,p.y)

func _pose(entry,t:float):
	if entry.has("awning"):
		entry.awning.pose(t)
		return
	if entry.has("drum"):
		entry.batch.advance(t)
		entry.target=Vector2(entry.drum.centre.x,entry.drum.centre.z)
		return
	var q=clampf((t-entry.at)/entry.duration,0.,1.)
	var root=entry.start
	var pivot=entry.local
	if q<=0.:
		entry.node.transform=root
		return
	if q<1.:
		var roll=smoothstep(0.,.89,q)+.056*sin((q-.82)*PI/.18)*smoothstep(.75,.9,q)
		if entry.has("spin"):
			var tip=entry.rot*Quaternion(entry.axle,-entry.spin)
			root.basis=Basis(Quaternion.IDENTITY.slerp(tip,roll)*Quaternion(entry.axle,entry.spin*roll))*root.basis
		else:
			root.basis=Basis(Quaternion.IDENTITY.slerp(entry.rot,roll))*root.basis
		var lift=4.*q*(1.-q)*entry.lift
		var center=entry.center.lerp(entry.finish,q)
		center.y=lerpf(entry.center.y,entry.finish.y,q*q)+lift
		root.origin=center-root.basis*pivot
	else:
		root.basis=Basis(entry.rot)*root.basis
		root.origin=entry.finish-root.basis*pivot
	entry.node.transform=root

func drop(hamlet,fragment,source,strip,index:int,impact:Vector2,quiet:bool,contact=null):
	var model=fragment.mesh
	var part=fragment.part
	var leaf=strip.opening>0.
	var hard=strip.protection<.8
	var body=hamlet.street_mesh(model,true)
	body.visibility_range_end=144.
	body.visibility_range_end_margin=9.
	body.extra_cull_margin=.34
	var pivot=model.get_aabb().get_center()
	var initial=source.transform
	var center=initial*pivot
	var along:Vector2=strip.axis
	var cross=Vector2(along.y,-along.x)
	var at=Vector2(center.x,center.z)
	var key=at.dot(Vector2(14.73,7.102))+index*.81+center.y*6.73+part*10.59
	var seed=sin(key)
	var side=signf(cross.dot(at-impact)+seed*.14)
	if side==0.: side=1.
	var spread=cos(key*2.47)
	var slip=.4+spread*(.79 if hard or leaf else .43)
	if hard and part>=3: slip+=seed*.34
	var radius=.5*model.get_aabb().size.length()
	var target=at+cross*(side*slip)+along*(seed*.26)
	var turn=(.55 if leaf else .9)*sin(key*2.177)
	var spin=1.53+seed*(.095 if leaf else (.994 if hard else .39))
	if leaf and part in [2,3]: spin+=.52*spread
	if leaf and part>=4:
		turn*=1.42
		target+=Vector2.from_angle(key)*.28
	if contact:
		var push:Vector2=contact.direction
		var depth=push.dot(cross)
		var effort=clampf(.23+.107*contact.speed,.24,1.53)
		if absf(depth)>.047: side=signf(depth)
		var shear=clampf((at-impact).dot(along),-.86,.86)
		target=at+push*effort*(.69+.391*spread)+along*(.52*shear+.227*seed)
		turn=effort*(.46*shear+.29*seed+.641*push.dot(along))
		spin=1.46+seed*.44+spread*effort*(.619 if hard else .28)
	var roll=Quaternion(Vector3(along.x,0.,along.y),-side*spin)
	var support={}
	for point in model.get_meta(&"street_surface")[0]: support[point]=true
	var span=model.get_aabb().size
	var edge=Vector3.RIGHT*span.x*.5 if span.x>span.y else Vector3.UP*span.y*.5
	var dust=.42+.24*spread if hard or leaf else 0.
	body.set_instance_shader_parameter(&"powder",dust)
	var entry={node=body,bay=index,trim=fragment.trim,part=part,major=edge,timber=leaf,
		support=PackedVector3Array(support.keys()),local=pivot,start=initial,center=center,target=target,radius=radius,
		roll=Quaternion(Vector3.UP,turn)*roll,direction=along.rotated(-turn),
		at=hamlet.clock+.064*(1.+seed),duration=(.58 if leaf else .42)+.101*seed,
		lift=(.24 if hard else .33)+seed*.117,burial=.81 if leaf else (.55 if hard else -.24)}
	if contact:
		entry.at=hamlet.clock+maxf(.0,(at-impact).dot(contact.direction))*.036
		entry.duration=clampf(.41-.013*contact.speed+.067*seed,.223,.473)
		entry.lift*=.31
	_land(entry,hamlet._terrain)
	_pose(entry,INF if quiet else hamlet.clock)
	if pieces.size()>=LIMIT: _dispose(pieces.pop_front())
	pieces.append(entry)
	if not quiet: moving.append(entry)
	return body

# [FICTIONAL] The authored part keeps its own pivot and a sparse set of
# support points. Loose rolls and cloth have separate contact solvers.
func scatter(hamlet,item,mesh:Mesh,index:int,p:Vector2,r:float,quiet:bool,contact=null):
	var initial=item.node.transform
	var bounds=mesh.get_aabb()
	var pivot=bounds.get_center()
	var center=initial*pivot
	var at=Vector2(center.x,center.z)
	var salt=at.dot(Vector2(19.63,58.37))+index*7.14+p.x*1.81
	var u=sin(salt)
	var v=cos(salt*2.778)
	var dir=p.direction_to(at).rotated(.413*v)
	if dir.length_squared()<.8: dir=Vector2.from_angle(salt)
	if contact:
		dir=(contact.direction*1.41+dir*.87).normalized()
	var rolling=item.key in ["bales","silage"]
	var textile=item.key=="canopy" and index>=27
	var round_log=item.key=="rounds" and index>=2
	var axis=Vector3(dir.y,0.,-dir.x)
	var radius=bounds.size.length()*.5
	var weight=clampf(1.217-radius*.284,.51,1.041)
	var power=clampf(r*.5,.587,2.21)
	var slip=(.77+.34*u)*weight*power
	var angle=1.37+.96*v
	if round_log:
		var course=Vector2(initial.basis.x.x,initial.basis.x.z).normalized()
		if course.dot(dir)<0.: course=-course
		dir=course.lerp(dir,.169).normalized()
		axis=Vector3(dir.y,0.,-dir.x)
		slip*=1.57
		angle=slip/.219
	var slat=item.key=="canopy" and index>=6 and not textile
	if slat:
		axis=initial.basis.x
		dir=dir.rotated(.83*sin(salt*1.357))
		slip*=1.01+.39*sin(index*3.455)
	var turn=Quaternion(Vector3.UP,v*(.253 if round_log else .77 if slat else 1.111))
	var target=at+dir*slip
	var support=PackedVector3Array()
	var points=mesh.get_meta(&"street_surface")[0]
	# Retain the extreme contacts of a long beam. A log on a rim should
	# rest on its edge even when the centre of the roll is above the bowl.
	for j in range(0,points.size(),maxi(1,points.size()/104)):
		support.append(points[j])
	var bundle=hamlet.street_mesh(mesh,true)
	bundle.material_override=hamlet.yards.skin
	bundle.visibility_range_end=148.
	bundle.visibility_range_end_margin=8.
	bundle.set_instance_shader_parameter(&"patina",item.tint)
	bundle.set_instance_shader_parameter(&"powder",.237+.133*u)
	var major=Vector3.ZERO
	if round_log: major=Vector3.BACK*bounds.size.z*.433
	elif bounds.size.y>1.36 and bounds.size.x<.69: major=Vector3.UP*bounds.size.y*.444
	elif bounds.size.x>1.86 and bounds.size.y<.72: major=Vector3.RIGHT*bounds.size.x*.43
	var entry={node=bundle,part=index,major=major,timber=true,support=support,
		local=pivot,start=initial,center=center,target=target,radius=radius,
		roll=turn*Quaternion(axis,angle),direction=dir,spin=angle,axle=axis,
		at=hamlet.clock+.043*(1.+u),duration=.537+.086*v+.042*power,
		lift=(.361+.119*u)*weight*power,burial=.67,stock=item.key}
	if contact:
		entry.at=hamlet.clock+clampf((at-p).dot(contact.direction)/maxf(contact.speed,4.),.0,.383)
		entry.lift*=.298
		entry.duration*=.817
	if textile:
		bundle.transform=initial
		bundle.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		entry.awning=Awning.new()
		entry.awning.begin(hamlet,bundle,p,r)
		entry.at=hamlet.clock
		entry.duration=Awning.DURATION
		entry.target=at
		if quiet: entry.awning.pose(INF)
	elif rolling:
		bundle.transform=initial
		entry.target=at
		rolls+=1
		entry.fresh_roll=true
		if contact: entry.shove=contact.direction*clampf(.714+contact.speed*.31,.793,4.1)
	else:
		_land(entry,hamlet._terrain)
		_pose(entry,INF if quiet else hamlet.clock)
	if pieces.size()>=LIMIT: _dispose(pieces.pop_front())
	pieces.append(entry)
	if not quiet: moving.append(entry)

func start_rolls(parent,p:Vector2,r:float,quiet:bool):
	var batch
	for entry in pieces:
		if not entry.get("fresh_roll",false):
			if not entry.has("drum") or entry.target.distance_to(p)>r+entry.radius: continue
		if not batch:
			batch=Rolls.new()
			batch.field=parent._terrain
			batch.origin=parent.clock
		entry.erase("fresh_roll")
		batch.loose(entry,p,r)
		if quiet: moving.erase(entry)
		elif not moving.has(entry): moving.append(entry)
	if not batch: return
	batch.standing(parent.yards.items)
	if quiet:
		batch.advance(INF)
		for entry in pieces:
			if entry.get("batch")==batch: _pose(entry,INF)

func resettle(land,at:Vector2,r:float):
	for entry in pieces:
		if at.distance_squared_to(entry.target)>pow(1.53*r+entry.radius+1.,2.): continue
		if entry.has("awning"):
			entry.awning.drape()
			continue
		if entry.has("drum"):
			if not moving.has(entry):
				entry.drum.centre.y+=land.height(entry.target)-entry.drum.ground_y
				entry.drum.show_roll(land)
			continue
		_land(entry,land)
		_pose(entry,elapsed if moving.has(entry) else INF)

func update(clock:float,sim=null,vehicles=null):
	if rolls and clock>elapsed:
		var bodies=Rolls.vehicles(sim,vehicles)
		var awake={}
		for lump in pieces:
			var batch=lump.get("batch")
			if not batch: continue
			if not awake.has(batch): awake[batch]=batch.watch(clock,bodies)
			if awake[batch] and not moving.has(lump): moving.append(lump)
	elapsed=clock
	for i in range(moving.size()-1,-1,-1):
		var entry=moving[i]
		_pose(entry,clock)
		if entry.has("batch"):
			if entry.batch.step>=entry.batch.until: moving.remove_at(i)
		elif clock>=entry.at+entry.duration: moving.remove_at(i)

func clear_plot(at:Vector2,span:Vector2,yaw:float):
	for i in range(pieces.size()-1,-1,-1):
		var entry=pieces[i]
		var d=(entry.target-at).rotated(yaw).abs()-span*.5
		if maxf(d.x,d.y)>entry.radius: continue
		_dispose(entry)
		pieces.remove_at(i)
