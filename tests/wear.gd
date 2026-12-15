extends SceneTree
# [FICTIONAL] Geometry-bound marks, support actions and quiet remains under fog.
const Book = preload("res://code/book.gd")
const Match = preload("res://code/match.gd")
const Company = preload("res://code/company.gd")
const Panels = preload("res://code/column/panels.gd")
const Support = preload("res://code/sim/encounters.gd")
var failures=0
var level=0.

var slope=Vector2.ZERO
var anchor=Vector2.ZERO
func height(p): return level+slope.dot(p-anchor)
func expect(ok,label):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",label)

func _initialize(): call_deferred("exercise")

func exercise():
	Book.configure()
	var g=Match.new()
	g.setup({faction=0,region=0,weather=1,light=1,seed=17091,players=2,ffa=false})
	var player=g.players[0]
	var repair=g.create(player,15,false,Vector2.ZERO,0.)
	var medics=g.create(player,12,false,Vector2.ZERO,0.)
	var crew=g.create(player,11,false,Vector2.ZERO,0.)
	var squad=g.create(player,0,false,Vector2(2.,2.),0.)
	var rival=g.create(g.players[1],13,false,Vector2(4.,3.),0.)
	var car=g.create(player,13,false,Vector2(1.,0.),0.)
	var pilot=g.create(player,8,false,Vector2(0.,1.),0.)
	var build=g.create(player,1,true,Vector2(11.,2.),0.)
	build.progress=.39
	var convoy=preload("res://code/column.gd").new()
	var drones=preload("res://code/drones.gd").new()
	var flight=preload("res://code/flight.gd").new()
	var scene=Company.new()
	root.add_child(scene)
	var single={entities={car.id:car}}
	scene.setup(single,null,self,[null,null,convoy,convoy,drones,drones,drones,flight,flight,convoy])
	scene.place(1.)
	var vehicle=scene.roots[car.id]
	expect(not vehicle.has_meta("surface_wear"),"pristine vehicle has no wear state")
	var early=[]
	var previous=Vector3.INF
	var changed=true
	for i in 9:
		g.damage(car,car.max_hp*.1)
		scene.snapshot()
		var state=vehicle.get_meta("surface_wear")
		if i==3: early=state.marks.duplicate()
		if i>=4:
			changed=changed and state.serials.has(i) and state.local!=previous and state.marks.slice(0,2)==early.slice(0,2)
		previous=state.local
	expect(changed,"successive impacts move and two early marks persist")
	var skin=vehicle.get_meta("surface_wear")
	expect(is_equal_approx(skin.loss,.9),"damage state follows current health")
	var before=scene.damage.contact(vehicle)
	vehicle.body.position.y+=.12
	var after=scene.damage.contact(vehicle)
	expect(is_equal_approx((after-before).y,.12),"smoke source follows simulated body motion")
	var scars=skin.marks.duplicate()
	g.damage(squad,squad.max_hp*.48)
	g.damage(pilot,10.)
	g.damage(rival,7.)
	var wounded=squad.hp
	var count=squad.count
	var units=[car,squad,pilot,rival,build]
	Support._support(g,crew,units)
	expect(build.assisted_until>g.tick and squad.hp==wounded,"engineers assist only the unfinished site")
	for i in 400: Support._support(g,repair,units)
	scene.snapshot()
	expect(car.hp==car.max_hp and skin.loss<.01 and skin.marks==scars,"restoration clears severe shading but keeps scuffs")
	expect(squad.hp==wounded and pilot.hp==pilot.max_hp-10 and rival.hp==rival.max_hp-7,"recovery excludes rival, foot and air formations")
	for i in 400: Support._support(g,medics,units)
	expect(squad.hp>wounded and squad.count==count and is_equal_approx(squad.hp,squad.max_hp*count/squad.spec.count),"medics restore surviving members only")
	car.hp-=1.
	repair.pos=Vector2(120.,90.)
	Support._support(g,repair,units)
	expect(car.hp==car.max_hp-1.,"remote team gets no support")
	g.events.clear()
	var fog=Vector2(176.,177.)
	var hidden=g.create(g.players[1],15,false,fog,.7)
	g.damage(hidden,hidden.max_hp)
	g._purge()
	expect(g.events.is_empty() and g.unseen_cuts.size()==1 and not g.entities.has(hidden.id),"hidden wreck has no active actor or notification")
	expect(g.unseen_cuts[0].has("remains") and not g.unseen_cuts[0].remains.has("spec"),"only a compact appearance record is retained")
	g.intel._observe({pos=fog,team=0},22.)
	g.step(0.)
	expect(g.events.size()==1 and g.events[0].get("quiet",false),"wreck and ground change revealed together")
	scene.lost(g.events[0].remains,true)
	var wreck=scene.remains[0]
	expect(not scene.roots.has(hidden.id) and wreck.visible and wreck.get_meta("surface_wear").loss==1.,"newly discovered remains stay outside the roster")
	expect(wreck.scatter.finished and wreck.scatter.pieces.size()>0,"belated discovery shows the settled loose cargo")
	var hub=wreck.hubs[0]
	var wheel=wreck._hub_transform(hub)
	expect(wreck.wrecked and not wreck.first and wheel.origin.length()>.1 and is_equal_approx(wheel.basis.y.length(),hub.w*.72),"discovered wreck uses a settled, collapsed wheel pose")
	g.events.clear()
	g.step(0.)
	expect(g.events.is_empty(),"history is published once")
	var old=wreck.position.y
	level=-.43
	scene.settle(fog,2.)
	expect(is_equal_approx(wreck.position.y-old,level),"a later change to terrain moves the wreck")
	anchor=fog
	slope=Vector2(.14,-.09)
	var still=wreck.carriage.global_transform
	var local_wear=wreck.body.transform
	var phase=wreck.path
	scene.settle(fog+Vector2(15.,0.),2.)
	expect(still==wreck.carriage.global_transform,"unrelated cuts leave wreck transforms alone")
	scene.settle(fog,2.)
	var fitted=wreck.carriage.global_transform
	var up=Vector3(-slope.x,1.,-slope.y).normalized()
	expect(fitted.basis.y.dot(up)>.9999 and fitted!=still,"new slope refits both axes of the carriage")
	for point in wreck.hubs:
		var rim=wreck.carriage.to_global(wreck._hub_transform(point).origin)
		var offset=rim.y-height(Vector2(rim.x,rim.z))-.72*.822*point.w
		expect(offset>-.06 and offset<.012,"collapsed rim remains seated after a tilt")
	scene.settle(fog,2.)
	expect(wreck.carriage.global_transform==fitted and wreck.path==phase and wreck.body.transform==local_wear,"settlement preserves shell, travel and bend on repeated updates")
	slope=Vector2.ZERO
	var models=0
	var coated=0
	var gloss=0
	var tilted=0
	var reference_texture
	var same_texture=true
	for faction in 4:
		player.faction=faction
		for design in [2,3,4,5,6,7,8,9,13,14,15]:
			var e=g.create(player,design,false,Vector2.ZERO,.5)
			g.damage(e,e.max_hp*.3)
			var body=scene.sources[e.kind].spawn(e)
			root.add_child(body)
			scene.damage.apply(body,e)
			if body.has_meta("surface_wear") and scene.damage.contact(body).is_finite():
				models+=1
				var shell=body.get_meta("surface_wear").shell
				for i in shell.mesh.get_surface_count():
					var mat=shell.get_active_material(i)
					if not mat is ShaderMaterial: continue
					var mask=mat.get_shader_parameter("wear_fields")
					if not reference_texture: reference_texture=mask
					same_texture=same_texture and mask==reference_texture and mask is ImageTexture and mask.get_width()==1024
					coated+=1
					if mat.shader.resource_path.ends_with("/laminate.gdshader"): gloss+=1
			if not e.air:
				slope=Vector2(-.075,.111)
				body.rotation.y=.5
				body.place(e,self,.03,2.)
				scene.damage.wreck(body,e)
				body.rest_on(self)
				var tilted_pose=body.carriage.global_transform
				var contact_up=Vector3(-slope.x,1.,-slope.y).normalized()
				body.rest_on(self)
				if tilted_pose.basis.y.dot(contact_up)>.9999 and tilted_pose==body.carriage.global_transform: tilted+=1
				slope=Vector2.ZERO
			body.free()
	expect(models==44,"all 44 vehicle and air variants accept body-local marks")
	expect(same_texture and coated>44 and gloss>=8,"all "+str(coated)+" shell materials share the coating atlas including aircraft glazing")
	expect(tilted==24,"all 24 chassis follow changed grade without drift")
	scene.free()
	# A posthumous load may finish after the last actor was freed.
	# Drain the real polling queue before checking for engine leaks.
	var deadline=Time.get_ticks_msec()+60000
	while not Panels.pending.is_empty() and Time.get_ticks_msec()<deadline:
		await process_frame
	expect(Panels.pending.is_empty(),"no pending panel loads after release")
	print("END failures=",failures)
	quit(failures)
