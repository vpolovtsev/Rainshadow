extends "res://code/inspection/fleet.gd"
# [FICTIONAL] Use the actual viewer controls and the game's live floor.
func _state(loss,choice:int):
	for i in 2:
		if loss.mode==choice: break
		await rig.key(KEY_H)
	rig.check(loss.mode==choice and loss.finished and loss.well.visible==(choice!=0)
		and loss.crown.visible==(choice!=0) and v.tracked_keys[3].caption=="Loss",
		"Select "+["seated","caught","free"][choice])

func _subject(key:int,hour:float,start:int=0):
	if v.role!=key/10: await rig.key(KEY_RIGHT if v.role==2 else KEY_LEFT)
	await rig.key(KEY_1+key%10)
	rig.game.set_hour(hour)
	if start>0:
		if not v.firing: await rig.key(KEY_V)
		v._rate(2)
		await rig.draw(start)
		v._rate(0)
		await rig.draw(2)
	rig.check(v.playback==0 and v.faction==key%10 and v.actor.design==key/10,"Stop subject %d"%key)
	await rig.key(KEY_D)
	await rig._wait_for_panels(v.model,false)
	for i in 3: await rig.key(KEY_D)
	var loss=v.model.separation
	rig.check(v.wrecked and loss and loss.finished and v.model.scatter.finished,"Complete while paused %d"%key)
	return loss

func _look(key:int):
	var loss=await _subject(key,[13.24,10.27,15.11,12.38][key%10],0 if key in [21,22,30,33] else 26)
	var side=loss.left_edge
	var azimuth=side*2.384-2.43
	var near_side= -side*1.944-2.43
	var range_factor=.772 if key<30 else .733
	rig.record("POSE %d side %s seed %d direction %s"%[key,side,loss.seed_value,loss.direction])
	await _state(loss,0)
	await _show("%d-seated"%key,near_side,range_factor,.329)
	await _state(loss,1)
	await _show("%d-caught"%key,near_side,range_factor,.329)
	await rig.key(KEY_C)
	rig.check(v.cabin and v.tyre_view<0,"Ring lens %d"%key)
	await _show("%d-gap"%key,-.262,.991,.248)
	await rig.key(KEY_Y)
	rig.check(v.tyre_view>=0 and not v.cabin,"Leave ring for wheel %d"%key)
	await _state(loss,2)
	rig.check(v.tyre_view<0 and not v.cabin and loss.contacts>0,"Release clears wheel view %d"%key)
	await _show("%d-ground"%key,side*.26-2.43,1.08,.571)
	await _show("%d-basin"%key,azimuth,1.039,.174)
	await rig.key(KEY_C)
	await _show("%d-ring"%key,-.37,.944,1.11)
	await rig.key(KEY_C)
	var final=v.model.mount.upper.global_transform
	await rig.key(KEY_R)
	rig.check(loss.time==.0 and not loss.finished,"Hold first frame %d"%key)
	v._rate(2)
	await rig.draw(18)
	v._rate(0)
	var mid=v.model.mount.upper.global_transform
	await _show("%d-air"%key,side*.139-2.43,1.224,.318)
	rig.check(mid==v.model.mount.upper.global_transform and not loss.finished and absf(loss.time-.6)<.002,
		"Hold in flight %d"%key)
	v._rate(2)
	await rig.draw(162)
	v._rate(0)
	rig.check(final.is_equal_approx(v.model.mount.upper.global_transform) and loss.finished,"Repeat landing %d"%key)
	await rig.key(KEY_D)
	rig.check(not v.wrecked and not v.model.separation and v.tracked_keys[3].caption=="Gun","Return to undamaged %d"%key)

# [FICTIONAL] A turn under power, two variations with the turret still
# attached, then two complete separations with the camera following
# the moving centre. End in the well and at the edge of the road.
func _wreck(tag:String,n:int,key:int,hour:float,start:int,mode:int,a:Vector3,b:Vector3,lens=false,half=false):
	var loss=await _subject(key,hour,start)
	await _state(loss,mode)
	if lens:
		await rig.key(KEY_C)
	else:
		await rig.key(KEY_R)
	await _angle(a.x,a.y,a.z)
	var dir=rig.base.path_join(tag)
	if not rig.logic_only: DirAccess.make_dir_recursive_absolute(dir)
	var ok=true
	var t=v.stream
	var first=Engine.get_frames_drawn()
	var mix=rig.game.atmos.mix
	var choice=rig.game.atmos.landing_take
	rig.record("POSE %d side %s / at %s / direction %s"%[key,loss.left_edge,loss.anchor,loss.direction])
	v._rate(1 if half else 2)
	for i in n:
		var f=float(i)/(n-1)
		var p=a.lerp(b,lerpf(f,smoothstep(.0,1.,f),.42))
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
	var audible=choice!=rig.game.atmos.landing_take
	if audible: rig.check(mix.last.has("landing"),"Heard ground contact after release")
	rig.check(audible==(not lens and mode==2 and loss.touched),"Time the contact on "+tag)
	rig.check(ok and absf(age-n/(60. if half else 30.))<.001 and v.cabin==lens and loss.mode==mode,
		"Record "+tag+" over "+str(n)+" frames")
	await rig.draw(4)

func _record():
	await _take("approach",71,2,12.13,false,4,Vector3(-.678,.883,.12),Vector3(.041,.746,.186))
	await _wreck("held",86,22,12.13,0,0,Vector3(-.127,.788,.171),Vector3(.456,1.02,.32))
	await _wreck("tilt",123,21,15.16,8,1,Vector3(-.641,.664,.104),Vector3(.301,.892,.215),false,true)
	await _wreck("edge",58,31,10.37,0,1,Vector3(-.41,1.01,.22),Vector3(.57,1.224,.263),true)
	await _wreck("spill",141,20,13.34,26,2,Vector3(-2.705,1.31,.37),Vector3(-1.861,1.133,.212))
	await _wreck("opening",72,23,11.23,0,2,Vector3(.337,1.253,.703),Vector3(-.442,.736,1.128),true)
	await _wreck("turn",169,32,16.51,38,2,Vector3(.165,1.168,.361),Vector3(.928,1.218,.146),false,true)

func run(test):
	rig=test
	await rig.choose("Unit viewer")
	await rig.draw(9)
	v=rig.game.studies
	if not v:
		rig.check(false,"Open catalogue")
		return
	for i in 2: await rig.key(KEY_RIGHT)
	await rig.key(KEY_F3)
	await rig.key(KEY_SPACE)
	if "--motion" in rig.args:
		await _record()
	else:
		for key in [20,21,22,23,30,31,32,33]: await _look(key)
	await rig.key(KEY_ESCAPE)
	await rig.draw(5)
