extends "res://code/inspection/skyline.gd"
# [FICTIONAL] Drive actual orders through ordinary scenery. The replay
# moves the camera and stops the clock, never the contacts or the driver.
const Reel=preload("res://code/inspection/take.gd")
var lab
var lane
var unit
var serial=0
var prefix=""
var movie=false

func _front()->float:
	return unit.pos.y-lane.center.y

func _lens(at:Vector2,angle:float,pitch:float,distance:float,height:float):
	rig._district_view(at,height,distance,angle,pitch)

func _show(name,at:Vector2,angle:float,pitch:float,distance:float,height:float):
	_lens(at,angle,pitch,distance,height)
	await rig.draw(10)
	await rig.shot(prefix+"-"+name)

func _advance(z:float):
	lab.hold(false)
	for i in 340:
		if _front()<=z: break
		await rig.draw()
	lab.hold(true)
	await rig.draw(2)
	rig.record("%s tick %d depth %.2f speed %.2f"%[prefix,game.sim.tick,_front(),unit.vel.length()])
	rig.check(_front()<=z,"Reach %.1f on the lane"%z)

var tape={}
var stored_version=-1
var layout:Vector4
var zero=Vector2.ZERO
var facing=.0
var rows=[]
const Cross=preload("res://code/sim/crossing.gd")

func _track(_index:int):
	var version=0
	var offset=zero
	var yaw=facing
	var item=game.hamlet.parking.rolled.get(lane.car)
	if item:
		var sheet=item.node.get_meta(&"pressed")
		version=sheet.version
		offset+=sheet.shift
		yaw+=sheet.twist
		if rows.is_empty() or version!=stored_version:
			stored_version=version
			var bytes=PackedByteArray()
			for cell in sheet.strain: bytes.append(roundi(cell.y*255.))
			tape.cells.append(Marshalls.raw_to_base64(bytes))
	var at=(unit.pos-offset).rotated(yaw)
	var theta=unit.yaw-yaw
	# One small row per film frame, including frames after contact.
	rows.append([tape.cells.size()-1,roundi(at.x*1000.),roundi(at.y*1000.),roundi(theta*1000.),
		roundi(unit.vel.length()*1000.),game.sim.tick])

func _track_start():
	stored_version=-1
	layout=Cross.frame(unit)
	zero=lane.at
	facing=PI*.5 if serial==0 else .0
	rows=[]
	var size=game.hamlet.plot(["saloon","van","wagon"][serial])
	tape={tag=prefix,width=size.x,length=size.y,
		drums=[layout.x,layout.y,layout.z,layout.w],cells=[""]}

func _track_end():
	rig.check(tape.cells.size()>1 and rows.size()==168,"Grid follows "+str(rows.size())+" draws")
	if rig.logic_only: return
	tape.frames=rows
	var file=FileAccess.open(rig.base.path_join(prefix+".json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(tape))
	file.close()

func _film():
	_track_start()
	lab.hold(false)
	await rig.draw(31)
	lab.hold(true)
	await rig.draw(3)
	var shoot=func(f):
		var depth=_front()
		var lead=smoothstep(-3.72,5.74,depth)*.885
		var z=clampf(depth-1.27+lead,-10.43,4.83)
		z=lerpf(z,2.,.744*smoothstep(-4.13,.73,depth)*(1.-smoothstep(2.37,6.6,depth)))
		var angle=[-1.956,-1.84,-1.34][serial]
		var tilt=[.235,.18,.343][serial]
		var lens=[11.67,11.42,13.787][serial]
		var p=lane.center+Vector2(.0,z)
		_lens(p,angle+.531*f,tilt+.044*f,lens-1.2*sin(f*PI),.79+.42*f)
	await Reel.run(rig,prefix,168,shoot,_track)
	_track_end()
	await _advance(-16.9)

func _drive():
	var prev=game.sim.tick
	await rig.key(KEY_PERIOD)
	rig.check(lab.frozen and game.sim.tick==prev+1 and unit.travel>.0,"Step the ordered tank once")
	await _show("original",lane.at,-1.221,.302,7.72,.447)
	await _show("start",lane.at,-2.04,.288,13.42,1.06)
	await _advance(5.125)
	await _show("lead",lane.at,-1.79,.121,7.6,.678)
	await _advance(2.331)
	await _show("press",lane.at,1.729,.139,8.2,.66)
	await _advance(-1.363)
	await _show("heel",lane.at,-.723,.197,8.25,.64)
	await _advance(-4.785)
	await _show("drop",lane.center+Vector2(0.,-7.),-1.828,.164,11.2,1.17)
	await _advance(-9.8)
	await _show("post",lane.center+Vector2(0.,-11.),-1.823,.287,12.1,.983)
	await _advance(-16.91)
	await _show("scar",lane.at,-1.221,.302,7.72,.447)
	await _show("flank",lane.at,2.742,.191,6.981,.491)
	await _show("plan",lane.at,.031 if serial==0 else 1.652,1.323,8.113,.24)
	await _show("end",lane.center+Vector2(0.,-6.),-1.742,.583,24.533,.55)
	var where=lane.center+Vector2(.49,-8.84)
	await _show("detail",where,-1.556,.539,11.783,.461)

func _cross_lane(index):
	serial=index
	prefix=["saloon","van","estate"][index]
	game._sandbox_tool("lab_force",[0,2,3][index])
	var before=lab.placed
	var score=game.sim.players[0].credits
	var stamp=game.terrain.earth_revision
	var incidents=game.sim.ground.crossing.touched
	await rig.key(KEY_I)
	await rig.draw(7)
	rig.check(lab.frozen and lab.placed==before+4 and lab.lanes.size()==index+1,"Prepare "+prefix+" lane "+game.message)
	if lab.lanes.size()<=index: return false
	lane=lab.lanes.back()
	unit=game.sim.entities.get(lane.unit)
	if not unit: return false
	rig.record("%s at %s order %s speed %.4f"%[prefix,lane.center,unit.order,unit.pace])
	rig.check(unit.order=="move" and unit.faction==lab.force and game.ids==[unit.id] and game.tool=="select",
		"Drive the selected faction on a normal move order")
	rig.check(not game.sim.ground.open(lane.at) and game.sim.ground.open(lane.at,true),"Only the heavy route goes through")
	if index==0 and not movie:
		await rig.shot("course")
		await rig.key(KEY_F3)
	if movie: await _film()
	else: await _drive()
	var item=game.hamlet.parking.rolled.get(lane.car)
	rig.check(item and item.version>1 and item.node.has_meta(&"pressed") and
		item.images.size()==2 and item.node.is_visible_in_tree(),"One persistent deformed vehicle")
	if item:
		var mean=item.node.get_meta(&"fold").w
		rig.record("%s %s versions mean %.4f panes %d"%[prefix,item.version,mean,item.panes.size()])
		rig.check(mean>.103 and mean<.913 and item.panes.size()>0 and game.sim.ground.open(lane.at),"Broken glass, weight and open road")
		var post=game.hamlet.furniture.items.get(lane.post)
		rig.check(post and post.down and post.lamps.is_empty(),"Roadside fitting down with no light pool")
		if lane.wall:
			var wall=game.hamlet._wall_by_strip.get(lane.wall)
			rig.check(wall and wall.seen.has(1) and wall.seen.has(0) and wall.seen==wall.strip.spans,"Only the crossed bays leave the wall")
		if lane.stack:
			var contacts=0
			for piece in game.hamlet.toppled.pieces:
				if piece.has("batch"): contacts=maxi(contacts,piece.batch.shoves)
			rig.check(contacts>0,"Moving hull maintains contact with loose rolls %d"%contacts)
			rig.check(not game.sim.ground.stock.has(lane.stack) and not game.hamlet.yards.fixtures.has(lane.stack),"Free the stack")
	rig.check(game.sim.ground.crossing.touched>=incidents+3 and score==game.sim.players[0].credits and stamp==game.terrain.earth_revision,
		"No crater, spending or fire order during the drive")
	return true

func _return_pass(parked):
	var sheet=parked.node.get_meta(&"pressed")
	var entry=sheet.weight
	var first=sheet.bed.duplicate()
	await rig._study_point(lane.center,.0,1.34,71.,.0)
	await rig.click(rig.project(lane.start),MOUSE_BUTTON_RIGHT)
	rig.check(unit.order=="move" and unit.dest.distance_to(lane.start)<.82,"Queue the return order with a right-click")
	lab.hold(false)
	for k in 392:
		if _front()>9.: break
		await rig.draw()
	lab.hold(true)
	await rig.draw(4)
	var stable=true
	for i in first.size(): stable=stable and sheet.bed[i]<=first[i]+.0001
	rig.check(stable and sheet.weight>entry+.012 and _front()>9. and
		game.hamlet.parking.rolled[lane.car].node==parked.node,
		"Same shell after both passes %.4f to %.4f"%[entry,sheet.weight])
	await _show("return",lane.at,-1.221,.302,7.72,.447)

func _find_tree():
	var ground=game.sim.ground
	var nearest=INF
	var p=Vector2.INF
	var rng=RandomNumberGenerator.new()
	rng.seed=13
	for s in ground.crossing.shapes.values():
		if s.kind!=&"plant" or s.index not in [1,2,3,5,6]: continue
		var at=s.spot
		if at.length()>game.sim.half*.893 or at.length()<31.: continue
		var start=at+Vector2(.0,10.)
		var finish=at+Vector2(.0,-16.)
		if not ground.clear_path(start,finish,true): continue
		if not lab.blocked(game.sim,start,.0).is_empty(): continue
		var score=at.length()*.005+game.terrain.verge(at)*.263+rng.randf()*.13
		if s.index in [1,2]: score+=.367
		if score>=nearest: continue
		var clear=true
		for near in ground.crossing._near(at,20.,true):
			if near==s or near.index in [0,4] and near.kind==&"plant": continue
			var d=near.spot-at
			if absf(d.x)<4.14 or (d.x>0. and absf(d.y)<7.214):
				clear=false
				break
		if clear:
			nearest=score
			p=at
	return p

func _forest():
	_hour(13.6)
	game._sandbox_tool("lab_force",1)
	game._sandbox_tool("lab_tab",lab.UNITS)
	var point=_find_tree()
	rig.check(point.is_finite(),"Find a planted tree beside an open route")
	if not point.is_finite(): return
	prefix="grove"
	lane={center=point}
	var start=point+Vector2(.0,10.)
	var finish=point+Vector2(.0,-16.)
	var original=game.growth.stands.revision
	var placed=lab.placed
	await rig._study_point(point,.0,1.33,74.,.0)
	game._sandbox_tool("lab_place",2)
	await rig.click(rig.project(start))
	rig.check(lab.placed==placed+1,"Place a fourth tank at the edge of the grove")
	if lab.placed==placed: return
	unit=game.sim.entities[lab.last]
	await rig.click(rig.project(finish),MOUSE_BUTTON_RIGHT)
	await _show("start",point+Vector2.DOWN*4.48,1.944,.225,19.86,2.282)
	await _advance(3.06)
	await _show("fall",point,1.96,.241,16.22,2.226)
	await _advance(1.47)
	await _show("down",point,1.784,.246,14.93,1.83)
	await _advance(-14.9)
	lab.hold(false)
	await rig.draw(56)
	lab.hold(true)
	await _show("rest",point+Vector2.UP*2.,1.14,.317,15.31,1.26)
	var rooted=false
	for piece in game.growth.timber.pieces:
		if piece.location().distance_to(point)<.05 and piece.tree:
			rooted=piece.grounded and piece.travel.z<-.41
	rig.check(rooted and game.growth.stands.revision>original,"The struck trunk and its own crown settle in the direction of travel")

func run(inspection):
	rig=inspection
	game=rig.game
	var config=game.cfg.duplicate()
	var optics=game.gfx.optics
	var vision=game.gfx.night_vision
	game._settings({night_vision=false,optics=0})
	movie="--motion" in rig.args
	game.cfg.region=0
	game.cfg.weather=1
	game.cfg.day_minutes=0
	await rig.choose("Sandbox")
	await rig._field_ready("play")
	lab=game.sim.sandbox
	await rig.key(KEY_K)
	if movie: await rig.key(KEY_F3)
	for i in 3:
		_hour([15.44,10.06,16.08][i])
		if not await _cross_lane(i): break
		if i==0 and not movie and game.hamlet.parking.rolled.has(lane.car):
			await _return_pass(game.hamlet.parking.rolled[lane.car])
	if not movie: await _forest()
	game._settings({night_vision=vision,optics=optics})
	game.cfg=config
	await game._load_field(true)
	await rig.draw(6)
	rig.check(game.mode=="brief" and game.sim.time==0.,"Return to deployment")
