extends RefCounted
# [FICTIONAL] The live F4 rig, clothing attachment and lens through changes
# of selection, play state, limb pose, heading, group size and lighting.
var rig
var game
var viewer

func _angle(label:String,turn:float,pitch:float,factor:float,offset=Vector2.ZERO):
	viewer.theta=turn
	viewer.zoom=factor
	game.camera.elevation=pitch
	viewer.crop=offset
	viewer._reframe=true
	game.camera.cut()
	await rig.draw(17)
	await rig.shot(label)

func _freeze(actor):
	return [viewer.stream,actor.rig.get_bone_global_pose(actor.bones[2]),actor.gear.model.transform,
		actor.gear.cloth_delta,actor.pack_lag,actor.carry_lag]

func _control():
	await rig.key(KEY_M)
	await rig.draw(22)
	var outside=Vector3(viewer.theta,viewer.zoom,game.camera.elevation)
	await rig.key(KEY_SPACE)
	await rig.click(viewer.gear_key.get_global_rect().get_center())
	await rig.draw(14)
	var first=viewer.model.members[0]
	var start=_freeze(first)
	rig.check(viewer.gear_mode and not viewer.pack_mode and viewer.member_index==0 and
		viewer.gear_key.caption=="Group","Follow the first person's kit")
	await rig.shot("kit")
	await rig.key(KEY_C)
	await rig.key(KEY_G)
	rig.check(viewer.pack_mode and not viewer.gear_mode and viewer.member_index==0,"Switch between all three lenses")
	await rig.key(KEY_H)
	await rig.key(KEY_R)
	viewer._pan(Vector2(39.,27.))
	await rig.draw(5)
	rig.check(viewer.gear_mode and viewer.member_index==1 and viewer.crop.length()>.0,"Change performer and pan the kit")
	await rig.key(KEY_H)
	rig.check(not viewer.gear_mode and viewer.member_index==-1 and viewer.crop==Vector2.ZERO and
		outside.is_equal_approx(Vector3(viewer.theta,viewer.zoom,game.camera.elevation)) and _freeze(first)==start,
		"Moving the camera keeps the pose and returns the group angle")
	await rig.key(KEY_SPACE)
	await rig.key(KEY_F3)

func _study(i:int):
	var label="look"+str(i)
	await rig.key(KEY_1+i)
	await rig.key(KEY_H)
	await rig.draw(29+i*8)
	var actor=viewer.model.members[0]
	var mesh=actor.gear.model.mesh
	var count=mesh.surface_get_array_index_len(0)
	var distant=mesh.get_meta("distant_indices",0)
	rig.check(viewer.faction==i and viewer.gear_mode and viewer.member_index==0 and actor.gear.kit=="carry%d"%i
		and count>distant and distant>0,"Shared mesh and two draw levels %d / %d / %d"%[i,count/3,distant/3])
	if "--motion" in rig.args:
		viewer.theta=[.365,1.076,.46,1.07][i]
		viewer.zoom=[1.174,.936,1.018,1.316][i]
		game.camera.elevation=[.083,.223,.014,.126][i]
		game.camera.cut()
		await rig.draw(14)
		var x=viewer.stream
		var pose=actor.gear.model.transform
		await rig._clip(label,76)
		rig.check(viewer.stream>x and pose!=actor.gear.model.transform,"Carried pose changes during "+label)
		await rig.key(KEY_M)
		return
	await rig.key(KEY_SPACE)
	var held=_freeze(actor)
	await _angle(label,.748,.046,1.)
	if not "--short" in rig.args:
		await _angle(label+"-near",1.051,.226,.493,Vector2(.012,-.037))
		await _angle(label+"-high",.325,.744,.877)
		await _angle(label+"-low",1.296,-.165,.794)
		await _angle(label+"-chest",.831,.018,1.899,Vector2(.02,.058))
	rig.check(held==_freeze(actor),"Cloth and hand pose stay together while orbiting")
	await rig.key(KEY_SPACE)
	await rig.key(KEY_R)
	await rig.draw(34)
	if not "--short" in rig.args: await _angle(label+"-step",.533,.186,1.133)
	await rig.key(KEY_H)
	await rig.draw(12)
	rig.check(not viewer.gear_mode and viewer.member_index<0 and viewer.model.members[0].visible,"Rejoin the moving section")
	if not "--short" in rig.args: await rig.shot(label+"-group")

func run(inspection):
	rig=inspection
	game=rig.game
	await rig.choose("Unit viewer")
	await rig.draw(11)
	viewer=game.studies
	rig.check(viewer and viewer.gear_key.visible and viewer.shell<2,"Foot study offers a kit camera")
	if not viewer: return
	for i in 3:
		if game.gfx.optics==0: break
		await rig.key(KEY_O)
	await _control()
	for i in 4: await _study(i)
	await rig.key(KEY_RIGHT)
	await rig.key(KEY_H)
	await rig.draw(18)
	rig.check(viewer.gear_mode,"Alternative equipment follows the same shoulder")
	await rig.shot("case")
	await rig.key(KEY_RIGHT)
	await rig.key(KEY_H)
	rig.check(not viewer.gear_mode and not viewer.gear_key.visible and viewer.shell>=2,"Leave the carried study on a vehicle")
	await rig.key(KEY_F3)
	await rig.key(KEY_ESCAPE)
	rig.check(game.mode=="brief" and game.sim.time==0.,"Return to deployment")
