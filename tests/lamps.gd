extends SceneTree
# [FICTIONAL] Cab wiring, individual damage, projected light selection,
# pause, visibility and braking on the actual 16 road vehicle profiles.
const Fleet=preload("res://code/column.gd")
const Pools=preload("res://code/column/road_light.gd")
const Lens=preload("res://code/column/lenses.gd")
var fleet=Fleet.new()
var lights=Pools.new()
var rigs=[]
var errors=0
var lenses=0
var types={}
var posed=0

func _initialize(): call_deferred("exercise")
func check(ok,what):
	if not ok: errors+=1
	print("PASS " if ok else "FAIL ",what)

func _test_mesh(mesh):
	var a=mesh.surface_get_arrays(0)
	var p=a[Mesh.ARRAY_VERTEX]
	var normals=a[Mesh.ARRAY_NORMAL]
	var uv=a[Mesh.ARRAY_TEX_UV2]
	var index=a[Mesh.ARRAY_INDEX]
	var max_err=.0
	for i in range(0,index.size(),3):
		var a0=index[i]
		var b=index[i+1]
		var c=index[i+2]
		if uv[a0]!=uv[b] or uv[a0]!=uv[c]: return false
		var area=(p[b]-p[a0]).cross(p[c]-p[a0])
		if not area.is_finite() or area.length_squared()<.0000000000000001: return false
		var n=normals[a0]+normals[b]+normals[c]
		max_err=maxf(max_err,n.normalized().dot(area.normalized()))
	posed+=index.size()/3
	return max_err<.0001

func _roster():
	var ok=true
	for design in [9,13,14,15]:
		for side in 4:
			var number=design*10+side
			var ride=fleet.spawn({design=design,faction=side,id=number})
			root.add_child(ride)
			var r=ride.lamps
			if not r or r.get_parent()!=ride.body: return false
			var plan=Lens.library[r.style]
			lenses+=plan.lamps
			if types.has(r.style):
				ok=ok and types[r.style]==r.mesh
			else:
				types[r.style]=r.mesh
				var correct=_test_mesh(r.mesh)
				if not correct: print("Check mesh ",r.style)
				ok=ok and correct
			for index in 2:
				for end in [r.front,r.rear]:
					var p=end[index]
					ok=ok and signf(p.x)==(-1. if index==0 else 1.) and p.y>.74
			if design==13: ok=ok and r.style==number
			if number==90: ok=ok and absf(r.front[0].x+r.front[1].x)>.044
			ride.position=Vector3(-2.+side,0.,-13.-rigs.size()*3.)
			rigs.append(ride)
	for key in [20,21,22,23,30,31,32,33]:
		ok=ok and Lens.catalogue(key,key)==null
	return ok and rigs.size()==16 and types.size()==14 and lenses>=180

func _pick(quality:int,power=1.):
	for vehicle in rigs:
		lights._candidate(vehicle.lamps,Vector3.ZERO,Vector3.FORWARD,.77,Pools.REACH[quality],power)
	lights._assign(power,quality)

func _pool():
	var ok=true
	for q in [0,1,2,0,2]:
		_pick(q)
		ok=ok and lights.active==q+1 and lights.claims.size()==lights.active
		for vehicle in rigs.slice(0,q+1):
			var glass=vehicle.lamps
			var slot=lights.claims.get(glass.get_instance_id())
			if not slot: return false
			for i in 2:
				var beam=slot.heads[i]
				ok=ok and beam.global_position.distance_to(glass.to_global(glass.front[i]))<.00001
				ok=ok and beam.shadow_enabled and beam.light_projector and beam.is_visible_in_tree()
				ok=ok and beam.global_basis.z.y>.09 and beam.light_energy>1.
				ok=ok and slot.tails[i].visible
	_pick(2,.0)
	for slot in lights.slots:
		for light in slot.heads+slot.tails: ok=ok and not light.is_visible_in_tree()
	ok=ok and not lights.active and lights.claims.is_empty()
	var braking=rigs[4].lamps
	braking.signals.x=1.
	_pick(0,.0)
	var priority=lights.claims.get(braking.get_instance_id())
	if not priority: return false
	ok=ok and lights.active==1 and priority.tails[0].is_visible_in_tree() and not priority.heads[0].is_visible_in_tree()
	braking.signals.x=.0
	var subject=rigs[0]
	var id=subject.lamps.get_instance_id()
	subject.body.rotation=Vector3(.04,.06,.09)
	subject.body.position=Vector3(-.027,.044,.03)
	_pick(2)
	for i in 2:
		var beam=lights.claims[id].heads[i]
		ok=ok and beam.global_position.distance_to(subject.body.to_global(subject.lamps.front[i]))<.00001
	subject.hide()
	_pick(2)
	ok=ok and not lights.claims.has(id) and lights.active==3
	subject.show()
	subject.position=Vector3(0.,0.,22.)
	_pick(2)
	ok=ok and not lights.claims.has(id)
	subject.position=Vector3(0.,0.,-11.)
	_pick(2)
	ok=ok and lights.claims.has(id)
	subject.lamps.retire()
	_pick(1)
	ok=ok and not lights.claims.has(id) and not subject.lamps.visible
	for vehicle in rigs: vehicle.hide()
	_pick(2)
	for pair in lights.slots: ok=ok and not pair.holder.visible
	for vehicle in rigs: vehicle.show()
	return ok and not lights.active and lights.slots.size()==3

func _wear():
	# One corner at a time. No channel on the far side should change.
	for i in range(1,rigs.size()):
		var ride=rigs[i]
		var set_of_lamps=ride.lamps
		var lamp=i%4
		var point=set_of_lamps.front[lamp] if lamp<2 else set_of_lamps.rear[lamp-2]
		ride.body.set_instance_shader_parameter(&"loss",.38)
		ride.body.set_instance_shader_parameter(&"strike0",Vector4(point.x,point.y,point.z,.471))
		set_of_lamps.wear(ride.body)
		for k in 4:
			if not is_equal_approx(set_of_lamps.intact[k],.0 if k==lamp else 1.): return false
		ride.body.set_instance_shader_parameter(&"loss",.991)
		set_of_lamps.wear(ride.body)
		if not set_of_lamps.intact.is_zero_approx(): return false
		ride.body.set_instance_shader_parameter(&"strike0",Vector4.ZERO)
		ride.body.set_instance_shader_parameter(&"loss",.0)
		set_of_lamps.wear(ride.body)
		if set_of_lamps.intact!=Vector4.ONE: return false
	return true

func _drive():
	var menu=preload("res://code/studies.gd")
	for fps in [24,30,60,144]:
		var lamps=rigs[[24,30,60,144].find(fps)+6].lamps
		var dt=1./fps
		lamps.advance(.0,4.,.0,true)
		var seconds=Vector3.ZERO
		for i in range(1,ceili(7.24*fps)):
			var pace=menu._lamp_pace(i*dt,4.)
			lamps.advance(dt,pace,.0,false)
			if lamps.signals.x>.9: seconds.x+=dt
			if lamps.signals.y>.9: seconds.y+=dt
			if absf(pace)<.01: seconds.z+=dt
		if seconds.x<1.7 or seconds.y<.78 or seconds.z<.9: return false
		if lamps.signals!=Vector4.ZERO: return false
	return true

func _motion():
	for fps in [24,30,60,144]:
		var dt=1./fps
		var lamps=rigs[[24,30,60,144].find(fps)+1].lamps
		lamps.advance(.0,7.,.0,true)
		for i in fps: lamps.advance(dt,7.,.012,false)
		if lamps.signals!=Vector4.ZERO: return false
		var flashes=0
		var was=false
		for i in 2*fps:
			lamps.advance(dt,7.,.346,false)
			if lamps.signals.w!=.0: return false
			if lamps.signals.z>.5 and not was: flashes+=1
			was=lamps.signals.z>.5
		if flashes!=3: return false
		var held=lamps.signals
		for i in fps: lamps.advance(.0,.0,-.34,false)
		if lamps.signals!=held: return false
		for i in fps: lamps.advance(dt,7.*(1.-(i+1)*dt),.0,false)
		if lamps.signals.x<.97 or lamps.signals.y+lamps.signals.z+lamps.signals.w!=.0: return false
		for i in 2*fps: lamps.advance(dt,.0,.0,false)
		if lamps.signals!=Vector4.ZERO: return false
		for i in fps: lamps.advance(dt,-1.36,.0,false)
		if lamps.signals.y<.99: return false
	return true

func exercise():
	root.add_child(lights)
	check(_roster(),"%d unique meshes, %d lens locations and %d triangles on 16 carriers"%[types.size(),lenses,posed])
	check(_pool(),"pool budget, sprung beams, shadow maps, daylight, hiding and retirement")
	check(_wear(),"each broken corner independent, heavy damage and clearing")
	check(_drive(),"F4 lighting circuit has full stops, reverse, free running and clean release")
	check(_motion(),"braking, reverse, turn pulse, release and paused lamps at four frame cadences")
	check(Pools.brightness(1.,.08)==.0 and Pools.brightness(1.,.91)>.3 and Pools.brightness(.0,.91)==1.,"daylight, rain and night dimmer")
	for r in rigs: r.free()
	lights.free()
	print("END failures=",errors)
	quit(1 if errors else 0)
