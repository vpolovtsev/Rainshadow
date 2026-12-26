extends RefCounted
# [FICTIONAL] Test through the same controls and held steps as Sandbox.
const Cut=preload("res://code/terrain/trench.gd")
var rig
var game
var lab
var sim
var site
var men
var at:Vector2
var yaw:float


func _advance(n:int,rate=3):
	game.action("lab_rate",rate)
	await rig.draw(n)
	lab.hold(true)
	await rig.draw(3)


func _scene(label:String,height:float,d:float,az:float,el:float,x=.0,z=.0):
	var p=at+Vector2(x,z).rotated(-yaw)
	var ground=game.terrain.cut_depth(p)
	rig._district_view(p,height-ground,d,yaw+az,el)
	await rig.draw(10)
	if label: await rig.shot(label)


func _locate():
	yaw=sim.home_yaw+.361
	lab.structures=true
	lab.site=5
	var axis=Vector2.RIGHT.rotated(-yaw)
	for slot in [Vector2(-24,-39),Vector2(27,-43),Vector2(35,-23),Vector2(-38,-22),Vector2(50,-22)]:
		at=sim.starts[0]+slot.rotated(-sim.home_yaw)
		if lab.blocked(sim,at,yaw) or lab.blocked(sim,at+axis*11.,yaw): continue
		if not sim.ground.open(at-axis*5.72) or not sim.ground.open(at+axis*5.72): continue
		if game.terrain._verge_script(at)<5.: continue
		return true
	return false


func _build():
	var ground=game.terrain.height(at)
	lab.building_up=true
	var issued=lab.place(sim,at,yaw)
	rig.check(not issued,"Order a field trench "+issued)
	if issued: return false
	site=sim.entities[lab.last]
	await rig.draw(3)
	await _scene("stake",.093,12.63,.617,.704)
	await _advance(24)
	var half=game.terrain.height(at)
	await _scene("dig",.093,12.63,.617,.704)
	await _advance(42)
	await rig.shot("lining")
	await _advance(37)
	var below=game.terrain.height(at)
	var real=game.nodes[site.id]
	rig.record("Location %s heading %.4f grade %.4f   /   %.4f   /   %.4f"%[at,yaw,ground,half,below])
	rig.check(half<ground-.24 and below<half-.21 and below<ground-1.02 and is_equal_approx(site.progress,1.),"Builders lower the bed in stages")
	rig.check(real.visible and absf(real.global_position.y-ground)<.03 and game.hamlet._excavated[site.id]==Cut.STAGES,"Lining follows original elevation")
	await rig.shot("open")
	await _scene("ramp",-.29,7.19,1.573,.315,.78)
	await _scene("boards",-.588,4.07,1.067,.71,-.415)
	await _scene("plan",.015,11.443,.0,1.521)
	return await _post()


func _post():
	lab.building_up=false
	lab.structures=false
	lab.role=0
	lab.force=0
	var issued=lab.place(sim,at+Vector2(10.27,.267).rotated(-yaw),yaw+PI*.5)
	rig.check(not issued,"Post a foot section by the east ramp "+issued)
	if issued: return false
	men=sim.entities[lab.last]
	game.ids.assign([men.id])
	await _advance(14)
	return true


func _enter(first:bool):
	await _scene("",.319,16.67,.583,.824)
	if first: await rig.key(KEY_G)
	var pixel=rig.project(at,.899)
	await rig.click(pixel,MOUSE_BUTTON_LEFT if first else MOUSE_BUTTON_RIGHT)
	rig.check(men.entering==site.id,"G and click" if first else "Return with right-click")
	if men.entering!=site.id: return false
	await _advance(35)
	if first: await rig.shot("approach")
	await _advance(57)
	if first:
		await _scene("step",.382,9.25,.211,.455,3.72)
		await _advance(46)
		await _scene("file",.503,11.29,1.125,.587,2.031)
	await _advance(113 if first else 140,4)
	var group=game.nodes[men.id]
	var safe=0
	var settled=0
	for i in men.count:
		var actor=group.members[i]
		var local=(actor.location-at).rotated(yaw)
		var bottom=game.terrain.cut_depth(actor.location)
		rig.record("Member %d %s depth %.4f standing Y %.4f"%[i,local,bottom,actor.global_position.y])
		if actor.visible and bottom<-.78: safe+=1
		if group.crossing and actor.carriage in group.crossing.entered: settled+=1
	rig.check(men.dug_in and men.room==site.id and safe==men.count and settled==men.count,"Everyone reaches a post below grade   /   %d of %d, %d settled"%[safe,men.count,settled])
	return men.dug_in


func _exercise():
	if not await _build(): return
	if not await _enter(true): return
	await _scene("muster",.0,9.304,.0,1.428)
	await _scene("inside",.059,5.621,1.452,.259)
	await _scene("watch",.346,7.31,3.338,.145)
	await _scene("",.21,15.8,.531,.737)
	await rig.key(KEY_F3)
	await rig.shot("selected")
	await rig.key(KEY_U)
	var room=sim.quarters.rooms[men.room]
	rig.check(room.working,"Fortify the occupied position with U")
	await _advance(77)
	await rig.shot("ordering")
	await rig.key(KEY_F3)
	await _scene("bags",.25,9.921,3.974,.526)
	await _advance(121)
	var sacks=game.company.garrisons.signs.get(site.id)
	rig.check(men.fortified and sacks and sacks.parts.size()==2 and sacks.bank.rows.size()==29 and sacks.stage==1.,"29 sacks follow the two banks")
	await rig.shot("raised")
	await _scene("fortified",.138,10.48,-.385,.477)
	await _scene("elbow",.2,3.79,-.51,.273)
	await _scene("sight",.47,5.311,3.052,.147)
	await _scene("gutter",-.081,4.832,-1.794,.318,-.341,.19)
	lab.impact=0
	var target=at+Vector2(2.,-42.).rotated(-yaw)
	var watch=game.nodes[men.id].observation
	var before=watch.flashes
	await _scene("",.44,8.83,4.443,.267)
	lab.fire(sim,target,0,men.id)
	game.action("lab_rate",1)
	for tick in 124:
		await rig.draw()
		if watch.flashes>before: break
	lab.hold(true)
	var muzzle=watch.last
	var displacement=.0
	if muzzle.is_finite():
		var p=Vector2(muzzle.x,muzzle.z)
		displacement=muzzle.y-game.terrain.height(p)
	rig.record("Muzzle %s height above bank %.3f"%[muzzle,displacement])
	rig.check(watch.flashes==before+1 and displacement>.066,"A raised member fires from above the lip")
	await rig.shot("rifle")
	await _advance(7,1)
	await _scene("smoke",.328,7.42,.596,.321)
	await rig.key(KEY_G)
	await _advance(51)
	await rig.shot("leaving")
	await _advance(116,4)
	rig.check(not men.room and not men.dug_in and not game.nodes[men.id].crossing and room.progress==1.,"Walk out without abandoning the sandbags")
	await _scene("empty",.4,14.38,.314,.63,3.3)
	if not await _enter(false): return
	rig.check(men.fortified,"Resuming occupancy restores prepared protection")
	await _scene("relief",.38,11.48,-2.473,.872)
	var victim=game.nodes[men.id].members[1]
	var count=men.count
	lab.impact=1
	lab.fire(sim,victim.location,men.id,0,victim.global_position+Vector3.UP*1.2)
	await _advance(83)
	rig.check(men.count<count and men.count>0 and not game.company.fallen.entries.is_empty(),"Partial losses stay in the open trench")
	for body in game.company.fallen.entries:
		var p=body.center()
		var q=(Vector2(p.x,p.z)-at).rotated(yaw)
		var height=p.y-game.nodes[site.id].global_position.y
		rig.record("Landing %s relative height %.3f"%[q,height])
		rig.check(absf(q.y-Cut.bend(q.x))<.56 and height<-.33,"A fallen member remains inside the trench")
	await rig.shot("fallen")
	await _scene("worn",-.168,6.48,.526,.72)
	lab.impact=2
	lab.fire(sim,at,site.id)
	await _advance(9)
	await _scene("collapse",.412,13.71,.964,.672)
	await _advance(117,4)
	rig.check(not men.dug_in and not men.room and not sim.quarters.rooms.has(site.id) and not game.company.garrisons.signs.has(site.id) and
		game.terrain.cut_depth(at)<-1.,"Destroying the lining evacuates survivors and leaves the earthwork")
	await rig.shot("ruin")
	await _scene("scar",-.07,10.62,-.786,.937)


func _film():
	lab.building_up=true
	var error=lab.place(sim,at,yaw)
	rig.check(not error,"Build on the live field "+error)
	if error: return
	site=sim.entities[lab.last]
	await rig.draw(4)
	await _scene("",.079,12.567,.713,.643)
	await rig.take("cut",105,3,-.257)
	if not await _post(): return
	await _scene("",.582,15.0,.628,.663,3.91)
	await rig.key(KEY_G)
	await rig.click(rig.project(at,.86))
	rig.check(men.entering==site.id,"Walk to the ramp")
	await rig.take("approach",103,3,-.527)
	await _scene("",.41,9.67,1.14,.521,2.136)
	await rig.take("file",123,3,-.475)
	await _scene("",.069,10.459,.0,1.37)
	await rig.take("posts",76,3,-.151)
	await _advance(84)
	await rig.key(KEY_U)
	await _scene("",.28,10.701,3.945,.598)
	await rig.take("bags",105,4,-.651)
	rig.check(men.fortified,"Fortified on camera")
	var watch=game.nodes[men.id].observation
	var flashes=watch.flashes
	await _scene("",.442,7.086,4.426,.206)
	lab.impact=0
	lab.fire(sim,at+Vector2(2.,-42.).rotated(-yaw),0,men.id)
	await rig.take("salvo",79,1,-.056)
	rig.check(watch.flashes>flashes,"The shot leaves an infantry socket")
	await _advance(69)
	await _scene("",.046,10.621,.461,.983)
	var actor=game.nodes[men.id].members[1]
	lab.impact=1
	lab.fire(sim,actor.location,men.id,0,actor.global_position+Vector3.UP*1.23)
	await rig.take("inside",96,3,-.346)
	rig.check(not game.company.fallen.entries.is_empty() and men.count>0,"Members remain after an impact")
	await _scene("",.306,12.239,-.616,.837)
	lab.impact=2
	lab.fire(sim,at,site.id)
	await rig.take("timbers",137,3,.375)
	rig.check(not men.dug_in and game.terrain.cut_depth(at)<-1.,"Evacuated after collapse")


func run(owner):
	rig=owner
	game=rig.game
	await rig.choose("Sandbox")
	await rig._field_ready("play")
	await rig.key(KEY_K)
	sim=game.sim
	lab=sim.sandbox
	game.set_hour(15.82)
	if game.gfx.night_vision: await rig.key(KEY_F7)
	await rig.key(KEY_V)
	await rig.key(KEY_F3)
	var found=_locate()
	rig.check(found,"Find open ground for both ramps")
	if found:
		if "--motion" in rig.args: await _film()
		else: await _exercise()
	if game.hidden: await rig.key(KEY_F3)
	await rig.key(KEY_P)
	await rig.choose("Change setup")
	await rig.choose("Leave")
	await rig._field_ready("brief")
