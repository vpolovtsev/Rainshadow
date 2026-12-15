extends RefCounted
# [FICTIONAL] F4 close inspection of the imported costumes, held poses,
# curved glove and turned handle at the worker's original stations.
var rig
var game
var cam
var viewer

func _orbit(name:String,angle:float,tilt:float):
	viewer.theta=angle
	cam.elevation=tilt
	viewer._reframe=true
	cam.cut()
	await rig.draw(4)
	await rig.shot(name)
	var aim=viewer.site.hands_at(cam.range_m)
	rig.check(cam.global_position.is_finite() and cam.optical_axis.distance_to(aim)<.003,"Held lens centred on "+name)

func _view_work():
	viewer._rate(0)
	await rig.key(KEY_J)
	await rig.draw(4)
	await rig.shot("stitches-controls")
	await rig.key(KEY_F3)
	var worker=viewer.site.piece.worksite.crew.members[1]
	var shape=worker.body.find_blend_shape_by_name(&"BenchGrip")
	var cloth=worker.body.material_override
	rig.check(shape>=0 and worker.body.get_blend_shape_value(shape)==1. and cloth.get_shader_parameter("gloves").get_width()==1024 and cloth.get_shader_parameter("twill").get_width()==512,"Closed hand and both live surfaces")
	await rig.key(KEY_H)
	rig.check(is_equal_approx(cam.range_m,1.06) and viewer.stream==.0,"H approaches the workbench while held")
	viewer._rate(2)
	await rig.draw(14)
	viewer._rate(0)
	await rig.draw(2)
	var first=viewer.stream
	await _orbit("settled",-.238,.213)
	await _orbit("cheek",.495,.31)
	await _orbit("knuckles",-1.08,.276)
	await _orbit("crown",-.85,1.07)
	rig.check(viewer.stream==first and not game.lighting.shutter.enabled,"Orbit a held shot without exposure or animation")
	viewer._rate(2)
	await rig.draw(10)
	viewer._rate(0)
	await _orbit("lift",-.238,.213)
	await _orbit("under",.811,.056)
	await _orbit("edge",1.176,.422)
	await _orbit("top",-.417,.865)
	await rig.key(KEY_R)
	rig.check(is_equal_approx(cam.range_m,1.06) and viewer.stream==.0,"Replay keeps the close setting")
	for i in 4: await rig.click(rig.size*.5,MOUSE_BUTTON_WHEEL_UP)
	rig.check(is_equal_approx(cam.range_m,.752),"Near limit")
	await rig.key(KEY_H)
	rig.check(is_equal_approx(cam.range_m,2.97),"H returns to normal distance")
	await rig.key(KEY_C)
	rig.check(not viewer.site.detail_camera and cam.follow_min==1.66,"Overview restores clearance")
	await rig.key(KEY_H)
	rig.check(viewer.site.detail_camera and cam.range_m<1.1,"H also works from overview")

func _delivery():
	await rig.key(KEY_B)
	await rig.key(KEY_H)
	rig.check(is_equal_approx(cam.range_m,1.31) and viewer.phase==10,"H follows the carrier")
	viewer._rate(2)
	await rig.draw(21)
	viewer._rate(0)
	await _orbit("reach",-.756,.215)
	await _orbit("cross",.431,.26)
	await _orbit("plank",-1.5,.393)
	await _orbit("side",-1.96,.21)
	await _orbit("high",-.708,.886)
	viewer._rate(2)
	await rig.draw(61)
	viewer._rate(0)
	await _orbit("lifted",-.756,.215)
	await _orbit("topside",-.424,.87)
	await _orbit("low",-.576,-.273)
	var through=viewer.site.hand_clearance(cam.optical_axis,cam.global_position)
	rig.check(through.y<.036,"Low orbit clears the trestle")
	await _orbit("shelf",-1.691,-.231)
	rig.check(cam.global_position.y<cam.optical_axis.y-.22,"Reveals the underside of the grip")
	await _orbit("return",-2.47,-.195)
	await _orbit("timber",-1.276,.128)
	await _orbit("upright",.457,.221)
	await _orbit("palm",-1.944,.248)
	viewer._rate(2)
	await rig.draw(64)
	viewer._rate(0)
	await _orbit("seat-board",-.798,.271)
	await _orbit("near",-1.57,.327)
	viewer._rate(2)
	await rig.draw(9)
	viewer._rate(0)
	await _orbit("empty",-.756,.215)
	rig.check(not viewer.site.piece.worksite.crew.members[0].gear.handling,"Lens follows the hand through release")
	await rig.key(KEY_C)
	await rig.key(KEY_TAB)
	await rig.key(KEY_H)
	rig.check(viewer.earth_mode and cam.follow_min==1.66,"No hand control or lens leakage into ground studies")

func run(inspection):
	rig=inspection
	game=rig.game
	cam=game.camera
	await rig.choose("Unit viewer")
	viewer=game.studies
	await rig.key(KEY_TAB)
	await rig.key(KEY_O)
	await rig.key(KEY_O)
	rig.check(game.gfx.optics==0,"Clear for close inspection")
	await _view_work()
	await _delivery()
	await rig.key(KEY_O)
	await rig.key(KEY_ESCAPE)
	await rig.draw(5)
	rig.check(game.mode=="brief" and game.gfx.optics==1 and cam.follow_min==1.66,"Field lens restored on return")
