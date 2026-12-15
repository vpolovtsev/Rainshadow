extends "res://pipeline/cards/extract.gd"
# [FICTIONAL] Reuse the F4 motion, ground solver and prop poses for a scout study.
const People=preload("res://code/people.gd")
func make():
	Book.configure()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT+"walk/"))
	var people=People.new()
	var e={id=153,design=10,kind=0,spec=Book.unit(10,0),count=1,yaw=0.,faction=0}
	var model=people.spawn(e)
	root.add_child(model)
	var lead=model.members[0]
	lead.sync_performance(4.31)
	var goal=Vector2.ZERO
	for i in range(-12,192):
		var t=i/24.
		var speed=People.study_pace(t,e.spec.speed)
		goal+=Vector2.UP*speed/24.
		lead.advance(goal,0.,speed,self,1./24.,t,3.)
		if i<0: continue
		# Translate the studio camera rig with the formation. The legs keep
		# their individual stance and plant positions from the full walk.
		lead.position.z-=goal.y
		_start()
		await process_frame
		_geometry(model,e)
		_save("walk/reader-%03d"%i)
	model.free()
	quit()
