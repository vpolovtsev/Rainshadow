extends SceneTree
# [FICTIONAL] Physical continuity of a lost aircraft. Use the imported
# meshes against a tilted field and a lower, newly marked landing point.
const Stage=preload("res://code/flight.gd")
const Wear=preload("res://code/aftermath.gd")
const Drop=preload("res://code/sim/drop.gd")
const Match=preload("res://code/match.gd")
const Book=preload("res://code/book.gd")
var artist=Stage.new()
var wear=Wear.new()
var failures=0
var samples=0
var dent=Vector2.ZERO
var depth=.0
var ticks=0
var fractures=0
var dropped=0
var wing_losses=0
var maximum=.0
var signatures={}

func _initialize(): exercise.call_deferred()


func height(p:Vector2):
	return .051*p.x+.012*p.y+.23*sin(p.y*.627)-depth*(1.-smoothstep(.0,3.14,p.distance_to(dent)))


func expect(ok:bool,what:String):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",what)


func _event(point,slide,axis,force):
	ticks+=1
	if not (point.is_finite() and slide.is_finite() and axis.y>.41 and force>.0): ticks=-999


func _run(k:int,style:int,rate:int,variation:int,low:bool=false):
	var id=201+style+100*k
	var vel=Vector2(-3.641,-18.3) if k==8 else Vector2(6.32,-39.21)
	var p=Vector2(-8.2,14.36)
	var air={id=id,kind=k,design=k,faction=style,pos=p,air=true,yaw=.153,vel=vel,
		pace=vel.length(),hp=.0,max_hp=100.,strikes=4}
	if low: air.vel=Vector2.ZERO
	var arc=Drop.new().launch(air,310.,1.82 if low else -1.,variation)
	var craft=artist.spawn(air)
	root.add_child(craft)
	depth=.0
	dent=arc.stop
	craft.position=Vector3(p.x,height(p)+arc.height,p.y)
	craft.rotation.y=air.yaw
	artist.pose(craft,air,self,.0,1.08,11.)
	craft.body.rotation.z+=.12 if not low else .0
	if low:
		craft.spool=.0
		craft.body.transform=Transform3D.IDENTITY
	var before=craft.body.global_transform
	var lost=artist.release(craft,air,self,wear,arc,false,true)
	lost.struck.connect(_event)
	ticks=0
	var initial=craft.body.global_transform
	lost.advance(.0)
	var ok=before.is_equal_approx(initial) and not lost.contact and lost.frame==0
	var at=initial.origin
	var largest=.0
	# Descent, a secondary separation on landing and the last fragment
	# all run on their own clocks. Do not cut the last roll short.
	for i in rate*18:
		if float(i+1)/rate>=arc.duration-1.e-6: depth=.44
		lost.advance(1./rate)
		samples+=1
		var current=craft.body.global_transform
		if not current.is_finite(): ok=false
		var delta=at.distance_to(current.origin)
		largest=maxf(largest,delta)
		at=current.origin
		if lost.finished: break
	var count=lost.scatter.parts.size()
	if not lost.finished or (low and count):
		print("Settle ",lost.body.point," motion ",lost.body.speed," spin ",lost.body.spin," phase ",lost.body.age," force ",lost.force," on ",lost.body.on_ground)
		for obj in lost.scatter.parts: print("    loose ",obj.body.age," speed ",obj.body.speed," spin ",obj.body.spin," on ",obj.body.on_ground)
	var bound=absf(lost.body.floor_offset(self))
	for piece in lost.scatter.parts:
		bound=maxf(bound,absf(piece.body.floor_offset(self)))
		ok=ok and piece.node.global_transform.is_finite() and piece.body.sleeping
	ok=ok and bound<.002 and lost.finished and ticks==1 and lost.contact==4*arc.steps
	var output=craft.global_transform
	var identity=lost.split.mask
	print("flight ",k,"/",style," @",rate," / v",variation," t",lost.frame," jump ",snappedf(largest,.001)," gaps ",snappedf(bound,.001)," split ",identity," blades ",lost.scatter.broken_blades," loose ",count," rest ",Vector3(snappedf(at.x,.01),snappedf(at.y,.01),snappedf(at.z,.01)))
	ok=ok and largest<vel.length()/rate+2.48
	maximum=maxf(maximum,bound)
	if low: ok=ok and count==0
	if not low and rate==30:
		signatures[identity]=true
		fractures+=lost.scatter.broken_blades
		wing_losses+=lost.scatter.detached
		dropped+=count
	# A later crater must refit the settled pieces, preserving their X/Z.
	depth+=.32
	craft.rest_on(self)
	for piece in lost.scatter.parts:
		ok=ok and absf(piece.body.floor_offset(self))<.002
	ok=ok and absf(lost.body.floor_offset(self))<.002 and craft.position.x==at.x and craft.position.z==at.z
	expect(ok,"Grounded wreck %d/%d at %d Hz, variant %d"%[k,style,rate,variation])
	craft.free()
	return [output,identity,count]


func _match(hidden:bool):
	var g=Match.new()
	g.setup({faction=0,region=0,weather=1,light=1,seed=17091,players=2,ffa=false},true)
	var start=g.players[0].start if "start" in g.players[0] else g.starts[0]
	var e=g.create(g.players[0],8,false,start,.0)
	e.visible=not hidden
	e.vel=Vector2(9.2,-4.1)
	g.events.clear()
	g.damage(e,e.max_hp)
	g.flush_sandbox()
	expect(g.flights.size()==1 and not g.entities.has(e.id) and not g.events.any(func(x):return x.type=="blast"),"No ground burst before contact")
	var arc=g.flights[0]
	expect(arc.stop.distance_to(start)>10. and (not hidden or arc.abandoned!=null),"Moving loss carries its momentum")
	g.events.clear()
	for i in arc.steps-1: g.step(1./30.)
	expect(g.flights.size()==1 and not g.events.any(func(x):return x.type=="blast"),"No early impact on a fixed tick")
	g.step(1./30.)
	var all=g.events.filter(func(x):return x.type=="blast")
	all.append_array(g.unseen_cuts)
	expect(g.flights.is_empty() and all.size()==1 and all[0].pos.is_equal_approx(arc.stop),"Exactly one ground event at the landing site")
	if hidden:
		expect(all[0].has("remains") and not all[0].remains.has("spec"),"Unseen loss carries only appearance")
		var wreck=Drop.new().discovered(all[0].remains,g.half)
		expect(wreck.point(.0)==arc.stop and wreck.speed(wreck.duration).is_equal_approx(arc.speed(arc.duration)) and
			wreck.seed_value==arc.seed_value and not all[0].remains.has("drop"),"Hidden arrival remembers the landing without retaining an approach")
	g.step(1./30.)
	expect(g.flights.is_empty(),"No second arrival")


func _impact_lot():
	var mesh=MeshInstance3D.new()
	mesh.mesh=BoxMesh.new()
	mesh.mesh.size=Vector3(8.,5.,12.)
	root.add_child(mesh)
	mesh.position=Vector3(5.,2.5,.0)
	var lot={cleared=false}
	var blocks=preload("res://code/flight/barriers.gd").new()
	blocks.add(Rect2(1.,-6.,8.,12.),mesh,lot)
	var points=PackedVector3Array()
	for x in [-.9,.9]:
		for z in [-.4,.4]:
			for h in [-.23,.23]: points.append(Vector3(x,h,z))
	var test=preload("res://code/flight/impact_body.gd").new().fit(points)
	test.barriers=blocks
	test.place(Transform3D(Basis.IDENTITY,Vector3(-4.,2.12,.0)),Vector3(17.,1.,.0),Vector3(.0,.6,.0))
	var cross=-INF
	for i in 250:
		test.step(self)
		for p in points: cross=maxf(cross,(test.frame()*p).x)
	expect(cross<1.01 and test.wall_hits>0,"A moving fragment contacts the wall on its leading edge")
	var panel=preload("res://code/flight/impact_body.gd").new().fit(points)
	panel.barriers=blocks
	panel.place(Transform3D(Basis.IDENTITY,Vector3(4.1,8.24,.0)),Vector3.DOWN*4.,Vector3.ZERO)
	for i in 363: panel.step(self)
	print("Roof ",panel.point," t=",panel.age," sleep=",panel.sleeping," roof=",panel.on_roof)
	expect(panel.sleeping and panel.on_roof and panel.point.y>4.5,"Flat sheet rests on the roof")
	var before=panel.point
	lot.cleared=true
	panel.refit(self)
	expect(not panel.sleeping and panel.point==before,"A collapsing roof takes support away without snapping")
	for i in 479: panel.step(self)
	print("Field ",panel.point," t=",panel.age," sleep=",panel.sleeping," roof=",panel.on_roof)
	expect(panel.sleeping and not panel.on_roof and panel.point.y<2. and absf(panel.floor_offset(self))<.002,"Sheet settles again on the field")
	mesh.free()
	var beam=preload("res://code/flight/impact_body.gd").new()
	var solid=PackedVector3Array()
	for p in points: solid.append(Vector3(.51*p.x,p.y,11.*p.z))
	beam.fit(solid)
	var up=Basis(Vector3.RIGHT,1.246)
	beam.place(Transform3D(up,Vector3(-16.,5.01,6.)),Vector3.DOWN*3.1,Vector3.ZERO)
	for i in 294: beam.step(self)
	expect(absf(beam.basis.z.y)<.68,"Weight outside the support region tips a long body over")


func exercise():
	Book.configure()
	_impact_lot()
	_match(false)
	_match(true)
	for k in [8,7]:
		for style in 4:
			var normal=_run(k,style,30,0)
			var fine=_run(k,style,90,0)
			expect(normal[0].is_equal_approx(fine[0]) and normal[1]==fine[1] and normal[2]==fine[2],"Repeat at 90 Hz %d/%d"%[k,style])
			_run(k,style,30,1)
			if k==8: _run(k,style,30,2,true)
			await process_frame
	expect(fractures>0 and wing_losses>0 and signatures.size()>2,"Several different release patterns")
	print("Patterns ",signatures.keys()," blade pieces ",fractures," wing and tail sections ",wing_losses," max gap ",maximum)
	wear.close()
	Stage.Hangar.close()
	await process_frame
	print("END failures=",failures," poses=",samples)
	quit(1 if failures else 0)
