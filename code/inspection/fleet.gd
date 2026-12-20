extends RefCounted
# [FICTIONAL] Use the live catalogue, weather, camera, animation and damage.
var rig
var v

func _angle(theta:float,zoom:float,height:float):
	v.theta=theta
	v.zoom=zoom
	rig.game.camera.elevation=height
	v._reframe=true
	rig.game.camera.cut()
	await rig.draw(9)

func _show(label:String,theta:float,zoom:float,height:float):
	await _angle(theta,zoom,height)
	await rig.shot(label)

func _gear(key:int):
	var vehicle=v.model
	var n=vehicle.hubs.size()/2
	var last=vehicle.path
	var front=key in [30,31,33]
	var head="drive" if front else "guide"
	var tail="guide" if front else "drive"
	rig.check(v.tracked_keys[0].visible and vehicle.terminals.size()==2,"Track lens on %d"%key)
	await rig.key(KEY_Y)
	rig.check(v.tyre_view==n-2 and v.tracked_keys[1].caption=="Next" and head.to_upper() in v.pace_line.text,
		"Front %s %d"%[head,key])
	await _show("%d-%s"%[key,head],-.511,.861,.118)
	await rig.key(KEY_R)
	rig.check(v.tyre_view==0,"First road wheel %d"%key)
	await _show("%d-road"%key,.32,.812,.087)
	for i in n-2: await rig.key(KEY_R)
	rig.check(v.tyre_view==n-1 and tail.to_upper() in v.pace_line.text,"Rear %s %d"%[tail,key])
	await _show("%d-%s"%[key,tail],.465,.872,.176)
	await rig.key(KEY_R)
	rig.check(v.tyre_view==2*n-2 and last==vehicle.path,"Held while changing side %d"%key)
	await rig.key(KEY_Y)
	rig.check(v.tyre_view<0 and v.tracked_keys[1].caption=="Replay","Restore whole vehicle %d"%key)

func _fire(key:int):
	await rig.key(KEY_V)
	if not v.firing or not v.model.mount:
		rig.check(false,"V enters tracked motion")
		return
	var gun=v.model.mount
	var weather=rig.game.atmos.effects
	var sp=gun.long_gun
	if sp: await _angle(-.238,1.354,.119)
	else: await _angle(.095,1.266,.162)
	await rig.key(KEY_SPACE)
	for i in 80:
		if gun.released: break
		await rig.draw()
	await rig.key(KEY_SPACE)
	var frozen=[gun.tube.global_transform,weather.now,gun.phase]
	rig.check(gun.released==1 and gun.recoil>.023 and gun.last.is_finite(),"Muzzle event %d"%key)
	if weather.quality:
		rig.check(weather.burst.count==1 and weather.billows.plumes.size()>2,
			"Held ignition and pressure dust %d"%key)
		rig.check(weather.burst.residue.active==1,"Local cloud anchored to visible ground %d"%key)
		if weather.burst.residue.active:
			var gas=weather.burst.residue.banks[0]
			var grade=gas.node.get_instance_shader_parameter(&"grade")
			rig.check(gas.pale==sp and absf(gas.node.global_position.y+grade.x-gun.last.y)<.006,
				"Cloud profile and airborne origin %d"%key)
		if weather.burst.count:
			var pocket=weather.burst.pieces[0].node
			rig.check(pocket.to_global(Vector3(0.,0.,1.57)).distance_to(gun.last)<.004,
				"Release holds the mouth %d"%key)
	await rig.shot("%d-fire"%key)
	var outside=Vector3(v.theta,v.zoom,rig.game.camera.elevation)
	await rig.key(KEY_H)
	rig.check(v.gun_view and v.tracked_keys[3].caption=="Whole","Tracked gun lens %d"%key)
	await _show("%d-hinge"%key,.416,1.146,.218)
	await rig.key(KEY_H)
	rig.check(not v.gun_view and outside.is_equal_approx(Vector3(v.theta,v.zoom,rig.game.camera.elevation)),
		"Restore orbit after close gun %d"%key)
	if sp: await _show("%d-burst"%key,-1.723,1.237,.06)
	else: await _show("%d-burst"%key,-1.697,1.098,.262)
	rig.check(frozen==[gun.tube.global_transform,weather.now,gun.phase],"Orbit held flash %d"%key)
	await rig.key(KEY_SPACE)
	if sp:
		await rig.draw(5)
		await rig.key(KEY_SPACE)
		rig.check(gun.recoil>.27 and gun.stow==1. and weather.burst.count==0,
			"Travel support clear under recoil %d"%key)
		await _show("%d-cross"%key,-1.801,1.39,.113)
		await _show("%d-roll"%key,-.831,1.372,.045)
		await rig.key(KEY_SPACE)
		await rig.draw(22)
	else: await rig.draw(13)
	await rig.key(KEY_SPACE)
	rig.check(gun.released==1 and gun.recoil<.008 and weather.burst.count==0,"Return %d"%key)
	await _show("%d-smoke"%key,-.08 if sp else .095,1.497,.204)
	if "--short" not in rig.args:
		await _show("%d-dust"%key,-2.02,1.22,.138)
		await rig.key(KEY_SPACE)
		await rig.draw(25)
		await rig.key(KEY_SPACE)
		await _show("%d-lift"%key,-1.756,1.16,.144)
	if "--short" not in rig.args:
		await rig.key(KEY_H)
		await rig.key(KEY_Y)
		rig.check(not v.gun_view and v.tyre_view>=0,"Switch to tracks %d"%key)
		await rig.key(KEY_H)
		await rig.key(KEY_D)
		await rig._wait_for_panels(v.model,false)
		await rig.key(KEY_C)
		rig.check(not v.gun_view and v.panel_index==0 and v.tyre_view<0,"Switch to mark %d"%key)
		await rig.key(KEY_C)
		await _show("%d-scar"%key,.614,.628,.264)
		if "--brief" not in rig.args:
			await rig.key(KEY_SPACE)
			await rig.draw(102)
			await rig.key(KEY_SPACE)
			rig.check(gun.released==2 and gun.yaw<(-.95 if sp else -1.),"Return pass %d"%key)
			await _show("%d-return"%key,1.023,1.12,.116)
			for i in 3: await rig.key(KEY_D)
			rig.check(v.wrecked and v.model.wrecked and not gun.pending and not v.gun_view,"Wreck under traverse %d"%key)
			await _show("%d-broken"%key,-.361,.914,.575)
	await rig.key(KEY_V)
	rig.check(not v.firing and not v.wrecked and not weather.burst.count and not weather.burst.residue.active,"Return to drive %d"%key)

# Record the same camera and sound as the normal viewer. Settle at each
# starting angle while held, then leave a little motion either side of a cut.
func _take(tag:String,n:int,side:int,hour:float,turn:bool,start:int,a:Vector3,b:Vector3,wheel:int=-1):
	await rig.key(KEY_1+side)
	if v.firing!=turn: await rig.key(KEY_V)
	if wheel==-2: await rig.key(KEY_H)
	if wheel>=0:
		await rig.key(KEY_Y)
		for i in wheel: await rig.key(KEY_R)
	rig.game.set_hour(hour)
	await _angle(a.x,a.y,a.z)
	if start>0:
		v._rate(2)
		await rig.draw(start)
		v._rate(0)
		await rig.draw(3)
	var dir=rig.base.path_join(tag)
	if not rig.logic_only: DirAccess.make_dir_recursive_absolute(dir)
	var ok=true
	var t=v.stream
	var first=Engine.get_frames_drawn()
	v._rate(2)
	for i in n:
		var f=float(i)/(n-1)
		var p=a.lerp(b,lerpf(f,smoothstep(.0,1.,f),.45))
		v.theta=p.x
		v.zoom=p.y
		rig.game.camera.elevation=p.z
		await rig.draw()
		if not rig.logic_only:
			var frame=rig.viewport.get_texture().get_image()
			var result=frame.save_jpg(dir.path_join("%04d.jpg"%i),.973)
			ok=ok and result==OK
	v._rate(0)
	var age=v.stream-t
	rig.record("TAKE %s engine frames %d..%d / clock %.4f"%[tag,first,Engine.get_frames_drawn(),age])
	await rig.draw(3)
	rig.check(ok and v.playback==0 and absf(age-n/30.)<.001 and v.firing==turn and
		(wheel<0 or v.tyre_view>=0) and (wheel!=-2 or v.gun_view) and (not turn or v.model.mount.released>0),
		"Record "+tag+" over "+str(n)+" frames")

func _film():
	await _take("cross",112,0,13.4,true,0,Vector3(-.247,1.018,.133),Vector3(.196,1.437,.189))
	await _take("deck",66,1,15.2,false,5,Vector3(1.42,.686,.645),Vector3(2.01,.887,.229))
	await _take("spur",70,2,11.6,false,4,Vector3(-.506,.868,.072),Vector3(.135,1.318,.167),0)
	await _take("drive",93,3,9.4,false,0,Vector3(.461,.94,.102),Vector3(-.407,1.106,.167))
	await _take("echo",109,2,14.7,true,4,Vector3(-1.915,1.286,.205),Vector3(-1.584,1.167,.155))
	await _take("return",129,0,17.2,true,119,Vector3(.696,1.222,.147),Vector3(1.347,1.443,.108))

func _battery():
	# [FICTIONAL] A stationary shot, a drive past the camera, the plume
	# from behind, a close running wheel and two different release poses.
	await _take("support",137,0,14.27,true,0,Vector3(-.979,.923,.132),Vector3(-.696,1.533,.061))
	await _take("ridge",78,1,9.67,false,2,Vector3(.274,.867,.186),Vector3(-.569,1.052,.082))
	await _take("jets",126,1,12.11,true,6,Vector3(-2.087,1.142,.206),Vector3(-1.66,1.537,.04))
	await _take("wheel",62,2,15.64,false,7,Vector3(.416,.928,.091),Vector3(-.043,1.132,.173),2)
	await _take("slide",79,0,14.81,true,32,Vector3(.749,1.388,.265),Vector3(.091,1.008,.287),-2)
	await _take("cheek",125,3,16.72,true,7,Vector3(1.171,.709,.258),Vector3(.388,1.417,.133))
	await _take("high",143,2,10.83,true,139,Vector3(-2.846,1.054,.208),Vector3(-2.269,1.654,.111))

func run(test):
	rig=test
	await rig.choose("Unit viewer")
	await rig.draw(9)
	v=rig.game.studies
	if not v:
		rig.check(false,"Open catalogue")
		return
	var role=3 if "--guns" in rig.args else 2
	for i in role:
		await rig.key(KEY_RIGHT)
	await rig.key(KEY_F3)
	await rig.key(KEY_SPACE)
	if "--motion" in rig.args:
		if role==3: await _battery()
		else: await _film()
		await rig.key(KEY_ESCAPE)
		await rig.draw(5)
		return
	for side in 4:
		await rig.key(KEY_1+side)
		var key=role*10+side
		rig.check(v.playback==0 and v.actor.design==role and v.faction==side,
			"Hold at first frame of %d"%key)
		if "--running-gear" in rig.args:
			await _gear(key)
			continue
		if "--burst" in rig.args:
			await _fire(key)
			continue
		if role==3 and "--brief" in rig.args:
			# Registration frame for the earlier builds' hull-centred camera.
			var lead=v.transit_lead
			v.transit_lead=.0
			if side in [1,2]: await _show("%d-pair"%key,-2.984,.82,.3)
			else: await _show("%d-pair"%key,.003,.89,.38)
			v.transit_lead=lead
		await _show("%d-bow"%key,.003,.89,.38)
		await _show("%d-back"%key,-2.984,.82,.3)
		if "--short" not in rig.args:
			await _show("%d-sun"%key,-.927,.984,.135)
			await _show("%d-roof"%key,1.298,.636,.841)
			await _show("%d-port"%key,2.24,.758,.092)
			await _show("%d-starboard"%key,-.84,.689,.155)
		if "--brief" not in rig.args:
			await rig.key(KEY_SPACE)
			var travelled=v.actor.travel
			await rig.draw(45)
			rig.check(v.actor.travel>travelled,"Drive %d"%key)
			await _show("%d-run"%key,-.416,.86,.125)
			await rig.key(KEY_SPACE)
		await _gear(key)
		await _fire(key)
	await rig.key(KEY_ESCAPE)
	await rig.draw(5)
