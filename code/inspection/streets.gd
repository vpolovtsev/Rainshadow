extends RefCounted
# [FICTIONAL] Street study. The real Sandbox controls place an overhead run
# and two lights, then the held game clock drives the fall and the blackout.
const Cards=preload("res://code/desk/cards.gd")
const Scenery=preload("res://code/inspection/scenery.gd")
const Utilities=preload("res://code/hamlet/utilities.gd")
var rig
var game
var lab
var ui
var manager
var movie=false

func _spot() -> Vector2:
	var best=-INF
	var choice=Vector2.INF
	# Prefer a road edge, with an unobstructed view onto the two bases.
	for road in game.sim.ground.spokes:
		var a=Vector2(road.x,road.y)
		var b=Vector2(road.z,road.w)
		if absf(b.x-a.x)<26.: continue
		for i in range(0,ceili(a.distance_to(b)/6.)):
			var f=a.move_toward(b,i*6.)
			for side in [-1.,1.]:
				var p=f+Vector2(.0,5.14*side)
				if maxf(absf(p.x),absf(p.y))>242.: continue
				if lab.blocked(game.sim,p,PI*.5)!="": continue
				var zone=Rect2(p-Vector2(16.,8.),Vector2(34.,22.))
				if manager.overlaps(zone): continue
				var free=true
				for rect in game.sim.ground.houses:
					if rect.intersects(zone):
						free=false
						break
				if not free: continue
				for home in game.sim.starts:
					if home.distance_to(p)<72.: free=false
				if not free: continue
				var score=absf((b-a).normalized().x)*2.-absf(p.length()-136.)*.011
				var land=game.terrain
				for x in [-11.,-4.,.0,4.,11.]:
					var q=p+Vector2(x,0.)
					score-=absf(land.verge(q)-1.64)*.25+absf(land.height(q)-land.height(p))
				if score>best:
					best=score
					choice=p
	if choice.is_finite(): return choice
	var empty=Scenery.new()
	empty.lab=lab
	empty.game=game
	empty.sim=game.sim
	return empty._site()

func _view(p:Vector2,y:float,r:float,angle:float,tilt:float,label:String):
	rig._district_view(p,y,r,angle,tilt)
	await rig.draw(11)
	if not label.is_empty(): await rig.shot(label)

func _controls():
	await rig._lab_key("Scenery")
	await rig._lab_key("Forest")
	await rig._lab_key("Pine cabin")
	await rig._lab_key("Streets")
	var charts=Scenery.new()
	charts.lab=lab
	charts.ui=ui
	var count={}
	for item in lab.props.slots: count[lab.props.atlas(item)]=true
	rig.check(charts._table() and lab.category==lab.STREETS and lab.props.streets and count.size()==12 and
		Cards.scenery and ui.street_guide.visible and not ui.regions[0].visible,"All twelve street controls fit the fourth tab")
	await rig._lab_key("Twin lamps")
	await rig._lab_key("Scenery")
	rig.check(lab.title()=="Pine cabin" and lab.props.page==1 and not ui.street_guide.visible,"Return to the cabin page")
	await rig._lab_key("Streets")
	rig.check(lab.title()=="Twin lamps","Keep the selected street detail")
	await rig._lab_key("Wood poles")
	await rig.key(KEY_R)

func _place(label:String,p:Vector2,rotate=false):
	await rig._lab_key(label)
	if rotate: await rig.key(KEY_R)
	var before=lab.placed
	await rig.click(rig.project(p))
	var ok=lab.placed==before+1
	rig.check(ok,"Place "+label+" "+game.message)
	return manager.items[manager._id] if ok else {}

func _play(frames:int,label:String):
	var start=game.sim.tick
	lab.hold(false)
	if movie: await rig._clip(label,frames)
	else: await rig.draw(frames)
	lab.hold(true)
	await rig.draw(3)
	rig.check(game.sim.tick-start==frames,"Street clock "+label+" advanced "+str(game.sim.tick-start)+" of "+str(frames))

func _time(hour:int):
	var amount=roundi(fposmod(float(hour)-game.lighting.hour,24.))
	var key="+ 1 h"
	if amount>12:
		key="− 1 h"
		amount=24-amount
	for i in amount:
		await rig._lab_key(key)

func _pools(bulbs:PackedVector3Array):
	var total=0
	for lamp in game.hamlet._lights:
		if lamp.visible and lamp.position in bulbs and lamp.light_energy>1.: total+=1
	return total

func _study():
	await rig.choose("City")
	await rig.choose("Sandbox")
	await rig._field_ready("play")
	manager=game.hamlet.furniture
	lab=game.sim.sandbox
	ui=game.desk.lab_tools
	await rig.key(KEY_K)
	var first=game.sim.tick
	if game.gfx.night_vision: await rig.key(KEY_F7)
	await _controls()
	var p=_spot()
	rig.check(p.is_finite(),"Street test strip "+str(p))
	if not p.is_finite(): return
	await _view(p+Vector2(-3.,-.4),2.5,49.,.251,.58,"")
	var anchor=rig.project(p)
	rig.point(anchor)
	await rig.draw(5)
	var preview=game.reticle.preview
	rig.check(preview and preview.is_visible_in_tree() and preview.allowed and preview.preview_line and
		preview.current=="linewood","Two bases and three wires follow the street preview")
	await rig.shot("palette")
	var count=manager.spans.size()
	await rig.click(anchor)
	if manager.spans.size()!=count+1:
		rig.check(false,"Missing placed run "+game.message)
		return
	var link=manager.spans[-1]
	var left=manager.items[link.ends[0]]
	var right=manager.items[link.ends[1]]
	rig.check(absf(left.spot.distance_to(right.spot)-16.)<.002 and absf(left.spot.y-right.spot.y)<.01,
		"Rotated run rests on both feet")
	await _view(p,1.7,60.,.03,.88,"")
	var side=-signf(p.y) if absf(p.y)<6. and absf(p.y)>1. else 1.
	var lamp=await _place("Lantern",p+Vector2(-4.86,10.16*side))
	var twin=await _place("Twin lamps",p+Vector2(5.6,10.16*side))
	if lamp.is_empty() or twin.is_empty(): return
	rig.check(lab.placed==3 and lab.frozen and game.sim.tick==first,"All fixtures placed on a single frame")
	await rig.key(KEY_F3)
	await _view(left.spot,7.13,6.42,-.742,.054,"arm")
	await _view(lamp.spot,3.707,4.39,-.875,.084,"glass")
	await _view(twin.spot,6.265,8.052,1.027,.054,"bow")
	await _view(p,3.647,29.1,2.997,.153,"span")
	await rig.key(KEY_F3)
	await _time(22)
	await rig.key(KEY_F3)
	await _view(lamp.spot,3.707,4.39,-.875,.084,"light")
	await _view(twin.spot,6.265,8.052,1.027,.054,"pair")
	var bulbs=twin.lamps.duplicate()
	var eye=twin.spot+Vector2(-1.83,.03)
	await _view(eye,2.89,27.85,.173,.229,"lit")
	rig.check(game.lighting.sky_mat.get_shader_parameter("daylight")<.04 and game.lighting.last_sky==game.sim.time,"The sky changes on a frozen frame")
	rig.check(_pools(bulbs)==2 and _pools(lamp.lamps)==1 and game.hamlet._dark>.99,"Both shades and their neighbour light the held frame")
	await rig.key(KEY_F3)
	await rig._lab_key("Light")
	await rig.key(KEY_F3)
	var hit=game.camera.unproject_position(twin.node.transform*Vector3(.0,6.61,-1.845))
	await rig._frozen_click(hit)
	rig.check(twin.down and _pools(bulbs)==0 and _pools(lamp.lamps)==1 and lab.shots==1 and first==game.sim.tick and
		twin.node.get_instance_shader_parameter(&"loadout")< -1.5,"A direct shade click disconnects both pools on the held frame")
	if not twin.down: return
	await _play(87,"lamps")
	await rig.shot("dark")
	rig.check(twin.node.mesh==twin.damage and not game.hamlet.glazing.active.is_empty(),"Seated broken shade and released chips")
	var rim=twin.node.transform*Vector3(.0,6.451,-1.91)
	var bearing=atan2(twin.node.basis.y.x,twin.node.basis.y.z)
	await _view(Vector2(rim.x,rim.z),.189,3.68,bearing+PI-.478,.38,"shattered")
	await rig.key(KEY_F3)
	await _time(16)
	await rig.key(KEY_F3)
	await _view(Vector2(rim.x,rim.z),.189,3.68,bearing+PI-.478,.38,"daylight")
	await _view(p+Vector2(-3.688,.0),3.712,36.94,2.809,.406,"standing")
	rig.check(game.lighting.sky_mat.get_shader_parameter("daylight")>.94,"Daylight returns on a held frame")
	var end=game.camera.unproject_position(left.node.transform*Vector3(.0,6.2,.0))
	var pick=preload("res://code/sandbox_pick.gd").mark(game,end,game.camera.ground_at(end),false)
	rig.check(pick.contact.is_finite() and pick.pos.distance_to(left.spot)<.05 and pick.nearest>4.,"A clear view of the pole from "+str(game.camera.global_position))
	await rig._frozen_click(end)
	var snap=game.sim.tick
	rig.check(left.down and not right.down and link.open==1 and lab.shots==2 and lab.frozen,"A post and the three left ends are free")
	if not left.down: return
	await rig.key(KEY_PERIOD)
	rig.check(game.sim.tick==snap+1 and left.node.transform!=left.home and lab.frozen,"Step one frame into the fall")
	await _play(23,"release")
	var pose=left.node.transform
	var cable=link.strokes[2].points.duplicate()
	await rig.shot("falling")
	rig.check(pose==left.node.transform and cable==link.strokes[2].points and pose.basis.y.y<.9,"Post and line hold through a still")
	await _play(116,"slack")
	await rig.shot("down")
	rig.check(manager.falling.is_empty() and manager.loose.is_empty() and link.open==1 and
		right.home==right.node.transform and link.strokes[2].points[0].y<left.home.origin.y+1.14,"The far end stays up")
	var rest=left.node.transform*Vector3(0.,6.95,.0)
	await _view(Vector2(rest.x,rest.z),.389,6.77,-1.871,.283,"rest")
	await _view(right.spot,3.397,28.95,2.806,.193,"")
	await rig._frozen_click(rig.project(right.spot,2.1))
	await _play(123,"last")
	rig.check(right.down and link.open==3 and lab.shots==3 and manager.loose.is_empty(),"Second release has no suspended end")
	await rig.shot("both")

func _landscapes():
	for region in 5:
		game.cfg.region=region
		game.cfg.day_minutes=0
		game.cfg.light=1
		game.cfg.weather=1
		await game._load_field(false,true)
		game.hidden=true
		game.sim.sandbox.hold(true)
		manager=game.hamlet.furniture
		var tag=game.Book.REGIONS[region]
		var counts={}
		var closest=INF
		var mark
		var correct=true
		for item in manager.items.values():
			counts[item.key]=counts.get(item.key,0)+1
			if item.key in manager.HEADS: correct=correct and item.key==Utilities.POLES[region]
			if item.key in manager.BULBS: correct=correct and item.key==Utilities.LAMPS[region]
			if item.key!=Utilities.MARKS[region]: continue
			var grade=game.terrain.verge(item.spot)
			var score=absf(item.spot.length()-114.)
			correct=correct and grade>.47
			if score<closest:
				closest=score
				mark=item
		rig.record(tag+" spans "+str(manager.spans.size())+" props "+str(counts))
		rig.check(correct and mark!=null and not manager.spans.is_empty() and counts.has(Utilities.LAMPS[region]),
			"Connected runs, working lamps and a regional marker on "+tag)
		if not mark: continue
		var turn=mark.node.rotation.y
		if region in [0,1,3,4]: turn-=PI*.5
		var eye=turn+PI*.5+(.59 if region==2 else .321)
		var angle=Vector2(sin(eye),cos(eye))
		var where=mark.spot-angle*1.16
		await _view(where,mark.height*.41,9.5,eye,.148,"marker-"+tag)
		if not manager.spans.is_empty():
			var best=INF
			var link
			for line in manager.spans:
				var length=line.strokes[0].width
				var p=manager.items[line.ends[0]].spot
				var score=absf(length-18.)+absf(p.length()-104.)*.051
				if score<best:
					best=score
					link=line
			var post=manager.items[link.ends[0]]
			var next=manager.items[link.ends[1]]
			var toward=next.spot.direction_to(post.spot)
			var bearing=atan2(toward.x,toward.y)
			await _view(post.spot.lerp(next.spot,.321),3.518,28.8,bearing+(-.37 if region==1 else .594),.184,"street-"+tag)

func run(inspection):
	rig=inspection
	game=rig.game
	movie="--motion" in rig.args
	var original=game.cfg.duplicate()
	var vision=game.gfx.night_vision
	await _study()
	if game.gfx.night_vision!=vision: await rig.key(KEY_F7)
	if not movie: await _landscapes()
	game.cfg=original
	await game._load_field(true)
	await rig.draw(5)
