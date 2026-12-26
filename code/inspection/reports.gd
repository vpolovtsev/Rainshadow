extends "res://code/inspection/carriers.gd"
# [FICTIONAL] F4 uses the same visible tip, animated shoulder and mounts
# as the field. Inspect the first exposure, a later position and the wake.
const Styles=preload("res://code/atmos/signatures.gd")


func _orientation(a:Vector3):
	v.theta=a.x
	v.zoom=a.y
	rig.game.camera.elevation=a.z
	v._reframe=true
	rig.game.camera.cut()


func _start(role:int,side:int,hour:float):
	v._rate(0)
	v._role(role)
	await rig.key(KEY_1+side)
	rig.game.set_hour(hour)
	if role==0:
		await rig.key(KEY_K)
		rig.check(v.shot_key.visible and v.stride_mode==3 and v.gear_mode and
				v.model.observation.pending.is_valid(),"Visible load and held release %d"%side)
		_orientation(Vector3(-.671,1.94,.11))
	else:
		if not v.firing: await rig.key(KEY_V)
		rig.check(v.firing and v.model.mount and not v.model.mount.released,"Mount prepared %d"%role)
		if role==13: _orientation(Vector3(.081,1.16,.132))
		else: _orientation(Vector3(.117,1.27 if role==3 else 1.592,.16))
	await rig.draw(11)


func _fire_sequence(role:int,side:int):
	var tag="rifle%d"%side if role==0 else {2:"tank",3:"battery",13:"roof"}[role]
	var hour=[15.77,9.36,18.66,21.37][side] if role==0 else {2:15.37,3:10.26,13:18.16}[role]
	await _start(role,side,hour)
	var fx=rig.game.atmos
	var burst=fx.effects.burst
	var traces=fx.traces
	rig.check(traces.is_empty() and burst.count==0 and burst.gas.active==0,"Change of subject resets the source "+tag)
	if not side and not role:
		await rig.key(KEY_F3)
		await rig.shot("controls")
		await rig.key(KEY_F3)
	v._rate(2)
	for k in 156:
		await rig.draw()
		if not traces.is_empty(): break
	v._rate(0)
	rig.check(traces.size()==1,"One visible release "+tag)
	if traces.is_empty(): return
	var tr=traces[0]
	var style=side if not role else {2:Styles.MAIN,3:Styles.HOWITZER,13:Styles.ROOF}[role]
	var point=v.model.observation.last if role==0 else v.model.mount.last
	rig.check(tr.style==style and tr.start.distance_to(point)<.001 and tr.head.distance_to(point)>.21,
			"Streak from the displayed tip "+tag)
	var frozen=[tr.head,tr.tail,tr.node.global_transform,fx.effects.now]
	if fx.effects.quality:
		var pocket=burst.pieces[0]
		var size=pocket.node.get_instance_shader_parameter(&"footprint")
		rig.check(burst.count==1 and pocket.style==style and
			pocket.node.to_global(Vector3(.0,.0,1.57*size)).distance_to(point)<.003,
			"Hot volume stays on the tip "+tag)
		rig.check((burst.gas.active==1 if style<=4 else burst.residue.active==1),"Independent gas layer "+tag)
	await rig.draw(5)
	await rig.shot(tag+"-flash")
	rig.check(frozen==[tr.head,tr.tail,tr.node.global_transform,fx.effects.now],"Frozen streak "+tag)
	v._rate(2)
	await rig.draw()
	v._rate(0)
	rig.check(tr.head.distance_to(point)>frozen[0].distance_to(point) and tr.start==point,
			"Next exposure travels forward "+tag)
	await rig.draw(4)
	await rig.shot(tag+"-trail")
	v._rate(2)
	await rig.draw(12 if role!=13 else 18)
	v._rate(0)
	await rig.draw(6)
	rig.check(traces.is_empty() and burst.count==0,"Afterglow clears "+tag)
	if fx.effects.quality:
		rig.check((burst.gas.active>=1 if style<=4 else burst.residue.active==1),
				"Smoke stays after the release "+tag)
	await rig.shot(tag+"-smoke")
	if role!=0: await rig.key(KEY_V)


# The player and the CPU checks share the same draw count. Movie mode
# uses the F4 half-speed control for close views of the short release.
func _take_light(tag:String,role:int,side:int,hour:float,angle:Vector3,drift:Vector3,frames:int,lead=0,rate=1):
	await _start(role,side,hour)
	var folder=rig.base.path_join(tag)
	var plan="--montage" in rig.args
	if not (rig.logic_only or plan): DirAccess.make_dir_recursive_absolute(folder)
	_orientation(angle)
	if lead>0:
		v._rate(2)
		await rig.draw(lead)
		v._rate(0)
	await rig.draw(7)
	var start=Engine.get_frames_drawn()
	var elapsed=v.stream
	var ok=true
	var ignition=-1
	var sample_count=0
	v._rate(rate)
	for i in frames:
		var f=float(i)/(frames-1)
		var p=angle+drift*lerpf(f,smoothstep(.0,1.,f),.27)
		v.theta=p.x
		v.zoom=p.y
		rig.game.camera.elevation=p.z
		await rig.draw()
		if not rig.game.atmos.traces.is_empty():
			sample_count+=1
			if ignition==-1: ignition=i
		if plan:
			if i in [0,ignition,ignition+2 if ignition>=0 else -1,frames-1]:
				v._rate(0)
				await rig.shot("%s-%d"%[tag,i])
				v._rate(rate)
		elif not rig.logic_only:
			var image=rig.viewport.get_texture().get_image()
			ok=ok and image.save_jpg(folder.path_join("%04d.jpg"%i),.977)==OK
	v._rate(0)
	var span=v.stream-elapsed
	rig.record("TAKE %s engine frames %d..%d / clock %.4f"%[tag,start,Engine.get_frames_drawn(),span])
	rig.record("First streak %d / exposures %d"%[ignition,sample_count])
	rig.check(ok and absf(span-frames/(60. if rate==1 else 30.))<.001 and ignition>0 and
			ignition<frames-8 and sample_count>=2,"Unbroken take "+tag)
	await rig.draw(5)
	if role!=0: await rig.key(KEY_V)


func _record_lights():
	await _take_light("meadow",0,0,13.85,Vector3(-.395,1.911,.098),Vector3(-.281,.314,-.061),75)
	await _take_light("north",0,1,17.38,Vector3(2.77,1.963,.143),Vector3(.269,-.214,.031),94)
	await _take_light("patrol",13,1,17.91,Vector3(.036,1.13,.237),Vector3(.38,-.27,-.143),91,23)
	await _take_light("lastlight",0,2,18.58,Vector3(-.882,1.62,.094),Vector3(.371,.086,.051),72)
	await _take_light("road",2,0,15.36,Vector3(.074,1.432,.189),Vector3(.181,.261,-.063),114,23)
	await _take_light("woods",0,3,19.37,Vector3(-.398,1.943,.125),Vector3(-.366,-.303,-.064),74)
	await _take_light("height",3,2,9.83,Vector3(-.384,1.26,.153),Vector3(.43,.225,.068),110,44)
	await _take_light("dusk",2,1,18.37,Vector3(-.408,1.48,.093),Vector3(.367,.246,.078),124,21)


func run(test):
	rig=test
	await rig.choose("Unit viewer")
	await rig.draw(9)
	v=rig.game.studies
	if not v:
		rig.check(false,"Open unit viewer")
		return
	if not v.clean: await rig.key(KEY_F3)
	if rig.game.gfx.night_vision: await rig.key(KEY_F7)
	if "--motion" in rig.args: await _record_lights()
	else:
		for i in 4: await _fire_sequence(0,i)
		for role in [13,2,3]: await _fire_sequence(role,0)
	await rig.key(KEY_ESCAPE)
	await rig.draw(5)
