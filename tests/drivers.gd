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
	return palm_surface(d,i,glove_cache)

static func palm_surface(d,i,cache:Dictionary):
	var key=d.profile.faction*2+i
	if cache.has(key): return cache[key]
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
	cache[key]=sample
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
	var ok=centers.size()==[4,4,5,3][d.profile.cab%10]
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

# [FICTIONAL] Exercise both turns and a second wrap. The palms meet
# the grab rails fixed to the upper section. Probe the skinned hands
# against the cylinder, including the recovery from a firing cue.
func _grip_clearance(d,i):
	var slot=d.bones[&"LHand" if i==0 else &"RHand"]
	var hand=d.person.transform*d.rig.get_bone_global_pose(slot)
	var gap=INF
	var inside=0
	for v in _glove(d,i):
		var q=hand*v-d.grips[i]
		var edge=Vector2(Vector2(q.x,q.z).length(),maxf(.0,absf(q.y)-.081)).length()-.019
		gap=minf(gap,edge)
		if absf(edge)<.006: inside+=1
	return Vector2(gap,inside)

func _lookout(side:int):
	var key=130+side
	var subject={design=13,faction=side,id=key,kind=9,vel=Vector2(.0,-3.),air=false,hp=40.,max_hp=40.,strikes=0}
	var unit=fleet.spawn(subject)
	root.add_child(unit)
	fleet.pose(unit,subject,self,.0,.0,96.)
	var ok=not unit.lookout
	fleet.pose(unit,subject,self,.0,.021,9.)
	if key==131:
		check(ok and not unit.lookout and unit.driver,"Remote observation with a seated driver")
		unit.free()
		return
	var d=unit.lookout
	if not d:
		check(false,"Missing observer %d"%key)
		unit.free()
		return
	var rig=unit.mount
	ok=ok and d.get_parent()==rig.upper and d.face!=unit.driver.face
	var hip=d.bones[&"Chest"]
	var previous=d.head_frame
	var low=Vector3(1.,1.,1.)
	var high=-low
	var peak=.0
	var far=.0
	var tip=.0
	var gaps=Vector2.ZERO
	var samples=Vector2(1.e8,1.e8)
	var flash=[]
	rig.activate(func(at,axis):flash.append([at,axis]))
	for j in 957:
		var t=(j+2)*1./60.
		unit.sway=Vector3(sin(t*6.23)*.054,.0,.079*cos(t*4.013))
		rig.simulate(1./60.,subject)
		d.advance(unit,t,9.)
		peak=maxf(peak,previous.angle_to(d.head_frame))
		previous=d.head_frame
		var p=d.eye_point()
		low=low.min(p)
		high=high.max(p)
		far=maxf(far,d.misses[d.misses.max_axis_index()])
		var chest=d.person.transform*d.rig.get_bone_global_pose(hip)
		tip=maxf(tip,absf(chest.origin.x))
		ok=ok and p.is_finite() and d.head_frame.is_normalized()
		if j%142==0:
			for i in 2:
				var probe=_grip_clearance(d,i)
				gaps[i]=maxf(gaps[i],absf(probe.x))
				samples[i]=minf(samples[i],probe.y)
	print("Crew ",key," eyes ",low," to ",high," torso ",tip," turn ",peak," reach ",far," touch ",gaps," samples ",samples)
	check(ok and low.y>.64 and high.y<1.14 and (high-low).x>.106 and tip<.094 and peak<.153 and flash.size()==12,"Sight line and steady return through both turns %d"%key)
	check(far<.0002 and maxf(gaps.x,gaps.y)<.0047 and minf(samples.x,samples.y)>=20,"Both gloves in contact %d"%key)
	var start=d.eye_point()
	d.advance(unit,d.previous_clock,.0)
	ok=d.eye_point()==start
	fleet.pose(unit,subject,self,.0,16.,62.)
	ok=ok and not unit.driver and unit.lookout==d
	fleet.pose(unit,subject,self,.0,16.1,91.)
	ok=ok and not unit.lookout and not d.visible
	fleet.pose(unit,subject,self,.0,16.2,7.)
	ok=ok and unit.lookout and d!=unit.lookout and d.face==unit.lookout.face
	unit.retire()
	check(ok and not unit.lookout and not unit.driver,"Observer pause, gates, recovery and removal %d"%key)
	unit.free()

func exercise():
	for model in [9,13,14,15]:
		for faction in 4:
			var id=model*10+faction
			check(await _case(id),"cab %d through steering, pause, distance and loss"%id)
	check(geometry.size()==24 and figures==16,"sixteen drivers across twelve cab interiors and twelve handwheels")
	check(cameras==288,"passenger camera lines and zoom in %d seat positions"%cameras)
	check(worst<.0002,"reach %.4f mm across %d poses"%[worst*1000.,tested])
	check(grip_error<.0047 and work>100000,"grip %.3f mm across %d glove samples"%[grip_error*1000.,work])
	for side in 4: _lookout(side)
	print("END failures=",failures)
	quit(int(failures>0))
