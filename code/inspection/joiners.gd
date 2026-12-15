extends RefCounted
# [FICTIONAL] Use the player's construction clock and ordinary structure
# cameras for matched footage of the bench, ladder and upper deck.
var rig
var viewer
var game
var film=false

func _reset(mode:int,zoom:float,orbit:float,tilt:float):
	viewer._rate(0)
	if viewer.phase!=mode: viewer._phase(mode)
	else: viewer._restart()
	if not viewer.site.detail_camera: viewer._focus()
	viewer.zoom=zoom
	viewer.theta=orbit
	game.camera.elevation=tilt
	viewer._reframe=true
	game.camera.cut()
	await rig.draw(5)
	rig.check(viewer.site.detail_camera and viewer.stream==.0 and viewer.site.piece.worksite!=null,"Rebuilt frozen site with the workers present")
	viewer._rate(2)

func _capture(tag:String,count:int,stills:Dictionary):
	var initial=viewer.stream
	if film:
		await rig._clip(tag,count)
	else:
		var last=0
		for frame in stills:
			await rig.draw(frame-last-2)
			await rig.shot(stills[frame])
			last=frame
		await rig.draw(count-last)
	var elapsed=viewer.stream-initial
	rig.record("%s from %.3f to %.3f"%[tag,initial,viewer.stream])
	rig.check(absf(elapsed-count/30.)<.04 and game.camera.global_position.is_finite(),"Stable clock and camera for "+tag)

func run(inspection):
	rig=inspection
	game=rig.game
	film="--motion" in rig.args
	await rig.choose("Unit viewer")
	if game.mode!="study":
		rig.check(false,"Open the study viewer")
		return
	viewer=game.studies
	await rig.key(KEY_TAB)
	if not (viewer.site and viewer.site_mode and viewer.site_index==2):
		rig.check(false,"Start the motor pool")
		await rig.key(KEY_ESCAPE)
		return
	await rig.key(KEY_F3)
	rig.check(viewer.clean and not viewer.panel.visible,"Construction view without the HUD")
	await _reset(0,1.28,.047,.201)
	var work=viewer.site.piece.worksite
	rig.check(work and work.crew.members.size()==2 and work.hoist,"Both ground workers and a deck hand")
	await _capture("trestle",246,{22:"collect",64:"carry",118:"turn",146:"deliver",201:"return"})
	await _reset(0,.462,-.637,.199)
	await rig.draw(23)
	await _capture("bench",126,{7:"bench-a",19:"bench-b",28:"bench-c",48:"bench-d",75:"bench-e",111:"bench-f"})
	await _reset(7,1.,.806,.176)
	await rig.draw(63)
	await _capture("scaffold",366,{51:"climb",107:"platform",155:"raise",222:"guide",266:"release",323:"descend"})
	rig.check(viewer.site.piece.worksite and not viewer.site.piece.worksite.hoist.held,"Panel released before the crew clears the bay")
	await rig.key(KEY_SPACE)
	var before=viewer.stream
	await rig.draw(6)
	rig.check(viewer.stream==before,"Crew playback holds")
	await rig.key(KEY_ESCAPE)
	await rig.draw(5)
	rig.check(game.mode!="study","Return to deployment")
