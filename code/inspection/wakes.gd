extends "res://code/inspection/rotors.gd"
# [FICTIONAL] Photographic checks on the player's actual ground contact,
# Sandbox clock, formation orders and catalogue start / landing sequence.
const Wake=preload("res://code/atmos/ground_wake.gd")
var game
var sim
var lab
var dust
var front:Vector2
var right:Vector2
var yaw:float
var road=false
var wet=false
var cold=false
var film=false
var starts=[]


func _look(p:Vector2,h:float,d:float,side:float,pitch:float,label=""):
	rig._district_view(p,h,d,yaw+side,pitch)
	await rig.draw(9)
	if label: await rig.shot(label)


func _turn(n:int,speed=3):
	game.action("lab_rate",speed)
	await rig.draw(n)
	lab.hold(true)
	await rig.draw(2)


func _patch(p:Vector2,span:float,tracked:bool):
	if lab.blocked(sim,p,yaw): return false
	for spot in starts:
		if absf((spot-p).dot(right))<18. and absf((spot-p).dot(front))<76.: return false
	for i in range(-1,ceili(span/2.)+2):
		var at=p+front*float(i*2)
		if not sim.ground.open(at,tracked): return false
		for side in [-1.,1.]:
			var wheel=at+right*side*1.6
			if not sim.ground.open(wheel,tracked): return false
			var soft=game.terrain.soft_ground(wheel)
			if (road and soft>.03) or (not road and soft<.78): return false
	return true


func _lane(role:int,span:float):
	var scout=preload("res://code/inspection/motors.gd").new()
	scout.game=game
	var backup=Vector2.INF
	var spaces=[.0] if road else [31.,-39.,51.,-61.,78.,-84.,105.,-119.,16.,-15.,141.,-156.]
	for off in [37.,51.,66.,81.,96.,117.,133.,155.,171.]:
		for offset in spaces:
			var p=sim.starts[0]+right*offset+front*off
			if not _patch(p,span,role==2): continue
			if road: return p
			if not backup.is_finite(): backup=p
			var open=true
			for fraction in [.196,.366,.57,.817]:
				if not scout._clear_lens(p+front*(fraction*span)):
					open=false
					break
			if open: return p
	return backup


func _roll(role:int,side:int,span:float):
	lab.category=lab.UNITS
	lab.role=role
	lab.force=side
	var p=_lane(role,span)
	rig.check(p.is_finite(),"Through lane %d"%role)
	if not p.is_finite(): return
	var why=lab.place(sim,p,yaw)
	rig.check(why.is_empty(),"Issue a unit %d, lane %s, yaw %.3f  %s"%[role,p,yaw,why])
	if why: return
	starts.append(p)
	var e=sim.entities[lab.last]
	await rig.draw(2)
	var on_foot=role==0
	await _look(p,.95 if on_foot else 1.73,11. if on_foot else 21.,1.329,.18)
	await _turn(6)
	var path=sim.order([e.id],"move",p+front*span)
	rig.check(path.is_empty(),"Start the drive "+path)
	return e


func _record(e):
	var moved=e.pos.distance_to(starts[-1])
	rig.record("Course %d travelled %.3f m, pace %.3f, released %s, live %d, visible %d, volumes %d, shadows %d"%[
		e.design,moved,e.vel.length(),dust.issued,dust.active.size(),dust.visible.size(),
		dust.columns.visible_instance_count,dust.shadows.visible_instance_count])
	rig.check(moved>1.2 and dust.active.size()<=Wake.LIMIT,"Clear the start within the dust budget")


func _track(e,title:String,n:int,speed:int,azimuth:float,sweep:float,h:float,d:float,tilt:float,behind=.0):
	var start=e.pos
	await _look(start-front*behind,h,d,azimuth,tilt)
	var folder=rig.base.path_join(title)
	if not rig.logic_only: DirAccess.make_dir_recursive_absolute(folder)
	var frames=Engine.get_frames_drawn()
	var start_clock=sim.time
	var ok=true
	game.action("lab_rate",speed)
	for i in n:
		var phase=smoothstep(.0,1.,float(i)/(n-1))
		game.camera.bearing=yaw+azimuth+sweep*phase
		game.camera.focus=e.pos-front*behind
		await rig.draw()
		if not rig.logic_only:
			var image=rig.viewport.get_texture().get_image()
			ok=ok and image.save_jpg(folder.path_join("%04d.jpg"%i),.973)==OK
	lab.hold(true)
	var span=sim.time-start_clock
	rig.record("TAKE %s engine frames %d..%d / clock %.4f"%[title,frames,Engine.get_frames_drawn(),span])
	rig.check(ok and absf(span-n*lab.RATES[speed]/30.)<.034 and e.pos.distance_to(start)>1.2,"Unbroken travelling take "+title)
	await rig.draw(2)

func _armor():
	var e=await _roll(2,0,49. if not road else 31.)
	if not e: return
	var nearly=road or wet
	await _turn(64)
	_record(e)
	if nearly:
		rig.check(dust.active.is_empty(),"No rolling dry column on sealed or wet ground")
	else:
		rig.check(dust.issued[Wake.SHOE]>8 and dust.issued[Wake.TRAIL]>1 and
			dust.columns.visible_instance_count>0,"Two track shoulders and a hanging veil")
		for cloud in dust.active:
			if cloud.cold!=cold:
				rig.check(false,"Debris follows the surface temperature")
				break
	if film:
		await _track(e,"shoulder",97,2,2.529,-1.466,1.344,16.58,.104,.595)
		await _track(e,"tail",88,2,1.279,-.791,1.416,26.311,.268,3.706)
	else:
		var before=dust.serial
		var first=dust.active.front() if not dust.active.is_empty() else null
		var mark=first.position if first else Vector3.ZERO
		await _look(e.pos,1.289,16.81,2.53,.125,"nose")
		await _look(e.pos+front*1.77,.891,10.29,-1.967,.08,"shoe")
		await _look(e.pos-front*1.673,1.477,21.6,.917,.268,"skirt")
		await _look(e.pos-front*5.,1.221,39.4,1.298,.612,"overview")
		rig.check(before==dust.serial and (not first or first.position==mark),"The frozen cloud can be inspected from any angle")
		await _turn(55)
		await _look(e.pos-front*4.2,1.443,29.5,-1.187,.074,"pass")
		await _look(e.pos-front*3.,1.277,22.41,-.351,.285,"chain")
		_record(e)
		if not nearly:
			var budget=dust.issued[Wake.TRAIL]
			rig.check(budget>6 and not dust.visible.is_empty(),"Both paths continue to shed soil")
	var issue=sim.order([e.id],"stop",e.pos)
	rig.check(issue.is_empty(),"Stop before checking the drift")
	await _turn(24)
	if not film: await _look(e.pos-front*5.,1.417,31.511,.882,.131,"drift")
	if not road and not wet and not cold: await _fall_back(e)
	await _turn(84,5)
	rig.check(dust.active.is_empty() and not dust.columns.visible_instance_count,"The loose trail outlives the tank's motion, then clears")


func _fall_back(e):
	var start=e.pos
	var hit=start-front*5.537-right*3.47
	await _look(start.lerp(hit,.43),1.497,24.33,1.928,.193)
	if not film: await rig.shot("flank")
	lab.impact=1
	var why=lab.fire(sim,hit)
	await rig.draw(2)
	var pushed=0
	for c in dust.active:
		if c.pulse: pushed+=1
	rig.check(why.is_empty() and pushed>0,"Heavy Sandbox impact disturbs %d passing clouds %s"%[pushed,why])
	if film:
		await rig.take("impact",53,2,-.16)
	else:
		await _turn(7)
		await rig.shot("hit")
		await _turn(36)
		await rig.shot("rush")
	await _look(e.pos,1.942,30.322,-1.175,.245)
	game.ids.assign([e.id])
	game._update_ui()
	await rig.key(KEY_Z,false,true)
	rig.check(e.order=="move" and sim.smoke.charges.size()==3,"Fall back under an active smoke charge")
	if e.order!="move": return
	var n=dust.serial
	if film: await rig.take("reverse",119,3,.392,(e.dest-e.pos)*.364)
	else: await _turn(76)
	rig.check(e.get("backing",false) and (e.pos-start).dot(front)<-.8 and dust.serial>n,"Reverse along the open lane and lift dust at the other end")
	if not film:
		await _look(e.pos+front*4.,1.43,26.414,-1.094,.192,"reverse")
		await _look(e.pos+front*7.,2.084,39.124,.671,.364,"screen")
	sim.order([e.id],"stop",e.pos)
	await _turn(51,5)


func _tyres():
	var car=await _roll(13,2,56.)
	if not car: return
	rig.check(not game.nodes[car.id].belts,"Wheel rig independent from the tracked run")
	var count=dust.serial
	await _turn(42)
	_record(car)
	rig.check(dust.serial>count,"Driven wheels contribute their own material")
	if film:
		await _track(car,"tyres",118,2,-2.19,.851,1.092,18.12,.136,1.145)
	else:
		await _look(car.pos,1.121,13.869,-2.087,.156,"tyres")
		await _turn(41)
		await _look(car.pos-front*3.41,1.548,25.645,.829,.285,"wheel-line")
		await _look(car.pos-front*5.81,1.063,36.443,-1.32,.113,"wheel-trail")
		_record(car)
	sim.order([car.id],"stop",car.pos)
	await _turn(64,5)


func _section():
	var e=await _roll(0,0,23.)
	if not e: return
	var count=dust.issued[Wake.BOOT]
	await _turn(55)
	_record(e)
	rig.check(dust.issued[Wake.BOOT]>count,"Individual foot contacts emit at the sole")
	if film:
		await _track(e,"heel",93,2,-1.839,.411,.386,6.066,.131,.18)
	else:
		await _look(e.pos,.575,7.28,-1.931,.092,"stride")
		await _look(e.pos,.421,6.112,.712,.209,"heels")
		await _turn(16)
		await _look(e.pos,.991,11.33,2.36,.134,"patrol")
	sim.order([e.id],"stop",e.pos)
	await _turn(8,5)

func _hover():
	if road or wet or cold or film: return
	lab.role=8
	lab.force=0
	var p=_lane(8,18.)
	rig.check(p.is_finite(),"Open area for a normal hover")
	if not p.is_finite(): return
	var why=lab.place(sim,p,yaw)
	rig.check(why.is_empty(),"Place the field helicopter "+why)
	if why: return
	await _look(p,11.296,58.42,2.33,.34)
	await _turn(107)
	rig.record("Field lift emitted %s from %s"%[dust.issued,p])
	rig.check(dust.issued[Wake.ROTOR]>2,"A moving volume beneath the normal field hover")
	await rig.shot("hover")
	await _look(p,1.293,34.24,.931,.287,"fan")


func _pad():
	await rig.choose("Unit viewer")
	await rig.draw(9)
	v=game.studies
	if not v:
		rig.check(false,"Enter the aircraft viewer")
		return
	for i in 8: await rig.key(KEY_RIGHT)
	if not v.clean: await rig.key(KEY_F3)
	await rig.key(KEY_SPACE)
	if game.gfx.night_vision: await rig.key(KEY_F7)
	if film:
		await _flight("rotor",131,0,16.35,0,6.75,Vector3(.722,1.49,.131),Vector3(1.124,1.411,.203))
		await _flight("landing",138,2,14.62,0,30.517,Vector3(-1.33,1.531,.094),Vector3(-.822,1.24,.361))
	else:
		await rig.key(KEY_V)
		await rig.key(KEY_1)
		game.set_hour(16.35)
		rig.check(v.lifting and v.playback==0 and dust.active.is_empty(),"Start on a clean pad with stopped blades")
		await _show("pad",.78,35.5,.134)
		v.stream=4.13
		v._rate(2)
		await rig.draw(86)
		v._rate(0)
		await _show("clutch",.78,35.5,.134)
		v._rate(2)
		await rig.draw(64)
		v._rate(0)
		await _show("lift",.78,35.5,.134)
		await _show("basin",1.346,48.86,.627)
		await _show("backlight",2.633,39.21,.147)
		rig.record("Lift emitted %s, rotor load %.3f, eye %s"%[dust.issued,v.model.lift,game.camera.global_position])
		rig.check(dust.issued[Wake.ROTOR]>=8 and dust.shadows.visible_instance_count>0,"Low lift throws material beyond the hub")
		v._rate(2)
		await rig.draw(49)
		v._rate(0)
		await _show("clear",.949,54.,.216)
		await rig.key(KEY_3)
		game.set_hour(14.62)
		await _angle(-1.112,42.5,.121)
		v.stream=29.761
		v._rate(2)
		await rig.draw(103)
		v._rate(0)
		await _show("landing",-1.112,42.5,.121)
		await _show("touchdown",.596,48.289,.293)
		rig.check(dust.issued[Wake.ROTOR]>5,"A second paint and landing release a new cloud")
		v._rate(2)
		await rig.draw(372)
		v._rate(0)
		await _show("still",-1.112,42.5,.121)
		rig.check(dust.active.is_empty(),"The stopped machine no longer lifts material")
	await rig.key(KEY_ESCAPE)
	await rig.draw(6)



# [FICTIONAL] Check also the severe case. Keep all underlying ray work,
# lights, footprints, silt, exhaust, cockpit glass and the simulation fixed.
func _measure(tag:String):
	if rig.logic_only: return
	var frame=rig._frame_clock()
	var layers=[dust.veil,dust.columns,dust.shadows]
	var keep={}
	var split={}
	for node in game.atmos.effects.get_children():
		if node is MultiMeshInstance3D and node.multimesh in layers:
			keep[node]=node.layers
			split[node]=1<<layers.find(node.multimesh)
	rig.check(keep.size()==3,"Independent dust draw lists")
	var view=rig.viewport.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view,true)
	var mask=[0,1,3,7]
	var samples=[[],[],[],[]]
	for tour in 4:
		for slot in 4:
			var ix=posmod((slot if tour%2==0 else 3-slot)+int(tour/2),4)
			for m in keep:
				m.layers=keep[m] if (split[m]&mask[ix]) else 0
			await rig.draw(10)
			if tour==0 and ix in [0,3]: await rig.shot(tag+("-off" if not ix else "-full"))
			for i in 21:
				await rig.draw()
				samples[ix].append(RenderingServer.viewport_get_measured_render_time_gpu(view))
	RenderingServer.viewport_set_measure_render_time(view,false)
	for m in keep: m.layers=keep[m]
	await rig.draw(11)
	for i in 4:
		samples[i].sort()
		rig.record("COST %s mask %d / GPU median %.3f ms p95 %.3f ms over %d frames"%[
			tag,mask[i],samples[i][42],samples[i][79],samples[i].size()])
	rig.check(frame==rig._frame_clock() and Engine.max_fps==0,"Natural frame rate and the same held tick across all layer masks")


func _cost():
	var e=await _roll(2,0,49.)
	if not e: return
	for k in 102: lab.step_once()
	await rig.draw(107)
	await _look(e.pos-front*1.238,1.356,17.79,.772,.143,"cost")
	_record(e)
	rig.check(dust.shadows.visible_instance_count and dust.columns.visible_instance_count,"Time a loaded cloud")
	await _measure("cost")
	await _look(e.pos-front*4.086,1.284,47.251,1.179,.645,"command")
	_record(e)
	await _measure("command")


# [FICTIONAL] Drive two tanks over the same uninterrupted lane. Keep
# the first vehicle ahead, then drop its trail by letting the field run.
func _repeat():
	var e=await _roll(2,0,49.)
	if not e: return
	var p=starts[-1]
	var center=p+front*12.7
	var samples=[]
	var mark=e.pos
	for run in 2:
		if run:
			await _turn(143,5)
			game.terrain.ruts.publish()
			rig.check(e.pos.distance_to(p)>39. and dust.active.is_empty(),"Lead tank and trail cleared the start")
			var why=lab.place(sim,p,yaw)
			rig.check(why.is_empty(),"A second vehicle in the same lane "+why)
			if why: return
			e=sim.entities[lab.last]
			await rig.draw(2)
			await _look(p,1.73,21.,1.329,.18)
			await _turn(6)
			var issue=sim.order([e.id],"move",p+front*49.)
			rig.check(issue.is_empty(),"Follow the old impressions "+issue)
		await _turn(102)
		_record(e)
		var sum=.0
		var count=0
		for c in dust.active:
			if c.mode==Wake.SHOE:
				sum+=c.alpha
				count+=1
		samples.append(sum)
		rig.record("Pass %d at %s, contact opacity %.3f in %d rolls"%[run+1,e.pos,sum,count])
		if not run: mark=e.pos
		else: rig.check(mark.distance_to(e.pos)<.68,"Both drivers reach the same part of the lane")
		var label="used" if run else "open"
		await _look(center,1.26,19.23,.916,.176,label)
		await _look(center-front*4.29,1.15,31.85,-.412,.692,label+"-high")
	rig.check(samples[0]>1. and samples[1]<.79*samples[0],"The second pass picks up less loose material")


func _parade():
	lab.force=0
	lab.role=2
	var positions=[]
	var roles=[2,2,2,13,13,3]
	for offset in [31.,-35.,55.,-63.,89.,-103.,117.,-134.]:
		for stretch in [51.,76.,99.,126.,158.]:
			var origin=sim.starts[0]+right*offset+front*stretch
			var valid=true
			positions.clear()
			for i in roles.size():
				var spot=origin+right*(10.2*(i%3-1))-front*(17.*int(i/3)+absf(i%3-1)*6.)
				if lab.blocked(sim,spot,yaw) or not sim.ground.clear_path(spot,spot+front*54.,true):
					valid=false
					break
				positions.append(spot)
			if valid: return positions
	return []


func _convoy():
	var points=_parade()
	rig.check(points.size()==6,"Open course for six scouting and tracked vehicles")
	if points.size()!=6: return
	var group=[]
	for i in points.size():
		lab.role=[2,2,2,13,13,3][i]
		var why=lab.place(sim,points[i],yaw)
		rig.check(why.is_empty(),"Convoy unit %d %s"%[i,why])
		if why: return
		group.append(sim.entities[lab.last])
	game.set_hour(17.06)
	await _look(points[1],2.256,44.,2.848,.288)
	for i in group.size():
		var issue=sim.order([group[i].id],"move",points[i]+front*54.)
		rig.check(issue.is_empty(),"Convoy order %d %s"%[i,issue])
	var rolling="--cost-wake" in rig.args
	if rolling:
		for k in 150: lab.step_once()
		await rig.draw(155)
	else: await _turn(93)
	var moving=0
	for i in group.size():
		if group[i].pos.distance_to(points[i])>1.: moving+=1
	rig.check(moving>=5 and dust.serial>84,"The column shares one field budget")
	var tank=group[1]
	starts.append(points[1])
	_record(tank)
	if rolling:
		await _look(tank.pos-front*9.22,1.393,65.641,.732,.146,"field")
		_record(tank)
		await _measure("field")
		await _look(tank.pos-front*10.56,.992,102.477,1.968,.815,"wide")
		_record(tank)
		await _measure("wide")
	elif film:
		game.set_hour(17.861)
		await _track(tank,"column",124,3,3.047,-.701,2.51,58.459,.302,7.663)
	else:
		await _look(tank.pos-front*8.3,2.012,56.121,2.618,.229,"point")
		await _look(tank.pos-front*9.15,2.741,73.525,-1.956,.675,"ridge")
		await _turn(57)
		await _look(tank.pos-front*9.22,1.393,65.641,.732,.146,"convoy")
		await _look(tank.pos-front*4.456,1.622,35.601,2.141,.206,"escort")
		await _look(tank.pos-front*10.56,.992,102.477,1.968,.815,"district")
		var clock=rig._frame_clock()
		game.set_hour(14.13)
		await _look(tank.pos-front*4.2,1.445,42.13,PI-.136,.043,"sunward")
		game.set_hour(17.931)
		await rig.draw(18)
		await rig.shot("dusk")
		rig.check(clock==rig._frame_clock(),"Only the sun changes across the pair")
	rig.check(dust.active.size()<=Wake.LIMIT and dust.columns.visible_instance_count<=Wake.DEEP[dust.quality] and
		dust.shadows.visible_instance_count<=Wake.SHADOW[dust.quality],"No loss of gun or exhaust capacity under convoy load")


func run(owner):
	rig=owner
	game=rig.game
	var saved=game.cfg.duplicate()
	wet="--wet" in rig.args
	cold="--frost" in rig.args
	road="--asphalt" in rig.args
	film="--motion" in rig.args
	var pad="--lift" in rig.args
	var timing="--cost-wake" in rig.args
	if timing: game._settings({limit=0})
	if "--cinematic" in rig.args: game._settings({quality=2})
	game.cfg.seed=17091
	game.cfg.start_seed=0
	game.cfg.region=4 if cold else (2 if road else 3)
	game.cfg.light=1
	game.cfg.weather=3 if cold else (2 if wet else 1)
	game.cfg.day_minutes=0
	await game._load_field(pad,not pad)
	sim=game.sim
	dust=game.atmos.effects.wake
	yaw=sim.home_yaw
	front=Vector2.UP.rotated(-yaw)
	right=Vector2.RIGHT.rotated(-yaw)
	if pad:
		await _pad()
	else:
		lab=sim.sandbox
		lab.hold(true)
		game.set_hour(15.83)
		await rig.key(KEY_V)
		game.hidden=true
		game._update_ui()
		var follow="--compaction" in rig.args
		if follow: await _repeat()
		elif "--convoy" in rig.args: await _convoy()
		elif timing: await _cost()
		else: await _armor()
		if not follow and not timing and "--convoy" not in rig.args and not road and not wet:
			await _tyres()
			await _section()
			await _hover()
	game.cfg=saved
	await game._load_field(true)
	await rig.draw(6)
	rig.check(game.mode=="brief" and game.sim.time==.0 and game.atmos.effects.wake.active.is_empty(),"No powder carried into the next deployment")
