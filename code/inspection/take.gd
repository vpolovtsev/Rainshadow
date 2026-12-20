extends RefCounted
# [FICTIONAL] Field reel cut, recorded from the normal game camera.
# The movie writer includes loading and step holds. A draw number at
# either end plus the original frames resolve the matching sound.
static func run(rig,tag:String,n:int,lens:Callable,record:Callable=Callable()):
	var dir=rig.base.path_join(tag)
	if not rig.logic_only: DirAccess.make_dir_recursive_absolute(dir)
	var ok=true
	var lab=rig.game.sim.sandbox
	var tick=rig.game.sim.tick
	var t=rig.game._elapsed
	lens.call(0.)
	await rig.draw(12)
	var first=Engine.get_frames_drawn()
	lab.hold(false)
	for i in n:
		# Keep some motion on both sides of the cut.
		var f=float(i)/(n-1)
		lens.call(lerpf(f,smoothstep(0.,1.,f),.57))
		await rig.draw()
		if record.is_valid(): record.call(i)
		if not rig.logic_only:
			var image=rig.viewport.get_texture().get_image()
			var result=image.save_jpg(dir.path_join("%04d.jpg"%i),.974)
			ok=ok and result==OK
	lab.hold(true)
	var age=rig.game._elapsed-t
	rig.record("TAKE %s engine frames %d..%d / clock %.4f"%[tag,first,Engine.get_frames_drawn(),age])
	await rig.draw(3)
	rig.check(ok and lab.frozen and rig.game.sim.tick==tick+n and absf(age-n/30.)<.001,
		"Move and pause the camera for "+tag+" over "+str(n)+" frames")
