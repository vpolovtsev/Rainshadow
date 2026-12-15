extends RefCounted
# [FICTIONAL] Keep the camera on the same generated crossroads. A held
# Sandbox impact cuts the curb, then a second click reaches the same lip.
const Plan=preload("res://code/terrain/city_plan.gd")
var rig
var game
var lab
var landscape
var plan
var center:Vector2
var at:Vector2
var inlet:Vector2
var cover:Vector2
var movie:bool

func _visible() -> bool:
	# Compare data in the live graphics batches with its CPU animation.
	# The server used by the headless input tests has no graphics buffers.
	if rig.logic_only: return true
	var curb=game.hamlet.kerb
	var count=0
	for g in curb.groups.values():
		for i in g.coords.size():
			if g.paint[i].a<.11: continue
			if not g.poses[i].is_equal_approx(g.mm.get_instance_transform(i)): return false
			count+=1
	return count>12

func _nearest(point:Vector2,kind:int) -> Vector2:
	var best=Vector2.INF
	for g in game.hamlet.kerb.groups.values():
		if g.kind!=kind: continue
		for anchor in g.coords:
			var p=Vector2(anchor.x,anchor.z)
			if p.distance_squared_to(point)<best.distance_squared_to(point): best=p
	return best

func _view(point:Vector2,height:float,distance:float,bearing:float,tilt:float,key:String):
	rig._district_view(point,height,distance,bearing,tilt)
	await rig.draw(12)
	if key!="": await rig.shot(key)

func _study():
	await rig.choose("City")
	await rig.choose("Sandbox")
	await rig._field_ready("play")
	landscape=game.terrain
	lab=game.sim.sandbox
	await rig.key(KEY_K)
	var start=game.sim.tick
	await rig._lab_key("Heavy")
	if game.gfx.night_vision: await rig.key(KEY_F7)
	await rig.key(KEY_F3)
	rig.record("Kerb batches "+str(game.hamlet.kerb.groups.size())+" totals "+str(game.hamlet.kerb.counts))
	plan=Plan.new()
	plan.prepare(game.sim.ground.spokes,landscape.lanes)
	for v in plan.crossings:
		if v.z<15. or v.w<15.: continue
		var point=Vector2(v.x,v.y)
		if point.x>60. and point.y>60.: center=point
	rig.record("City crossing "+str(center)+" roads "+str(plan.roads.size())+" junctions "+str(plan.crossings.size()))
	rig.check(center.length()>55. and plan.crossings.size()>16,"Choose a connected crossroad")
	at=center+Vector2(9.815,3.611)
	inlet=_nearest(at,1)
	cover=_nearest(at,2)
	rig.record("Ironwork "+str(inlet)+" "+str(cover))
	rig.check(inlet.distance_to(at)<2. and cover.distance_to(at)<4.,"A gully at the channel and a cover in the road")
	await _view(center,1.45,46.36,-.823,.873,"square")
	await _view(center+Vector2(4.53,.0),.41,17.63,1.514,.193,"along")
	await _view(center+Vector2(5.52,3.698),.115,6.671,2.166,.448,"ramp")
	await _view(center+Vector2(5.511,.84),.028,5.91,.36,.488,"zebra")
	await _view(at,.052,6.494,2.041,.273,"kerb")
	await _view(inlet,.072,3.923,2.743,.467,"inlet")
	await _view(cover,.04,4.17,1.87,.591,"cover")
	await _view(at,.13,17.54,2.173,.606,"before")
	var click=rig.project(at)
	var old=landscape.earth_revision
	var y=landscape.height(at)
	await rig._frozen_click(click,true)
	rig.check(lab.shots==1 and start==game.sim.tick and lab.frozen and landscape.earth_revision>old and landscape.height(at)<y-.02,"A first edit cuts the curb while held")
	await rig.key(KEY_PERIOD)
	rig.check(game.sim.tick==start+1 and lab.frozen,"Advance the edit one tick at a time")
	var pieces=game.hamlet.kerb.moving
	rig.check(pieces.size()>5,"At least six pieces in flight")
	lab.hold(false)
	if movie: await rig._clip("split",12)
	else: await rig.draw(12)
	lab.hold(true)
	await rig.draw(6)
	rig.check(_visible() and not pieces.is_empty(),"CPU and drawn kerbs agree in flight")
	await rig.shot("lift")
	lab.hold(false)
	if movie: await rig._clip("rest",77)
	else: await rig.draw(77)
	lab.hold(true)
	await rig.draw(6)
	rig.record("Stones "+str(game.hamlet.kerb.counts)+" disabled "+str(game.hamlet.kerb.disabled.size())+" settled "+str(game.hamlet.kerb.changed))
	rig.check(game.hamlet.kerb.changed>6 and game.hamlet.kerb.moving.is_empty(),"The curb fragments and settles")
	rig.check(_visible(),"Local fragments match the settled graphics batches")
	await rig.shot("after")
	var seats=[]
	for layer in game.atmos.chips.patches:
		if layer.has("seal") and at.distance_to(layer.center)<.36:
			seats=layer.seal.spots
			rig.record("Broken course "+str(layer.center)+" "+str(seats.size()))
	rig.check(seats.size()>4,"Asphalt projects into the cut")
	await _view(at,.125,8.89,2.056,.288,"chips")
	await _view(at+Vector2(2.01,.0),.112,6.81,2.614,.357,"joint")
	await _view(at+Vector2(-.57,-3.18),.086,3.794,.413,.109,"lip")
	await _view(at+Vector2(-3.22,-1.715),.057,3.386,1.227,.01,"binder")
	await _view(at+Vector2(2.398,1.027),.032,4.316,-2.218,.189,"slab")
	await _view(at,.13,17.54,2.173,.606,"")
	var impact=at+Vector2(2.108,-.068)
	var last=landscape.earth_revision
	await rig._frozen_click(rig.project(impact),true)
	rig.check(lab.shots==2 and landscape.earth_revision>last and lab.frozen,"A second edit changes the first rim")
	lab.hold(false)
	if movie: await rig._clip("second",135)
	else: await rig.draw(135)
	lab.hold(true)
	await _view(at+Vector2(1.21,.0),.06,15.39,1.026,.736,"twice")
	await _view(at+Vector2(-1.23,.0),.08,9.392,-1.148,.207,"cut")
	rig.check(_visible(),"A second edit brings every GPU piece to the final pose")
	var gone=seats.filter(func(spot): return not spot.active).size()
	rig.record("Removed "+str(gone)+" of "+str(seats.size())+" projections")
	rig.check(gone>0 and gone<seats.size(),"The far lip survives a close second cut")
	rig.check(game.sim.tick==start+225,"Inspect both edits on the held clock")

func _rain():
	game.cfg.region=2
	game.cfg.weather=2
	game.cfg.light=2
	game.cfg.day_minutes=0
	await game._load_field(false,true)
	game.hidden=true
	await rig.draw(58)
	game.sim.sandbox.hold(true)
	await _view(center+Vector2(4.53,.0),.41,17.63,1.514,.193,"wet")
	await _view(at,.052,6.494,2.041,.273,"channel")
	await _view(inlet,.072,3.923,2.743,.467,"drain")
	await _view(cover,.04,4.17,1.87,.591,"iron")
	rig.check(game.terrain.rain!=null and game.sim.sandbox.frozen,"Inspect the same corner at a wet dusk")

# [FICTIONAL] A live input replay, uncapped. Measure the command, the next
# frames and the steady scene separately. No screenshots in timed windows.
func _measure_cut(spot:Vector2,seq:int):
	var pixel=rig.project(spot)
	var revision=landscape.earth_revision
	var first=lab.shots
	var ticks=game.sim.tick
	var times=PackedFloat64Array()
	times.resize(138)
	var send=0
	var stamp=Time.get_ticks_usec()
	for i in times.size():
		if i==24:
			rig.point(pixel,0,true)
			for down in [true,false]:
				var event=InputEventMouseButton.new()
				event.position=pixel
				event.global_position=pixel
				event.button_index=MOUSE_BUTTON_LEFT
				event.pressed=down
				event.ctrl_pressed=true
				rig.viewport.push_input(event,true)
			send=Time.get_ticks_usec()-stamp
		await rig.draw()
		var now=Time.get_ticks_usec()
		times[i]=(now-stamp)*.001
		stamp=now
	rig.check(lab.shots==first+1 and landscape.earth_revision>revision and game.sim.tick>ticks,
		"One live click reaches the pavement")
	var before=times.slice(4,24)
	var burst=Array(times.slice(24,42))
	var rest=times.slice(42)
	before.sort()
	rest.sort()
	rig.record("HIT %d at %s input %.2f ms / baseline %.2f / first %.2f / peak %.2f at %d / next 96 p95 %.2f / %.1f FPS"%[
		seq,spot,send*.001,before[before.size()/2],burst[0],burst.max(),burst.find(burst.max()),rest[91],96000./_sum(rest)])

static func _sum(data) -> float:
	var total=.0
	for x in data: total+=x
	return total

func _time_street():
	await rig.choose("City")
	await rig.choose("Sandbox")
	await rig._field_ready("play")
	await rig.key(KEY_F5)
	await rig._option("limit",0)
	await rig.choose("Done")
	await rig.draw(30)
	landscape=game.terrain
	lab=game.sim.sandbox
	await rig._lab_key("Heavy")
	await rig.key(KEY_F3)
	rig.check(Engine.max_fps==0 and not lab.frozen,"Uncapped live street edits")
	rig.record("Contact sampler %s"%("C++" if landscape._contacts else "GDScript"))
	var i=0
	# Six distinct paved locations followed by a second hit on the same rim.
	for entry in landscape.city.crossings:
		if entry.z<15. or entry.w<15.: continue
		var crossing=Vector2(entry.x,entry.y)
		if maxf(absf(entry.x),absf(entry.y))>187.: continue
		var location=crossing+Vector2(9.815,3.611)
		if i==0: location=Vector2(160.9447,156.5449)
		elif location.distance_to(Vector2(160.9447,156.5449))<12.: continue
		await _view(location,.13,17.54,2.173,.606,"")
		await rig.draw(39)
		await _measure_cut(location,i+1)
		await _measure_cut(location+Vector2(2.108,-.068),i+2)
		i+=2
		if i==12: break
	rig.check(i==12 and lab.shots==12,"Six pairs on different city corners")

func run(inspection):
	rig=inspection
	game=rig.game
	movie="--motion" in rig.args
	var original=game.cfg.duplicate()
	var vision=game.gfx.night_vision
	if "--time-cuts" in rig.args:
		await _time_street()
	else:
		await _study()
		if not movie: await _rain()
	if game.gfx.night_vision!=vision: await rig.key(KEY_F7)
	game.cfg=original
	await game._load_field(true)
	await rig.draw(5)
