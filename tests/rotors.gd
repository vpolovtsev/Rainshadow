extends SceneTree
# [FICTIONAL] Cold start / landing registration, solid skins and phase.
const Stage=preload("res://code/flight.gd")
const Rotor=Stage.Rotor
const Lift=Stage.Lift
var artist=Stage.new()
var failures=0
var samples=0

func _initialize(): exercise.call_deferred()

func expect(ok:bool,what:String):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",what)


func _integrity(blades):
	var k=blades.side
	var f=int(blades.aft)
	var data=blades.mesh.surface_get_arrays(0)
	var cloud=data[Mesh.ARRAY_VERTEX]
	var coord=data[Mesh.ARRAY_TEX_UV]
	var profile=data[Mesh.ARRAY_TEX_UV2]
	var faces=data[Mesh.ARRAY_INDEX]
	var boundary={}
	var angles={}
	var smallest=INF
	for i in range(0,faces.size(),3):
		var a=cloud[faces[i]]
		var b=cloud[faces[i+1]]
		var c=cloud[faces[i+2]]
		smallest=minf(smallest,(b-a).cross(c-a).length())
		for j in 3:
			var x=faces[i+j]
			var y=faces[i+(j+1)%3]
			var pair=Vector2i(mini(x,y),maxi(x,y))
			boundary[pair]=boundary.get(pair,0)+(1 if y>x else -1)
	for i in cloud.size():
		var theta=profile[i].x
		var radius=cloud[i].dot(Vector3(cos(theta),.0,sin(theta)))
		if absf(radius-coord[i].x*Rotor.SIZE[k][f])>.001: return false
		if not angles.has(theta): angles[theta]=Vector2(INF,-INF)
		var span=angles[theta]
		angles[theta]=Vector2(minf(radius,span.x),maxf(radius,span.y))
	for theta in angles:
		var span=angles[theta]
		if absf(span.x-Rotor.MOUNT[k][f])>.002 or absf(span.y-Rotor.SIZE[k][f])>.002: return false
	for e in boundary.values():
		if e!=0: return false
	return angles.size()==Rotor.COUNT[k][f] and smallest>1.e-8 and blades.shadow.mesh==blades.mesh


func _lowest(craft):
	# Extract the actual low outline. Keep tyre-to-tail coverage while
	# skipping redundant fasteners at almost the same location.
	var bins={}
	var cabin=false
	var cards=false
	var fittings=false
	for j in craft.deck.mesh.get_surface_count():
		var mat=craft.deck.get_surface_override_material(j)
		if not mat: continue
		cards=cards or mat.shader==Stage.INSTRUMENTS and mat.get_shader_parameter("consoles") is Texture2D
		cabin=cabin or mat.shader==Stage.CASTINGS and mat.get_shader_parameter("enclosed")==1.
		fittings=fittings or mat.shader==Stage.ENAMEL
		var data=craft.deck.mesh.surface_get_arrays(j)
		for v in data[Mesh.ARRAY_VERTEX]:
			if v.y>-.31: continue
			var key=Vector2i(roundi(v.x*4.),roundi(v.z*4.))
			if not bins.has(key) or bins[key].y>v.y: bins[key]=v
	expect(cabin and cards and fittings,"Cabin, instrument and paint shaders on the actual hull")
	return PackedVector3Array(bins.values())


func _one(style:int):
	var actor={kind=8,id=733+style*4,faction=style,vel=Vector2.ZERO}
	var craft=artist.spawn(actor)
	root.add_child(craft)
	var book=Lift.new()
	craft.rehearsal=book
	var pad=Vector2(21.72,16.53)
	book.park(style,pad,craft.phase)
	var tag="Airframe %d  "%style
	expect(_integrity(craft.main) and _integrity(craft.tail),tag+"closed shells reach both hubs and tips")
	var foot=_lowest(craft)
	var steady=true
	var spinning=true
	var minimum=INF
	var max_gap=.0
	var max_rate=.0
	var max_error=.0
	var peak=.0
	var last=pad
	var trace=[]
	for hz in [30,90]:
		craft.initialized=false
		var prior=Vector2.ZERO
		for step in range(int(hz*Lift.LENGTH)+1):
			var dt=1./hz
			var time=step*dt
			var y=book.sample(time,actor,.683)
			craft.position=Vector3(actor.pos.x,y,actor.pos.y)
			craft.rotation.y=actor.yaw
			artist.pose(craft,actor,null,dt if step else 0.,time,88.)
			samples+=1
			var mark=craft.phase
			if hz==30: trace.append(mark)
			elif step%3==0: max_error=maxf(max_error,trace[step/3].distance_to(mark))
			if step:
				var change=absf(angle_difference(prior.x,mark.x))
				max_rate=maxf(max_rate,change/dt)
				spinning=spinning and change<PI*.93 and craft.main.arc>=.0 and craft.main.arc<1.34
				var d=actor.pos.distance_to(last)
				steady=steady and d<19.*dt
			peak=maxf(peak,y)
			if book.rise<3.:
				var base=INF
				for v in foot:
					base=minf(base,(craft.body.transform*v).y+y)
				minimum=minf(minimum,base)
				if book.rise<.0001: max_gap=maxf(max_gap,base)
			if time<1.2 or time>45.3:
				steady=steady and craft.main.arc<.0001 and craft.spool==.0 and craft.main.flex.x<-.02
			if time>9. and time<32.: spinning=spinning and craft.main.flex.x>.02 and craft.spool>.97
			if step%171==0:
				var pose=[craft.phase,craft.main.arc,craft.main.flex,craft.body.transform,craft.tail.transform,craft.crown.transform]
				artist.pose(craft,actor,null,.0,time,88.)
				steady=steady and pose==[craft.phase,craft.main.arc,craft.main.flex,craft.body.transform,craft.tail.transform,craft.crown.transform]
			prior=mark
			last=actor.pos
		steady=steady and pad.distance_to(actor.pos)<.001
	expect(steady and peak>24.,tag+"freeze, continuous route, parked weight and shutdown")
	expect(spinning and max_rate>10. and max_error<.001,tag+"phase at 30 and 90 Hz (delta %.5f)"%max_error)
	expect(minimum>-.029 and max_gap<.009 and foot.size()>23,tag+"contact from mesh min %.3f max gap %.3f"%[minimum,max_gap])
	craft.free()


func exercise():
	for i in 4: _one(i)
	Stage.Hangar.close()
	await process_frame
	print("END failures=",failures," poses=",samples)
	quit(1 if failures else 0)
