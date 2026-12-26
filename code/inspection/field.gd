extends RefCounted
# [FICTIONAL] Reproduce a small course on every map. Use real selection,
# placement, orders, collision, terrain, time controls, weather and lighting.
const Cover=preload("res://code/sim/field_cover.gd")
const NAMES=["village","forest","city","desert","tundra"]
const TAGS=["stone","hedge","fence"]
var rig
var game
var sim
var lab
var world
var zone
var rows
var origin
var angle
var name
var infantry
var tank
var start_tick=0


func _view(label:String,at:Vector2,height:float,dist:float,bearing:float,tilt:float):
	rig._district_view(at,height,dist,bearing,tilt)
	await rig.draw(11)
	if not label.is_empty(): await rig.shot(label)


func _local(x:float,z:float):
	return origin+Vector2(x,z).rotated(-angle)


func _locate():
	lab.category=lab.COVER
	lab.props.select_region(zone)
	var home=sim.starts[0]
	for slot in [Vector2(-22,-23),Vector2(20,-29),Vector2(-25,-12),Vector2(33,-17),Vector2(-18,-35),Vector2(36,6),Vector2(-35,7),Vector2(-24,23)]:
		origin=home+slot.rotated(-sim.home_yaw)
		for turn in [.0,PI*.5,PI,PI*1.5]:
			angle=sim.home_yaw+turn
			var good=true
			for k in 3:
				lab.props.choice=k
				if lab.blocked(sim,_point(k),angle): good=false
			for i in range(-19,14):
				if not sim.ground.open(_local(.0,i),true): good=false
			if good: return true
	return false


func _point(k):
	return [_local(10.56,-4.5),_local(.0,-9.3),origin][k]


func _stage():
	rows=[]
	for k in 3:
		lab.props.choice=k
		var at=_point(k)
		var count=world.entries.size()
		var reason=lab.place(sim,at,angle)
		rig.check(reason.is_empty(),"Place "+lab.title()+" "+reason)
		if reason: return false
		game.growth.clear_lot(lab.footprint(at,angle),true)
		game._obstacles()
		var fresh=world.entries.slice(count)
		rows.append(fresh)
		rig.check(fresh.size()==Cover.length_of(k,zone),"Visible pieces match colliders")
	lab.category=lab.UNITS
	game.action("lab_select",null)
	await rig.draw(6)
	return true


func _cards():
	for kind in 3:
		var n=rows[kind].size()
		var center=rows[kind][n/2].item
		var pos=center.spot
		var az=angle+([.598,.719,.762][kind])
		var height=center.size.y*[.473,.471,.48][kind]
		var dist=[7.36,4.793,5.767][kind]
		if kind==0 and zone==2: dist=5.31
		if kind==2 and zone==2: dist=6.82
		if kind==0 and zone==3: dist=8.361
		var tilt=[.315,.267,.242][kind]
		await _view(name+"-"+TAGS[kind],pos,height,dist,az,tilt)
		await _view(name+"-back-"+TAGS[kind],pos,height,dist*1.26,az+2.136,tilt+.169)
	await _view(name+"-plot",_local(2.7,-4.25),.32,33.56,angle+.627,.683)


func _load(i:int):
	zone=i
	name=NAMES[zone]
	game.cfg.region=i
	game.cfg.weather=1
	game.cfg.light=1
	game.cfg.seed=17091
	game.cfg.start_seed=0
	game.cfg.day_minutes=0
	await game._load_field(false,true)
	sim=game.sim
	lab=sim.sandbox
	world=game.hamlet.outdoors
	lab.hold(true)
	game.hidden=true
	game._update_ui()
	game.set_hour([15.72,9.36,15.42,16.315,10.17][zone])
	await rig.draw(7)
	rig.record("SURVEY %s pieces %d, groups %d, hard barriers %d"%[name,world.entries.size(),sim.ground.field.group_count,world.hard.size()])
	if not _locate():
		rig.check(false,"Find open ground for "+name)
		return false
	rig.record("Course %s %.3f"%[origin,angle])
	return await _stage()


func _advance(n:int,rate=3):
	game.action("lab_rate",rate)
	await rig.draw(n)
	lab.hold(true)
	await rig.draw(3)


func _tools():
	game.hidden=false
	game._update_ui()
	await rig.draw(4)
	var panel=game.desk.lab_tools
	await rig.click(panel.categories[lab.COVER].get_global_rect().get_center())
	rig.check(lab.props.field and lab.props.slots.size()==3,"Sixth tab opens cover palette")
	for n in 5:
		await rig.click(panel.regions[n].get_global_rect().get_center())
		rig.check(lab.props.page==n and panel.cards[2].art_index==49+n*3,"Field cards on "+NAMES[n])
	await rig.click(panel.regions[2].get_global_rect().get_center())
	await rig.click(panel.cards[2].get_global_rect().get_center())
	var p=rig.size*Vector2(.668,.669)
	rig.point(p)
	await rig.draw(3)
	rig.record("Placement %s at %s, UI %s projection %s"%[game.tool,p,game.reticle._over_ui,game.reticle.point])
	rig.check(game.tool=="place" and game.reticle.preview and game.reticle.preview.subject.get_child_count()==5,"Chain-link ghost")
	await rig.shot("palette")
	await rig.key(KEY_R)
	if game.reticle.preview: rig.check(not is_zero_approx(game.reticle.preview_yaw),"Turn a run with R")
	await rig.key(KEY_V)
	await rig.click(panel.categories[lab.UNITS].get_global_rect().get_center())
	game.hidden=true
	game._update_ui()
	await rig.draw(4)


func _seek(film=false):
	lab.category=lab.UNITS
	lab.role=0
	lab.force=zone%4
	var problem=lab.place(sim,_local(.0,7.147),angle)
	rig.check(not problem,"Place a foot section "+problem)
	if problem: return
	infantry=sim.entities[lab.last]
	game.ids.assign([infantry.id])
	await _advance(9)
	await _view("",_local(.0,1.93),.413,16.97,angle+.237,.73)
	var click=rig.project(origin,.612)
	if not film:
		game.hidden=false
		game._update_ui()
		rig.point(click)
		await rig.draw(7)
		await rig.shot("near-side")
	await rig.click(click,MOUSE_BUTTON_RIGHT)
	rig.check(infantry.get("screen",-1)==rows[2][2].item.id,"Right-click selects the middle bay on the approach side")
	game.hidden=true
	game._update_ui()
	if film:
		await _view("",_local(.0,4.73),.71,12.611,angle+1.103,.348)
		await rig.take("line",137,3,.428,Vector2(.0,-3.231).rotated(-angle))
	else:
		await _advance(93)
	await _advance(57)
	var dir=sim.ground.field.protection(infantry.pos,_local(0.,-2.))
	var open=sim.ground.field.protection(infantry.pos,_local(0.,10.))
	rig.check(is_equal_approx(dir,game.Book.rules.fence_multiplier) and is_equal_approx(open,1.),"Standing screen protects only the facing side")
	if not film:
		await _view("sheltered",_local(.0,1.499),.751,8.713,angle+.889,.197)
		await _view("flank",_local(.0,1.243),.748,7.83,angle+2.683,.134)
		game.hidden=false
		game._update_ui()
		await rig.draw(4)
		await rig.shot("shelter-ui")
		game.hidden=true
		game._update_ui()
	var cue=game.company.frames[infantry.id].node.observation
	var count=cue.flashes
	await _view("",_local(.0,1.154),1.051,6.394,angle+1.996,.123)
	if not film: await rig.shot("low-rail")
	lab.impact=0
	lab.fire(sim,_local(1.132,-23.53),0,infantry.id)
	if film:
		await rig.take("cover",92,1,-.647)
	else:
		game.action("lab_rate",1)
		for i in 122:
			await rig.draw()
			if cue.flashes>count: break
		lab.hold(true)
		await rig.shot("over-rail")
		await _advance(7,1)
		await rig.shot("over-rail-smoke")
	rig.check(cue.flashes==count+1,"Rifle clears the fence and fires from a standing shoulder")
	if cue.flashes>count:
		rig.record("Visible shot from member %d at %s above rail center %s"%[cue.index,cue.last,game.terrain.height(origin)+rows[2][2].item.size.y])
		rig.check(cue.last.y>game.terrain.height(origin)+rows[2][2].item.size.y,"Observed muzzle above the timber")
	sim.order([infantry.id],"move",_local(-9.,6.))
	await _advance(52,5)


func _natural():
	var best=[INF,INF,INF]
	var choose=[null,null,null]
	var zone_land=game.terrain
	for entry in world.entries:
		var item=entry.item
		if item.id>=rows[0][0].item.id: break
		if item.bay!=item.total/2: continue
		var at=item.spot
		var d=absf(at.distance_to(sim.starts[0])-112.)
		var score=d*.14+absf(zone_land.verge(at)-5.)
		var kind=item.kind
		if score<best[kind]:
			best[kind]=score
			choose[kind]=item
	for kind in 3:
		var near=choose[kind]
		rig.check(near!=null,"Survey includes "+TAGS[kind])
		if not near: continue
		var eye=near.angle+(.907 if kind!=0 else .563)
		await _view(name+"-wild-"+TAGS[kind],near.spot,near.size.y*.417,12.734 if kind else 9.751,eye,.366)
		if kind==1:
			await _view(name+"-border",near.spot,.241,43.41,eye,.631)


func _roll(film=false):
	lab.category=lab.UNITS
	lab.role=2
	lab.force=[0,2,1,3,0][zone]
	var problem=lab.place(sim,_local(.0,12.1),angle)
	rig.check(not problem,"Place the driver "+problem)
	if problem: return
	tank=sim.entities[lab.last]
	game.ids.assign([tank.id])
	await _advance(8)
	var route=sim.order([tank.id],"move",_local(.0,-21.))
	rig.check(not route,"Road laid through the standing hedge and fence")
	game.ids.clear()
	var az=angle+[2.14,1.971,2.411,1.852,2.34][zone]
	var dist=[12.617,11.437,12.49,10.36,13.521][zone]
	var tilt=[.206,.321,.282,.373,.356][zone]
	if film:
		await _advance([48,43,41,95,44][zone])
		var camera_yaw=angle+[2.134,-1.088,2.793,1.459,-2.423][zone]
		var offset=[1.593,1.899,1.741,-5.674,1.672][zone]
		var pan=Vector2(.0,[-7.83,-7.776,-5.394,-8.327,-9.243][zone]).rotated(-angle)
		var altitude=[.293,.639,.226,.359,.862][zone]
		await _view("",_local(.0,offset),.897,dist+1.94,camera_yaw,altitude)
		await rig.take(name+"-push",[154,117,140,124,132][zone],[1,2,1,1,2][zone],[-.511,-.834,-.612,.637,1.212][zone],pan)
		await _advance(31)
	else:
		await _advance(63)
		await _view(name+"-drive",_local(.0,1.81),.93,dist+1.541,az,tilt)
		for tick in 50:
			await _advance(1)
			if world.live_rows>0: break
		rig.check(world.live_rows>0,"Contact comes from the moving hull")
		await _advance(6)
		await rig.shot(name+"-fold")
		await _advance(16)
		await _view(name+"-cross",_local(.0,-1.342),.72,12.836,angle+1.214,.45)
		await _advance(24)
		await _view(name+"-leaves",_local(.0,-9.34),.909,11.719,angle+1.836,.261)
		await _advance(47)
	await _advance(39)
	var fence=rows[2]
	var hedge=rows[1]
	rig.record("%s vehicle displacement %.3f broken %d"%[name,tank.travel,world.live_rows])
	rig.check(fence[0].item.active and fence[-1].item.active and not fence[2].item.active,"Vehicle leaves both ends standing")
	rig.check(hedge[0].item.active and hedge[-1].item.active and not hedge[3].item.active,"Vegetation is cut only under the hull")
	var middle=sim.ground.field.protection(_local(0,1.621),_local(0,-1.441))
	rig.check(is_equal_approx(middle,1.),"Open ground through the middle of the strip")
	rig.check(tank.travel>23. and rows[0][0].item.active,"Half the course behind a moving vehicle, hard obstacle intact")
	if not film:
		await _view(name+"-opening",_local(.0,-4.56),.43,22.41,angle+.09,.935)
		await _view(name+"-rest",_local(1.151,-.13),.394,6.349,angle-.739,.426)
		var pose=world.pixels.get_data()
		await rig.draw(5)
		rig.check(lab.frozen and pose==world.pixels.get_data(),"K freezes the broken pieces")
		await _blast()
	elif zone==0:
		var spot=rows[2][0].item.spot
		await _view("",spot,.637,12.148,angle+.893,.358)
		lab.impact=1
		lab.fire(sim,spot)
		await rig.take("break",86,2,.383)
		rig.check(not rows[2][0].item.active and not rows[2][-1].lost,"Fire breaks the end of a run")


func _blast():
	var point=rows[2][0].item.spot
	await _view("",point,.49,10.174,angle+.733,.391)
	game.action("lab_impact",1)
	var pixel=rig.project(point,.519)
	var mark=preload("res://code/sandbox_pick.gd").mark(game,pixel,game.camera.ground_at(pixel),false)
	rig.check(mark.contact.is_finite() and mark.pos.distance_to(point)<1.67,"Fire ray meets the remaining fence above the ground")
	await rig.click(pixel)
	await _advance(9)
	rig.check(not rows[2][0].item.active and not rows[2][-1].lost,"Aimed damage opens one end of a surviving run")
	await rig.shot(name+"-burst")
	await _advance(46,4)
	await rig.shot(name+"-breach")
	game.action("lab_select",null)
	var item=rows[0][rows[0].size()/2].item
	var at=item.spot+item.rear*(item.half.y+.297)
	var before=game.terrain.height(at)
	lab.impact=1
	lab.fire(sim,at)
	await _advance(31,4)
	rig.check(game.terrain.height(at)<before-.09 and item.active and not sim.ground.open(item.spot,true),"Crater touches but does not erase a roadblock")
	await _view(name+"-scuff",item.spot,.523,8.341,angle+.392,.492)


func run(owner):
	rig=owner
	game=rig.game
	var original=game.cfg.duplicate()
	var movie="--motion" in rig.args
	var card="--field-cards" in rig.args
	for i in 5:
		if not await _load(i): continue
		if not movie:
			await _cards()
			if card: continue
			await _natural()
		if zone==0:
			await _view("",_local(.0,.0),.34,25.74,angle+.819,.717)
			if not movie: await _tools()
			await _seek(movie)
		await _roll(movie)
	game.cfg=original
	await game._load_field(true)
	await rig.draw(6)
