extends SceneTree
# [FICTIONAL] Cross-check enclosed basins, spillways, rainfall progression,
# recovery after a second cut and contact waves. The water is visual only.
const Field=preload("res://code/terrain.gd")
const Rain=Field.Rain
const Basin=Rain.Basin
const Book=preload("res://code/book.gd")
const Steps=preload("res://code/terrain/strides.gd")
const People=preload("res://code/people.gd")
const Match=preload("res://code/match.gd")
var failures=0
var shape=0
var pass_height=.16
var _quality=1
var probes=0

func _initialize(): call_deferred("exercise")

func expect(ok,label):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",label)

func height(p:Vector2) -> float:
	probes+=1
	var bed=.22*p.length_squared()
	match shape:
		1: return .128*p.x-.07*p.y
		2: return minf(bed,pass_height) if p.x>.5 and absf(p.y)<.3 else bed
		3: return .0 if p.x>.0 and is_equal_approx(p.x,p.y) else bed
		4: return minf(.39*p.distance_squared_to(Vector2(-1.7,0.)),.071+.46*p.distance_squared_to(Vector2(1.7,0.)))
		5: return minf(.093*p.distance_squared_to(Vector2(-1.,0.)),.041+.111*p.distance_squared_to(Vector2(1.,0.)))
	return bed

func sample(mode:int,cuts:Array):
	shape=mode
	var survey=Basin.new()
	survey.survey(PackedVector4Array(cuts))
	survey.sample(self,99999)
	survey.solve()
	return survey

func forms():
	var center=Vector4(.0,.0,3.,.85)
	var pond=sample(0,[center])
	var top=pond.height_at(Vector2.ZERO,1.)
	var horizontal=pond.pools.size()==1 and top>.28 and top<.33
	var n=pond.vertices.size()
	for p in pond.vertices: horizontal=horizontal and absf(p.y-top)<.00001
	for k in pond.indices: horizontal=horizontal and k>=0 and k<n
	expect(horizontal and n>=14 and pond.indices.size()>=30,"a bounded bowl collects a level surface under a finite supply")
	expect(pond.height_at(Vector2(-2.,0.),1.)==-INF and pond.height_at(Vector2(51.,2.),1.)==-INF,"the dry bank and distant ground stay outside the mask")
	expect(sample(1,[center]).pools.is_empty(),"a uniform slope drains")
	for lip in [.09,.17,.235]:
		pass_height=lip
		var spill=sample(2,[center])
		var level=spill.height_at(Vector2.ZERO,1.)
		expect(level<lip and absf(level-(lip-Basin.MARGIN))<.005,"lowered outlet limits the surface below the sill %.2f"%lip)
	var diagonal=sample(3,[center])
	expect(diagonal.pools.is_empty(),"a diagonal notch also releases the water")
	var separate=sample(4,[Vector4(-1.7,.0,2.,.54),Vector4(1.7,.0,2.,.68)])
	expect(separate.pools.size()==2 and absf(separate.height_at(Vector2(-1.7,0.),1.)-separate.height_at(Vector2(1.7,0.),1.))>.07,"a dry saddle separates adjacent pools")
	var joined=sample(5,[Vector4(-1.,.0,2.,.9),Vector4(1.,.0,2.,.67)])
	expect(joined.pools.size()==1 and joined.height_at(Vector2(-1.,0.),1.)==joined.height_at(Vector2(1.,0.),1.),"one continuous level after the saddle floods")
	var reverse=sample(5,[Vector4(1.,.0,2.,.67),Vector4(-1.,.0,2.,.9)])
	expect(joined.vertices==reverse.vertices and joined.indices==reverse.indices,"survey order does not change the shared surface")

func flow():
	shape=0
	var rain=Rain.new()
	root.add_child(rain)
	rain.setup(self)
	rain.stamp(Vector2.ZERO,3.,.85)
	rain.advance(Vector3(2.,5.,1.),.0)
	expect(rain._subject==null and rain._task<0,"a paused update does not start a new survey")
	var limited=true
	var worst=0
	for i in 170:
		probes=0
		var start=Time.get_ticks_usec()
		rain.advance(Vector3(2.,5.,1.),1./30.)
		worst=maxi(worst,Time.get_ticks_usec()-start)
		limited=limited and probes<=rain.budget
		if rain._task>=0: await process_frame
	var batch=rain.basins[0]
	print("Match sampler ",rain.budget," points/update, longest update ",worst," us")
	var half=rain.depth_at(Vector2.ZERO)
	expect(limited and batch.solved and batch.node and half>.1 and half<.28,"bounded sampling and gradual accumulation")
	for i in 25: rain.advance(Vector3(2.,5.,1.),.0)
	expect(rain.depth_at(Vector2.ZERO)==half,"pausing stops accumulation")
	rain.advance(Vector3(2.,5.,1.),7.)
	var full=rain.depth_at(Vector2.ZERO)
	expect(full>half and full<.33 and batch.fraction==1.,"the surface stops below the rim")
	expect(rain.touch(Vector2.ZERO,.43) and not rain.touch(Vector2(.04,.02),.91) and not rain.touch(Vector2(2.,0.),1.),"waves start at submerged contacts without duplicate pulses")
	expect(is_equal_approx(batch.rings[0].w,.91) and batch.rings.size()==1,"a nearby heel strengthens a wake without creating a duplicate crest")
	for i in 9:
		rain.advance(Vector3(2.,5.,1.),.2)
		rain.touch(Vector2(.3,.0),.7)
	expect(batch.rings.size()==Rain.RINGS.size() and batch.ring==4,"the contact ring buffer is bounded")
	rain.advance(Vector3(231.,5.,-17.),.1)
	expect(not batch.node and rain.nearby.is_empty(),"leaving the neighborhood retires the sheet")
	rain.advance(Vector3(2.,5.,1.),.1)
	expect(batch.node and rain.depth_at(Vector2.ZERO)==full and batch.rings.is_empty(),"returning to the basin restores its level without stale waves")
	var sheet=batch.node
	var t=rain.clock
	rain.quality(2,false)
	expect(rain.sheet.shader==Rain.SkyOnly and rain.clock==t and sheet==batch.node,"switching off local reflections retains the same clock and water mesh")
	rain.quality(1,true)
	expect(rain.sheet.shader==Rain.Surface and rain.depth_at(Vector2.ZERO)==full,"switching on local reflections retains the water level")
	rain.quality(0)
	expect(not rain.visible and rain.depth_at(Vector2.ZERO)==0. and not rain.touch(Vector2.ZERO,1.),"fast quality removes the close surface and its contacts")
	rain.quality(2)
	shape=2
	pass_height=.113
	rain.stamp(Vector2(.5,.0),1.4,.43)
	expect(batch.retired and not batch.node and rain.basins.size()==1,"a new cut removes the previous sheet")
	rain.resolve(Vector3(2.,5.,1.),true)
	var level=rain.depth_at(Vector2.ZERO)
	expect(level>.063 and level<pass_height,"the changed relief drains through a lower spillway")
	rain.clear_plot(Vector2.ZERO,Vector2(4.,4.),.9)
	expect(rain.basins.is_empty() and not rain.touch(Vector2.ZERO,.8),"no sheet remains in a new building plot")
	for i in 240: rain.stamp(Vector2(4.*i,4.),1.,.32)
	rain.advance(Vector3(811.,1.,4.),1.)
	expect(rain.nearby.size()<=Rain.ACTIVE and rain.basins.size()==Rain.HISTORY,"a crowded field has bounded working sets")
	for i in 62:
		rain.advance(Vector3(811.,1.,4.),.02)
		if rain._task>=0: break
	rain.free()
	expect(true,"retirement joins any outstanding worker")

func garment():
	for n in 4:
		var model=load("res://assets/units/people/crew_%d.glb"%n).instantiate()
		var geometry=model.find_child("Walker",true,false).mesh
		var cloth=geometry.surface_get_arrays(0)
		var pos=cloth[Mesh.ARRAY_VERTEX]
		var uv=cloth[Mesh.ARRAY_TEX_UV2]
		var count=Vector2i.ZERO
		var errors=0
		for j in pos.size():
			if pos[j].y>.56: continue
			var height_m=(absf(uv[j].y-.5)-.041)/.55
			if uv[j].x>.04 or absf(height_m-maxf(pos[j].y,0.))>.003 or (pos[j].x<0.)!=(uv[j].y>.5):
				errors+=1
			count[int(uv[j].y>.5)]+=1
		print("Hem ",n,"  samples ",count,"  misplaced ",errors)
		expect(count.x>300 and count.y>300 and errors==0,"crew %d garment coordinates follow each leg in the bind pose"%n)
		model.free()

class WetHeels extends "res://code/atmos/spray.gd":
	var throws=[]
	func cast_step(field,mark,now:float):
		var point=outer_heel(mark)
		var before=serial
		super.cast_step(field,mark,now)
		if field.rain.depth_at(point)>.014:
			throws.append(step_parameters(field,mark,point) if serial>before else Vector4.ZERO)

func crossing(sim,actual,center,lens):
	var people=People.new()
	var actor=sim.create(sim.players[0],Steps.ROLE,false,center,0.)
	sim.entities.erase(actor.id)
	actor.id=27
	var model=people.spawn(actor)
	root.add_child(model)
	var walk=Steps.new()
	walk.spray=WetHeels.new()
	actual.add_child(walk.spray)
	walk.arrange(actual,actor,model,people,center,-sim.starts[0].normalized(),4.,2,0,0.,false,true)
	var front=walk.walker
	var rain=actual.rain
	var batch=rain.nearby[0]
	var high=batch.survey.height_at(center,1.)
	var separate=false
	var both=false
	var swung=false
	var planted=false
	var unchanged=true
	var peak=.0
	var spray_underwater=false
	expect(front.water_marks.x==.0 and front.water_marks.y==.0 and batch.rings.is_empty(),"dry approach has no stains or waves")
	for k in 204:
		rain.advance(lens,1./24.)
		walk.advance(1./24.)
		var marks=front.water_marks
		separate=separate or absf(marks.x-marks.y)>.035
		both=both or minf(marks.x,marks.y)>.15
		peak=maxf(peak,maxf(marks.x,marks.y))
		for ring in batch.rings:
			if ring.w>.6: planted=true
			elif ring.w>.2: swung=true
		if k==100:
			rain.advance(lens,.0)
			walk.advance(.0)
			unchanged=marks==front.water_marks
	expect(separate and both and peak<.55,"each leg soaks independently as the field surface deepens")
	expect(swung and planted,"both the swinging and planting boot displace water")
	for splash in walk.spray.throws:
		if absf(splash.x-high-.017)>.002 or splash.y!=2. or splash.z<.79: spray_underwater=true
	print("Water throws ",walk.spray.throws.size(),"  leg prints ",walk.path.size(),"  total spray ",walk.spray.serial)
	expect(walk.spray.throws.size()>0 and not spray_underwater,"submerged heel throws begin on the surface including on firm ground")
	expect(unchanged and minf(front.water_marks.x,front.water_marks.y)>.08 and maxf(front.water_marks.z,front.water_marks.w)<walk.t-1.,"pause holds the mark and drying starts after exit")
	walk.soles.node.free()
	walk.spray.free()
	model.free()

class Span:
	var belts=null
	var front=Vector3.ZERO
	var rear=Vector3.ZERO
	var carriage={global_basis=Basis.IDENTITY}
	func front_contact(_side): return front
	func rear_contact(_side): return rear

class SprayProbe extends "res://code/atmos/spray.gd":
	var water=[]
	func _emit(basis:Basis,origin:Vector3,shape:Color,now:float):
		if shape.b>=2. and shape.b<3. and shape.a==0.:
			water.append([now,origin,basis])
		super._emit(basis,origin,shape,now)

func bridge():
	var rain=Rain.new()
	root.add_child(rain)
	rain.setup(self)
	shape=0
	rain.stamp(Vector2.ZERO,3.,.85)
	var eye=Vector3(.0,3.,2.)
	rain.resolve(eye,true)
	var film=rain.depth_at(Vector2.ZERO)
	var span=Span.new()
	var spray=SprayProbe.new()
	root.add_child(spray)
	span.front=Vector3(.0,film+.1,-.43)
	span.rear=Vector3(.0,film+.1,.43)
	var speed=Vector2.UP*2.9
	var batch=rain.nearby[0]
	var locked=rain.roll(span,-1,speed,spray,.0)
	expect(locked==Rain.ABOVE and spray.serial==0 and batch.rings.is_empty(),"axles bridging a hollow do not start a wake or throw soil")
	span.front.y=.035
	var near=rain.roll(span,-1,speed,spray,.01)
	expect(near==(Rain.FRONT|Rain.ABOVE) and spray.serial==1 and batch.rings.size()==1,"only the front contact is wet when the back is above water")
	span.rear.y=.036
	var rear=rain.roll(span,-1,speed,spray,.02)
	expect(rear==(Rain.FRONT|Rain.REAR) and spray.serial==2 and batch.rings.size()==2,"the rear contact joins without repeating the front wake")
	rain.advance(eye,.25)
	span.front.y=film+.1
	rain.roll(span,-1,-speed,spray,.27)
	var outward=spray.water.size()==3
	for emission in spray.water:
		outward=outward and emission[1].x<.0 and absf(emission[1].y-film-.022)<.001
	expect(outward,"the fan stays above the surface and outside the wheel during reverse")
	rain.advance(eye,.35)
	expect(rain.roll(span,-1,Vector2.ZERO,spray,.62)==0 and spray.serial==3,"a stopped vehicle produces no new pulses")
	rain.free()
	spray.free()

func fords(sim,actual,center,lens):
	var vehicle=preload("res://code/column.gd").new()
	var wheel=preload("res://code/terrain/driving.gd")
	for role in wheel.ROLES:
		actual.ruts.clear()
		var actor=sim.create(sim.players[0],role,false,center,0.)
		sim.entities.erase(actor.id)
		var car=vehicle.spawn(actor)
		root.add_child(car)
		var trip=wheel.new()
		var spray=SprayProbe.new()
		root.add_child(spray)
		trip.spray=spray
		trip.arrange(actual,actor,car,center,-sim.starts[0],4.,2,true)
		var first_front=INF
		var first_rear=INF
		for i in 147:
			actual.rain.advance(lens,1./24.)
			trip.advance(1./24.)
			if trip.front_wet>0: first_front=minf(first_front,trip.t)
			if trip.rear_wet>0: first_rear=minf(first_rear,trip.t)
		print("Crossing ",role," contacts ",trip.front_wet,"/",trip.rear_wet," arrival ",first_front,"/",first_rear," fans ",spray.water.size())
		expect(trip.finished and first_front<first_rear and first_rear<4.9 and not spray.water.is_empty(),"ordered water contacts for role %d"%role)
		spray.free()
		car.free()

func terrain():
	Book.configure()
	var sim=Match.new()
	sim.setup({faction=0,region=0,weather=2,light=1,seed=17091,players=2,ffa=false})
	var actual=Field.new()
	root.add_child(actual)
	actual.setup(sim)
	var center=sim.starts[0]-sim.starts[0].normalized()*39.
	var dry=actual.height(center)
	var lens=Vector3(center.x,4.,center.y)
	actual.stamp(center,4.,.912)
	var floor=actual.height(center)
	var edits=actual.earth_revision
	var table=actual._stamp_table().get_data()
	var pool=actual.rain
	pool.resolve(lens,true)
	var water=pool.depth_at(center)
	print("Rain on game surface  dry ",dry,"  bed ",floor,"  depth ",water)
	expect(water>.06 and water<.52 and floor+water<dry,"the actual crater traps rain below original grade")
	expect(actual.height(center)==floor and actual.tread_height(center)==floor and actual.earth_revision==edits and table==actual._stamp_table().get_data(),"water leaves the permanent height, foot support and deformation data unchanged")
	var scratch=Field.new()
	root.add_child(scratch)
	scratch.study_from(actual)
	scratch.stamp(center+Vector2(1.,.6),2.8,.68)
	scratch.rain.resolve(lens,true)
	expect(not scratch.rain.nearby.is_empty() and scratch.rain!=pool and pool.depth_at(center)==water,"F4 uses independent water history")
	scratch.free()
	crossing(sim,actual,center,lens)
	fords(sim,actual,center,lens)
	actual.prepare_plot(center,Vector2(9.,9.),.11)
	expect(pool.nearby.is_empty() and pool.basins.is_empty(),"building placement clears the actual pool")
	actual.free()

func exercise():
	forms()
	garment()
	await flow()
	bridge()
	terrain()
	print("END failures=",failures)
	quit(failures)
