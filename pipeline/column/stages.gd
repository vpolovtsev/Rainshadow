extends "res://pipeline/cards/extract.gd"
# [FICTIONAL] Export the five inspection poses on the same cut as the soil
# study. Capture mesh-space scars, axle transforms and the first forty
# samples of detached trim at the clip rate. Hold the final pose afterward.
const Ground=preload("res://code/terrain.gd")
const Wear=preload("res://code/aftermath.gd")

func make():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT+"wear"))
	Book.configure()
	var game=Match.new()
	game.setup({faction=0,region=0,weather=1,light=1,seed=17091,players=2,ffa=false})
	var land=Ground.new()
	root.add_child(land)
	land.setup(game)
	var front=-game.starts[0].normalized()
	var center=game.starts[0]+front*37.+front.orthogonal()*13.
	var origin=Vector3(center.x,land.height(center),center.y)
	land.stamp(center,4.,.912)
	var factory=preload("res://code/column.gd").new()
	var damage=Wear.new()
	var e=game.create(game.players[0],13,false,center+Vector2(4.12,3.14),-.66)
	e.id=27
	var unit=factory.spawn(e)
	root.add_child(unit)
	unit.position=Vector3(e.pos.x,land.height(e.pos),e.pos.y)
	unit.rotation.y=e.yaw
	unit.place(e,land,.01,4.)
	var stages=[]
	var flight=[]
	for index in 5:
		e.strikes=index
		e.hp=e.max_hp*Wear.PREVIEW_HEALTH[index]
		if index==4:
			damage.wreck(unit,e)
			unit.rest_on(land)
			for i in unit.scatter.pieces.size():
				unit.scatter.pieces[i].node.set_meta(&"loose_index",i)
		else:
			damage.apply(unit,e)
		_start()
		_geometry(unit,e)
		_save("wear/pose%d"%index)
		if index==4:
			for n in 40:
				var frame=[]
				for part in unit.scatter.pieces: frame.append(_matrix(part.node.global_transform))
				flight.append(frame)
				unit.fall(1./24.)
			assert(unit.scatter.finished,"Extend vehicle clip")
		var marks=[]
		var state=unit.get_meta("surface_wear",{})
		var loss=state.get("loss",0.)
		for j in 4:
			var v=Vector4.ZERO
			if not state.is_empty() and state.marks[j]!=null: v=state.marks[j]
			marks.append([v.x,v.y,v.z,v.w*(.85+.8*loss)])
		var up=unit.carriage.global_basis.y
		stages.append({up=[up.x,up.y,up.z],loss=loss,seed=fposmod(e.id*7.719+e.kind*3.391,30.),patina=fposmod(e.id*.61803399,1.),
			marks=marks,base=[origin.x,origin.y,origin.z],location=[e.pos.x-center.x,e.pos.y-center.y]})
		print("Stage ",index," loss ",loss," angle ",unit.carriage.rotation," scar ",marks[maxi(index-1,0)])
	FileAccess.open(OUT+"wear/flight.json",FileAccess.WRITE).store_string(JSON.stringify(flight))
	FileAccess.open(OUT+"wear/pose.json",FileAccess.WRITE).store_string(JSON.stringify(stages))
	unit.free()
	land.free()
	quit()

