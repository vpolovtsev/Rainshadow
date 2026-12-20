extends "res://code/inspection/skyline.gd"
# [FICTIONAL] Aim through the live Sandbox picker. Return to the same plot,
# lighting and lens for three different points on the same piece of art.
var house
var plot
var frame:Transform3D
var middle:Vector3
var lab
var distance:float
var signatures=[]
var heading:float
var incline:float
var movie=false
var quick=false
const Pick=preload("res://code/sandbox_pick.gd")
const Reel=preload("res://code/inspection/take.gd")

func _viewpoint(p:Vector3,bearing:float,tilt:float,range_m:float):
	var pt=frame*p
	var at=Vector2(pt.x,pt.z)
	rig._district_view(at,pt.y-game.terrain.height(at),range_m,bearing+heading,tilt)

func _scene(region:int,model:String) -> bool:
	selected=Vector2i(-1,-1)
	await _field(region,1)
	lab=game.sim.sandbox
	_hour(14.77)
	var best=INF
	plot=null
	for lot in game.hamlet._lots:
		if lot.car or lot.node.mesh.resource_path.get_file().get_basename()!=model: continue
		var cost=lot.node.position.length()
		if cost>=best: continue
		plot=lot
		house=lot.node
		best=cost
	rig.check(plot!=null,"Matched "+model+" plot")
	if not plot: return false
	frame=house.global_transform
	heading=house.rotation.y
	var box=house.mesh.get_aabb()
	distance=maxf(16.,maxf(box.size.x*1.83,box.size.y*2.66))
	middle=Vector3(.0,box.end.y*.369,.0)
	incline=.36
	await rig.key(KEY_F)
	_viewpoint(middle,2.79,incline,distance)
	await rig.draw(18)
	rig.record("Focus %s %s angle %.3f extent %s %.1f"%[model,frame.origin,heading,box,distance])
	return true

func _time(n:int):
	var then=game.sim.tick
	lab.hold(false)
	await rig.draw(n)
	lab.hold(true)
	await rig.draw(3)
	rig.check(game.sim.tick==then+n and lab.frozen,"Advance %d frames"%n)

func _hit(p:Vector3,level:int):
	var then=rig._frame_clock()
	var shots=lab.shots
	lab.impact=level
	var screen=game.camera.unproject_position(frame*p)
	var selected_hit=Pick.mark(game,screen,game.camera.ground_at(screen),false)
	rig.record("Aim at %s, nearest %s on %s / %s"%[p,frame.affine_inverse()*selected_hit.contact,selected_hit.lot,plot.key])
	rig.check(selected_hit.lot==plot.key,"The intended wall is under the cursor")
	if selected_hit.lot!=plot.key: return null
	var started=Time.get_ticks_usec()
	var end=await rig._frozen_click(screen)
	var charge=Time.get_ticks_usec()-started
	rig.check(lab.shots==shots+1 and then==rig._frame_clock(),"One contact without advancing the field")
	var batch
	for item in game.hamlet.panels.active:
		if item.has("cut") and item.node.global_position.is_equal_approx(frame.origin): batch=item
	rig.check(batch!=null,"Live local solve")
	if not batch: return null
	var cut=batch.cut
	rig.record("Panel time in us, input %d / three draws %d / ground, motion, launch, deposit %s"%[
		end-started,charge-(end-started),batch.usec])
	rig.record("Release %d direct %d unsupported %d waves %d mass %.3f / click + three draws %dus"%[
		cut.number,cut.direct,cut.secondary,cut.waves,cut.weight,charge])
	rig.check(cut.hit.distance_to(frame.affine_inverse()*selected_hit.contact)<.42 and
		batch.motion.get_height()==batch.graph.count*2 and batch.motion.get_width()>141,
		"Three-dimensional contact, one independent motion channel per panel")
	return batch

func _show(tag:String,local:Vector3):
	var eye=game.camera.global_transform
	await rig.shot(tag+"-whole")
	var batch=await _hit(local,1)
	if not batch: return
	var cut=batch.cut
	signatures.append(hash(cut.remaining))
	rig.check(not cut.whole and cut.weight>0. and cut.weight<1.,"Local material loss")
	if movie:
		var orbit=func(_f:float): _viewpoint(middle,2.79,incline,distance)
		await Reel.run(rig,tag,149,orbit)
	else:
		await rig.shot(tag+"-held")
		await _time(9)
		await rig.shot(tag+"-start")
		await _time(16)
		await rig.shot(tag+"-drop")
		await _time(28)
		await rig.shot(tag+"-contact")
		await _time(89)
		await rig.shot(tag+"-after")
		await _time(63)
	rig.check(not game.hamlet.panels.active.has(batch) and batch.deposit.settled==batch.drawn.size(),
		"The deposit inherits every released piece")
	rig.check(game.camera.global_transform.is_equal_approx(eye),"Hold camera throughout the fall")
	await rig.shot(tag+"-rest")

func _stress():
	# [FICTIONAL] Collapse all storeys at once. Return to exactly this view,
	# then cut the surviving bay while the first debris is still moving.
	for pass_index in 3:
		if not await _scene(2,"estate"): return
		var size=house.mesh.get_meta("plot")
		incline=.50
		_viewpoint(middle,2.79,incline,distance)
		await rig.draw(12)
		var name="estate-"+str(pass_index)
		var target=Vector3(size.x*.31,1.47,-size.y*.455)
		await rig.shot(name+"-before")
		var batch=await _hit(target,2 if pass_index==0 else 1)
		if not batch: return
		var total=batch.graph.count
		var pile=batch.deposit
		if pass_index:
			rig.check(not batch.cut.whole,"Local edit retains load-bearing walls")
			if batch.cut.whole: return
			await _time(19 if pass_index==1 else 137)
			await rig.shot(name+"-cut")
			var follow=await _hit(Vector3(-size.x*.34,2.12,-size.y*.455),2)
			if not follow: return
			rig.check(follow.deposit==pile and follow.cut.number==2 and follow.cut.whole,
				"The second loss shares the same deposit")
		await _time(27)
		await rig.shot(name+"-drop")
		await _time(104)
		await rig.shot(name+"-rest")
		if pass_index==0:
			_viewpoint(Vector3(2.81,.86,-3.27),2.79,.325,8.36)
			await rig.draw(13)
			await rig.shot("aggregate")
		rig.check(game.hamlet.panels.active.is_empty() and pile.settled==total and
			not game.hamlet._lots.has(plot),"All %d loose pieces settle once"%total)
		if quick: break

func run(inspection):
	rig=inspection
	game=rig.game
	var config=game.cfg.duplicate()
	var optics=game.gfx.optics
	var vision=game.gfx.night_vision
	game._settings({night_vision=false,optics=0})
	movie="--motion" in rig.args
	quick="--short" in rig.args
	var stress="--fracture-load" in rig.args
	if stress: await _stress()
	for angle in ([] if stress else [0,1,2]):
		if not await _scene(4,"lodge"): break
		var span=house.mesh.get_meta("plot")
		var point=Vector3(span.x*[.33,-.31,.0][angle],1.02,-span.y*.467)
		if angle==2: point=Vector3(.0,house.mesh.get_aabb().end.y*.741,-span.y*.29)
		await _show(["left","right","ridge"][angle],point)
		if quick: break
	if not quick and not stress:
		rig.check(signatures.size()==3 and signatures[0]!=signatures[1] and signatures[0]!=signatures[2] and signatures[1]!=signatures[2],
			"Identical houses keep different walls and roof sections")
	game._settings({night_vision=vision,optics=optics})
	game.cfg=config
	await game._load_field(true)
	await rig.draw(6)
	rig.check(game.mode=="brief" and game.sim.time==0.,"Return to deployment")
