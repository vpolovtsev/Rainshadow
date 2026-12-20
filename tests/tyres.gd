extends SceneTree
# [FICTIONAL] Sixteen wheeled designs on graded ground. Exercise the
# presentation scene, its picking surface and its moving ray instances.
const Fleet=preload("res://code/column.gd")
const Paint=preload("res://code/aftermath.gd")
const Pick=preload("res://code/sandbox_pick.gd")
const Rays=preload("res://code/rays/scene.gd")
const LAND=Vector2(7.11,-6.27)
var failures=0
var edit=Vector2.INF
var slope=Vector2(.052,-.083)
var count=0
var peak_stretch=.0
var sleep_frame=0
var peak_lift=.0
var drawings={}

func height(p:Vector2) -> float:
	var y=1.26+slope.dot(p-LAND)
	return y-.418*(1.-smoothstep(.89,1.55,p.distance_to(edit))) if edit.is_finite() else y

func check(ok:bool,message:String):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",message)

func _initialize(): call_deferred("run")

func _spawn(fleet,record):
	var unit=fleet.spawn(record)
	root.add_child(unit)
	unit.position=Vector3(LAND.x,height(LAND),LAND.y)
	unit.rotation.y=record.yaw
	unit.path=Vector2(record.id*.178,record.id*.163)
	unit.place(record,self,.012,6.)
	unit.steer=cos(record.id)*.38
	unit._rollers()
	return unit

func _ray(unit,i:int):
	var frame=unit.carriage.global_transform*unit._hub_transform(unit.hubs[i])
	var eye=frame*Vector3(4.,.195,.761)
	var aim=frame*Vector3(.44,.195,.761)
	var out={eye=eye,dir=eye.direction_to(aim),nearest=32.}
	var first=Pick._wheel(out,unit,unit.unit_id)
	if not first or out.get("tyre",-1)!=i or out.dish.is_finite(): return false
	var metal={eye=frame*Vector3(4.,.05,.01),dir=-frame.basis.x.normalized(),nearest=32.}
	if not Pick._wheel(metal,unit,unit.unit_id) or metal.tyre!=i or not metal.dish.is_finite(): return false
	var hit=frame.affine_inverse()*out.contact
	var near={eye=eye,dir=out.dir,nearest=.1}
	return hit.x>.22 and absf(hit.z-.761)<.001 and absf(hit.y-.195)<.001 and not Pick._wheel(near,unit,unit.unit_id)

func _strain(band):
	var top=.0
	for edge in band.links:
		if edge.w<.61: continue
		var d=band.centres[int(edge.x)].distance_to(band.centres[int(edge.y)])
		top=maxf(top,absf(d/edge.z-1.))
	return top

func _sample(fleet,damage,view,record):
	var id=record.id
	slope=Vector2(cos(id*.41),sin(id*.27))*.094
	var unit=_spawn(fleet,record)
	var hits=true
	for i in unit.hubs.size(): hits=hits and _ray(unit,i)
	if record.design in [13,14]:
		var mesh=unit.wheels.multimesh.mesh
		var pick=unit.band_mesh.get_meta(&"tyre_data")[0]
		var exact=pick==mesh.get_faces() and pick.size()>30000
		var finish=unit.wheels.material_override.get_shader_parameter(&"livery")
		var line=unit.hubs.size()
		for i in line:
			unit.chip_wheel(i,Vector3(.331,.061,.031),.162)
			exact=exact and unit.chips[i].w>.15
			if id==141:
				var tone=unit.wheel_tint(i)
				exact=exact and ((tone>.248 and tone<.482)==(i%4==1))
		check(exact and finish==id and line==(4 if record.design==13 else (8 if id==141 else 6)) and not drawings.has(mesh) and
			not drawings.has(unit.band_mesh) and not drawings.has(unit.casing),str(id)+" distinct wheel, casing, finish and exact indexed hit surface")
		drawings[mesh]=true
		drawings[unit.band_mesh]=true
		drawings[unit.casing]=true
	var index=posmod(id*7+2,unit.hubs.size())
	var hub=unit.hubs[index]
	var start=unit._hub_transform(hub)
	unit.scuff_tyre(index,1.79,.79)
	var first=unit.punctures[index]
	unit.place(record,self,.0,5.)
	var hold=unit.punctures[index]==first
	for t in 26: unit.place(record,self,1./30.,5.)
	var wheel=unit._hub_transform(hub)
	var only_one=unit.punctures.count(.0)==unit.hubs.size()-1
	var tyre=unit.punctures[index]
	check(hits and hold and only_one and first<tyre and is_equal_approx(tyre,.79) and
		absf(wheel.origin.y-start.origin.y+.227*tyre*hub.w)<.0002 and is_equal_approx(unit.tears[index],.79),
		str(id)+" exact pick, occlusion, single moving bruise and pressure")
	var axle=unit.carriage.global_transform*wheel
	var whole=unit.body.global_transform
	damage.wreck(unit,record)
	unit.rest_on(self)
	var movement=unit.tyres
	var ring=movement.hoop
	var band=movement.strip
	var quiet=unit.body.global_transform.is_equal_approx(whole)
	quiet=quiet and unit.wheels.multimesh.mesh==unit.casing and movement.multimesh.mesh==unit.band_mesh
	var axis=movement.global_transform*movement.poses[index]
	var open=movement.split
	quiet=quiet and axis.is_equal_approx(axle) and movement.wheel==index and index!=open
	quiet=quiet and is_equal_approx(unit.hubs[open].x,hub.x) and movement.ready_pose
	var state=movement.profile.get_pixel(index,movement.profile.get_height()-1)
	var up=axle.basis.orthonormalized().transposed()*unit.carriage.global_basis.y
	quiet=quiet and is_equal_approx(state.b,tyre) and is_equal_approx(state.a,unit.tears[index])
	quiet=quiet and Vector2(state.r,state.g).is_equal_approx(Vector2(up.y,up.z))
	var initial=movement.centerline.duplicate()
	unit.fall(.0)
	quiet=quiet and movement.stamp==.0 and initial==movement.centerline
	var pose=unit.carriage.global_transform
	var start_pose=movement.centerline.duplicate()
	view.instances.clear()
	view._eye=unit.position
	view._rigid(unit)
	var proxy=false
	var near=movement.chords(false)
	var far=movement.chords(true)
	var n=0
	for item in view.instances:
		if item.key==view._tread_key: n+=1
	proxy=n==near.size() and n==16*unit.hubs.size() and n==2*far.size()
	var origin_y=ring.centre.y
	var lift=.0
	var ok=true
	var roll=.0
	var stretch=.0
	var opening=.0
	for t in 130:
		unit.fall(1./30.)
		if t==8:
			var snap=movement.centerline.duplicate()
			unit.fall(.0)
			quiet=quiet and movement.centerline==snap and snap!=initial
			proxy=proxy and near!=movement.chords(false)
		if t==28: roll=ring.centre.distance_to(movement.poses[index].origin)
		stretch=maxf(stretch,_strain(band))
		opening=maxf(opening,band._centre(0).distance_to(band._centre(16)))
		lift=maxf(lift,ring.centre.y-origin_y)
		if t%3==0:
			for j in movement.centerline.size():
				ok=ok and movement.centerline[j].is_finite() and movement.frame_x[j].cross(movement.frame_y[j]).length_squared()>.0001
		if movement.settled: break
	peak_stretch=maxf(peak_stretch,stretch)
	peak_lift=maxf(peak_lift,lift)
	sleep_frame=maxi(sleep_frame,ring.tick)
	var gap=ring._contacts()
	var bent=opening>hub.w*.69 and band._centre(0).distance_to(band._centre(16))>hub.w*.314
	var still=movement.settled and ring.rested and band.rested and ring.taps>0 and absf(gap-.006)<.001
	var end=movement.centerline.duplicate()
	unit.fall(9.)
	quiet=quiet and movement.centerline==end and pose!=unit.carriage.global_transform
	check(ok and quiet and proxy and still and bent and stretch<.149 and lift>.054 and roll>.5,
		"%d hold %s, proxy %s, rest %s, opened %s, lift %.2f, roll %.2f, peak strain %.3f"%[id,quiet,proxy,still,bent,lift,roll,stretch])
	var before=movement.to_global(ring.centre)
	edit=Vector2(before.x,before.z)
	unit.rest_on(self)
	var lower=movement.to_global(ring.centre)
	var resettled=lower.y<before.y-.37 and absf(before.x-lower.x)<.001
	edit=Vector2.INF
	unit.rest_on(self)
	resettled=resettled and movement.to_global(ring.centre).distance_to(before)<.0001
	unit.replay(self)
	var rewound=movement.stamp==.0 and movement.centerline==start_pose
	unit.fall(9.)
	check(resettled and rewound and end==movement.centerline and unit.scatter.finished,
		"%d local second cut %s, rewind %s, quiet and live agree %s"%[id,resettled,rewound,end==movement.centerline])
	count+=1
	unit.free()

# Sample the underside, cut edges and both shoulders in the local
# bounds of the final rigid panels. Torn fabric has no solid box.
func _interference(unit):
	var motion=unit.tyres
	var counts=Vector2i.ZERO
	for item in unit.scatter.pieces:
		if item.soft or item.torn: continue
		var inv=item.node.transform.affine_inverse()
		var box=item.node.mesh.get_aabb().grow(.036)
		for i in [motion.wheel,motion.split]:
			for j in 33:
				var k=i*33+j
				for side in [-.43,.0,.43]:
					var p=motion.centerline[k]+motion.frame_x[k]*side
					for lower in [.064,-.107,-.294]:
						if box.has_point(inv*(p+motion.frame_y[k]*lower)):
							if i==motion.wheel: counts.x+=1
							else: counts.y+=1
	return counts

func _clearances(fleet,paint):
	var failures_here=Vector2i.ZERO
	var count_here=0
	for role in [9,13,14,15]:
		for house in 4:
			for sample in 12:
				var id=sample*16+house+role*113
				var record={id=id,design=role,kind=9,faction=house,air=false,hp=17.,max_hp=40.,
					strikes=2,yaw=.35*id,vel=Vector2.ZERO}
				slope=Vector2(cos(id*.41),sin(id*.27))*(.08 if sample%2 else 0.)
				var unit=_spawn(fleet,record)
				unit.last_tyre=posmod(sample,unit.hubs.size())
				unit.velocity=Vector2(unit.basis.z.x,unit.basis.z.z)*[-8.,0.,.0,4.][sample%4]
				paint.wreck(unit,record)
				unit.rest_on(self)
				unit.fall(9.)
				var overlap=_interference(unit)
				if overlap!=Vector2i.ZERO: print("Panel overlap ",id," ",overlap)
				failures_here+=overlap
				count_here+=1
				unit.free()
	check(count_here==192 and failures_here==Vector2i.ZERO,"Separate rigid panels and rubber across 192 releases")

# A stale cache can draw a convincing reflection of the wrong vehicle.
# Compare the baked geometry to every current surface, including folds.
func _metal():
	var metal=Fleet.Metal
	var keys=["sheet130","sheet131","sheet132","sheet133","rim130","rim131","rim132","rim133",
		"sheet90","sheet91","sheet92","sheet93","sheet140","sheet141","sheet142","sheet143","rim","rim140","rim141","rim142","rim143"]
	for family in [2,3,9,13,14,15]:
		for i in 4: keys.append("body%d"%(family*10+i))
	var checked=0
	var points=0
	for key in keys:
		var mesh=metal.load_part(key)
		for part in metal.parts(mesh):
			var streams=part.get_meta(&"ray_surfaces")
			for i in part.get_surface_count():
				var data=part.surface_get_arrays(i)
				var v=data[Mesh.ARRAY_VERTEX]
				var idx=data[Mesh.ARRAY_INDEX]
				if not idx: idx=PackedInt32Array(range(v.size()))
				if v!=streams[i][0] or idx!=streams[i][1]:
					check(false,"Stale stream "+key+" "+str(i))
					continue
				checked+=1
				points+=v.size()
	check(checked>=400 and points>700000,"All %d rigid ray surfaces share the exact %d render points"%[checked,points])

func _tread_proxy():
	var scene=Rays.new()
	scene._tread_surface()
	scene._tread_surface()
	var item=scene.additions[0]
	var v=item.vertices
	var index=item.indices
	var ok=scene.additions.size()==1 and scene.instances.is_empty()
	ok=ok and v.size()==8 and index.size()==36 and scene._tread_key==item.key
	var faces={}
	for i in range(0,index.size(),3):
		var a=v[index[i]]
		var b=v[index[i+1]]
		var c=v[index[i+2]]
		var normal=(c-a).cross(b-a)
		faces[normal]=faces.get(normal,0)+1
		ok=ok and normal.length_squared()==1. and a.dot(normal)==.5
	for num in faces.values(): ok=ok and num==2
	for corner in v: ok=ok and corner.abs()==Vector3.ONE*.5
	check(ok and faces.size()==6,"One closed, outward facing unit cube for all loose treads")

func run():
	_metal()
	_tread_proxy()
	var fleet=Fleet.new()
	var damage=Paint.new()
	var view=Rays.new()
	for family in [2,3,9,13,14,15]:
		for house in 4:
			var id=family*10+house
			var record={id=id,design=family,kind=mini(family,9),faction=house,air=false,hp=17.,max_hp=40.,
				strikes=3,yaw=.32*id,vel=Vector2.from_angle(id)*3.2}
			if family==2 or family==3:
				var unit=_spawn(fleet,record)
				unit.scuff_tyre(0,.0,.6)
				damage.wreck(unit,record)
				unit.rest_on(self)
				unit.fall(6.)
				check(unit.belts and unit.tyres==null and unit.punctures.is_empty(),"Belt carriage "+str(id))
				unit.free()
			else: _sample(fleet,damage,view,record)
	check(count==16 and view._mobile.is_empty(),"All wheeled designs, no stale ray nodes")
	_clearances(fleet,damage)
	damage.close()
	print("Last tick ",sleep_frame," peak tire lift ",peak_lift," m, peak edge stretch ",peak_stretch)
	print("END failures=",failures)
	quit(1 if failures else 0)
