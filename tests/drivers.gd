extends SceneTree
# [FICTIONAL] Inspect the seated poses, fingers, steering, material swaps,
# distance gates and driver retirement on all live wheeled models.
const Fleet=preload("res://code/column.gd")
const Driver=preload("res://code/column/driver.gd")
const Damage=preload("res://code/aftermath.gd")
var fleet=Fleet.new()
var damage=Damage.new()
var failures=0
var tested=0
var figures=0
var cameras=0
var work=0
var worst=.0
var grip_error=.0
var glove_cache={}
var geometry={}
func _initialize(): call_deferred("exercise")
func height(p:Vector2): return p.x*.063-p.y*.052
func check(ok,what):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",what)

func _valid_mesh(m):
	if geometry.has(m): return geometry[m]
	var a=m.surface_get_arrays(0)
	var points=a[Mesh.ARRAY_VERTEX]
	var normal=a[Mesh.ARRAY_NORMAL]
	var indices=a[Mesh.ARRAY_INDEX]
	if normal.size()!=points.size() or indices.size()%3!=0: return false
	for i in range(0,indices.size(),3):
		var x=indices[i]
		var y=indices[i+1]
		var z=indices[i+2]
		var area=(points[y]-points[x]).cross(points[z]-points[x])
		if not area.is_finite() or area.length_squared()<1.e-19 or area.dot(normal[x])>=.0:
			print("Facing ",i," ",area," ",area.dot(normal[x]))
			return false
	geometry[m]=true
	return true

# Recover the actual glove surface from the imported skin using its bind
# indices. Include triangle interiors so a crease cannot hide a deep cut.
func _glove(d,i):
	var key=d.profile.faction*2+i
	if glove_cache.has(key): return glove_cache[key]
	var hand=d.bones[&"LHand" if i==0 else &"RHand"]
	var slot=-1
	var skin=d.body.skin
	for j in skin.get_bind_count():
		var target=skin.get_bind_bone(j)
		if target<0: target=d.rig.find_bone(skin.get_bind_name(j))
		if target==hand: slot=j
	assert(slot>=0)
	var a=d.body.mesh.surface_get_arrays(0)
	var active={}
	var joints=a[Mesh.ARRAY_BONES]
	var weights=a[Mesh.ARRAY_WEIGHTS]
	var triangles=a[Mesh.ARRAY_INDEX]
	var vertices=a[Mesh.ARRAY_VERTEX]
	var bind=skin.get_bind_pose(slot)
	var sample=PackedVector3Array()
	for j in vertices.size():
		if joints[j*4]!=slot or weights[j*4]<.98: continue
		sample.append(bind*vertices[j])
		active[j]=true
	for j in range(0,triangles.size(),3):
		var x=triangles[j]
		if not active.has(x): continue
		var y=triangles[j+1]
		var z=triangles[j+2]
		if not active.has(y) or not active.has(z): continue
		var center=bind*((vertices[x]+vertices[y]+vertices[z])/3.)
		sample.append(center)
		sample.append(bind*((vertices[x]+vertices[y])*.5))
		sample.append(bind*((vertices[y]+vertices[z])*.5))
		sample.append(bind*((vertices[z]+vertices[x])*.5))
	glove_cache[key]=sample
	return sample

func _touch(d,i):
	var wheel=Basis(Vector3.RIGHT,d.profile.tilt)
	var hand=d.bones[&"LHand" if i==0 else &"RHand"]
	var pose=Transform3D(wheel,d.profile.hub).affine_inverse()*d.person.transform*d.rig.get_bone_global_pose(hand)
	var nearest=INF
	var samples=0
	var glove=_glove(d,i)
	var radius=.0198 if d.profile.donor==93 else .0151
	for x in glove:
		var q=pose*x
		var dist=Vector2(Vector2(q.x,q.y).length()-d.profile.radius,q.z).length()-radius
		nearest=minf(nearest,dist)
		if absf(dist)<.0075: samples+=1
	work+=glove.size()
	grip_error=maxf(grip_error,absf(nearest))
	if absf(nearest)>.0047 or samples<20:
		print("Seating ",d.profile.donor," ",d.profile.faction," hand ",i," distance ",nearest," samples ",samples)
		return false
	return true

func _sweep(unit):
	var d=unit.driver
	var profile=d.profile
	var start=d.size
	var ok=true
	var y0=unit.front_glass.y
	for k in 8:
		d.size=(.981 if k&4 else 1.014)*profile.size_m
		d.person.scale=Vector3.ONE*d.size
		d.person.position=profile.hips-d.sockets[0]*d.size
		unit.sway=Vector3(.059 if k&1 else -.059,.0,.076 if k&2 else -.076)
		for j in 129:
			unit.steer=(j-64)*.514/64.
			d.advance(unit,(129*k+j+1)*.041)
			var eye=d.eye_point()
			if absf(eye.y-y0)>.173 or eye.z<unit.front_glass.z+.19: ok=false
			worst=maxf(worst,d.misses[d.misses.max_axis_index()])
			if not eye.is_finite() or not d.head_frame.is_normalized(): return false
			tested+=1
			if k in [0,4] and j%64==0:
				for i in 2:
					if not _touch(d,i): ok=false
	d.size=start
	d.person.scale=Vector3.ONE*start
	d.person.position=profile.hips-d.sockets[0]*start
	return ok

# [FICTIONAL] A shot measured against the actual shell catches a camera
# on the wrong side of a door, roof or divider. Finish each probe just
# short of the hub where the fourth body includes the original spokes.
func _passenger(unit):
	var d=unit.driver
	var shell=unit.body.mesh.generate_triangle_mesh()
	var seat=d.instruments.mesh.generate_triangle_mesh()
	var ok=true
	for x in [-.071,.0,.071]:
		for y in [-.069,.0,.069]:
			for clean in [false,true]:
				var t=Vector2(x,y)
				var lens=d.passenger(t,1.,clean)
				var target=d.profile.hub
				var near=target+target.direction_to(lens.eye)*.109
				var gap=near.distance_to(lens.eye)
				var fine=d.passenger(t,.704,clean)
				var p=shell.intersect_segment(lens.eye,near)
				var q=seat.intersect_segment(lens.eye,near)
				if p or q:
					if ok: print("Cab obstruction ",d.profile.donor," ",t," ",clean," ",p," ",q)
					ok=false
				ok=ok and gap>.31 and fine.eye==lens.eye and fine.width<lens.width
				cameras+=1
	return ok

# [FICTIONAL] Even an intact driver can face an instrument panel
# covered by donor steel. Trace the centre of every raised dial from
# this occupant's eye. Steering, gloves and seat vibration move separately.
func _cluster(unit):
	var d=unit.driver
	if not Driver.Trim.DRIVING.has(d.profile.cab): return true
	var trim=d.instruments.mesh
	var a=trim.surface_get_arrays(0)
	var pos=a[Mesh.ARRAY_VERTEX]
	var colors=a[Mesh.ARRAY_COLOR]
	var seat=trim.generate_triangle_mesh()
	var shell=unit.body.mesh.generate_triangle_mesh()
	var centers=PackedVector3Array()
	var i=0
	while i<pos.size():
		if colors[i].a>.96:
			centers.append(pos[i])
			i+=33
		else: i+=1
	var ok=centers.size()==[4,4,5,3][d.profile.cab-140]
	for eye in [d.eye_point(),d.passenger(Vector2.ZERO,1.,true).eye]:
		for p in centers:
			var to=p.lerp(eye,.001)
			if shell.intersect_segment(eye,to) or seat.intersect_segment(eye,to):
				print("Covered instrument ",d.profile.cab," at ",p)
				ok=false
	check(ok,"%d visible gauges in the %d cab"%[centers.size(),d.profile.cab])
	return ok

func _case(key:int):
	var subject={design=key/10,faction=key%10,id=key,kind=9,vel=Vector2(.0,-3.),air=false,hp=40.,max_hp=40.,strikes=0}
	var unit=fleet.spawn(subject)
	root.add_child(unit)
	var p=unit.seat
	if p.is_empty(): return false
	var ok=true
	var slot=p.slot
	fleet.pose(unit,subject,self,.0,.0,60.)
	ok=ok and not unit.driver and unit.body.get_active_material(slot)==p.far_glass
	fleet.pose(unit,subject,self,.0,.0,8.)
	if not unit.driver: return false
	var d=unit.driver
	ok=ok and unit.body.get_active_material(slot)==p.near_glass and p.near_glass.shader==Fleet.CabGlass
	ok=ok and d.get_parent()==unit.body and d.body.get_instance_shader_parameter(&"sheltered")==1.
	for param in [&"passes",&"linkage",&"washer",&"pane_span",&"blade_fit",&"panes",&"wear_fields",&"creases",&"base"]:
		ok=ok and p.near_glass.get_shader_parameter(param)==p.far_glass.get_shader_parameter(param)
	var previous=d.eye_point()
	var turn=d.angle
	fleet.pose(unit,subject,self,.0,.0,33.)
	ok=ok and unit.driver==d and d.eye_point()==previous and d.angle==turn
	ok=_valid_mesh(Driver.Trim.cabin(p)) and ok
	if d.controls: ok=_valid_mesh(d.controls.mesh) and ok
	ok=_passenger(unit) and ok
	ok=_cluster(unit) and ok
	ok=_sweep(unit) and ok
	figures+=1
	unit.steer=.0
	unit.sway=Vector3.ZERO
	fleet.pose(unit,subject,self,.0,2.,48.)
	ok=ok and not unit.driver and not d.visible and unit.body.get_active_material(slot)==p.far_glass
	fleet.pose(unit,subject,self,.0,2.1,32.)
	ok=ok and not unit.driver
	fleet.pose(unit,subject,self,.0,2.1,3.)
	ok=ok and unit.driver!=d and unit.driver.face==d.face and unit.driver.size==d.size
	subject.hp=17.
	subject.strikes=2
	damage.apply(unit,subject)
	# Keep the subject alive through the background mesh swap, including
	# the last load. A freed test vehicle must not own a pending request.
	# The worker completes on wall time. Counting idle frames instead of
	# elapsed time can drop a valid client while its resource is still queued.
	var started=Time.get_ticks_msec()
	var frames=0
	while not unit.panels.skin and Time.get_ticks_msec()-started<15000:
		await process_frame
		frames+=1
	var mesh_ready=unit.panels.skin and unit.body.mesh==unit.panels.skin
	print("Cab %d mesh ready %s in %d ms, %d frames"%[key,mesh_ready,Time.get_ticks_msec()-started,frames])
	ok=ok and mesh_ready
	ok=ok and unit.driver and unit.body.get_active_material(slot)==p.near_glass
	damage.wreck(unit,subject)
	ok=ok and not unit.driver and unit.wrecked and not unit.lamps.visible
	unit.free()
	return ok

func exercise():
	for model in [9,13,14,15]:
		for faction in 4:
			var id=model*10+faction
			check(await _case(id),"cab %d through steering, pause, distance and loss"%id)
	check(geometry.size()==16 and figures==16,"eight cab interiors, eight handwheels and shared hand poses")
	check(cameras==288,"passenger camera lines and zoom in %d seat positions"%cameras)
	check(worst<.0002,"reach %.4f mm across %d poses"%[worst*1000.,tested])
	check(grip_error<.0047 and work>100000,"grip %.3f mm across %d glove samples"%[grip_error*1000.,work])
	print("END failures=",failures)
	quit(int(failures>0))
