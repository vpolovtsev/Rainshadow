extends "res://pipeline/cards/extract.gd"
# [FICTIONAL] The slowed Lift inspection, including the two trestles,
# press, hoist and climbing worker. Store each immutable mesh only once.
const Worksite=preload("res://code/hamlet/worksite.gd")
const Site=2
const Length=384

func make():
	Book.configure()
	var folder=OUT+"lift/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var people=preload("res://code/people.gd").new()
	var mesh=load("res://assets/structures/station%d.res"%Site)
	var size=Book.BUILDINGS[Site].size/mesh.get_meta("plot")
	var scale=Transform3D(Basis.from_scale(Vector3(size.x,1.,size.y)),Vector3.ZERO)
	var e={id=-300-Site,kind=Site,pos=Vector2.ZERO,yaw=0.,faction=0,progress=.018}
	var work=Worksite.new()
	root.add_child(work)
	work.setup(people,e)
	work.cycle=0.
	var clock=.0
	_start()
	for i in Length:
		var target=i/24.
		while clock<target or (i==0 and clock==.0):
			var dt=minf(1./30.,target-clock)
			clock+=dt
			e.progress=clampf(clock/16.,.018,1.)
			work.advance(e,self,dt,clock,Vector3(2.,3.,-11.))
			if clock>=target: break
		await process_frame
		if not filter_ids.is_empty() and str(i) not in filter_ids: continue
		parts=[]
		_bind(mesh,null,0,scale,"masonry")
		_geometry(work,{kind=0,faction=0})
		for part in parts: part.stage=e.progress
		var record=FileAccess.open(folder+"pose%03d.json"%i,FileAccess.WRITE)
		record.store_string(JSON.stringify(parts))
		record.close()
		if i%24==0 or filter_ids.size()>0: print("Frame ",i,"   ",parts.size()," parts")
	parts=[]
	_save("lift/mesh")
	work.free()
	quit()
