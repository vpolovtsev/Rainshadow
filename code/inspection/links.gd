extends "res://code/inspection/loss.gd"
# [FICTIONAL] The inherited run uses the same catalogue sequence and
# damage controls as the turret study. Change the end run with U.
func _mode(links,choice:int):
	if v.tyre_view<0: await rig.key(KEY_Y)
	for i in 2:
		if links.mode==choice: break
		await rig.key(KEY_U)
	rig.check(links.mode==choice and not links.running and links.visible==(choice>0)
		and v.tyre_view==links.anchor_index and "U" in v.pace_line.text,
		"Select "+["closed","split","shed"][choice])
	# The dummy driver has no instance buffer. On the real renderer also
	# read the original alpha and the pose of each displaced shoe.
	if rig.logic_only: return
	var fixed=v.model.belts.multimesh
	var exact=true
	for j in links.slot.size():
		var data=fixed.get_instance_custom_data(links.slot[j])
		var alpha=.0 if choice>0 else links.stored[j].a
		exact=exact and absf(data.a-alpha)<.001
		if choice>0:
			exact=exact and links.multimesh.get_instance_transform(j).is_equal_approx(links.poses[j])
	rig.check(exact,"One copy of each shoe in the render buffers")

func _look(key:int):
	var loss=await _subject(key,[13.24,10.27,15.11,12.38][key%10],0 if key in [20,22,31,33] else 28)
	await _state(loss,0)
	var links=v.model.broken
	var bank=links.sign_x*links.direction
	var aim=bank*.307
	rig.record("LINKS %d bank %d direction %d count %d seed %d initial %d"%[
		key,links.sign_x,links.direction,links.slot.size(),links.seed_value,links.mode])
	rig.check(v.tracked_keys[0].caption=="Links","Detail button after loss %d"%key)
	await _mode(links,0)
	await _show("%d-closed"%key,aim,.854,.176)
	await _mode(links,1)
	await _show("%d-split"%key,aim,.854,.176)
	await _show("%d-hooks"%key,-bank*.316,.641,.248)
	await _mode(links,2)
	await _show("%d-shed"%key,aim,.937,.315)
	await _show("%d-pins"%key,-bank*.234,.687,.123)
	rig.record("LANDED %d taps %d first %s last %s"%[key,links.split.taps,
		links.poses[links.split.first].origin,links.poses[links.split.last-1].origin])
	var final=links.poses.duplicate()
	await rig.key(KEY_R)
	rig.check(links.elapsed==.0 and links.running,"Hold first frame %d"%key)
	v._rate(2)
	await rig.draw(10)
	v._rate(0)
	var mid=links.poses.duplicate()
	await _show("%d-loose"%key,bank*.13,.941,.189)
	rig.check(mid==links.poses and links.running and mid!=final,"Held above ground %d"%key)
	v._rate(2)
	await rig.draw(79)
	v._rate(0)
	rig.check(final==links.poses and not links.running and loss.mode==0,"Same landing %d"%key)
	await rig.key(KEY_Y)
	rig.check(v.tyre_view<0,"Back to hull %d"%key)
	await rig.key(KEY_U)
	rig.check(v.tyre_view==links.anchor_index and links.mode==0,"U opens links and closes loop %d"%key)
	await rig.key(KEY_D)
	rig.check(not v.wrecked and not v.model.broken and v.tyre_view>=0,"Restored wheel view %d"%key)
	if key==33:
		var selected=v.tyre_view
		await rig.key(KEY_D)
		await rig._wait_for_panels(v.model,false)
		rig.check(v.model.band.target==Vector2i(1,selected),"Mark the selected end wheel")
		for i in 3: await rig.key(KEY_D)
		rig.check(v.wrecked and v.model.broken.anchor_index==selected and v.model.broken.mode==2,
			"Starting in wheel view keeps the selected end")
		await rig.key(KEY_D)
	await rig.key(KEY_Y)

# [FICTIONAL] Film each angle with one live draw per output frame.
func _track(tag:String,n:int,key:int,hour:float,start:int,mode:int,a:Vector3,b:Vector3,half=false,parked=false):
	var loss=await _subject(key,hour,start)
	await _state(loss,0)
	var links=v.model.broken
	await _mode(links,mode)
	if not parked: await rig.key(KEY_R)
	var bank=links.sign_x*links.direction
	a.x*=bank
	b.x*=bank
	await _angle(a.x,a.y,a.z)
	var dir=rig.base.path_join(tag)
	if not rig.logic_only: DirAccess.make_dir_recursive_absolute(dir)
	var ok=true
	var t=v.stream
	var first=Engine.get_frames_drawn()
	var mix=rig.game.atmos.mix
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
	var taps=links.split.taps
	rig.record("LINKS %s at %d Hz, %d ground taps on %d"%[tag,links.split.HZ,taps,key])
	if not parked and taps>0: rig.check(mix.last.has("shoe"),"Metal contact on "+tag)
	rig.check(ok and absf(age-n/(60. if half else 30.))<.001 and v.tyre_view==links.anchor_index
		and links.mode==mode and (parked or links.elapsed>1.73),"Record "+tag+" over "+str(n)+" frames")
	await rig.draw(3)

func _record():
	await _take("moving",63,2,12.94,false,12,Vector3(-.197,.964,.11),Vector3(.387,1.083,.186),0)
	await _track("hang",89,20,11.24,0,1,Vector3(.437,.956,.131),Vector3(.023,1.046,.176))
	await _track("curl",128,21,12.52,28,2,Vector3(.067,1.041,.164),Vector3(.412,.866,.192),true)
	await _track("slats",83,23,14.3,28,1,Vector3(.187,1.029,.082),Vector3(-.323,.869,.113))
	await _track("strike",100,31,14.61,0,2,Vector3(.112,1.148,.175),Vector3(.47,.939,.369))
	await _track("pads",63,32,15.21,28,2,Vector3(.027,.917,.357),Vector3(-.374,.763,.154),false,true)
	await _track("roll",134,33,12.84,0,2,Vector3(.239,1.188,.192),Vector3(-.188,.882,.126),true)
