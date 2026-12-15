extends "res://pipeline/cards/extract.gd"
# [FICTIONAL] Offline study of the live work crew, scaffold and parapet.
# Run with -- 2 0.12 0.42 0.81 1.00, or -- 2 film for all 24 fps poses.
const Worksite=preload("res://code/hamlet/worksite.gd")
const Defences=preload("res://code/hamlet/quarters.gd")

func make():
	Book.configure()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT+"jobs/"))
	var sim = Match.new()
	sim.setup({faction=0,region=0,weather=1,light=1,seed=17091,players=2,ffa=false})
	var people=preload("res://code/people.gd").new()
	var index=2 if filter_ids.is_empty() else int(filter_ids[0])
	var e=sim.create(sim.players[0],index,true,Vector2.ZERO,0.)
	var room=sim.quarters.rooms.get(e.id)
	var mesh=load("res://assets/structures/station%d.res"%index)
	var size=Book.BUILDINGS[index].size/mesh.get_meta("plot")
	var scale=Transform3D(Basis.from_scale(Vector3(size.x,1.,size.y)),Vector3.ZERO)
	var work=Worksite.new()
	root.add_child(work)
	work.setup(people,e)
	var watch=Defences.new()
	root.add_child(watch)
	if room:
		watch._place(room,self)
	var timeline=[.12,.27,.46,.73,.94,1.,1.53,2.] if room else [.12,.46,.8,1.]
	if filter_ids.size()>1:
		timeline=[]
		if filter_ids[1]=="sacks":
			for fraction in [.112,.39,.54,.633,.674,.676,.694,.713,.778,.781,.812,.93]:
				timeline.append(1.+fraction)
		elif filter_ids[1]=="crew":
			work.cycle=0.
			for t in [.76,.78,1.2,2.92,4.26,4.86,4.88,5.48,6.83]:
				timeline.append(t/float(Book.BUILDINGS[index].time))
		elif filter_ids[1]=="film":
			work.cycle=0.
			var span=Book.BUILDINGS[index].time
			var wall=Book.rules.fortification_time if room else 0
			for i in range(0,24*(span+wall+2)):
				var second=float(i)/24.
				if second<span or not room: timeline.append(clampf(second/span,.012,1.))
				else: timeline.append(1.+clampf((second-span-1.)/wall,0.,1.))
		else:
			for i in range(1,filter_ids.size()): timeline.append(float(filter_ids[i]))
	var clock=0.
	var sequence=0
	var laid=0.
	for progress in timeline:
		_start()
		var target = progress*Book.BUILDINGS[index].time
		if "film" in filter_ids: target=sequence/24.
		e.progress=minf(progress,1.)
		while clock<target and e.progress<1.:
			var dt = minf(1./30.,target-clock)
			clock+=dt
			work.advance(e,self,dt,clock,Vector3(0.,2.,-8.))
		if e.progress<1.: work.advance(e,self,0.,clock,Vector3(0.,2.,-8.))
		if room and progress>1.:
			var goal=progress-1.
			while laid<goal:
				var dt=minf(1./36.,(goal-laid)*Book.rules.fortification_time)
				laid=minf(goal,laid+dt/Book.rules.fortification_time)
				if goal-laid<.0000001: laid=goal
				room.progress=laid
				watch.show_work(room,self,0)
				watch.supply(room,people,self,e.faction,2,dt,laid*Book.rules.fortification_time,Vector3(0.,2.,-8.))
		await process_frame
		_bind(mesh,null,0,scale,"masonry")
		if progress<1.: _geometry(work,{kind=0,faction=e.faction})
		if progress>1. and room: _geometry(watch,{kind=0,faction=e.faction})
		for part in parts:
			part.stage = progress-1. if progress>1. and part.type=="fieldwork" else e.progress
		var suffix = "f%03d"%sequence if "film" in filter_ids else "%04d"%roundi(progress*1000)
		if "crew" in filter_ids: suffix="detail%02d"%sequence
		if "sacks" in filter_ids: suffix="sacks%02d"%sequence
		_save("jobs/%d-%s"%[index,suffix])
		sequence+=1
	work.free()
	watch.free()
	quit()
