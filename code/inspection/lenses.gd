extends RefCounted
# [FICTIONAL] Compare the same shots through all three presentation lenses.
# The site repeats its local cycle. The global weather clock remains live.
const Optics=preload("res://code/optics.gd")
var rig
var game
var cam
var viewer
var poses={}

func _check_lens(tag:String,moving:bool):
	var k=game.gfx.optics
	var attrs=cam._focus_lens
	var r=Optics.radius(k,game.gfx.quality,rig.size.y,cam.fov,cam.global_position.distance_to(cam.optical_axis),cam._actual_pitch)
	var using_dof=attrs.dof_blur_far_enabled and attrs.dof_blur_near_enabled
	var exposed=game.lighting.shutter.enabled
	var gpu=rig.logic_only or not exposed or game.lighting.shutter.sets.is_valid()
	rig.check(using_dof==(r>.12) and (not using_dof or is_equal_approx(r,attrs.dof_blur_amount*64.)),"Depth of field "+tag)
	rig.check(exposed==(moving and k!=Optics.CLEAR) and exposed==game.lighting.develop.enabled and gpu,"Matched exposure and resolve "+tag)
	rig.record("%s / %s / focus %.4f / radius %.4f / shutter %s"%[tag,Optics.NAMES[k],cam.global_position.distance_to(cam.optical_axis),r,exposed])
	if tag in poses:
		var prior=poses[tag]
		rig.check(prior.is_equal_approx(cam.global_transform),"Camera alignment "+tag)
	else: poses[tag]=cam.global_transform

func _profile(k:int):
	for i in 3:
		if game.gfx.optics==k: break
		await rig.key(KEY_O)
	rig.check(game.gfx.optics==k and cam.profile==k and game.lighting.shutter.profile==k,"Live lens "+Optics.NAMES[k])

func _options():
	await rig.key(KEY_F5)
	await rig.shot("options")
	await rig._option("optics",2)
	await rig._option("quality",0)
	await rig._option("optics",1)
	var keys=game.menu.strips.optics.buttons
	rig.check(game.gfx.optics==2 and keys[0].disabled and keys[1].disabled and keys[2].disabled and not cam._focus_lens.dof_blur_far_enabled,"Fast keeps Cinema without applying it")
	await rig.shot("fast")
	await rig._option("quality",1)
	rig.check(game.gfx.optics==Optics.CINEMA and cam.profile==Optics.CINEMA and not keys[2].disabled,"High restores the lens")
	await rig._option("motion",0)
	await rig.shot("still")
	await rig._option("motion",1)
	await rig._option("optics",0)
	rig.check(game.gfx.motion and cam.profile==Optics.CLEAR,"Clear independent of camera drift")
	await rig._option("optics",1)
	await rig.choose("Done")

func _work():
	await rig.choose("Unit viewer")
	viewer=game.studies
	await rig.key(KEY_TAB)
	viewer._rate(0)
	await rig.key(KEY_J)
	await rig.draw(6)
	await rig.shot("lens-key")
	var frame=cam.global_transform
	await rig.click(viewer.lens_key.get_global_rect().get_center())
	rig.check(viewer.lens_key.caption.ends_with("Cinema") and game.gfx.optics==2 and viewer.stream==.0,"Lens button works in a frozen study")
	await rig.key(KEY_F3)
	for k in [0,1,2]:
		await _profile(k)
		viewer._phase(9)
		await rig.draw(6)
		rig.check(viewer.stream==.0 and viewer.site.detail_camera and viewer.site.piece.worksite!=null,"Frozen bench ready")
		var suffix="-"+Optics.NAMES[k].to_lower()
		_check_lens("hold",false)
		viewer._rate(2)
		await rig.draw(12)
		await rig.shot("seat"+suffix)
		_check_lens("seat",true)
		await rig.draw(8)
		await rig.shot("stroke"+suffix)
		_check_lens("stroke",true)
		viewer._rate(0)
		await rig.draw(3)
		var clock=viewer.stream
		frame=cam.global_transform
		await rig.key(KEY_O)
		rig.check(frame==cam.global_transform and viewer.stream==clock and not game.lighting.shutter.enabled,"No motion while changing focus")
		await _profile(k)
		viewer._phase(10)
		await rig.draw(6)
		viewer._rate(2)
		await rig.draw(80)
		await rig.shot("walk"+suffix)
		_check_lens("walk",true)
		await rig.draw(59)
		await rig.shot("place"+suffix)
		_check_lens("place",true)
		viewer._rate(0)
	await _profile(1)
	game.action("gfx",{motion=false})
	viewer._rate(2)
	await rig.draw(4)
	rig.check(cam._focus_lens.dof_blur_far_enabled and not game.lighting.shutter.enabled,"Still retains depth of field without motion exposure")
	game.action("gfx",{motion=true})
	await rig.key(KEY_ESCAPE)
	await rig.draw(6)

func _city():
	var original=game.cfg.duplicate()
	game.cfg.region=2
	game.cfg.day_minutes=0
	await game._load_field(false,true)
	game.hidden=true
	await rig.draw(8)
	var meadow=preload("res://code/inspection/meadow.gd").new()
	meadow.game=game
	var where=meadow._site(2)
	game.sim.sandbox.hold(true)
	var stamp=game.sim.time
	for k in [0,1,2]:
		await _profile(k)
		var suffix="-"+Optics.NAMES[k].to_lower()
		for tag in ["road","flowers","wide"]:
			var dir=where.along
			if tag=="road":
				dir-=.13*where.out
				rig._district_view(where.road,.32,10.6,atan2(dir.x,dir.y),.101)
			elif tag=="flowers":
				dir-=.63*where.out
				rig._district_view(where.field,.168,3.84,atan2(dir.x,dir.y),.321)
			else:
				rig._district_view(where.road,.65,64.,atan2(dir.x,dir.y),.75)
			await rig.draw(10)
			if tag!="wide": await rig.shot(tag+suffix)
			_check_lens(tag,false)
	rig.check(game.sim.time==stamp and not cam._focus_lens.dof_blur_near_enabled,"No clock advance or command blur")
	await _profile(1)
	game.cfg=original
	await game._load_field(true)
	await rig.draw(5)

func run(inspection):
	rig=inspection
	game=rig.game
	cam=game.camera
	await _options()
	await _work()
	await _city()
