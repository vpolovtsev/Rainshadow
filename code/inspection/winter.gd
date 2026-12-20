extends "res://code/inspection/skyline.gd"
# [FICTIONAL] Winter field check. Pair the same live roof with and without
# its extra skin, then follow the panels through a Sandbox edit.
var movie=false
var quick=false
var house
var layer:MeshInstance3D
var anchor:Vector3
var peak:Vector3
var lab
var plot
var spot:Vector2
var width:float
const CLOCK=&"release_clock"

func _district(region:int,weather:int,favourite:String,settled:float):
	await _field(region,weather)
	lab=game.sim.sandbox
	var town=game.hamlet
	var best=INF
	house=null
	var seen={}
	var correct=true
	for lot in town._lots:
		var obj=lot.node
		var cap=obj.get_node_or_null("SnowCap")
		if lot.car:
			correct=correct and cap==null
			continue
		var key=obj.mesh.resource_path.get_file().get_basename()
		if key not in town.winter.KEYS: continue
		correct=correct and (cap!=null)==(settled>0.)
		if not cap: continue
		seen[key]=int(seen.get(key,0))+1
		var d=obj.position.length()+(0. if key==favourite else 1500.)
		if d<best:
			best=d
			house=obj
			layer=cap
			plot=lot
	rig.record("Winter survey %s  %s"%[game.Book.REGIONS[region],seen])
	rig.check(correct and (settled==0. or house!=null),"Cover on eligible architecture, clear parked cars")
	if not house: return false
	spot=Vector2(house.global_position.x,house.global_position.z)
	width=house.mesh.get_meta("plot").x
	rig.check(layer.mesh==town.winter.profiles[house.mesh.resource_path.get_file().get_basename()] and
		is_equal_approx(layer.material_override.get_shader_parameter(&"fall"),settled),"Correct shared survey and season")
	var data=layer.mesh.surface_get_arrays(0)
	var xyz=data[Mesh.ARRAY_VERTEX]
	var kind=data[Mesh.ARRAY_TEX_UV2]
	var uv=data[Mesh.ARRAY_TEX_UV]
	best=-INF
	peak=Vector3.DOWN*10.
	for i in xyz.size():
		var p:Vector3=xyz[i]
		if p.y>peak.y: peak=p
		if p.z>0.: continue
		var d=-p.z-.27*absf(p.x-width*.124)
		if kind[i].y>1.5: d+=20.+uv[i].x*.076
		if d>best:
			best=d
			anchor=p
	rig.record("Facade %s at %s yaw %.4f anchor %s crown %s"%[layer.mesh.resource_name,spot,house.rotation.y,anchor,peak])
	return true

func _frame(p:Vector3,dist:float,bearing:float,tilt:float):
	var focus=house.global_transform*p
	var at=Vector2(focus.x,focus.z)
	rig._district_view(at,focus.y-game.terrain.height(at),dist,bearing+house.rotation.y,tilt)

func _pair(tag:String,p:Vector3,dist:float,angle:float,tilt:float,hour:float,compare=true):
	var held=rig._frame_clock()
	_hour(hour)
	_frame(p,dist,angle,tilt)
	await rig.draw(15)
	var eye=game.camera.global_transform
	rig.record("%s eye %s forward %s"%[tag,eye.origin,-eye.basis.z])
	await rig.shot(tag)
	if compare and not quick:
		layer.visible=false
		await rig.draw(15)
		await rig.shot(tag+"-plain")
		layer.visible=true
		await rig.draw(15)
		if tag in ["ice","lodge","church","court","eaves","thaw"]: await rig.shot(tag+"-restored")
	rig.check(held==rig._frame_clock() and eye.is_equal_approx(game.camera.global_transform) and layer.visible,
		"Held daylight pair "+tag)

func _flow(tag:String,n:int):
	var begin=game.sim.tick
	lab.hold(false)
	await rig.draw(n)
	lab.hold(true)
	await rig.draw(2)
	rig.check(game.sim.tick==begin+n and lab.frozen,"Advance "+tag+" by "+str(n)+" frames")

func _release(second:bool):
	var now=game.sim.tick
	var before=lab.shots
	var position=house.global_position
	var span=house.mesh.get_meta(&"plot")
	var target=Vector3(.21*span.x,anchor.y*.93,-.385*span.y)
	if second: target=Vector3(-.23*span.x,anchor.y*.87,.34*span.y)
	rig._district_view(spot,0.,52.,.0,1.42)
	await rig.draw(8)
	var pixel=rig._wall_pixel(plot,target)
	if not pixel.is_finite(): return false
	lab.impact=2 if second else 1
	await rig._frozen_click(pixel)
	var sound=game.atmos.mix
	if not sound.muted:
		rig.check(sound.paused and sound.held_impacts.has("blast"),"Hold the sound until the roof moves")
	var cuts=game.hamlet.panels
	var changed=false
	for item in cuts.active:
		if not item.has("cut") or not item.node.global_position.is_equal_approx(position): continue
		var slide=item.node.get_node_or_null("SnowSlide")
		if not slide or item.part!=cuts.SECTION: continue
		var timing=slide.get_instance_shader_parameter(CLOCK)
		var mask=item.cut.remaining
		changed=item.cut.whole==second and item.graph.count==mask.size() and is_equal_approx(timing.x,item.started)
		if not second:
			changed=changed and house.get_meta(&"held_panels")==mask and layer.get_meta(&"attached")==mask
		else:
			changed=changed and not mask.has(1) and not house.visible
	var ok=changed and game.sim.tick==now and lab.shots==before+1
	rig.check(ok,"Snow and visible structure share one release and the same standing pieces at "+str(target))
	var haze=game.atmos.effects.billows
	var clouds=0
	for cloud in haze.plumes:
		if absf(cloud.color)>3. and cloud.start>=game.hamlet.clock-.001: clouds+=1
	rig.check(clouds>0 if haze.quality else clouds==0,"Turning snow and ground dust  "+str(clouds))
	return ok

# [FICTIONAL] Keep the original pose of the lot. The second turn
# continues over the same spot after the final node leaves the scene.
func _slide(tag:String,n:int,fixed:Transform3D,relative:float,a:Array,b:Array):
	var camera=func(t:float):
		var focus=fixed*(a[0] as Vector3).lerp(b[0],t)
		var at=Vector2(focus.x,focus.z)
		rig._district_view(at,focus.y-game.terrain.height(at),lerpf(a[1],b[1],t),
			relative+lerpf(a[2],b[2],t),lerpf(a[3],b[3],t))
	await preload("res://code/inspection/take.gd").run(rig,tag,n,camera)
	await rig.shot(tag+"-end")

func _snow(tag:String,count:int,settled:bool):
	var haze=game.atmos.effects.billows
	var found=0
	var flecks=0
	var down=true
	for b in haze.drift.pool:
		if b.pieces.is_empty(): continue
		found+=1
		flecks+=b.mesh.visible_instance_count
		down=down and b.end<=game._elapsed and b.pieces.size()==b.mesh.visible_instance_count
	var ok=found==count and flecks>0 and (down or not settled)
	rig.check(ok if haze.quality else found==0,"Loose snow  %s  %d groups  %d pieces"%[tag,found,flecks])

# Use a real resting piece on the front edge, after both cuts. Freeze
# with the same lens for a comparison against the underlying deposit.
func _edge() -> Vector3:
	var best=-INF
	var focus=Vector3(spot.x,game.terrain.height(spot),spot.y)
	var drift=game.atmos.effects.billows.drift
	for b in drift.pool:
		for chip in b.pieces:
			var q=Vector2(chip.resting.x,chip.resting.z)
			var lift=chip.resting.y-game.terrain.tread_height(q)
			var score=chip.size.x*4.8+minf(lift,1.13)*2.4-.056*q.distance_to(spot)
			if score>best and chip.size.x>.06:
				best=score
				focus=chip.resting
	rig.record("Settled point %s over %s"%[focus,spot])
	return focus

func _settled():
	var aim=_edge()
	var at=Vector2(aim.x,aim.z)
	var old=rig._frame_clock()
	rig._district_view(at,aim.y-game.terrain.height(at),4.51,2.36,.681)
	await rig.draw(15)
	var eye=game.camera.global_transform
	await rig.shot("bank")
	var dust=game.atmos.effects.billows.drift
	var saved=[]
	for b in dust.pool:
		if b.node.visible:
			saved.append(b.node)
			b.node.layers=0
	await rig.draw(15)
	await rig.shot("bank-plain")
	for node in saved: node.layers=1
	await rig.draw(15)
	await rig.shot("bank-restored")
	rig.check(old==rig._frame_clock() and eye.is_equal_approx(game.camera.global_transform),"Held deposit pair")

func _reel(middle:Vector3,front:Vector3,length:float):
	var fixed=house.global_transform
	var heading=house.rotation.y
	_hour(9.02)
	await _slide("eave",96,fixed,heading,
		[anchor+Vector3(-.46,.06,.0),4.85,2.184,.14],
		[anchor+Vector3(.56,-.13,.0),4.37,2.012,.066])
	_hour(13.76)
	await _slide("line",86,fixed,heading,
		[middle,length*1.044,2.427,.378],
		[middle,length*.895,2.613,.312])
	if not await _release(false): return
	await _slide("slide",122,fixed,heading,
		[front,10.93,2.019,.22],
		[.62*front,12.47,2.318,.182])
	rig.check(plot.breached and layer.is_visible_in_tree() and game.hamlet.panels.active.is_empty(),
		"End the close take on the surviving structure")
	_snow("close",1,true)
	if not await _release(true): return
	await _slide("rear",138,fixed,heading,
		[middle,length,2.54,.356],
		[.49*middle,length*.86,2.847,.302])
	rig.check(not is_instance_valid(layer) and not game.hamlet._lots.has(plot) and game.hamlet.panels.active.is_empty(),
		"End the wide take after the last loose piece")
	_snow("wide",2,true)
	var focus=_edge()
	await _slide("ground",94,Transform3D(Basis.IDENTITY,focus),0.,
		[Vector3(-.24,.058,.0),5.71,2.156,.74],
		[Vector3(.21,.013,.0),4.24,2.447,.586])

func _breakup():
	if not await _district(4,1,"lodge",.72): return
	await rig.key(KEY_F)
	var middle=Vector3(0.,anchor.y*.69,0.)
	var length=maxf(17.,width*1.94)
	var front=Vector3(.0,anchor.y*.943,anchor.z*.88)
	await _pair("lodge",middle,length,2.54,.356,13.76)
	if movie:
		await _reel(middle,front,length)
		return
	if not await _release(false): return
	_frame(front,10.93,2.019,.22)
	await rig.draw(13)
	await rig.shot("peel")
	await _flow("tip",12)
	await rig.shot("fall")
	_snow("first turn",1,false)
	var frozen=rig._frame_clock()
	await rig.draw(9)
	rig.check(frozen==rig._frame_clock(),"Hold release with the structural panel suspended")
	await _flow("turn",19)
	await rig.shot("powder")
	await _flow("land",100)
	await rig.shot("fracture")
	_snow("landing",1,true)
	rig.check(plot.breached and layer.is_visible_in_tree() and game.hamlet.panels.active.is_empty(),"Snow remains attached to the surviving panels")
	_frame(middle,length,2.54,.356)
	await rig.draw(10)
	await rig.shot("partial")
	if not await _release(true): return
	_frame(middle,length,2.54,.356)
	await rig.draw(13)
	await _flow("back",17)
	await rig.shot("fold")
	await _flow("ground",116)
	await rig.shot("clear")
	_snow("both",2,true)
	rig.check(not is_instance_valid(layer) and not game.hamlet._lots.has(plot) and game.hamlet.panels.active.is_empty(),
		"Complete loss retires all suspended geometry")
	if not quick: await _settled()

func _districts():
	if await _district(4,1,"lodge",.72):
		await _pair("ice",anchor,4.6,2.06,.088,9.02)
		await _pair("rim",anchor,6.37,-2.52,.397,15.65)
		await _pair("ridge",peak-Vector3(.0,.64,.0),8.32,1.906,.269,11.18)
		await _pair("tips",anchor+Vector3(.0,-.063,.0),2.72,2.746,.076,15.01)
		await _pair("glow",anchor,4.08,-2.296,.096,17.28,false)
		await _pair("pass",Vector3.ZERO,70.31,.714,.83,9.62,false)
	if await _district(0,3,"chapel",1.):
		await _pair("steps",peak,13.62,2.28,.349,11.94)
		await _pair("church",Vector3(0.,anchor.y*.89,0.),23.08,-2.545,.468,14.92)
	if await _district(2,3,"estate",1.):
		await _pair("court",peak,18.8,.79,.794,14.32)
		await _pair("chimney",peak,6.28,1.478,.296,10.73)
	if await _district(1,3,"pine",1.):
		await _pair("cabin",Vector3(0.,anchor.y*.85,0.),16.8,-2.283,.324,9.87)
		await _pair("eaves",anchor,4.84,-2.39,.29,12.42)
	if await _district(4,2,"tin",.43):
		await _pair("thaw",anchor,7.6,-2.8,.34,13.74)
	await _district(0,1,"",0.)
	rig.check(game.hamlet.winter.skin==null and game.hamlet.winter.profiles.is_empty() and game.atmos.effects.billows.drift.pool.is_empty(),"Warm fields incur no snow geometry")

func _worksite():
	game.cfg.region=1
	game.cfg.weather=3
	game.cfg.light=1
	game.cfg.day_minutes=0
	await game._load_field(true)
	await rig.draw(7)
	await rig.key(KEY_F4)
	await rig.key(KEY_TAB)
	await rig.draw(13)
	var s=game.studies
	if not s or not s.site_mode or not s.site:
		rig.check(false,"Open the winter construction study")
		return
	var coat=s.site.piece.get_node_or_null("SnowCap")
	rig.check(coat and s.site_index==2 and s.site.piece.worksite!=null and
		is_equal_approx(coat.get_instance_shader_parameter(CLOCK).w,s.actor.progress) and s.actor.progress<.5,
		"Foundation keeps the roof uninstalled")
	await rig.key(KEY_F3)
	await rig.shot("timber")
	await rig.draw(ceili((s.site.construction_time-s.stream+.34)*30.))
	rig.check(s.actor.progress==1. and coat and coat.get_instance_shader_parameter(CLOCK).w==1.,"Finish the roof with the construction crew")
	await rig.shot("built")
	await rig.key(KEY_D)
	await rig.draw(70)
	coat=s.site.piece.get_node_or_null("SnowCap")
	if not coat:
		rig.check(false,"Winter facility has a surveyed roof")
		await rig.key(KEY_F4)
		return
	var moving=game.hamlet.panels.active
	rig.check(s.phase==3 and moving.size()==1 and coat.has_meta(&"attached"),"Viewer keeps snow on surviving pieces")
	if moving.is_empty(): return
	var first=moving[0].node.get_node("SnowSlide")
	var a=first.get_instance_shader_parameter(CLOCK)
	await rig.key(KEY_SPACE)
	var age=s.stream
	await rig.draw(8)
	rig.check(s.stream==age and first.get_instance_shader_parameter(CLOCK)==a,"Hold the exact installation frames")
	await rig.shot("works-front")
	await rig.key(KEY_SPACE)
	await rig.draw(94)
	var latest=moving.back().node.get_node("SnowSlide")
	var b=latest.get_instance_shader_parameter(CLOCK)
	rig.check(moving.size()==2 and is_equal_approx(b.x-a.x,2.9) and first.is_visible_in_tree(),
		"Each fall has its own snow clock even after the shell is removed")
	await rig.shot("works-back")
	var drift=game.atmos.effects.billows.drift
	rig.check(s.site.snow_floor and drift.preview==s.site.snow_floor and drift.preview.current.size()==1 and
		drift.preview!=game.hamlet.footing,"Both falls use the private workshop deposit")
	s.stream=s.site.DAMAGE_CYCLE-.05
	await rig.draw(5)
	var empty=true
	for bank in drift.pool: empty=empty and bank.pieces.is_empty() and not bank.node.visible
	rig.check(empty and not coat.has_meta(&"attached") and coat.get_instance_shader_parameter(CLOCK).x>1.e6,"Next automatic loop clears all old clumps")
	await rig.key(KEY_R)
	await rig.draw(4)
	coat=s.site.piece.get_node_or_null("SnowCap")
	rig.check(coat and coat.get_instance_shader_parameter(CLOCK)==Vector4(1.e7,1.e7,.0,1.) and
		game.hamlet.panels.active.is_empty(),"A restart restores the complete structure without old loose parts")
	empty=true
	for bank in drift.pool: empty=empty and bank.pieces.is_empty() and not bank.node.visible
	rig.check(empty,"Replay clears the last deposits")
	await rig.shot("restored")
	await rig.key(KEY_K)
	await rig.key(KEY_N)
	await rig.draw(7)
	rig.check(s.phase==8 and s.site.wall_index==1 and s.site.piece.has_node("SnowCap"),
		"Street model uses its own accumulation in the wall viewer")
	await rig.key(KEY_F3)
	await rig.key(KEY_F4)
	await rig.draw(5)
	rig.check(game.mode=="brief","Leave the snowy study")

func run(inspection):
	rig=inspection
	game=rig.game
	var config=game.cfg.duplicate()
	var optics=game.gfx.optics
	var vision=game.gfx.night_vision
	game._settings({night_vision=false,optics=0})
	movie="--motion" in rig.args
	quick=movie or "--short" in rig.args
	await _breakup()
	if not quick:
		selected=Vector2i(-1,-1)
		await _districts()
		await _worksite()
	game._settings({night_vision=vision,optics=optics})
	game.cfg=config
	await game._load_field(true)
	await rig.draw(6)
	rig.check(game.mode=="brief" and game.sim.time==0.,"Leave the survey at deployment")
