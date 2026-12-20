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
	rig.check(v.tracked_keys[0].visible and vehicle.terminals.size()==2,"Track lens on %d"%key)
	await rig.key(KEY_Y)
	rig.check(v.tyre_view==n-2 and v.tracked_keys[1].caption=="Next","Start at guide %d"%key)
	await _show("%d-guide"%key,-.511,.861,.118)
	await rig.key(KEY_R)
	rig.check(v.tyre_view==0,"First road wheel %d"%key)
	await _show("%d-road"%key,.32,.812,.087)
	for i in n-2: await rig.key(KEY_R)
	rig.check(v.tyre_view==n-1,"End at drive %d"%key)
	await _show("%d-drive"%key,.465,.872,.176)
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
	await _angle(.095,1.266,.162)
	await rig.key(KEY_SPACE)
	for i in 68:
		if gun.released: break
		await rig.draw()
	await rig.key(KEY_SPACE)
	var frozen=[gun.tube.global_transform,weather.now,gun.phase]
	rig.check(gun.released==1 and gun.recoil>.023 and gun.last.is_finite(),"Muzzle event %d"%key)
	if weather.quality:
		rig.check(weather.burst.count==1 and weather.billows.plumes.size()>2,
			"Held ignition and pressure dust %d"%key)
		rig.check(weather.burst.residue.active==1,"Local cloud anchored to visible ground %d"%key)
		if weather.burst.count:
			var pocket=weather.burst.pieces[0].node
			rig.check(pocket.to_global(Vector3(0.,0.,1.57)).distance_to(gun.last)<.004,
				"Release holds the mouth %d"%key)
	await rig.shot("%d-fire"%key)
	await _show("%d-burst"%key,-1.697,1.098,.262)
	rig.check(frozen==[gun.tube.global_transform,weather.now,gun.phase],"Orbit held flash %d"%key)
	await rig.key(KEY_SPACE)
	await rig.draw(13)
	await rig.key(KEY_SPACE)
	rig.check(gun.released==1 and gun.recoil<.008 and weather.burst.count==0,"Return %d"%key)
	await _show("%d-smoke"%key,.095,1.497,.204)
	if "--short" not in rig.args:
		await _show("%d-dust"%key,-2.02,1.22,.138)
		await rig.key(KEY_SPACE)
		await rig.draw(25)
		await rig.key(KEY_SPACE)
		await _show("%d-lift"%key,-1.756,1.16,.144)
	if "--short" not in rig.args:
		await rig.key(KEY_D)
		await rig._wait_for_panels(v.model,false)
		await _show("%d-scar"%key,.614,.628,.264)
		if "--brief" not in rig.args:
			await rig.key(KEY_SPACE)
			await rig.draw(102)
			await rig.key(KEY_SPACE)
			rig.check(gun.released==2 and gun.yaw<-1.,"Return pass %d"%key)
			await _show("%d-return"%key,1.023,1.12,.116)
			for i in 3: await rig.key(KEY_D)
			rig.check(v.wrecked and v.model.wrecked and not gun.pending,"Wreck under traverse %d"%key)
			await _show("%d-broken"%key,-.361,.914,.575)
	await rig.key(KEY_V)
	rig.check(not v.firing and not v.wrecked and not weather.burst.count and not weather.burst.residue.active,"Return to drive %d"%key)

# Record the same camera and sound as the normal viewer. Settle at each
# starting angle while held, then leave a little motion either side of a cut.
func _take(tag:String,n:int,side:int,hour:float,turn:bool,start:int,a:Vector3,b:Vector3,wheel:int=-1):
	await rig.key(KEY_1+side)
	if v.firing!=turn: await rig.key(KEY_V)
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
		(wheel<0 or v.tyre_view>=0) and (not turn or v.model.mount.released>0),
		"Record "+tag+" over "+str(n)+" frames")

func _film():
	await _take("cross",112,0,13.4,true,0,Vector3(-.247,1.018,.133),Vector3(.196,1.437,.189))
	await _take("deck",66,1,15.2,false,5,Vector3(1.42,.686,.645),Vector3(2.01,.887,.229))
	await _take("spur",70,2,11.6,false,4,Vector3(-.506,.868,.072),Vector3(.135,1.318,.167),0)
	await _take("drive",93,3,9.4,false,0,Vector3(.461,.94,.102),Vector3(-.407,1.106,.167))
	await _take("echo",109,2,14.7,true,4,Vector3(-1.915,1.286,.205),Vector3(-1.584,1.167,.155))
	await _take("return",129,0,17.2,true,119,Vector3(.696,1.222,.147),Vector3(1.347,1.443,.108))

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
		await _film()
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
		if role==2:
			await _gear(key)
			await _fire(key)
	await rig.key(KEY_ESCAPE)
	await rig.draw(5)
