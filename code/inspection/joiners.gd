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

# Dedicated study controls come after the matched older camera paths.
# Leave the comparison film at exactly 738 frames.
func _studies():
	var state=[game.sim.time,game.sim.entities.keys(),game.terrain.earth_revision]
	await rig.key(KEY_J)
	await rig.draw(4)
	rig.check(viewer.phase==9 and viewer.site.detail_camera and viewer.stream==.0 and viewer.site.piece.worksite,"Bench view from paused Lift")
	await rig.key(KEY_F3)
	await rig.shot("bench-controls")
	await rig.key(KEY_F3)
	await rig.key(KEY_SPACE)
	await rig.draw(10)
	await rig.shot("seat")
	await rig.draw(8)
	await rig.shot("stroke")
	await rig.draw(38)
	await rig.shot("pin-two")
	await rig.key(KEY_SPACE)
	await rig.key(KEY_C)
	rig.check(viewer.phase==9 and not viewer.site.detail_camera,"Bench overview")
	await rig.key(KEY_C)
	await rig.key(KEY_R)
	rig.check(viewer.stream==.0 and viewer.site.detail_camera,"Replay at the same workbench")
	await rig.key(KEY_B)
	await rig.draw(4)
	rig.check(viewer.phase==10 and viewer.site.detail_camera and viewer.stream==.0,"Track timber without advancing the clock")
	var initial=viewer.site.mark()
	viewer._rate(2)
	await rig.draw(22)
	await rig.shot("pickup")
	await rig.draw(56)
	await rig.shot("walk")
	await rig.draw(59)
	await rig.shot("place")
	rig.check(initial.distance_to(viewer.site.mark())>2.1 and viewer.site.piece.worksite.crew.members[0].gear.handling,"Camera travelled to the bench with the board")
	await rig.draw(13)
	await rig.shot("placed")
	rig.check(not viewer.site.piece.worksite.crew.members[0].gear.handling and viewer.site.piece.worksite.fitted.visible,"Board released onto the trestle")
	await rig.draw(97)
	rig.check(viewer.site.piece.worksite and viewer.site.mark().distance_to(initial)<.3,"A second delivery can start")
	await rig.key(KEY_K)
	rig.check(viewer.phase==8 and viewer.next_wall.visible and not viewer.steps[9].visible,"Wall finish keeps the full row for browsing walls")
	await rig.key(KEY_B)
	await rig.key(KEY_LEFT)
	await rig.key(KEY_LEFT)
	rig.check(viewer.site_index==0 and viewer.phase==1 and viewer.steps[9].disabled,"Unavailable crew cameras retire when switching to command")
	await rig.key(KEY_J)
	rig.check(viewer.phase==1 and state==[game.sim.time,game.sim.entities.keys(),game.terrain.earth_revision],"Crew studies leave the skirmish alone")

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
	if not film: await _studies()
	await rig.key(KEY_ESCAPE)
	await rig.draw(5)
	rig.check(game.mode!="study","Return to deployment")
