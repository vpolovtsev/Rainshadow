extends RefCounted
# [FICTIONAL] Small street pieces have individual pivot, weight and rest
# poses. They use the field clock. A later edit can change the ground below.
const LIMIT=112
var pieces=[]
var moving=[]
var elapsed=0.

func _dispose(entry):
	moving.erase(entry)
	var node=entry.node
	if is_instance_valid(node):
		node.get_parent().boundary_changed.emit(node.mesh)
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
	var q=clampf((t-entry.at)/entry.duration,0.,1.)
	var root=entry.start
	var pivot=entry.local
	if q<=0.:
		entry.node.transform=root
		return
	if q<1.:
		var roll=smoothstep(0.,.89,q)+.056*sin((q-.82)*PI/.18)*smoothstep(.75,.9,q)
		root.basis=Basis(Quaternion.IDENTITY.slerp(entry.rot,roll))*root.basis
		var lift=4.*q*(1.-q)*entry.lift
		var center=entry.center.lerp(entry.finish,q)
		center.y=lerpf(entry.center.y,entry.finish.y,q*q)+lift
		root.origin=center-root.basis*pivot
	else:
		root.basis=Basis(entry.rot)*root.basis
		root.origin=entry.finish-root.basis*pivot
	entry.node.transform=root

func drop(hamlet,fragment,source,strip,index:int,impact:Vector2,quiet:bool):
	var model=fragment.mesh
	var part=fragment.part
	var leaf=strip.opening>0.
	var hard=strip.protection<.8
	var body=hamlet.street_mesh(model)
	body.visibility_range_end=144.
	body.visibility_range_end_margin=9.
	body.set_meta("downed_edge",true)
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
	var roll=Quaternion(Vector3(along.x,0.,along.y),-side*spin)
	var support={}
	for point in model.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]: support[point]=true
	var span=model.get_aabb().size
	var edge=Vector3.RIGHT*span.x*.5 if span.x>span.y else Vector3.UP*span.y*.5
	var dust=.42+.24*spread if hard or leaf else 0.
	body.set_instance_shader_parameter(&"powder",dust)
	var entry={node=body,bay=index,trim=fragment.trim,part=part,major=edge,timber=leaf,
		support=PackedVector3Array(support.keys()),local=pivot,start=initial,center=center,target=target,radius=radius,
		roll=Quaternion(Vector3.UP,turn)*roll,direction=along.rotated(-turn),
		at=hamlet.clock+.064*(1.+seed),duration=(.58 if leaf else .42)+.101*seed,
		lift=(.24 if hard else .33)+seed*.117,burial=.81 if leaf else (.55 if hard else -.24)}
	_land(entry,hamlet._terrain)
	_pose(entry,INF if quiet else hamlet.clock)
	if pieces.size()>=LIMIT: _dispose(pieces.pop_front())
	pieces.append(entry)
	if not quiet: moving.append(entry)
	return body

func resettle(land,at:Vector2,r:float):
	for entry in pieces:
		if at.distance_squared_to(entry.target)>pow(1.53*r+entry.radius+1.,2.): continue
		_land(entry,land)
		_pose(entry,elapsed if moving.has(entry) else INF)

func update(clock:float):
	elapsed=clock
	for i in range(moving.size()-1,-1,-1):
		var entry=moving[i]
		_pose(entry,clock)
		if clock>=entry.at+entry.duration: moving.remove_at(i)

func clear_plot(at:Vector2,span:Vector2,yaw:float):
	for i in range(pieces.size()-1,-1,-1):
		var entry=pieces[i]
		var d=(entry.target-at).rotated(yaw).abs()-span*.5
		if maxf(d.x,d.y)>entry.radius: continue
		_dispose(entry)
		pieces.remove_at(i)

