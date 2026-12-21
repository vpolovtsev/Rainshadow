extends RefCounted
# [FICTIONAL] Detached sections keep their material coordinates, motion
# and scale. The new body rotates about its own centre after release.
const Body=preload("res://code/flight/impact_body.gd")
const Rotor=preload("res://code/flight/rotor.gd")
signal knock(where:Vector3,slide:Vector2,size:float,velocity:float)
var parts=[]
var broken_blades=0
var detached=0
var tail_body
var finished=false


func panel(air,split,parent,i:int,rng):
	var node=split.release(air,i)
	var item=Body.new().fit(split.probes(i))
	item.barriers=parent.barriers
	var pin=split.joints[i-1]
	var centre=node.to_global(item.centre)
	var edge=node.to_global(pin)
	var outward=edge.direction_to(centre)
	var scatter=clampf(parent.speed.length()*.132,.158,5.1)
	var slide=parent.velocity_at(centre)*.83+outward*rng.randf_range(.187,.91)*scatter
	var twist=outward.cross(Vector3.UP)*rng.randf_range(-2.4,2.4)
	twist+=parent.spin*rng.randf_range(.8,1.1)
	slide.y=clampf(slide.y,-3.76,4.12)+scatter*.654
	item.place(node.global_transform,slide,twist)
	item.damping=rng.randf_range(.327,.528)
	item.restitution=.263
	item.clearance=.018
	if i==3: tail_body=item
	parts.append({node=node,body=item,size=1.12 if i==3 else .711})
	detached+=1
	finished=false


func blade(air,rotor,index:int,parent,omega:float,rng):
	# A full span started as twenty profile intervals. Split on an actual
	# station and close both section ends. The remainder stays on the hub.
	var station=rng.randi_range(4,11)
	var outer=rotor.reach(index)
	var node=rotor.break_tip(index,station)
	if not node: return
	air.add_child(node)
	node.top_level=true
	node.global_transform=rotor.global_transform
	var inner=rotor.reach(index)
	var along=rotor.axis_of(index)
	var half=Rotor.SPAN[rotor.side][int(rotor.aft)]*.452
	var across=Vector3(-along.z,.0,along.x)*half
	var points=PackedVector3Array()
	for reach in [inner,outer]:
		for s in [-1.,1.]:
			points.append(along*reach+across*s)
	var item=Body.new().fit(points)
	item.barriers=parent.barriers
	var centre=node.to_global(item.centre)
	var outward=rotor.global_basis*along
	var axis=rotor.global_basis.y
	var tangential=axis.cross(outward)
	var impulse=minf(absf(omega)*(.5*(outer+inner)),64.)
	var strike=clampf(-outward.y,.0,1.)
	var v=(parent.velocity_at(centre)*.422+
		tangential*impulse*rng.randf_range(.126,.416)+outward*minf(6.34,impulse*.17))
	v.y=clampf(v.y*(.747-.418*strike)+rng.randf_range(.36,2.416),-1.8,6.713)
	var twist=parent.spin+axis*minf(omega*.29,11.92)+tangential*rng.randf_range(-4.,4.)
	item.place(node.global_transform,v,twist)
	item.restitution=.334
	item.damping=1.264
	item.clearance=half*.17+.029
	parts.append({node=node,body=item,size=.28 if rotor.aft else .426})
	air.set_meta(&"changed_geometry",true)
	broken_blades+=1
	finished=false


func step(field,silent:bool):
	if finished: return
	finished=true
	for piece in parts:
		var b=piece.body
		if b.sleeping: continue
		b.step(field)
		finished=finished and b.sleeping
		if not silent and b.contact_speed>1.927 and b.contacts<4:
			knock.emit(b.touch,b.tangent,piece.size,b.contact_speed)
		piece.node.global_transform=b.frame()


func settle_near(field,at:Vector2,radius:float):
	for piece in parts:
		var b=piece.body
		if not b.sleeping: continue
		if at.distance_squared_to(Vector2(b.point.x,b.point.z))>(radius*1.54+b.distance)**2: continue
		b.refit(field)
		if not b.sleeping: finished=false
		piece.node.global_transform=b.frame()


func settle(field):
	for piece in parts:
		if piece.body.sleeping:
			piece.body.refit(field)
			if not piece.body.sleeping: finished=false
			piece.node.global_transform=piece.body.frame()
