extends SceneTree
# [FICTIONAL] Exercise the aircraft graphics cache separately from a match.
const Art=preload("res://code/flight.gd")
const Hangar=preload("res://code/flight/hangar.gd")
var failures=0

func expect(ok:bool,label:String):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",label)

func _initialize(): exercise.call_deferred()

func exercise():
	var artist=Art.new()
	var cold=Hangar.pending.is_empty() and Hangar.scenes.is_empty()
	for source in Hangar.WINGS+Hangar.ROTARY:
		cold=cold and ResourceLoader.exists(source) and not ResourceLoader.has_cached(source)
	Hangar.prepare(3,2)
	expect(cold and Hangar.pending.is_empty(),"No aircraft loaded on a ground-only field")
	for kind in [7,8]:
		for style in 4:
			var key=Hangar.path(kind,style)
			var queued=not (style==1 and kind==7)
			if queued:
				for i in 8: Hangar.prepare(kind,style)
			expect(Hangar.pending.size()==int(queued) and not Hangar.scenes.has(key),"One pending request or direct selection "+key)
			if queued and style%2==0:
				var until=Time.get_ticks_msec()+20000
				while ResourceLoader.load_threaded_get_status(key)==ResourceLoader.THREAD_LOAD_IN_PROGRESS and Time.get_ticks_msec()<until:
					await process_frame
				expect(ResourceLoader.load_threaded_get_status(key)==ResourceLoader.THREAD_LOAD_LOADED,"Warm scene "+key)
			var e={kind=kind,id=kind*4+style,faction=style}
			var body=artist.spawn(e)
			var model=body.body.get_child(0)
			var scene=Hangar.acquire(kind,style)
			var meshes=model.find_children("*","MeshInstance3D",true,false)
			var surfaces=0
			var clad=true
			for mesh in meshes:
				for i in mesh.mesh.get_surface_count():
					var source=mesh.mesh.surface_get_material(i)
					if source.resource_name.ends_with("_skin") or source.resource_name.ends_with("_glass"):
						clad=clad and mesh.get_surface_override_material(i) is ShaderMaterial
						surfaces+=1
			Hangar.prepare(kind,style)
			var other=artist.spawn(e)
			expect(model.scene_file_path==key and scene.resource_path==key and model!=other.body.get_child(0)
				and body.rotary==(kind==8) and clad and surfaces>0 and Hangar.pending.is_empty() and Hangar.scenes[key]==scene,
				"Original geometry and films on independent instances "+key)
			body.free()
			other.free()
	expect(Hangar.scenes.size()==8,"All distinct aircraft share the bounded cache")
	Hangar.close()
	Hangar.prepare(7,0)
	Hangar.prepare(8,2)
	Hangar.close()
	expect(Hangar.pending.is_empty() and Hangar.scenes.is_empty(),"Close while hovering with no placement")
	await process_frame
	print("END failures=",failures)
	quit(1 if failures else 0)
