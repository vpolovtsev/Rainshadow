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
	var mount=root.mount
	var found=false
	for i in (mount.parts.size() if mount else 1):
		var part=mount.parts[i] if mount else body
		var frame=part.global_transform.affine_inverse()
		var from:Vector3=frame*out.eye
		var dir:Vector3=frame.basis*out.dir
		if part.mesh.get_aabb().intersects_ray(from,dir)==null: continue
		var end=from+dir*sqrt(out.nearest)
		var tree=damage.section(mesh,mount,i) if mount else damage.surface(mesh)
		var hit:Dictionary=tree.intersect_segment(from,end)
		if hit.is_empty(): continue
		out.skin=hit.position
		out.contact=part.to_global(out.skin)
		out.nearest=out.eye.distance_squared_to(out.contact)
		out.group=i if mount else -1
		out.id=id
		out.lot=0
		out.pos=Vector2(out.contact.x,out.contact.z)
		found=true
	return found

# [FICTIONAL] Trace the actual banked airframe, including the wing and
# tail outside the old rectangle. Pass through empty sky between them.
# The translucent rotor exposure never acts as a solid disc.
static func _airframe(out:Dictionary,root,e,damage):
	var delta=root.global_position-out.eye
	var along=delta.dot(out.dir)
	if along< -15. or along>sqrt(out.nearest)+15.: return
	if (delta-out.dir*along).length_squared()>225.: return
	var shell=damage._shell(root,e)
	if not shell: return
	_air_piece(out,shell,e.id,damage,-1)
	if e.kind==7 and root.jet:
		for i in root.jet.parts.size():
			_air_piece(out,root.jet.parts[i],e.id,damage,i)


# [FICTIONAL] Return the contact in undeformed material coordinates. Keep
# the world point for the cursor and apply marks to the same moving sheet.
static func _air_piece(out:Dictionary,shell:MeshInstance3D,id:int,damage,group:int):
	var frame=shell.global_transform.affine_inverse()
	var ray=frame.basis*out.dir
	var start=frame*out.eye
	if shell.mesh.get_aabb().intersects_ray(start,ray)==null: return
	var tree=damage.air_surface(shell.mesh)
	var hit=tree.intersect_segment(start,start+ray*sqrt(out.nearest))
	if hit.is_empty(): return
	out.skin=hit.position
	out.contact=shell.to_global(out.skin)
	out.nearest=out.eye.distance_squared_to(out.contact)
	out.group=group
	out.id=id
	out.lot=0
	out.pos=Vector2(out.contact.x,out.contact.z)


# [FICTIONAL] The axle transform includes steering, grade, travel and
# lowering. Share the moulded tyre triangles across all the paint tools.
# The small rubber displacements in the material stay in the renderer.
static var rubber={}

static func _tread(mesh:ArrayMesh) -> TriangleMesh:
	if not rubber.has(mesh):
		var shape=TriangleMesh.new()
		shape.create_from_faces(mesh.get_meta(&"tyre_data")[0])
		rubber[mesh]=shape
	return rubber[mesh]

static func prepare_rubber():
	for key in ["","140","141","142","143"]:
		_tread(load("res://assets/units/column/salvage/tread"+key+".res"))

static func _wheel(out:Dictionary,root,id:int) -> bool:
	if root.belts: return root.band.pick(out,root)
	var origin:Vector3=root.global_position-out.eye
	var along:float=origin.dot(out.dir)
	# The trailing wheel on the long cab can reach past five metres on a grade.
	var reach=5.75 if root.hubs.size()==8 else 5.
	if along< -reach or along>sqrt(out.nearest)+reach or (origin-out.dir*along).length_squared()>reach*reach: return false
	var found=false
	for i in root.hubs.size():
		var wheel:Transform3D=root.carriage.global_transform*root._hub_transform(root.hubs[i])
		var offset=wheel.origin-out.eye
		if (offset-out.dir*offset.dot(out.dir)).length_squared()>.64: continue
		var inverse=wheel.affine_inverse()
		var start=inverse*out.eye
		var end=start+inverse.basis*out.dir*sqrt(out.nearest)
		var hit=_tread(root.band_mesh).intersect_segment(start,end)
		if hit.is_empty(): continue
		var point=wheel*hit.position
		var d=out.eye.distance_squared_to(point)
		if d>=out.nearest: continue
		found=true
		out.nearest=d
		out.contact=point
		out.id=id
		out.lot=0
		out.group=-1
		out.skin=root.body.to_local(point)
		out.pos=Vector2(point.x,point.z)
		out.tyre=i
		out.dish=hit.position if Vector2(hit.position.y,hit.position.z).length_squared()<=.574*.574 else Vector3.INF
		out.wheel_root=id
		out.azimuth=fposmod(atan2(hit.position.z,hit.position.y)/TAU,1.)
	return found

# [FICTIONAL] A hole in a building stays open to the next click, including
# a cut through a balcony above a surviving ground floor. Only test
# triangles on surviving pieces whose bounds intersect this segment.
static func _building(out:Dictionary,node:MeshInstance3D,id:int=0,stage=1.):
	var inv=node.global_transform.affine_inverse()
	var ray:Vector3=inv*out.eye
	var direction:Vector3=inv.basis*out.dir
	var mesh=node.mesh
	if mesh.get_aabb().intersects_ray(ray,direction)==null: return
	var remaining=node.get_meta(&"held_panels",PackedByteArray())
	if stage>=1.:
		var key=mesh.resource_path.get_file().get_basename()
		var graph=preload("res://code/sim/contacts.gd").fetch(key)
		var exact=graph.aim(ray,ray+direction*sqrt(out.nearest),remaining,mesh if remaining else null)
		if exact==null: return
		out.contact=node.to_global(exact)
		out.nearest=out.eye.distance_squared_to(out.contact)
		out.skin=Vector3.INF
		out.id=id
		out.lot=0
		out.pos=Vector2(out.contact.x,out.contact.z)
		return
	var owner=node
	if owner.get_meta(&"pick_stage",-1.)!=stage:
		var a=mesh.surface_get_arrays(0)
		var indices:PackedInt32Array=a[Mesh.ARRAY_INDEX]
		var xyz:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
		var data:PackedVector2Array=a[Mesh.ARRAY_TEX_UV2]
		var color:PackedColorArray=a[Mesh.ARRAY_COLOR]
		var visible=PackedInt32Array()
		for k in range(0,indices.size(),3):
			var v=indices[k]
			var group=roundi(data[v].y)
			if color[v].a>stage+.002 or group==26 or (group==7 and (stage<.126 or stage>=.947)): continue
			visible.append(v)
			visible.append(indices[k+1])
			visible.append(indices[k+2])
		if visible.is_empty(): return
		var stream=[]
		stream.resize(Mesh.ARRAY_MAX)
		stream[Mesh.ARRAY_VERTEX]=xyz
		stream[Mesh.ARRAY_INDEX]=visible
		var surface=ArrayMesh.new()
		surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,stream)
		owner.set_meta(&"pick_stage",stage)
		owner.set_meta(&"pick_surface",surface.generate_triangle_mesh())
	var hit=owner.get_meta(&"pick_surface").intersect_segment(ray,ray+direction*sqrt(out.nearest))
	if hit.is_empty(): return
	out.contact=node.to_global(hit.position)
	out.nearest=out.eye.distance_squared_to(out.contact)
	out.skin=Vector3.INF
	out.id=id
	out.lot=0
	out.pos=Vector2(out.contact.x,out.contact.z)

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
		elif e.building and e.kind<=5:
			_building(out,root,id,e.progress)
		elif e.building:
			var box:Rect2=e.get("breached",e.box)
			_check(out,AABB(Vector3(box.position.x,root.global_position.y-.25,box.position.y),
				Vector3(box.size.x,HEIGHT[e.kind]+.25,box.size.y)),Transform3D.IDENTITY,id)
		else:
			if e.air and e.kind in [7,8]:
				_airframe(out,root,e,app.company.damage)
				continue
			if not e.air:
				var paint=_painted(out,root,id,app.company.damage)
				if _wheel(out,root,id) or paint or root.mount: continue
			var box=_bounds(SPAN[e.kind])
			if e.air: box.position.y-=box.size.y*.5
			_check(out,box,root.global_transform,id)
	var cover=app.sim.ground.field.pick(app.terrain,eye,dir,sqrt(out.nearest))
	if cover:
		out.nearest=cover.distance*cover.distance
		out.id=0
		out.lot=0
		out.skin=Vector3.INF
		out.contact=cover.point
		out.pos=Vector2(cover.point.x,cover.point.z)
	var town=app.hamlet
	var pointer=town.pointer
	var nearby=pointer.along(eye,dir,sqrt(out.nearest)) if pointer else null
	for lot in (nearby[pointer.Group.HOUSE] if nearby else town._lots):
		var house=lot.node
		var before=out.nearest
		if lot.car: _check(out,house.mesh.get_aabb(),house.global_transform)
		else: _building(out,house)
		if out.nearest<before:
			# A projecting roof or balcony still belongs to this plot.
			var rect=lot.area
			out.pos=out.pos.clamp(rect.position,rect.end)
			out.lot=lot.key
	for wall in (nearby[pointer.Group.WALL] if nearby else town.borders):
		_check(out,wall.node.mesh.get_aabb(),wall.node.global_transform)
	town.furniture.pick(out,nearby[pointer.Group.POST] if nearby else null)
	town.yards.pick(out,nearby[pointer.Group.YARD] if nearby else null)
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
	if raycast and not out.id and not out.contact.is_finite() and not app.sim.entities[raycast].building:
		var node=app.nodes[raycast]
		var at=node.global_position
		if eye.distance_to(at)<sqrt(out.nearest)+3.:
			out.id=raycast
			out.pos=app.sim.entities[raycast].pos
			out.contact=at+Vector3.UP*.8
	if out.get("wheel_root",-1)!=out.id:
		out.erase("iron")
		out.erase("running")
		out.erase("tyre")
		out.erase("dish")
		out.erase("azimuth")
	out.erase("wheel_root")
	return out
