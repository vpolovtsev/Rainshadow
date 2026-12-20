extends SceneTree
# [FICTIONAL] Swing a moving rig outside its authored bounds, mark the
# exposed tube, stream a finer skin, turn back, and free the loose baggage.
const Fleet=preload("res://code/column.gd")
const Wear=preload("res://code/aftermath.gd")
const Pick=preload("res://code/sandbox_pick.gd")
const Mount=preload("res://code/column/traverse.gd")
var failures=0
var wear=Wear.new()
var fleet=Fleet.new()
var flashes=PackedVector3Array()
var peak=.0
var delta=.0

func _initialize(): call_deferred("exercise")

func height(pt:Vector2): return .041*pt.x-.073*pt.y

func check(ok,message):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",message)

func _flash(at:Vector3,_end:Vector3): flashes.append(at)

func _pick(unit,start:Vector3,finish:Vector3):
	var ray={eye=start,dir=start.direction_to(finish),nearest=1024.,skin=Vector3.INF,id=0,lot=0}
	Pick._painted(ray,unit,unit.unit_id,wear)
	return ray

func _reflections(rays,unit):
	rays.instances.clear()
	rays.additions.clear()
	rays._rigid(unit)
	var found=0
	for part in rays._mobile[unit.get_instance_id()]:
		if part.node==unit.body: return false
		if not (part.node is MeshInstance3D) or part.node not in unit.mount.parts: continue
		for row in rays.instances:
			if row.key==part.key and row.pose==part.node.global_transform:
				found+=1
				break
	return found==unit.body.mesh.get_surface_count()

func _cycle(key:int,rig,e):
	rig.clear()
	rig.yaw=.0
	rig.pitch=.0
	rig.apply_pose()
	var count=rig.released
	var points=[]
	var pivot=rig.frame.to_global(rig.foot)
	var ok=true
	var furthest=.0
	var spread=.0
	rig.activate(func(point:Vector3,axis:Vector3): points.append([point,axis,rig.phase]))
	for i in 358:
		rig.simulate(1./30.,e)
		var carriage=rig.parts[Mount.CARRIER]
		var rest=rig.parts[Mount.REST]
		var separation=carriage.to_global(rig.end)-rig.mouth()
		ok=ok and rest.to_global(rig.foot).distance_to(pivot)<.0001
		ok=ok and (absf(rig.yaw)<.01 or rig.stow>.9)
		ok=ok and absf(separation.length()-rig.recoil)<.0001
		ok=ok and separation.cross(rig.tube.global_basis*rig.axis).length()<.0001
		furthest=maxf(furthest,separation.length())
		spread=maxf(spread,rest.transform.basis.get_rotation_quaternion().get_angle())
	check(ok and spread>1.13 and absf(furthest-rig.throw_length)<.006,
		"%d saddle clears, hinge stays pinned and only tube slides %.4f"%[key,furthest])
	var both=rig.released-count==2 and points.size()==2
	if both:
		both=points[0][0].distance_to(points[1][0])>6. and points[0][1].y<points[1][1].y
		both=both and absf(points[0][2]-rig.FIRST)<.013 and absf(points[1][2]-rig.SECOND)<.013
	check(both and rig.stow==.0 and rig.recoil==.0 and absf(rig.yaw)+absf(rig.pitch)<.001,
		"%d two raised releases followed by a complete stow"%key)
	# Wreck on the next turn with the saddle open, away from bind pose.
	for i in 54: rig.simulate(1./30.,e)

func _probe(key:int):
	var e={id=key,design=key/10,kind=key/10,faction=key%10,air=false,hp=84.,max_hp=100.,
		strikes=0,yaw=.31,vel=Vector2.ZERO,pos=Vector2(13.,-14.)}
	var unit=fleet.spawn(e)
	root.add_child(unit)
	unit.position=Vector3(e.pos.x,height(e.pos),e.pos.y)
	unit.rotation.y=e.yaw
	unit.place(e,self,.016,11.)
	var rig=unit.mount
	var shell=unit.body.mesh
	var count=0
	var exact=true
	var raw=shell.get("_surfaces")
	wear.prepare(unit.body.mesh,key)
	var cached=wear.surfaces[shell]
	cached.join()
	for i in rig.parts.size():
		var mesh=rig.parts[i].mesh
		count+=mesh.get_surface_count()
		var tree=wear.section(shell,rig,i)
		exact=exact and tree.get_faces()==mesh.generate_triangle_mesh().get_faces()
		var slices=mesh.get("_surfaces")
		for j in mesh.get_surface_count():
			var slot=rig.design.groups[i][j]
			exact=exact and raw[slot].get("lods",[])==slices[j].get("lods",[])
			exact=exact and rig.parts[i].get_active_material(j)==unit.body.get_active_material(slot)
	check(exact and cached.joints.size()==rig.parts.size() and rig.parts.size()==(5 if key>=30 else 3) and count==shell.get_surface_count() and unit.body.layers==0,
		"%d split once with matching faces, levels, casts and finishes"%key)
	if rig.long_gun: rig.stow=1.
	rig.yaw=1.55
	rig.pitch=.116
	rig.apply_pose()
	var rays=preload("res://code/rays/scene.gd").new()
	check(_reflections(rays,unit),"%d coherent moving ray instances"%key)
	var sight=rig.tube.to_global(rig.end.lerp(rig.hinge,.172))
	var out=_pick(unit,sight+Vector3.UP*4.,sight)
	if out.get("group",-1)!=Mount.TUBE:
		check(false,"Hit the free section of %d"%key)
		unit.free()
		return
	var at=out.contact
	delta=maxf(delta,Vector2(at.x-sight.x,at.z-sight.z).length())
	e.strikes=1
	wear.pin(unit,0,out.skin,1,out.group)
	wear.apply(unit,e)
	var last=Time.get_ticks_msec()+7500
	while not unit.panels.skin and Time.get_ticks_msec()<last: await process_frame
	var contact=wear.contact(unit)
	var mark=rig.tube.get_instance_shader_parameter(&"strike0")
	var hull=rig.parts[Mount.HULL].get_instance_shader_parameter(&"strike0")
	check(unit.panels.skin and mark.w>.0 and hull.w==0. and at.distance_to(contact)<.0001 and
		rig.tube.mesh==rig.design.dense[2],"%d moved pick retained on only the tube across the close swap"%key)
	var before=rig.tube.global_transform
	var cursor=unit.body.to_global(Vector3(20.,2.45,-15.))
	rig.cue_shot(cursor,_flash)
	rig.simulate(0.,e)
	check(before==rig.tube.global_transform and rig.pending and rig.released==0,"%d held time"%key)
	var pulled=.0
	flashes.clear()
	var max_step=.0
	var after_return=false
	for i in (224 if key>=30 else 160):
		var prior=rig.yaw
		rig.simulate(1./60.,e)
		max_step=maxf(max_step,absf(angle_difference(prior,rig.yaw)))
		pulled=maxf(pulled,rig.recoil)
		if rig.released==1 and rig.elapsed>1. and rig.elapsed<1.35:
			after_return=after_return or (rig.yaw<-.8 and rig.recoil==.0)
		if rig.elapsed<.081:
			peak=maxf(peak,rig.last.distance_to(rig.mouth()))
	print("motion ",key," flashes ",flashes.size()," pull ",pulled," at ",rig.elapsed," residual ",rig.recoil," yaw ",rig.yaw," step ",max_step," attachment ",at.distance_to(wear.contact(unit)))
	var ok=flashes.size()==1 and flashes[0]==rig.last and pulled>.242 and rig.recoil==.0 and max_step<.06
	ok=ok and after_return and at.distance_to(wear.contact(unit))>4.
	ok=ok and rig.tube.to_global(out.skin).distance_to(wear.contact(unit))<.0001
	check(ok,"%d single discharge and return with an attached mark"%key)
	check(_reflections(rays,unit) and rays.additions.is_empty(),"%d rigid queries follow without a second upload"%key)
	var automatic=true
	for serial in range(1,6):
		e.strikes+=1
		wear.apply(unit,e)
		var state=unit.get_meta(&"surface_wear")
		automatic=automatic and state.group>=0 and state.group==unit.panels.attachment(state.local)
		automatic=automatic and wear.contact(unit).is_equal_approx(rig.parts[state.group].to_global(state.local))
		var index=state.serials.find(serial)
		for i in rig.parts.size():
			var dot_mark=rig.parts[i].get_instance_shader_parameter("strike%d"%index)
			automatic=automatic and (dot_mark.w>0.)==(state.group==i)
	check(automatic,"%d every wear patch stays on one section"%key)
	if rig.long_gun: _cycle(key,rig,e)
	var previous=unit.body.global_transform
	var released=[]
	var coherent=true
	for mesh in unit.salvage.get_meta(&"pieces"):
		var slots=mesh.get_meta(&"slots")
		var group=rig.design.slot[slots[0]]
		for j in slots: coherent=coherent and group==rig.design.slot[j]
		released.append(previous*rig.local_pose(group)*mesh.get_meta(&"pivot"))
	wear.wreck(unit,e)
	unit.rest_on(self)
	var err=.0
	for i in released.size():
		var loose=unit.scatter.pieces[i].node
		err=maxf(err,released[i].distance_to(loose.global_position))
	check(coherent and err<.0001,"%d fixed rails and %d breakaway origins, max shift %.7f"%[key,released.size(),err])
	unit.fall(10.)
	unit.free()

func exercise():
	for key in Mount.POINTS:
		await _probe(key)
	wear.close()
	print("Peak cursor offset ",delta," retreat ",peak)
	check(delta<.0001 and peak>.24,"hit tested against the displayed transform")
	print("END failures=",failures)
	quit(failures)
