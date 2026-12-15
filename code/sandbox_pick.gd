extends RefCounted
# [FICTIONAL] Picking uses the displayed models and their animated poses.
# Only a test click pays for the extra checks on roofs, spans and vegetation.
const Stands = preload("res://code/growth/stands.gd")
const HEIGHT = [6.3,3.5,5.1,5.8,2.2,.63,1.8,1.5,3.2]
const SPAN = [Vector3(.8,1.9,.8),Vector3(.8,1.9,.8),Vector3(3.65,2.94,7.3),
	Vector3(3.3,3.35,7.6),Vector3(3.15,.8,2.1),Vector3(1.3,.4,1.35),
	Vector3(.74,.27,.74),Vector3(10.,3.,12.),Vector3(5.,3.9,12.),Vector3(2.7,3.1,6.4)]

static func _check(out:Dictionary,box:AABB,transform:Transform3D,id:int=0,snap=false):
	var frame = transform.affine_inverse()
	var hit = box.intersects_ray(frame*out.eye,frame.basis*out.dir)
	if hit==null: return
	var point:Vector3=transform*hit
	var distance=out.eye.distance_squared_to(point)
	if distance>=out.nearest: return
	out.nearest=distance
	out.id=id
	out.lot=0
	out.skin=Vector3.INF
	out.contact=point
	var center=transform.origin if snap else point
	out.pos=Vector2(center.x,center.z)

static func _bounds(v:Vector3) -> AABB:
	return AABB(Vector3(-v.x*.5,.0,-v.z*.5),v)

# [FICTIONAL] A click uses the visible pose and undeformed body surface.
# This affects only the location of a cosmetic mark. Secondary motion,
# windows and the moving parts are still projections of the game art.
static func _painted(out:Dictionary,root,id:int,damage) -> bool:
	var body=root.body
	var mesh:Mesh=root.get_meta(&"surface_wear",{}).get("source",body.mesh)
	var frame=body.global_transform.affine_inverse()
	var from:Vector3=frame*out.eye
	var dir:Vector3=frame.basis*out.dir
	if mesh.get_aabb().intersects_ray(from,dir)==null: return false
	var end=from+dir*sqrt(out.nearest)
	var hit:Dictionary=damage.surface(mesh).intersect_segment(from,end)
	if hit.is_empty(): return false
	out.skin=hit.position
	out.contact=body.to_global(out.skin)
	out.nearest=out.eye.distance_squared_to(out.contact)
	out.id=id
	out.lot=0
	out.pos=Vector2(out.contact.x,out.contact.z)
	return true

static func mark(app,screen:Vector2,p:Vector2,bare:bool) -> Dictionary:
	var cam=app.camera
	var eye:Vector3=cam.project_ray_origin(screen)
	var dir:Vector3=cam.project_ray_normal(screen)
	var out={id=0,lot=0,skin=Vector3.INF,contact=Vector3.INF,pos=p,eye=eye,dir=dir,nearest=cam.far*cam.far}
	if bare: return out
	if p.is_finite():
		var end=Vector3(p.x,app.terrain.height(p),p.y)
		out.nearest=eye.distance_squared_to(end)+.002
	var raycast=app.reticle.pick(screen)
	for id in app.nodes:
		var root=app.nodes[id]
		var e=app.sim.entities.get(id)
		if not e or not root.visible or e.hp<=0.: continue
		if e.room or (not e.building and e.kind<2):
			if id==raycast:
				for person in root.get_children():
					if person is Node3D and person.visible and person.has_meta("member"):
						_check(out,_bounds(SPAN[0]),person.global_transform,id)
		elif e.building:
			var box:Rect2=e.get("breached",e.box)
			_check(out,AABB(Vector3(box.position.x,root.global_position.y-.25,box.position.y),
				Vector3(box.size.x,HEIGHT[e.kind]+.25,box.size.y)),Transform3D.IDENTITY,id)
		else:
			if not e.air and _painted(out,root,id,app.company.damage): continue
			var box=_bounds(SPAN[e.kind])
			if e.air: box.position.y-=box.size.y*.5
			_check(out,box,root.global_transform,id)
	for i in app.hamlet._lots.size():
		var lot=app.hamlet._lots[i]
		var house=lot.node
		var before=out.nearest
		_check(out,house.mesh.get_aabb(),house.global_transform)
		if out.nearest<before:
			# A projecting roof or balcony still belongs to this plot.
			var rect=app.hamlet.obstacles[i]
			out.pos=out.pos.clamp(rect.position,rect.end)
			out.lot=lot.key
	for wall in app.hamlet.borders:
		_check(out,wall.node.mesh.get_aabb(),wall.node.global_transform)
	app.hamlet.furniture.pick(out)
	app.hamlet.yards.pick(out)
	for batch in app.growth.stands.blocks.values():
		if batch.kind==Stands.STONE or batch.kind==Stands.HEDGE: continue
		# Reject whole groves beyond the closest hard surface or off this pixel.
		var delta:Vector3=batch.center-eye
		var along=delta.dot(dir)
		if along< -62. or along>sqrt(out.nearest)+62.: continue
		if (delta-dir*along).length_squared()>62.*62.: continue
		for pose in batch.poses:
			var scale=pose.basis.y.length()
			var h=Stands.HEIGHTS[batch.kind]*scale
			var r=clampf(.24*Stands.RADII[batch.kind]*scale,.2,1.2)
			var offset=pose.origin-eye
			if (offset-dir*offset.dot(dir)).length_squared()>(h+r)*(h+r): continue
			_check(out,_bounds(Vector3(2.*r,h,2.*r)),Transform3D(Basis.IDENTITY,pose.origin),0,true)
	# A distant unit can be smaller than a cursor. Keep its normal selection
	# affordance, without letting an actor hidden by a nearer roof take the hit.
	if raycast and not out.id and not out.contact.is_finite():
		var node=app.nodes[raycast]
		var at=node.global_position
		if eye.distance_to(at)<sqrt(out.nearest)+3.:
			out.id=raycast
			out.pos=app.sim.entities[raycast].pos
			out.contact=at+Vector3.UP*.8
	return out
