extends SceneTree
# [FICTIONAL] Compaction under the actual game roster, the sparse pressure
# atlas, and changes to the same terrain during a visit to a different tile.
const Field=preload("res://code/terrain.gd")
const Ruts=Field.Ruts
const Drive=preload("res://code/terrain/driving.gd")
const Match=preload("res://code/match.gd")
const Book=preload("res://code/book.gd")
const Model=preload("res://code/column.gd")
const Weather=preload("res://code/atmos/weather.gd")
var failures=0

class Counter:
	var calls=0
	var base
	func height(p:Vector2):
		calls+=1
		return base.height(p)
	func support_revision(p:Vector2):
		return base.support_revision(p)

func expect(ok,label):
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures+=1
func _initialize(): call_deferred("exercise")

func texel(layer:Image,q:Vector2):
	var pos=Vector2i(q.floor())
	var d=q-Vector2(pos)
	var first=layer.get_pixelv(pos).lerp(layer.get_pixelv(pos+Vector2i.RIGHT),d.x)
	var second=layer.get_pixelv(pos+Vector2i.DOWN).lerp(layer.get_pixelv(pos+Vector2i.ONE),d.x)
	return first.lerp(second,d.y)
func shader_height(map,slots,p):
	var wrap=(p/6.).floor()
	var id=Vector2i(wrap)+Vector2i(128,128)
	var layer=roundi(map.address.get_pixelv(id).r*255.)-1
	if layer<0: return 0.
	var uv=((p-wrap*6.)*24.+Vector2(4.,4.))/152.
	var data=texel(slots[layer],uv*152.-Vector2(.5,.5))
	return data.g*.024-data.r*.062

func split():
	var map=Ruts.new()
	map.bind(ShaderMaterial.new())
	var reference=Ruts.new()
	var centers=[Vector2.ZERO,Vector2(18.,-30.),Vector2(-228.,312.),Vector2(-618.,-624.)]
	for p in centers:
		var dir=Vector2.from_angle(.67)
		for i in range(-5,5):
			map.lay(p+dir*(i*.37),p+dir*((i+1)*.37),.61,float(i)*.37,.98,true)
			map.pump()
			reference.lay(p+dir*(i*.37),p+dir*((i+1)*.37),.61,float(i)*.37,.98,true)
	map.publish()
	reference.publish()
	var identical=map.pages.size()==16 and reference.pages.size()==16
	var slots={}
	for key in map.pages:
		var entry=map.pages[key]
		slots[entry.slot]=entry.image
		identical=identical and reference.pages[key].image.get_data()==entry.image.get_data()
	expect(identical,"overlapping asynchronous batches match a single pass in all quadrants")
	var peak=0.
	var lowest=INF
	var highest=-INF
	var probes=0
	var seam=0
	var pad=Ruts.PAD
	var n=Ruts.TILE
	for center in centers:
		var tile=Vector2i(center/6.)
		for axis in [Vector2i(0,1),Vector2i(1,0)]:
			for side in [0,1]:
				var key=tile-Vector2i(axis.y,axis.x)*side
				var base=map.pages[key].image
				var near=map.pages[key-axis].image
				for row in range(Ruts.SIZE):
					for k in pad*2:
						var pix=axis*k+Vector2i(axis.y,axis.x)*row
						if base.get_pixelv(pix)!=near.get_pixelv(pix+axis*n): seam+=1
		for x in range(-32,33):
			for z in range(-32,33):
				var q=center+Vector2(x,z)*.023
				var h=map.offset(q)
				peak=maxf(peak,absf(h-shader_height(map,slots,q)))
				lowest=minf(lowest,h)
				highest=maxf(highest,h)
				probes+=1
	print("height samples ",probes," maximum difference ",peak," low ",lowest," high ",highest," seam errors ",seam)
	expect(seam==0 and peak<.00005,"matching address, guards and filter centers on either side of a corner")
	expect(lowest<-.043 and lowest>=-Ruts.PUSH and highest>.012 and highest<=Ruts.LIFT,"a compressed floor between two raised shoulders")
	map.pump()
	expect(not map.updates and not map.changed,"a stationary frame uploads no pages")
	for i in range(320):
		var p=Vector2(i%24-12,i/24+18)*6.+Vector2.ONE*2.
		map.lay(p,p+Vector2.RIGHT,.33,0.,.72,false)
		if i%24==0: map.publish()
	map.publish()
	var used={}
	var stale=0
	for x in 256:
		for z in 256:
			var cell=Vector2i(x,z)
			var id=roundi(map.address.get_pixelv(cell).r*255.)-1
			if id<0: continue
			var key=cell-Ruts.MID
			if not map.pages.has(key) or map.pages[key].slot!=id or used.has(id): stale+=1
			used[id]=true
	expect(not stale and map.pages.size()==Ruts.LIMIT and used.size()==Ruts.LIMIT and map.offset(Vector2.ZERO)<-.01,"recycle old backgrounds without stale addresses or losing the foreground")
	map.clear()
	expect(map.pages.is_empty() and map.address.get_data().count(0)==65536 and map._job<0,"no stale cell on restart")

func cuts():
	var map=Ruts.new()
	for j in range(-9,10):
		for i in range(-3,3):
			map.lay(Vector2(i*.8,j*.216),Vector2((i+1)*.8,j*.216),.376,0.,.81,false)
	map.pump()
	map.erase(Vector2.ZERO,.89)
	var retained=true
	for x in range(-12,13):
		for z in range(-12,13):
			var p=Vector2(x,z)*.125
			if p.length()<.81: retained=retained and map.sample(p)==Ruts.ZERO
			if p.length()>1.01: retained=retained and map.sample(p).r>.22
	expect(retained and map._job<0,"later cut wins over pending presses and only clears its own disk")
	map.clear_plot(Vector2.ZERO,Vector2(5.,.62),-.785398)
	expect(map.offset(Vector2.ONE*1.32)==0. and map.offset(Vector2(1.32,-1.32))<-.01,"a diagonal foundation preserves the other diagonal")
	map.lay(Vector2(-.7,0.),Vector2(.7,0.),.68,0.,1.,true)
	map.pump()
	map.clear()
	expect(map._job<0 and map._queue.is_empty() and map.offset(Vector2.ZERO)==0.,"dispose a tile still in flight")

# Every weighted residual must equal the previous scalar interpolation at
# each station. This includes unevenly spaced and three-axle donors.
func fittings(car):
	var heights=Vector4(-.164,.216,-.079,.037)
	var a=car.primary_mix*heights
	var b=car.middle_mix*heights
	for i in 7:
		var z=car.primary_z[i/2] if i%2==0 else car.middle_z[i/2]
		var k=clampf(((z-car.axle_center)/car.reach+1.)*1.5,0.,3.)
		var j=mini(int(k),2)
		var h=lerpf(heights[j],heights[j+1],k-j)
		if absf(h-(a[i/2] if i%2==0 else b[i/2]))>.000001: return false
		if i==car.third_axle and not is_equal_approx(z,car.hubs[1].z): return false
	return true

func plants():
	var tuft=preload("res://code/growth/blades.gd")
	var mesh=preload("res://code/growth/scans.gd").mesh("blades")
	var data=mesh.surface_get_arrays(0)
	var uv=data[Mesh.ARRAY_TEX_UV]
	var roots={}
	var continuous=true
	var hidden=0
	var shown=0
	for i in tuft.COUNT:
		var heel=i*7
		roots[uv[heel]]=true
		var midpoint=(data[Mesh.ARRAY_VERTEX][heel]+data[Mesh.ARRAY_VERTEX][heel+1])*.5
		continuous=continuous and uv[heel].distance_to(Vector2(midpoint.x,midpoint.z))<.0001
		for v in 7: continuous=continuous and uv[heel+v]==uv[heel]
		if absf(uv[heel].x)<.079: hidden+=1
		else: shown+=1
	expect(continuous and roots.size()==tuft.COUNT and data[Mesh.ARRAY_INDEX].size()==tuft.COUNT*15,"a shared root through two bends and a tip for each blade")
	expect(hidden>0 and shown>0,"a narrow path can press individual blades within one grass clump")

func axles():
	Book.configure()
	var sim=Match.new()
	sim.setup({faction=0,region=0,weather=2,light=1,seed=17091,players=2,ffa=false})
	var field=Field.new()
	root.add_child(field)
	field.setup(sim)
	var effects=Weather.new()
	root.add_child(effects)
	effects.setup(sim,field,2)
	var front=-sim.starts[0].normalized()
	var start=sim.starts[0]+front*37.+front.orthogonal()*13.
	print("study ",start," softness ",field.soft_ground(start))
	var art=Model.new()
	var count=0
	var same=true
	var below=true
	var resumed=true
	var verified=0
	var aligned=true
	for faction in 4:
		sim.players[0].faction=faction
		for role in [2,3,9,13,14,15]:
			var entry=sim.create(sim.players[0],role,false,start,0.)
			var car=art.spawn(entry)
			aligned=aligned and fittings(car)
			root.add_child(car)
			var forward=Vector2.from_angle(.187+count*.87)
			var yaw=atan2(-forward.x,-forward.y)
			car.rotation.y=yaw
			var state={}
			field.ruts.clear()
			for i in range(3):
				var at=start+forward*(i*.86+car.back_station)
				car.position=Vector3(at.x,field.height(at),at.y)
				var strokes=Ruts.trace(field,car,state,2,true)
				if not i:
					same=same and not strokes
					continue
				same=same and strokes.size()==2
				for stroke in strokes:
					var last=stroke[1]
					var connected=false
					for h in car.hubs:
						var world=car.global_transform*Vector3(h.x,0.,h.z)
						if Vector2(world.x,world.z).distance_to(last)<.0002: connected=true
					same=same and connected
					if connected: verified+=1
			field.ruts.publish()
			var right=Vector2(cos(yaw),-sin(yaw))
			for sign_value in [-1,1]:
				var p=start+forward*.83+right*car.half_width*sign_value
				below=below and field.tread_height(p)<field.height(p)-.003
			car.position.x+=8.
			resumed=resumed and not Ruts.trace(field,car,state,2,true)
			count+=1
			car.free()
	expect(aligned and count==24,"projected grades match scalar interpolation at all 168 stations")
	expect(count==24 and same and verified==96,"96 contact endpoints on the actual rear axle of 24 moving variants")
	expect(below and resumed,"the surface follows the marks and a long jump makes no connecting stripe")
	field.ruts.clear()
	# Sample the straight length approaching this map's first gate.
	var pair=sim.starts[0]+front*55.
	expect(field.soft_ground(pair)==0. and field.soft_ground(start)>.6,"soft field off the paved street")
	var sample=sim.create(sim.players[0],13,false,start,0.)
	var vehicle=art.spawn(sample)
	root.add_child(vehicle)
	var state={next=0.}
	effects.eye=Vector3(start.x,0.,start.y)
	var at=start+Vector2(0.,-vehicle.back_station)
	for k in 4:
		vehicle.position=Vector3(at.x,.05,at.y-.8*k)
		effects._wake(sample,vehicle.position,state,vehicle)
	field.ruts.publish()
	var n=effects.trails.contacts.size()
	var marker=effects.trails.contacts[0]
	var old=field.ruts.offset(marker)
	field.stamp(marker,.37,.086)
	expect(n==6 and old<-.002 and field.ruts.offset(marker)==0. and effects.trails.contacts.size()==n-1,"cuts retire only the overlapping mark and reset its displacement")
	var next=effects.trails.contacts[1]
	field.prepare_plot(next,Vector2(.54,.54),.52)
	expect(effects.trails.contacts.size()==n-2 and field.ruts.offset(next)==0.,"plot clears the surface and the transient marking")
	field.ruts.clear()
	pickup(field,vehicle,start)
	stationary(field,vehicle,sample,start+Vector2(24.,23.))
	vehicle.free()
	effects.free()
	field.free()

func pickup(field,model,p):
	var clay=preload("res://code/terrain/ruts.gd").grain()
	var mat=model.wheels.material_override
	expect(mat.get_shader_parameter("sediment")==clay and model.body.get_active_material(0).get_shader_parameter("sediment")==clay,"one scanned soil texture on body and rolling parts")
	var a=[p,p+Vector2.RIGHT,-1,0.,1.]
	var b=[p,p+Vector2.RIGHT,1,1.,0.]
	var wet=[a,b]
	model.pickup=Vector4.ZERO
	for i in 11: model.gather(wet,2,0)
	var full=model.pickup
	expect(full.x>.7 and full.y==0. and full.z==1.,"wet left wheel and clean right wheel on a road margin")
	model.pickup=Vector4.ZERO
	var half=[p,p+Vector2.RIGHT*.5,-1,0.,1.]
	for i in 22: model.gather([half],2,0)
	expect(model.pickup.is_equal_approx(full),"coating depends on distance and stays independent of sample frequency")
	var dry=[p,p+Vector2.RIGHT,-1,1.,0.]
	for i in 31: model.gather([dry],2,0)
	expect(model.pickup.x<full.x*.45 and model.pickup.x>.12,"driving on a hard surface sheds loose material gradually")
	model.gather([a],3,4)
	expect(model.pickup.z<0. and model._published==model.pickup,"winter material reaches the shared instance parameters")
	var flakes=preload("res://code/atmos/spray.gd").new()
	root.add_child(flakes)
	var state={}
	flakes.cast_soil(field,a,state,Vector2.ZERO,2,0.)
	flakes.cast_soil(field,dry,state,Vector2.RIGHT*4.,1,0.)
	expect(flakes.serial==0,"parked and dry asphalt do not throw clods")
	flakes.cast_soil(field,a,state,Vector2.RIGHT*4.,2,0.)
	flakes.cast_soil(field,a,state,Vector2.RIGHT*4.,2,0.)
	expect(flakes.serial==1 and flakes.multimesh.visible_instance_count==1,"a single moving patch produces a single group of droplets")
	for i in flakes.LIMIT+17:
		flakes.cast_soil(field,b,{},Vector2.RIGHT*4.,3,.1)
	expect(flakes.multimesh.visible_instance_count==flakes.LIMIT and flakes.cursor==18,"spray ring is bounded during a long pass")
	flakes.retire(1.2)
	expect(flakes.multimesh.visible_instance_count==0,"airborne flecks retire after the last impact")
	flakes.free()

func stationary(field,actor,unit,p):
	var counter=Counter.new()
	var floor_surface=preload("res://code/hamlet/rubble.gd").new()
	floor_surface.setup(field)
	counter.base=floor_surface
	actor.position=Vector3(p.x,counter.height(p),p.y)
	actor.rotation=Vector3.ZERO
	unit.vel=Vector2.ZERO
	for i in 3: actor.place(unit,counter,.02,5.)
	counter.calls=0
	for i in 22: actor.place(unit,counter,.02,4.+i*.15)
	var point=p+Vector2(actor.half_width,actor.back_station)
	var away=point+Vector2(86.,64.)
	field.ruts.lay(away,away+Vector2.DOWN,.44,0.,1.,false)
	field.ruts.publish()
	actor.place(unit,counter,.02,6.)
	expect(counter.calls==0,"a parked vehicle keeps its fit when only a distant page changes")
	var old=actor.carriage.position.y+actor.right_ride.w
	field.ruts.lay(point-Vector2.DOWN*.43,point+Vector2.DOWN*.43,.44,0.,1.,false)
	field.ruts.publish()
	actor.place(unit,counter,.02,6.)
	var low=actor.carriage.position.y+actor.right_ride.w
	expect(counter.calls>0 and low<old-.015,"a local impression lowers a parked wheel")
	counter.calls=0
	field.ruts.clear()
	actor.place(unit,counter,.02,6.)
	expect(counter.calls>0 and absf(actor.carriage.position.y+actor.right_ride.w-old)<.0001,"clearing the mark refreshes parked support")
	counter.calls=0
	field.stamp(point,1.34,.269)
	actor.place(unit,counter,.02,6.)
	expect(counter.calls>0 and actor.carriage.position.y+actor.right_ride.w<old-.04,"a cut also invalidates a parked grade")
	counter.calls=0
	actor.place(unit,counter,.02,87.)
	expect(counter.calls>0,"crossing a detail boundary recomputes a parked grade")

# Reproduce the actual F4 moves. Measure support below the loaded hubs in
# world space. This includes roll, pitch, near-surface motion and the two
# different rear-axle profiles. The distance is in scene coordinates.
func rolling():
	var sim=Match.new()
	sim.setup({faction=0,region=0,weather=2,light=1,seed=17091,players=2,ffa=false})
	var field=Field.new()
	root.add_child(field)
	field.setup(sim)
	var front=-sim.starts[0].normalized()
	var p=sim.starts[0]+front*37.+front.orthogonal()*13.
	field.stamp(p,4.,.912)
	var art=Model.new()
	for i in 2:
		var unit=sim.create(sim.players[0],Drive.ROLES[i],false,p,0.)
		unit.id=27
		var actor=art.spawn(unit)
		root.add_child(actor)
		field.ruts.clear()
		var motion=Drive.new()
		motion.arrange(field,unit,actor,p,front,4.,Book.weather(sim.cfg))
		var low=INF
		var high=-INF
		var count=0
		var at_stop=0
		var within_limits=true
		for frame in 144:
			if frame: motion.advance(1./24.,true)
			var up=actor.carriage.global_basis.y
			for spring in [actor.left_ride,actor.right_ride,actor.left_inset,actor.right_inset]:
				var top=spring[spring.max_axis_index()]
				if top>.41499: at_stop+=1
				within_limits=within_limits and top<=.41501 and spring[spring.min_axis_index()]>=-.43801
			for hub in actor.hubs:
				if actor.belts and hub.y>.5: continue
				var pose=actor.wheels.global_transform*actor._hub_transform(hub)
				var contact=pose.origin-up*hub.w*(1. if actor.belts else .953)
				var air=contact.y-field.tread_height(Vector2(contact.x,contact.z))-(.063 if actor.belts else 0.)
				low=minf(low,air)
				high=maxf(high,air)
				count+=1
		expect(actor.pickup.x+actor.pickup.y>.74 and actor._published.distance_to(actor.pickup)<.007,"both running surfaces collect the local soil")
		print(Drive.LABELS[i]," supports ",count," range ",low," to ",high)
		expect(count==[576,2016][i] and high<.02 and low>-.032,"moving hub heights follow the slope and pressed ground in "+Drive.LABELS[i])
		expect(within_limits and (not actor.belts or at_stop>0),"ride limits survive sharp crests in "+Drive.LABELS[i])
		expect(motion.touched>145 and motion.finished and absf(motion.left-motion.right)>.23 and field.ruts._job<0,"turn settles on two independent impressions")
		actor.free()
	field.free()

func exercise():
	split()
	cuts()
	axles()
	rolling()
	plants()
	print("END failures=",failures)
	quit(failures)
