extends Node
# [FICTIONAL] Test scenarios exercise invented game rules and effects.

# Opt-in native player inspection. Drive the same hit targets and keyboard
# input as the player; never seed credits, issue simulation commands, patch
# actor positions, or substitute another camera for the live game.
# Explicit --damage and --crowd fixtures below inject isolated simulation
# events and populations. Keep them separate from the input-driven checks.
var game
var viewport
var size:Vector2
var base:String
var fail = 0
var args
var logic_only = false
var _trace:FileAccess
var _cursor = Vector2.ZERO

func record(text):
	var line = "%.2f  %s" % [game.sim.time, text]
	print(line)
	_trace.store_line(line)
	_trace.flush()

func check(actual, text):
	if not actual: fail += 1
	record(("PASS " if actual else "FAIL ") + text)

func draw(n:int=1):
	for i in n:
		if logic_only: await get_tree().process_frame
		else: await RenderingServer.frame_post_draw

# [FICTIONAL] Prove that the packaged mesh really arrived before taking
# the shot. The close camera can also operate while the coarse copy remains.
func _wait_for_panels(ride,wheeled:bool):
	var until=Time.get_ticks_msec()+8000
	while not ride.panels.skin and Time.get_ticks_msec()<until: await draw()
	var mesh=ride.body.mesh
	var state=ride.get_meta(&"surface_wear",{})
	var hit=ride.body.get_instance_shader_parameter(&"strike0")
	check(mesh and mesh==ride.panels.skin and mesh!=state.get("source") and
		(mesh.get_meta(&"panes",0)>0)==wheeled and hit!=null and hit.w>0. and
		Vector3(hit.x,hit.y,hit.z)==Vector3(state.marks[0].x,state.marks[0].y,state.marks[0].z),
		"streamed close body and retained the first mark on %s"%("wheels" if wheeled else "tracks"))

# [FICTIONAL] Record an uninterrupted take on the Sandbox clock. A
# slow renderer can take longer than real time without dropping frames.
func take(label:String,count:int,rate:int,turn=.0,pan=Vector2.ZERO,track=null):
	var folder=base.path_join(label)
	if not logic_only: DirAccess.make_dir_recursive_absolute(folder)
	var start=Engine.get_frames_drawn()
	var sim=game.sim
	var lab=sim.sandbox
	var t=sim.time
	var ok=true
	var eye=game.camera
	var yaw=eye.bearing
	var start_focus=eye.focus
	var offset=start_focus-track.pos if track else Vector2.ZERO
	game.action("lab_rate",rate)
	for i in count:
		eye.bearing=yaw+turn*float(i)/(count-1)
		if track or not pan.is_zero_approx():
			var origin=track.pos+offset if track else start_focus
			eye.focus=origin+pan*smoothstep(.0,1.,float(i)/(count-1))
		await draw()
		if not logic_only:
			var frame=viewport.get_texture().get_image()
			ok=ok and frame.save_jpg(folder.path_join("%04d.jpg"%i),.973)==OK
	lab.hold(true)
	var span=sim.time-t
	record("TAKE %s engine frames %d..%d / clock %.4f"%[label,start,Engine.get_frames_drawn(),span])
	check(ok and absf(span-count*lab.RATES[rate]/30.)<.034,"Unbroken take "+label)
	await draw(2)


func shot(label:String):
	await draw(2)
	if logic_only:
		record("Headless checkpoint "+label)
		return
	var image = viewport.get_texture().get_image()
	if image==null:
		check(false,"Empty viewport: "+label)
		return
	var path = base.path_join(label+".png")
	var code = image.save_png(path)
	check(code==OK and Vector2i(size)==image.get_size(),"frame %s %s"%[label,image.get_size()])

func key(k,ctrl=false,shift=false):
	for down in [true,false]:
		var event = InputEventKey.new()
		event.keycode = k
		event.shift_pressed = shift
		event.ctrl_pressed = ctrl
		event.pressed = down
		viewport.push_input(event,true)
	await draw(2)

func point(p,held=0,ctrl=false):
	var hover = InputEventMouseMotion.new()
	hover.position = p
	hover.global_position = p
	hover.relative = p-_cursor
	hover.button_mask = held
	hover.ctrl_pressed = ctrl
	viewport.push_input(hover,true)
	_cursor = p

func button(p,b,down):
	var e = InputEventMouseButton.new()
	e.position = p
	e.global_position = p
	e.pressed = down
	e.button_index = b
	viewport.push_input(e,true)

func click(p,b=MOUSE_BUTTON_LEFT):
	point(p)
	button(p,b,true)
	button(p,b,false)
	await draw(2)

func choose(title:String):
	if game.menu.plate:
		for c in game.menu.plate.get_children():
			if c is BaseButton and c.caption==title:
				var hit = c.get_global_rect().get_center()
				record("button "+title+" at "+str(hit))
				await click(hit)
				return true
	check(false,"Missing visible control: "+title)
	return false

func desk_button(name:String,value):
	var hit = game.desk._panel._keys
	for i in hit._count:
		var entry = hit._keys[i]
		if entry.command==name and entry.value==value and entry.enabled:
			record("desk "+name+" "+str(value)+" at "+str(entry.area.get_center()))
			await click(entry.area.get_center())
			return true
	check(false,"No enabled desk button: "+name+" / "+str(value))
	return false

func project(p:Vector2,lift:float=0.):
	return game.camera.unproject_position(Vector3(p.x,game.terrain.height(p)+lift,p.y))

func owned(kind,building):
	for e in game.sim.entities.values():
		if e.owner==0 and e.building==building and e.kind==kind: return e
	return null

func select(e):
	var screen = project(e.pos,1.3)
	if e.air: screen = game.camera.unproject_position(game.nodes[e.id].global_position)
	if not e.building and e.kind<2:
		for child in game.nodes[e.id].get_children():
			if child is Node3D and child.has_meta("member") and child.visible:
				screen = game.camera.unproject_position(child.global_position+Vector3.UP)
				break
	record("click %s entity %d"%[screen,e.id])
	check(Rect2(Vector2.ZERO,size).has_point(screen),"selection point within viewport")
	await click(screen)
	check(game.ids.has(e.id),"picked %s, selected %s"%[e.id,game.ids])

func run(app):
	game = app
	viewport = get_viewport()
	size = viewport.get_visible_rect().size
	args = OS.get_cmdline_user_args()
	logic_only = DisplayServer.get_name()=="headless"
	var root = OS.get_executable_path().get_base_dir().get_base_dir()
	base = root.path_join("captures")
	for s in args:
		if s.begins_with("--set="): base = base.path_join(s.trim_prefix("--set=").get_file())
	DirAccess.make_dir_recursive_absolute(base)
	_trace = FileAccess.open(base.path_join("run.txt"),FileAccess.WRITE)
	record("RAINSHADOW / "+Engine.get_version_info().string+" / "+RenderingServer.get_video_adapter_name())
	record("Source project" if OS.has_feature("editor") else "Packaged player")
	if logic_only: record("HEADLESS   /   %s   /   simulation and viewport input only. No renderer, captures or performance evidence."%size)
	else: record("Native %s scale %.2f, TAA %s, seed %s, MSAA %s"%[size,viewport.scaling_3d_scale,viewport.use_taa,app.cfg.seed,viewport.msaa_3d])
	await draw(22)
	await shot("01-deployment")
	record("Ray queries %s / scene instances %d / frames %d"%[game.lighting.rays.capable,game.lighting.rays.active_count,game.lighting.rays.dispatched])
	if "--station" in args: await preload("res://code/inspection/deployment.gd").new().run(self)
	if "--parked" in args: await _parked()
	if "--bankfall" in args: await _bankfall()
	if "--stride" in args: await _stride()
	if "--gloss" in args: await _gloss()
	if "--districts" in args: await _districts()
	if "--tailoring" in args: await preload("res://code/inspection/tailoring.gd").new().run(self)
	if "--lenses" in args: await preload("res://code/inspection/lenses.gd").new().run(self)
	if "--joiners" in args: await preload("res://code/inspection/joiners.gd").new().run(self)
	if "--meadow" in args: await preload("res://code/inspection/meadow.gd").new().run(self)
	if "--sandbox" in args:
		await _sandbox()
	if "--airfield" in args: await preload("res://code/inspection/airfield.gd").new().run(self)
	if "--frames" in args: await _freeze_test()
	if "--bays" in args: await preload("res://code/inspection/bays.gd").new().run(self)
	if "--cinders" in args: await preload("res://code/inspection/cinders.gd").new().run(self)
	elif "--plumes" in args: await preload("res://code/inspection/plumes.gd").new().run(self)
	if "--shoes" in args: await preload("res://code/inspection/shoes.gd").new().run(self)
	elif "--tyres" in args: await preload("res://code/inspection/tyres.gd").new().run(self)
	if "--scrap" in args: await preload("res://code/inspection/scrap.gd").new().run(self)
	if "--sampling" in args: await preload("res://code/inspection/sampling.gd").new().run(self)
	if "--fracture" in args: await preload("res://code/inspection/fracture.gd").new().run(self)
	if "--patrol-report" in args: await preload("res://code/inspection/patrol_report.gd").new().run(self)
	if "--road-report" in args: await preload("res://code/inspection/road_report.gd").new().run(self)
	if "--foot-report" in args: await preload("res://code/inspection/foot_report.gd").new().run(self)
	if "--startle" in args: await preload("res://code/inspection/startle.gd").new().run(self)
	if "--winter" in args: await preload("res://code/inspection/winter.gd").new().run(self)
	if "--yards" in args: await preload("res://code/inspection/yards.gd").new().run(self)
	if "--skyline" in args: await preload("res://code/inspection/skyline.gd").new().run(self)
	if "--corners" in args: await preload("res://code/inspection/corners.gd").new().run(self)
	if "--streets" in args: await preload("res://code/inspection/streets.gd").new().run(self)
	if "--rollover" in args: await preload("res://code/inspection/rollover.gd").new().run(self)
	if "--scenery" in args: await preload("res://code/inspection/scenery.gd").new().run(self)
	if "--scenery-art" in args:
		if OS.has_feature("editor") and not logic_only:
			await load("res://pipeline/cards/scenery.gd").new().render(self)
		else: check(false,"Use a source GPU replay to create scenery cards")
	if "--lighting" in args:
		await _lighting()
	if "--landscapes" in args:
		await _landscapes()
	if "--workshops" in args:
		await _workshops()
	if "--roster" in args:
		await _roster()
	if "--caspian" in args:
		await choose("Iran")
		await choose("Desert")
	if "--cedar" in args:
		await choose("China")
		await choose("Forest")
		await choose("Rain")
	if "--boreal" in args:
		await choose("Russia")
		await choose("Tundra")
		await choose("Snow")
	if "--city" in args:
		await choose("City")
		await choose("Rain")
	if "--stress" in args:
		await choose("Free-for-all")
		await draw(2)
		await choose("10")
		await choose("Tundra")
		await choose("Regional")
	await choose("Deploy")
	for i in 180:
		if app.mode=="play" and not app.busy: break
		await draw()
	check(game.mode=="play", "Deploy enters live field")
	if game.mode=="play":
		await draw(25)
		await shot("02-command")
		if "--sandbox" in args:
			check(not game.sim.sandbox and not game.desk.lab_tools.visible and game.desk._panel.visible,"Normal desk restored after sandbox")
		elif "--sampling" in args or "--fracture" in args or "--startle" in args or "--patrol-report" in args or "--road-report" in args or "--foot-report" in args or "--winter" in args or "--plumes" in args or "--tyres" in args or "--yards" in args or "--skyline" in args or "--corners" in args or "--streets" in args or "--tailoring" in args or "--lenses" in args or "--joiners" in args or "--meadow" in args or "--bays" in args or "--scrap" in args or "--rollover" in args or "--scenery" in args or "--scenery-art" in args or "--frames" in args or "--bankfall" in args or "--parked" in args or "--districts" in args or "--gloss" in args or "--stride" in args: pass
		elif "--catalogue" in args or "--workshops" in args:
			pass
		elif "--landscapes" in args:
			await _works()
		elif "--station" in args:
			await preload("res://code/inspection/deployment.gd").new().report(self)
		elif "--desk" in args:
			await preload("res://code/inspection/command.gd").new().run(self)
		elif "--operations" in args:
			await _operations()
		elif "--soil" in args:
			await _soil()
		elif "--damage" in args:
			await _damage()
		elif "--performance" in args:
			await _performance()
		elif "--lighting" in args:
			await _options()
		elif "--stress" in args:
			await _stress()
		elif "--outcome" in args:
			await _result()
		elif "--air" in args:
			await _overflight()
		else:
			await _journey()
	if not logic_only: check(not game.lighting.rays.supported or game.lighting.rays.capable and game.lighting.rays.dispatched>0,"available GPU lighting initialized and remained valid")
	record("END failures=%d"%fail)
	_trace.close()
	game.shutdown(1 if fail else 0)

# [FICTIONAL] Drive the same on-screen controls used by the player.
func _lab_key(caption):
	for c in game.desk.lab_tools.panel.get_children():
		if c is BaseButton and c.is_visible_in_tree() and c.caption==caption:
			await click(c.get_global_rect().get_center())
			await draw(3)
			return true
	check(false,"Missing sandbox control "+caption)
	return false

# [FICTIONAL] Aim at the live triangles using the same picker as the player.
# Empty bays fall through, so a follow-up must locate a surviving surface.
func _wall_pixel(lot,local:Vector3) -> Vector2:
	var node=lot.node
	var sites=[local]
	var held=node.get_meta(&"held_panels",PackedByteArray())
	if held:
		var model=node.mesh.resource_path.get_file().get_basename()
		var graph=preload("res://code/sim/contacts.gd").fetch(model)
		for j in graph.count:
			if held[j] and graph.points[j].y>.45: sites.append(graph.points[j])
	for site in sites:
		var pixel=game.camera.unproject_position(node.to_global(site))
		if not Rect2(Vector2.ZERO,size).has_point(pixel): continue
		var hit=preload("res://code/sandbox_pick.gd").mark(game,pixel,game.camera.ground_at(pixel),false)
		if hit.lot==lot.key: return pixel
	check(false,"No standing panel under the cursor for plot "+str(lot.key))
	return Vector2.INF

func _clear_lab_site():
	for y in [.54,.41,.64,.32,.73]:
		for x in [.60,.74,.47,.81,.39]:
			var at = size*Vector2(x,y)
			var p = game.camera.ground_at(at)
			if game.sim.sandbox.blocked(game.sim,p,game.reticle.preview_yaw).is_empty():
				if not game.reticle.pick(at): return at
	check(false,"No open site under camera")
	return size*.61

func _field_ready(screen:String):
	for i in 400:
		if game.mode==screen and not game.busy: break
		await draw()
	await draw(7)

# [FICTIONAL] Cross the four configurations in different orders on a
# frozen world. Reuse the existing draw lists and leave game effects on.
func measure_layers(tag:String,layers:Array,mask:Array):
	if logic_only: return
	var keep={}
	var split={}
	for node in game.atmos.effects.get_children():
		if node is MultiMeshInstance3D and node.multimesh in layers:
			keep[node]=node.layers
			split[node]=1<<layers.find(node.multimesh)
	check(keep.size()==layers.size(),"Independent draw lists for "+tag)
	var change=func(bits):
		for m in keep:
			m.layers=keep[m] if (split[m]&bits) else 0
	await measure_modes(tag,mask,change)
	for m in keep: m.layers=keep[m]


func measure_modes(tag:String,mask:Array,apply:Callable):
	if logic_only: return
	var frame=_frame_clock()
	var view=viewport.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view,true)
	var samples=[[],[],[],[]]
	var wall=[[],[],[],[]]
	var frames=Engine.get_frames_drawn()
	for tour in 4:
		for slot in 4:
			var ix=posmod((slot if tour%2==0 else 3-slot)+int(tour/2),4)
			apply.call(mask[ix])
			await draw(10)
			if tour==0 and ix in [0,3]: await shot(tag+("-off" if not ix else "-full"))
			var last=Time.get_ticks_usec()
			for i in 21:
				await draw()
				var now=Time.get_ticks_usec()
				wall[ix].append(float(now-last)*.001)
				last=now
				samples[ix].append(RenderingServer.viewport_get_measured_render_time_gpu(view))
	RenderingServer.viewport_set_measure_render_time(view,false)
	apply.call(mask[3])
	await draw(11)
	for i in 4:
		samples[i].sort()
		wall[i].sort()
		record("FRAME %s mask %d / draw median %.3f ms p95 %.3f ms over %d frames"%[
			tag,mask[i],wall[i][42],wall[i][79],wall[i].size()])
		record("COST %s mask %d / GPU median %.3f ms p95 %.3f ms over %d frames"%[
			tag,mask[i],samples[i][42],samples[i][79],samples[i].size()])
	check(Engine.get_frames_drawn()-frames>=16*31,"Full draws between each timing sample")
	check(frame==_frame_clock() and Engine.max_fps==0,"Natural frame rate and the same held tick across all layer masks")


# [FICTIONAL] Exercise the same frozen clicks, speed choices and frame
# nudges as a player. The render loop continues at the inspection cadence.
func _frame_clock():
	return [game.sim.tick,game.sim.time,game._elapsed,game.atmos.effects.now,game._accum]

func _frozen_click(p:Vector2,ground=false):
	point(p,0,ground)
	for down in [true,false]:
		var event=InputEventMouseButton.new()
		event.position=p
		event.global_position=p
		event.button_index=MOUSE_BUTTON_LEFT
		event.pressed=down
		event.shift_pressed=true
		event.ctrl_pressed=ground
		viewport.push_input(event,true)
	var handled=Time.get_ticks_usec()
	await draw(3)
	return handled

func _freeze_test():
	await choose("Sandbox")
	await _field_ready("play")
	var sim=game.sim
	var lab=sim.sandbox
	var ui=game.desk.lab_tools
	if not lab or not ui:
		check(false,"Open field test")
		return
	var bar=ui.playback
	var rates=bar.speeds
	var bounds=Rect2(Vector2.ZERO,size)
	var valid=bar.is_visible_in_tree() and bounds.encloses(bar.get_global_rect()) and not bar.get_global_rect().intersects(ui.panel.get_global_rect())
	for b in bar.get_children():
		valid=valid and bar.get_global_rect().encloses(b.get_global_rect())
		for c in bar.get_children():
			if b!=c: valid=valid and not b.get_global_rect().intersects(c.get_global_rect())
	check(not bar.lens.visible,"Inspect stays hidden before the first edit")
	check(valid and rates.size()==lab.RATES.size() and rates[game.speed].chosen and lab.RATES[game.speed]==1.,"Clock starts live with reachable separate controls")
	await click(rates[0].get_global_rect().get_center())
	var slow=sim.tick
	await draw(40)
	check(not lab.frozen and game.speed==0 and rates[0].chosen and absi(sim.tick-slow-10)<=1,"Quarter speed from the field bar")
	await shot("clock")
	await key(KEY_K)
	var anchor=_frame_clock()
	await draw(11)
	check(lab.frozen and anchor==_frame_clock() and bar.hold.chosen and game.atmos.mix.paused,"K holds match, field, visual effects, audio and remainder")
	await _lab_key("Tank")
	var point_on_map=_clear_lab_site()
	await click(point_on_map)
	check(anchor==_frame_clock() and lab.placed==1 and game.nodes.has(lab.last),"Frozen placement visible without a tick")
	if not game.nodes.has(lab.last): return
	var subject=sim.entities[lab.last]
	var ground=subject.pos
	var pos=game.nodes[lab.last].global_transform
	await key(KEY_SPACE)
	await draw(16)
	check(game.camera.follows and not game.lighting.shutter.enabled and anchor==_frame_clock(),"Follow with a still exposure while frozen")
	var eye=game.camera.global_position
	var float_time=game.camera._float_time
	await click(size*.57,MOUSE_BUTTON_WHEEL_UP)
	await draw(14)
	check(game.camera.global_position.distance_to(eye)>.05 and game.camera._float_time==float_time and anchor==_frame_clock(),"Move the lens without playing camera drift")
	await key(KEY_SPACE)
	await _study_point(ground,sim.home_yaw+1.47,.31,18.,1.06)
	await key(KEY_F)
	await _lab_key("Light")
	var tap=project(ground,1.1)
	await click(tap)
	check(lab.shots==1 and subject.strikes==1 and subject.hp<subject.max_hp and game.nodes[subject.id].global_transform==pos and anchor==_frame_clock(),"A frozen shot updates the subject immediately")
	await shot("held-mark")
	var original_view=game.camera.global_transform
	await key(KEY_C)
	check(lab.lens==1 and game.camera.range_m<10. and anchor==_frame_clock(),"Inspect a held mark")
	await key(KEY_C)
	check(lab.lens==2 and game.camera.range_m>25.,"Open the view before a wreck")
	await key(KEY_C)
	check(lab.lens==0 and original_view.is_equal_approx(game.camera.global_transform) and anchor==_frame_clock(),"Return to the original mark view")
	var before=game.lighting.hour
	await _lab_key("+ 1 h")
	check(is_equal_approx(fposmod(before+1.,24.),game.lighting.hour) and game.lighting.last_update==sim.time and game.hamlet._last_sun==sim.time and anchor==_frame_clock(),"Update the sun and street lights on a frozen clock")
	await click(bar.step.get_global_rect().get_center())
	await key(KEY_PERIOD)
	await draw(9)
	var exact=lab.frozen and sim.tick==anchor[0]+2 and lab.last_shot==anchor[0] and lab.queued==0
	exact=exact and absf(game._elapsed-anchor[2]-2.*game.STEP)<.000002 and absf(game.atmos.effects.now-anchor[3]-2.*game.STEP)<.000002
	check(exact and game._accum==anchor[4] and game.atmos.mix.paused,"Button and period each advance one tick with remainder and audio held")
	await key(KEY_L)
	check(not lab.frozen and game.speed==1,"L resumes one speed higher")
	await key(KEY_J)
	check(not lab.frozen and game.speed==0,"J moves back through available speeds")
	await click(rates[lab.LIVE_RATE].get_global_rect().get_center())
	await _lab_key("Ruin")
	await _frozen_click(project(ground,1.1))
	anchor=_frame_clock()
	check(lab.frozen and sim.tick==lab.last_shot and lab.shots==2 and not sim.entities.has(subject.id) and not game.nodes.has(subject.id),"Shift-click freezes on first impact and retires destroyed actor")
	await shot("held-hit")
	await _lab_key("Heavy")
	var raw=size*Vector2(.628,.642)
	var site=game.camera.ground_at(raw)
	var elevation=game.terrain.height(site)
	await _frozen_click(raw,true)
	check(lab.shots==3 and anchor==_frame_clock() and game.terrain.height(site)<elevation-.28,"Control and Shift reach the ground at the held frame")
	await key(KEY_C)
	check(lab.lens==1 and game.camera.focus.is_equal_approx(site) and game.camera.focus_height<.2,"C aims at the cut ground")
	await key(KEY_C)
	await key(KEY_C)
	check(lab.lens==0 and lab.shots==3 and anchor==_frame_clock(),"Ground view leaves the last shot alone")
	await key(KEY_F8)
	check(not bar.is_visible_in_tree() and ui.show_tools.is_visible_in_tree(),"Fold bar with Sandbox")
	for i in 7: await key(KEY_PERIOD)
	check(lab.frozen and sim.tick==anchor[0]+7 and lab.shots==3 and game._accum==anchor[4],"Single steps work with the palette folded")
	await key(KEY_F8)
	await shot("grains")
	await key(KEY_F3)
	await key(KEY_PERIOD)
	check(not bar.is_visible_in_tree() and sim.tick==anchor[0]+8,"Single step with the entire HUD hidden")
	await shot("clean")
	await key(KEY_F3)
	await key(KEY_P)
	await draw(4)
	var pause=_frame_clock()
	await choose("2×")
	await choose("Resume")
	await draw(6)
	check(lab.frozen and pause==_frame_clock() and lab.RATES[game.speed]==2.,"Pause menu preserves the held frame and changes the playback rate")
	await click(bar.hold.get_global_rect().get_center())
	var normal=sim.tick
	await draw(18)
	check(not lab.frozen and absi(sim.tick-normal-36)<=1 and not game.atmos.mix.paused,"Resume at the chosen rate without repaying frozen time")
	await key(KEY_K)
	await key(KEY_P)
	await draw(4)
	await choose("Reset sandbox")
	await choose("Reset")
	await _field_ready("play")
	var fresh=game.sim.sandbox
	check(fresh and not fresh.frozen and not fresh.queued and fresh.last_shot<0 and fresh.RATES[game.speed]==1.,"Reset clears the held clock")
	await key(KEY_P)
	await draw(4)
	await choose("Change setup")
	await choose("Leave")
	await _field_ready("brief")
	check(not game.sim.sandbox and game.speed==2,"Normal match rate restored")

func _sandbox():
	var config=game.cfg.duplicate()
	await choose("Sandbox")
	await _field_ready("play")
	check(game.mode=="play" and game.sim.sandbox!=null,"Sandbox begins with its own field")
	if not game.sim.sandbox: return
	var lab=game.sim.sandbox
	var ui=game.desk.lab_tools
	check(ui.panel.visible and not game.desk._panel.visible,"Independent sandbox desk")
	await shot("sandbox-open")
	await _lab_key("Iran")
	await _lab_key("Tank")
	await key(KEY_R)
	check(game.tool=="place" and lab.force==3 and is_equal_approx(game.reticle.preview_yaw,PI*.5),"Rotate a different force's model")
	var here=_clear_lab_site()
	point(here)
	await draw(4)
	await shot("sandbox-place")
	await click(here)
	await draw(8)
	check(lab.placed==1 and game.ids==[lab.last] and game.nodes.has(lab.last),"Place and select model")
	if not game.sim.entities.has(lab.last): return
	var target=game.sim.entities[lab.last]
	check(target.faction==3 and target.owner==0 and target.kind==2,"Foreign model under local control")
	await _lab_key("Structures")
	await _lab_key("Watch build")
	await _lab_key(game.Book.BUILDINGS[1].name)
	await click(_clear_lab_site())
	await draw(10)
	var works=game.sim.entities[lab.last]
	check(works.building and works.progress>0. and works.progress<1.,"Live construction crew option")
	await _lab_key("Hold sun")
	var day=game.lighting.hour
	await draw(16)
	check(is_equal_approx(day,game.lighting.hour),"Hold sun without pausing simulation")
	await _lab_key("+ 1 h")
	check(is_equal_approx(fposmod(day+1.,24.),game.lighting.hour),"Scrub daylight")
	await _lab_key("Run sun")
	await draw(5)
	check(game.sim.cfg.day_minutes>0 and not is_equal_approx(fposmod(day+1.,24.),game.lighting.hour),"Release sun at current hour")
	await _lab_key("Units")
	await key(KEY_F8)
	await draw(4)
	check(not ui.panel.visible and ui.show_tools.visible,"Collapse tools")
	await key(KEY_F8)
	await draw(4)
	var source=owned(2,false)
	await select(source)
	await key(KEY_F)
	await _lab_key("Light")
	var at=project(target.pos,1.43)
	var mount=game.nodes[source.id].mount
	point(at)
	await draw(6)
	check(mount.target.is_finite() and not mount.pending and mount.released==0,"Aim from the selected model before the click")
	lab.hold(true)
	await draw(2)
	var held=mount.tube.global_transform
	await click(at)
	await draw(5)
	check(mount.pending and mount.released==0 and held==mount.tube.global_transform,"Keep queued fire and joint pose while held")
	lab.hold(false)
	for i in 62:
		if mount.released: break
		await draw()
	check(mount.released==1 and not mount.pending and mount.last.is_finite(),"Selected source turns and fires on release")
	check(lab.shots==1 and target.hp<target.max_hp and target.strikes==1,"Click a vehicle to damage it")
	await _lab_key("Heavy")
	await click(at)
	await draw(5)
	check(target.hp>0 and target.hp<target.max_hp*.5 and target.strikes==2,"Repeated test shots accumulate")
	await shot("sandbox-damage")
	await _lab_key("Ruin")
	await click(at)
	await draw(10)
	check(not game.sim.entities.has(target.id) and not game.nodes.has(target.id),"Vehicle loss removes active actor")
	var home=owned(0,true)
	await click(project(home.pos,2.))
	await draw(12)
	check(game.mode=="play" and not game.sim.entities.has(home.id) and not game.sim.defeated,"Test command house destruction without defeat")
	var bare=_clear_lab_site()
	var before=lab.shots
	point(bare,0,true)
	for down in [true,false]:
		var e=InputEventMouseButton.new()
		e.button_index=MOUSE_BUTTON_LEFT
		e.position=bare
		e.global_position=bare
		e.ctrl_pressed=true
		e.pressed=down
		viewport.push_input(e,true)
	await draw(12)
	check(lab.shots==before+1 and not game.sim.ground.scars.is_empty(),"Force a terrain edit")
	await shot("sandbox-wrecks")
	await key(KEY_V)
	await key(KEY_P)
	await draw(5)
	await choose("Reset sandbox")
	await choose("Reset")
	await _field_ready("play")
	check(game.sim.sandbox and game.sim.sandbox.shots==0 and game.sim.entities.size()==4 and game.sim.ground.scars.is_empty(),"Reset sandbox removes edits")
	await key(KEY_P)
	await draw(5)
	await choose("Change setup")
	await choose("Leave")
	await _field_ready("brief")
	check(game.mode=="brief" and not game.sim.sandbox and game.cfg==config and game.sim.cfg==game.cfg,"Leave without overwriting deployment")

# [FICTIONAL] Controlled composition study. Change only the map and the
# normal player camera. Use the same seed, clock, weather and ground heights.
func _district_view(at:Vector2,height:float,distance:float,angle:float,tilt:float):
	var lens=game.camera
	lens.follows=false
	lens.focus=at
	lens.focus_height=height
	lens.range_m=distance
	lens.bearing=angle
	lens.elevation=tilt
	lens.cut()

# [FICTIONAL] An inspection-only test card sits out of view above a polished
# sample. Its reflection should reach the same camera even when SSR cannot.
func _gloss_sample(dimensions:Vector3,center:Vector3,tint:Color,rough:float):
	var shape=BoxMesh.new()
	shape.size=dimensions
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,shape.get_mesh_arrays())
	var mat=StandardMaterial3D.new()
	mat.albedo_color=tint
	mat.roughness=rough
	mesh.surface_set_material(0,mat)
	var part=MeshInstance3D.new()
	part.mesh=mesh
	part.position=center
	game.port.add_child(part)
	return part

func _gloss_frame(level:int,label:String,frames:Array=[]):
	game._settings({reflections=level})
	game.lighting.present(game)
	await draw(5)
	await shot(label)
	var img=viewport.get_texture().get_image()
	frames.append(img)
	var mean=Vector3.ZERO
	for y in range(-32,33,4):
		for x in range(-32,33,4):
			var color=img.get_pixel(int(size.x*.5)+x,int(size.y*.5)+y)
			mean+=Vector3(color.r,color.g,color.b)
	mean/=289.
	record("Gloss sample %s RGB %s"%[label,mean])
	return mean

# [FICTIONAL] Paired native captures keep simulation, rain and camera still
# across the three settings. The field advances between scenes only.
func _gloss_pair(label:String):
	if logic_only:
		await shot(label)
		return
	game.set_process(false)
	var frames=[]
	await _gloss_frame(1,label+"-screen",frames)
	await _gloss_frame(2,label+"-hybrid",frames)
	await _gloss_frame(1,label+"-control",frames)
	game.set_process(true)
	# A working pass should affect more than a handful of pixels. Compare
	# against a second screen-only exposure to reject incidental movement.
	var samples=0
	var changed=0
	var drift=0
	for y in range(3,int(size.y),8):
		for x in range(3,int(size.x),8):
			var base_color:Color=frames[0].get_pixel(x,y)
			var diff:Color=frames[1].get_pixel(x,y)-base_color
			var again:Color=frames[2].get_pixel(x,y)-base_color
			samples+=1
			if maxf(absf(diff.r),maxf(absf(diff.g),absf(diff.b)))>.025: changed+=1
			if maxf(absf(again.r),maxf(absf(again.g),absf(again.b)))>.025: drift+=1
	check(changed>maxi(drift*4,samples/2000),"Hybrid image changed %d of %d samples in %s, control drift %d"%[changed,samples,label,drift])

func _gloss_street():
	var lab=game.sim.sandbox
	lab.role=9
	var at=Vector2(.45,54.)
	var error=lab.place(game.sim,at,PI)
	check(error.is_empty(),"Vehicle placed on the wet street")
	if not error.is_empty(): return
	var driver=game.sim.entities[lab.last]
	_district_view(Vector2(-.3,61.),.25,12.4,-.32,.104)
	await draw(16)
	check(game.sim.order([driver.id],"move",Vector2(.45,81.)).is_empty(),"Rain drive begins")
	for i in 95:
		await draw()
		if driver.pos.y>=58.: break
	check(driver.vel.length()>.2 and driver.pos.y>55.,"Moving vehicle in the wet street")
	await _gloss_pair("arrival")
	var before=driver.pos
	await draw(16)
	check(driver.pos.distance_to(before)>.6,"Vehicle moved between comparisons")
	await _gloss_pair("passing")
	var nearest=INF
	var house
	for lot in game.hamlet._lots:
		if lot.car or not lot.node.mesh.has_meta("plot"): continue
		if lot.node.mesh.resource_path.get_file() not in ["town.res","estate.res","flats.res"]: continue
		var score=lot.node.position.distance_squared_to(Vector3(0.,0.,65.))
		if score<nearest:
			nearest=score
			house=lot
	check(house!=null,"Found a city building beside the wet road")
	if not house: return
	var model=house.node
	var foot=model.mesh.get_meta("plot")
	var p=model.position-model.basis.z*(foot.y*.5+3.74)
	var centre=Vector2(model.position.x,model.position.z)
	var bearing=model.rotation.y+PI
	_district_view(Vector2(p.x,p.z),.13,12.7,bearing+.32,.24)
	await draw(24)
	await _gloss_pair("facade")
	lab.fire(game.sim,centre)
	await draw(67)
	check(house.breached,"Gloss scene has a breached shell")
	await _gloss_pair("breach")

func _gloss():
	if not logic_only and not game.lighting.rays.capable:
		record("Hybrid reflections unavailable on this renderer")
		return
	var original=game.cfg.duplicate()
	game.cfg.region=2
	game.cfg.weather=2
	game.cfg.light=1
	game.cfg.day_minutes=0
	await game._load_field(false,true)
	game.hidden=true
	await draw(8)
	if logic_only:
		await _gloss_street()
		game.cfg=original
		await game._load_field(true)
		await draw(5)
		return
	_district_view(Vector2.ZERO,38.,10.,0.,.44)
	await draw(16)
	var origin=game.camera.optical_axis
	var floor_tile=_gloss_sample(Vector3(8.,.24,10.),origin-Vector3(0.,.12,0.),Color("384046"),.11)
	var marker=_gloss_sample(Vector3(2.75,2.4,.6),origin+Vector3(0.,7.*tan(.44),-7.),Color("90332b"),.65)
	await draw(10)
	var outside=true
	for i in 8:
		var corner=marker.global_transform*marker.mesh.get_aabb().get_endpoint(i)
		if game.camera.is_position_in_frustum(corner): outside=false
	check(outside,"Gloss test card outside the camera")
	game.set_process(false)
	var screen=await _gloss_frame(1,"sample-screen")
	var hybrid=await _gloss_frame(2,"sample-hybrid")
	marker.visible=false
	var empty=await _gloss_frame(2,"sample-clear")
	var control=await _gloss_frame(1,"sample-control")
	check(hybrid.distance_to(screen)>.012 and hybrid.distance_to(empty)>.012,"Hybrid sees the off-screen surface")
	check(screen.distance_to(control)<.012 and empty.distance_to(control)<.012,"Removing the off-screen card restores the sky")
	marker.queue_free()
	floor_tile.queue_free()
	game.set_process(true)
	_district_view(Vector2(0.,65.),.42,14.,.19,.19)
	await draw(27)
	await _gloss_pair("road")
	await _gloss_street()
	game.cfg=original
	await game._load_field(true)
	await draw(5)

# [FICTIONAL] Inspect occupied street plots through the same picker and
# damage path as the field. Keep camera placement independent of the mesh.
func _parked():
	var original=game.cfg.duplicate()
	game.cfg.region=2
	game.cfg.weather=1
	game.cfg.light=1
	game.cfg.day_minutes=0
	await game._load_field(false,true)
	game.hidden=true
	await draw(13)
	var candidates={}
	var sites=[]
	for i in game.hamlet._lots.size():
		var plot=game.hamlet._lots[i]
		if not plot.car: continue
		var kind=plot.node.mesh.resource_path.get_file().get_basename()
		var p=Vector2(plot.node.position.x,plot.node.position.z)
		var reach=8.4 if kind=="van" else 7.55
		var bearing=plot.node.rotation.y
		var best=-INF
		for side in [-1.,1.]:
			var score=-.005*absf(p.length()-144.)
			for angle in [PI+.886*side,-.99*side]:
				var eye=p+Vector2(sin(bearing+angle),cos(bearing+angle))*reach
				for j in game.hamlet.obstacles.size():
					if i==j: continue
					var rect=game.hamlet.obstacles[j]
					for fraction in [.32,.54,.76,1.]:
						var at=p.lerp(eye,fraction)
						score-=maxf(0.,2.1-at.distance_to(at.clamp(rect.position,rect.end)))
			if score>best:
				best=score
				if not candidates.has(kind) or score>candidates[kind].score:
					candidates[kind]={plot=plot,p=p,angle=bearing,side=side,score=score,reach=reach}
		sites.append(kind)
	record("Street vehicles "+str(sites.size())+" / "+str(candidates.keys()))
	await key(KEY_F)
	for kind in ["saloon","wagon","van"]:
		check(candidates.has(kind),"Parked "+kind+" in the street plan")
		if not candidates.has(kind): continue
		var site=candidates[kind]
		var plot=site.plot
		var node=plot.node
		check(is_instance_valid(node),"Independent "+kind+" plot")
		if not is_instance_valid(node): continue
		var center=site.p
		var lens_height=.98 if kind=="van" else .743
		record("Body %s at %s, side %s, score %s"%[kind,center,site.side,site.score])
		for front in [false,true]:
			var angle=site.angle+(PI+.886*site.side if front else -.99*site.side)
			_district_view(center,lens_height,site.reach,angle,.121 if front else .153)
			await draw(15)
			await shot(("nose-" if front else "rear-")+kind)
		var tap=game.camera.unproject_position(node.to_global(Vector3(-.35*site.side,.64,-1.58)))
		var mark=preload("res://code/sandbox_pick.gd").mark(game,tap,game.camera.ground_at(tap),false)
		record("%s from %s, lot %s / %s, reached %s"%[tap,mark.eye,mark.lot,plot.key,mark.contact])
		check(mark.lot==plot.key,"Sandbox pick reaches "+kind)
		if mark.lot!=plot.key: continue
		var count=game.sim.sandbox.shots
		if "--motion" in args:
			await _clip("before-"+kind,22)
			point(tap)
			button(tap,MOUSE_BUTTON_LEFT,true)
			button(tap,MOUSE_BUTTON_LEFT,false)
			await _clip("after-"+kind,89)
		else:
			await click(tap)
			await draw(6)
			await shot("break-"+kind)
			await draw(79)
		check(game.sim.sandbox.shots==count+1 and not is_instance_valid(node),"Sandbox clears "+kind)
		var remains=game.hamlet.parking.shells.values()
		var found=false
		for shell in remains:
			if center.distance_to(Vector2(shell.position.x,shell.position.z))<.1:
				found=shell.get_meta(&"fold").w>.61 and shell.get_surface_override_material(1)==game.hamlet.parking.windows
		check(found,"Crumpled body and separate broken glass for "+kind)
		await shot("shell-"+kind)
	game.cfg=original
	await game._load_field(true)
	await draw(5)

func _districts():
	var original=game.cfg.duplicate()
	for region in 5:
		var name=game.Book.REGIONS[region]
		game.cfg.region=region
		game.cfg.weather=1
		game.cfg.light=1
		game.cfg.day_minutes=0
		await game._load_field(false,true)
		game.hidden=true
		await draw(8)
		_district_view(Vector2.ZERO,0.,740.,.0,1.54)
		await draw(17)
		var keys={}
		var score=-INF
		var house
		var chosen
		var desired=[["lime","stone","chapel"],["pine","timber","birch"],["estate","town","flats"],["adobe","plaza","sand"],["lodge","tin","birch"]][region]
		for plot in game.hamlet._lots:
			if plot.car: continue
			var mesh=plot.node.mesh.resource_path.get_file().get_basename()
			keys[mesh]=keys.get(mesh,0)+1
			var p=Vector2(plot.node.position.x,plot.node.position.z)
			var current=(10 if mesh in desired else 0)-absf(p.length()-144.)*.04
			if plot.node.has_node("Exterior"): current+=7.
			if current>score:
				score=current
				house=plot.node
				chosen=plot
		record("District %s, %d minor roads, %d civilian plots, %s"%[name,game.terrain.lanes.size(),game.hamlet._lots.size(),keys])
		check(house!=null and keys.size()>=3,"Street variety in "+name)
		await shot("plan-"+name)
		if not house: continue
		var center=Vector2(house.position.x,house.position.z)
		var front=house.rotation.y+PI
		_district_view(center,2.4,148.,front+.6,.74)
		await draw(18)
		await shot("quarter-"+name)
		var extent=house.mesh.get_aabb().size
		if house.has_node("Exterior"):
			extent.y=maxf(extent.y,house.get_node("Exterior").mesh.get_aabb().end.y)
		var side=1. if region%2 else -1.
		var distance=clampf(extent.length()*1.59,25.,50.)
		var pixel=Vector2.INF
		var span=house.mesh.get_meta("plot")
		for view in [[.51,.35],[-.54,.38],[.28,.51],[-.22,.57],[.46,.74],[.0,1.24]]:
			_district_view(center,extent.y*.49,distance,front+side*view[0],view[1])
			await draw(3)
			for x in [.0,.21,-.21]:
				var face=Vector3(x*span.x,extent.y*.43,-.49*span.y)
				var at=game.camera.unproject_position(house.to_global(face))
				if not Rect2(Vector2.ZERO,size).has_point(at): continue
				var pick=preload("res://code/sandbox_pick.gd").mark(game,at,game.camera.ground_at(at),false)
				if pick.lot==chosen.key:
					pixel=at
					break
			if pixel.is_finite(): break
		check(pixel.is_finite(),"Clear view of "+name+" house")
		if not pixel.is_finite(): continue
		await draw(16)
		await shot("house-"+name)
		await key(KEY_F)
		await click(pixel)
		await draw(7)
		check(chosen.breached,"Test shot reached the selected "+name+" wall")
		await shot("break-"+name)
		await draw(52)
		await shot("cut-"+name)
	game.cfg=original
	await game._load_field(true)
	await draw(5)

func _landscapes():
	for scene in [["Forest","Dawn","Clear",0],["Desert","Dusk","Clear",8],["Village","Day","Rain",9]]:
		for label in scene.slice(0,3): await choose(label)
		await key(KEY_F4)
		for i in 180:
			if game.mode=="study" and not game.busy: break
			await draw()
		if game.mode!="study":
			check(false,"enter viewer after landscape change")
			return
		await key(KEY_F3)
		record("Initial study %d, expected %d"%[game.studies.role,scene[3]])
		for i in posmod(game.studies.role-scene[3],game.sim.Book.UNITS.size()):
			await key(KEY_LEFT)
			check(game.studies.clean,"study controls hidden after navigation")
		await draw(23)
		if game.cfg!=game.sim.cfg: record("Requested %s / loaded %s"%[game.cfg,game.sim.cfg])
		check(game.cfg==game.sim.cfg and game.studies.role==scene[3],"study at "+scene[0]+" / "+scene[1]+" / "+scene[2])
		await shot(scene[0]+"-"+scene[1])
		if scene[3]==9:
			await key(KEY_4)
			await draw(30)
			await _orbit_lens(Vector2(320,17))
			await draw(23)
			await shot("freight-wet")
			for i in 3: await key(KEY_LEFT)
			await _orbit_lens(Vector2(107,6))
			await key(KEY_SPACE)
			var pose = game.studies.model.get_child(0).global_transform
			var glass = game.camera.global_transform
			await draw(16)
			check(game.studies.role==6 and game.studies.model.get_child(0).global_transform.is_equal_approx(pose) and game.camera.global_transform.is_equal_approx(glass),"freeze holds the compact and the tracking head")
			await shot("compact-hold")
			await key(KEY_SPACE)
			await draw(12)
			check(not game.studies.model.get_child(0).global_transform.is_equal_approx(pose),"moving compact resumes after freeze")
		await key(KEY_ESCAPE)
		check(game.mode=="brief" and game.sim.time==0. and not game.atmos.effects.trails.mesh.visible_instance_count,"study leaves no vehicle wake in deployment")
	await choose("Clear")

func _works():
	await key(KEY_L)
	await draw(6)
	var site = game.sim.orbit.works
	await desk_button("center",site)
	await draw(23)
	check(game.camera.focus.distance_to(site)<.1, "Locate works centers on the freight hangar")
	var home = game.sim.starts[0]
	var bend = home-home.normalized().orthogonal()*12.1
	var ring = Vector2(10.,10.)
	var road = game.sim.ground
	check(road.surface(ring)>1. and game.terrain.road(ring)>.99 and road.surface(Vector2.ZERO)==1.,"the paved loop surrounds the platform")
	check(road.surface(bend)>1. and game.terrain.road(bend)>.99 and road.surface(home)==1.,"movement follows the bypass around the starting house")
	await key(KEY_F3)
	for i in 3: await click(size*.5,MOUSE_BUTTON_WHEEL_UP)
	await draw(17)
	await shot("works")
	await key(KEY_F3)
	await draw(6)
	await desk_button("center",Vector2.ZERO)
	await key(KEY_F3)
	await draw(28)
	check(game.camera.focus.length()<.1, "Locate port centers on the civil platform")
	await shot("platform")

func _wall_finishes(s):
	var store=game.hamlet.chips
	if s.playback==0: await key(KEY_SPACE)
	await click(s.steps[8].get_global_rect().get_center())
	if s.phase!=8 or not s.site.wall_spot:
		check(false,"wall finish opens")
		return
	var frame=game.get_viewport().get_visible_rect().size
	var target=s.site.mark()
	var p=game.camera.unproject_position(target)/frame
	check(s.site.detail_camera and s.next_wall.visible and not s.help.visible and not s.next_wall.disabled and p.x>.51 and p.x<.84 and absf(p.y-.5)<.1,"finish has a clear camera and a street selector")
	await draw(32)
	await key(KEY_SPACE)
	var batch=store.marks(s.site.piece)
	var leader=store.active.back() if store.active else {}
	check(batch.size()==1 and leader and leader.parts>=45 and s.site.piece.material_override==store.exposed,"local finish releases individual chips")
	var haze=game.atmos.effects.billows
	check(haze.quality==0 or haze.plumes.size()>=4,"finish drops and dust share a clock")
	await shot("wall-cut")
	var before=[s.stream,game._elapsed,store.active.size()]
	await draw(4)
	check(before==[s.stream,game._elapsed,store.active.size()],"frozen wall holds all release times")
	await key(KEY_R)
	check(s.stream==.0 and s.site.detail_camera and not store.marks(s.site.piece) and not store.active and haze.plumes.is_empty(),"frozen replay retires fragments and dust")
	await click(s.next_wall.get_global_rect().get_center())
	check(s.site.wall_key=="adobe" and s.site.wall_spot.kind==1,"first civilian finish uses plaster")
	await key(KEY_C)
	check(not s.site.detail_camera and game.camera.range_m>17.,"whole civilian house")
	await key(KEY_C)
	var types={}
	for j in 17:
		var sp=s.site.wall_spot
		types[sp.kind]=true
		var mark=s.site.mark()
		p=game.camera.unproject_position(mark)/frame
		check(s.phase==8 and s.site.wall_index==j+1 and p.x>.51 and p.x<.84 and absf(p.y-.5)<.12 and not game.camera.is_position_behind(mark),"wall %s %s"%[s.site.wall_key,str(p)])
		await key(KEY_N)
	check(types.size()==5 and not s.wall_index and s.site.wall_key=="station0","all five finishes and return to site")
	await key(KEY_SPACE)
	for index in [1,2,3]:
		await click(s.roles[index].get_global_rect().get_center())
		await draw(31)
		check(s.phase==8 and s.site.wall_spot.kind==[0,4,3,2][index] and store.marks(s.site.piece).size()==1,"fitted finish on facility %d"%index)
	await click(s.roles[4].get_global_rect().get_center())
	await key(KEY_K)
	check(s.phase==1 and not s.next_wall.visible and not s.steps[8].visible,"compact site leaves the wall viewer")
	await click(s.roles[0].get_global_rect().get_center())
	await key(KEY_K)
	check(s.phase==8 and s.site.wall_key=="station0","wall finish shortcut")

func _living_rooms(s):
	await key(KEY_U)
	check(s.steps[6].disabled and s.phase==1,"windowless bunker skips the interior view")
	await click(s.roles[0].get_global_rect().get_center())
	await click(s.steps[6].get_global_rect().get_center())
	for index in 4:
		if index>0: await click(s.roles[index].get_global_rect().get_center())
		if s.phase!=6 or not s.site.inside:
			check(false,"open the occupied room")
			return
		await draw(7)
		var view=s.site.inside
		var sash=s.site.piece
		var n=s.site.party.members.filter(func(person): return person.visible).size()
		var center=s.site.mark()
		var eye=game.camera.global_position
		var hit=game.camera.unproject_position(center)/game.get_viewport().get_visible_rect().size
		var face=-view.furniture.global_basis.z.normalized()
		check(view.member==s.site.party.members[0] and n==1 and sash.get_instance_shader_parameter(&"viewed_frame")==int(view.layout.tag.x)
			and s.site.detail_camera and center.distance_to(eye)<5. and face.dot(center.direction_to(eye))>.91
			and hit.x>.51 and hit.x<.84 and absf(hit.y-.5)<.16,
			"window, reader and framing in room %d at %s"%[index,str(hit)])
		if index in [1,2]:
			await draw(88)
			check(s.site.inside.member.gear.focus>.55,"reader has stopped and opened the map")
			await shot("works-occupied-%d"%index)
	await key(KEY_SPACE)
	var inside=s.site.inside
	var still=[s.stream,inside.elapsed,inside.member.global_transform,inside.member.gear.model.transform]
	await draw(5)
	check(still==[s.stream,inside.elapsed,inside.member.global_transform,inside.member.gear.model.transform],"freeze holds the reader, page and room")
	await key(KEY_C)
	check(not s.site.detail_camera and game.camera.range_m>27.,"room can pull back to the workshop")
	await key(KEY_C)
	await key(KEY_R)
	check(s.site.detail_camera and s.site.inside.elapsed==0. and s.stream==0.,"replay from a frozen occupied room")
	await key(KEY_SPACE)
	await key(KEY_D)
	check(s.phase==3 and not s.site.inside,"damage removes the close room")
	await key(KEY_U)
	check(s.phase==6 and s.site.inside,"shortcut brings the room back")

# [FICTIONAL] Exercise the same hoist and worker as a real build. Keep
# handoff under the same camera on a replay and through a paused orbit.
func _lift_study(s):
	await click(s.steps[7].get_global_rect().get_center())
	if s.phase!=7 or not s.site.piece.worksite or not s.site.piece.worksite.hoist:
		check(false,"open the upper deck in the structure viewer")
		return
	await draw(113)
	var job=s.site.piece.worksite.hoist
	var receiver=job.guide
	check(s.site.detail_camera and receiver.step>1. and receiver.step<7. and job.held,"upper deck climb and held load")
	await shot("works-climb")
	await key(KEY_SPACE)
	var frozen=[s.stream,receiver.actor.global_transform,job.bundle.global_transform,job.gate.global_transform]
	await draw(4)
	check(frozen==[s.stream,receiver.actor.global_transform,job.bundle.global_transform,job.gate.global_transform],"freeze holds ladder, gate and cladding")
	await key(KEY_C)
	check(not s.site.detail_camera and game.camera.range_m>=20.,"lift switches to the whole building")
	await key(KEY_C)
	await key(KEY_R)
	check(s.site.detail_camera and s.stream==.0 and s.site.piece.worksite.hoist.guide.step==.0,"frozen replay returns to the foot of the ladder")
	await key(KEY_SPACE)
	await draw(289)
	job=s.site.piece.worksite.hoist
	var screen=game.get_viewport().get_visible_rect().size
	var actual=game.camera.unproject_position(job.bundle.global_position)/screen
	check(job.held and job.guide.on_load>.96 and s.site.handoff_view()>.99 and game.camera.range_m<3.8 and actual.x>.51 and actual.x<.86 and absf(actual.y-.5)<.156,
		"worker and load in the close camera at %s"%str(actual))
	await shot("works-guide")
	await draw(81)
	check(not job.held and job.guide.step<9. and job.guide.step>3. and job.head.position.y>job.bundle.position.y+.14,"clamps separate before the descent")
	await shot("works-release")
	await draw(114)
	check(s.site.piece.worksite==null and s.actor.progress==1.,"completed lifting bay clears")
	await click(s.roles[4].get_global_rect().get_center())
	await key(KEY_L)
	check(s.steps[7].disabled and s.phase==1,"compact site disables lift and shortcut")
	await click(s.roles[1].get_global_rect().get_center())
	await key(KEY_L)
	check(s.phase==7 and s.site.detail_camera,"lift shortcut at the barracks")
	await click(s.roles[3].get_global_rect().get_center())
	check(s.phase==7 and s.site.piece.worksite.hoist,"lift carries over to the flight deck")
	await click(s.roles[2].get_global_rect().get_center())

# [FICTIONAL] Keep a camera target on the actual face while motion is
# stopped. Rotate the selection within the same section then release it.
func _portrait_controls(s):
	if not s.portrait_key.visible or s.shell>=2:
		check(false,"foot unit opens portrait controls")
		return
	await key(KEY_SPACE)
	var group=s.model
	var prev=[s.stream,s.actor.travel]
	var angle=Vector3(s.theta,s.zoom,game.camera.elevation)
	var whole=game.camera.range_m
	var snapshot=[]
	for body in group.members:
		snapshot.append([body.transform,body.eye_line()])
	await click(s.portrait_key.get_global_rect().get_center())
	var view=game.get_viewport().get_visible_rect().size
	var good=group.members.size()==5 and s.playback==0
	var seen={}
	for i in group.members.size():
		if i==1: await click(s.member_key.get_global_rect().get_center())
		elif i>1: await key(KEY_R)
		var member=group.members[i]
		var eye=member.eye_line()
		var at=game.camera.unproject_position(eye)/view
		good=good and s.member_index==i and group.featured==i and group==s.model
		good=good and at.x>.54 and at.x<.82 and absf(at.y-.5)<.165 and game.camera.range_m<1.
		good=good and [s.stream,s.actor.travel]==prev
		seen[member.body.material_override.get_shader_parameter("portrait")]=true
		for k in group.members.size():
			var current=group.members[k]
			good=good and current.visible==(k==i) and [current.transform,current.eye_line()]==snapshot[k]
		if i in [0,1]: await shot("portrait-hold-%d"%i)
	check(good and seen.size()==5,"portrait picks all five faces at rest, isolates one subject and holds animation time")
	await key(KEY_R)
	check(s.member_index==0,"next wraps to the first member")
	await _orbit_lens(Vector2(-33,9))
	for j in 8: await click(view*.5,MOUSE_BUTTON_WHEEL_UP)
	check(is_equal_approx(game.camera.range_m,.323),"portrait close zoom limit")
	await click(view*.5,MOUSE_BUTTON_WHEEL_DOWN)
	check(is_equal_approx(game.camera.range_m,.323/.86),"portrait wheel reverses at the limit")
	await key(KEY_C)
	var reset=s.member_index==-1 and group.featured==-1 and is_equal_approx(whole,game.camera.range_m)
	for body in group.members: reset=reset and body.visible
	check(reset and angle.is_equal_approx(Vector3(s.theta,s.zoom,game.camera.elevation)),"whole group restores lens and all five members")
	await click(s.roles[1].get_global_rect().get_center())
	await key(KEY_C)
	var at_rest=s.model.members[0].eye_line()
	await key(KEY_SPACE)
	await draw(24)
	var eyes=s.model.members[0].eye_line()
	var screen=game.camera.unproject_position(eyes)/view
	check(s.model.members.size()==3 and s.member_index==0 and eyes.distance_to(at_rest)>.14 and absf(screen.y-.5)<.21,"short team portrait moves with the actual head")
	await click(s.roles[2].get_global_rect().get_center())
	check(s.member_index<0 and game.camera.follow_min>1.6 and not s.portrait_key.visible and not s.member_key.visible and
		not s.help.visible and s.tracked_keys[0].visible and s.tracked_keys[0].caption=="Tracks",
		"tank restores its controls and lens limits")
	await click(s.roles[0].get_global_rect().get_center())

# [FICTIONAL] Both halves of the same front light on a stopped and a
# rolling carriage. The camera controls never recreate the current unit.
func screen_pose_check(s,seat,view,index):
	var at=game.camera.unproject_position(seat)/view
	check(s.driver_view==index and at.x>.53 and at.x<.79 and absf(at.y-.5)<.139 and not game.camera.is_position_behind(seat),"driver view %d through live glass"%index)

func _glass_controls(s):
	await click(s.roles[14].get_global_rect().get_center())
	if not s.windscreen_key.visible or s.shell!=9 or not s.model.wipers:
		check(false,"wheeled unit opens glass controls")
		return
	await key(KEY_SPACE)
	var prev=[s.stream,s.actor.travel,game._elapsed]
	var angle=Vector3(s.theta,s.zoom,game.camera.elevation)
	var whole=game.camera.range_m
	var truck=s.model
	var view=game.get_viewport().get_visible_rect().size
	await click(s.windscreen_key.get_global_rect().get_center())
	var point=s._glass_mark()
	var at=game.camera.unproject_position(point)/view
	check(s.windscreen and game.camera.range_m<2.1 and at.x>.53 and at.x<.79 and absf(at.y-.5)<.136,"cab glass fills the frame")
	await shot("cab-front")
	var driver=truck.driver
	if not driver:
		check(false,"near cab has a driver")
		return
	var original_eye=driver.eye_point()
	var original_wheel=driver.angle
	await key(KEY_C)
	var seat=truck.body.to_global(driver.eye_point())
	screen_pose_check(s,seat,view,1)
	await shot("cab-driver")
	await key(KEY_R)
	screen_pose_check(s,seat,view,2)
	await shot("cab-profile")
	await key(KEY_R)
	var hub=truck.body.to_global(truck.seat.hub)
	var middle=game.camera.unproject_position(hub)/view
	var inside=truck.body.to_local(game.camera.global_position)
	var short_lens=game.camera.fov
	check(s.driver_view==3 and middle.x>.38 and middle.x<.76 and absf(middle.y-.5)<.24 and not game.camera.is_position_behind(hub),"passenger seat sees the steering hub")
	await shot("cab-passenger")
	for j in 4: await click(view*.5,MOUSE_BUTTON_WHEEL_UP)
	check(game.camera.fov<short_lens and truck.body.to_local(game.camera.global_position).distance_to(inside)<.001 and driver.angle==original_wheel,"seat zoom adjusts the lens inside the cab")
	await _orbit_lens(Vector2(-25,22))
	var shift=inside.distance_to(truck.body.to_local(game.camera.global_position))
	check(shift>.03 and shift<.17 and truck==s.model and game.camera.near<.04,"limited passenger orbit")
	await key(KEY_R)
	screen_pose_check(s,seat,view,1)
	check(game.camera.near>.06 and is_equal_approx(game.camera.fov,24.),"exterior lens restores clipping and focal length")
	await key(KEY_R)
	await key(KEY_R)
	await key(KEY_C)
	check(not s.driver_view and s.windscreen and s.side<0. and point.is_equal_approx(s._glass_mark()) and driver.eye_point()==original_eye and driver.angle==original_wheel,"glass lens returns without moving the driver")
	await click(s.action_key.get_global_rect().get_center())
	var other=s._glass_mark()
	var screen=game.camera.unproject_position(other)/view
	check(s.side>0. and point.distance_to(other)>.87 and screen.x>.53 and screen.x<.79 and absf(screen.y-.5)<.14,"other light on the same cab")
	await key(KEY_R)
	await _orbit_lens(Vector2(-13,6))
	for j in 9: await click(view*.5,MOUSE_BUTTON_WHEEL_UP)
	check(s.side<0. and game.camera.range_m>=.7 and game.camera.range_m<.76,"near glass, both controls")
	await shot("cab-hinge")
	await key(KEY_W)
	var same=prev==[s.stream,s.actor.travel,game._elapsed] and truck==s.model
	check(same and not s.windscreen and is_equal_approx(whole,game.camera.range_m) and angle.is_equal_approx(Vector3(s.theta,s.zoom,game.camera.elevation)),"cab framing, subject and held time restored")
	var saved_power=game.lighting.displayed
	await click(s.lamp_key.get_global_rect().get_center())
	var near=s._lamp_mark()
	at=game.camera.unproject_position(near)/view
	var lamps=truck.lamps
	var power=game.lighting.road_light.claims.get(lamps.get_instance_id())
	check(s.lamp_view==1 and not s.windscreen and absf(at.y-.5)<.14 and at.x>.53 and at.x<.79 and power and power.strength>.99 and is_equal_approx(game.lighting.displayed,1.),"daylight lamp preview and front beam")
	await shot("lamps-front")
	await click(s.action_key.get_global_rect().get_center())
	var rear=s._lamp_mark()
	screen=game.camera.unproject_position(rear)/view
	check(s.lamp_view==2 and near.distance_to(rear)>4. and absf(screen.y-.5)<.14 and screen.x>.53 and screen.x<.79,"rear light framing")
	for j in 14: await click(view*.5,MOUSE_BUTTON_WHEEL_UP)
	var close_mark=truck.body.to_global(lamps.rear[0])
	check(s._lamp_mark().distance_to(close_mark)<.002 and game.camera.range_m<.79 and game.camera.range_m>=.74,"near rear lens framed")
	await shot("lamps-rear")
	await key(KEY_R)
	check(s.lamp_view==1 and s._lamp_mark().distance_to(truck.body.to_global(lamps.front[0]))<.002,"swap close lights on hold")
	await key(KEY_W)
	check(s.windscreen and not s.lamp_view and is_equal_approx(game.lighting.displayed,saved_power),"glass closes lighting and restores dimmer")
	await key(KEY_L)
	check(s.lamp_view==1 and not s.windscreen,"lights close glass")
	await key(KEY_L)
	check(not s.lamp_view and prev==[s.stream,s.actor.travel,game._elapsed] and is_equal_approx(whole,game.camera.range_m) and angle.is_equal_approx(Vector3(s.theta,s.zoom,game.camera.elevation)) and is_equal_approx(game.lighting.displayed,saved_power),"release lamps and restore pose")
	await key(KEY_W)
	await key(KEY_SPACE)
	await draw(15)
	var current=s._glass_mark()
	screen=game.camera.unproject_position(current)/view
	check(current.distance_to(point)>.22 and not driver.eye_point().is_equal_approx(original_eye) and truck==s.model and s.windscreen and absf(screen.y-.5)<.17,"glass lens travels with the cab")
	await key(KEY_D)
	await key(KEY_C)
	check(s.panel_index==0 and not s.windscreen and game.camera.follow_min>1.6,"wear close-up releases glass")
	await key(KEY_W)
	check(s.panel_index==-1 and s.windscreen,"glass releases wear view")
	await key(KEY_D)
	await key(KEY_D)
	check(s.model.wipers.get_instance_shader_parameter(&"loss")>.78 and s.windscreen,"severe wear parks both blades")
	await key(KEY_L)
	check(s.lamp_view==1 and s.preview_wear==3 and not s.windscreen,"inspect damaged lamps")
	await key(KEY_D)
	check(s.wrecked and not s.lamp_view and not s.windscreen and s.windscreen_key.caption=="Cab" and s.lamp_key.caption=="Replay" and s.tyre_key.visible and s.action_key.caption=="Reset" and not truck.lamps.visible and not truck.wipers.visible and not truck.driver,"wreck retires lamps and glass and opens the replay controls")
	await key(KEY_D)
	check(not s.wrecked and s.windscreen_key.visible and s.model.wipers.visible,"replacing the wreck restores fittings")
	await key(KEY_L)
	await key(KEY_D)
	check(s.model.lamps.intact.is_equal_approx(Vector4(0.,1.,1.,1.)),"first lamp loses power independently")
	await key(KEY_R)
	await key(KEY_D)
	check(s.model.lamps.intact.is_equal_approx(Vector4(0.,1.,0.,1.)) and s.lamp_view==2,"rear mark leaves two corners lit")
	await key(KEY_D)
	check(s.lamp_side==1 and s.model.lamps.intact.is_equal_approx(Vector4(0.,1.,0.,0.)),"last mark selects the other rear glass")
	await click(s.roles[0].get_global_rect().get_center())

func _workshops():
	var g=game.sim
	var before=[g.entities.keys(),g.players[0].credits,g.players[0].hectares,g.players[0].income,
		game.terrain.earth_revision,game.hamlet._excavated.duplicate(),game.hamlet._porches.duplicate(),g.quarters.version]
	await choose("Unit viewer")
	if game.mode!="study":
		check(false,"open studies")
		return
	var s=game.studies
	await _portrait_controls(s)
	await _glass_controls(s)
	await key(KEY_4)
	check(s.roles[9].art_force==3 and s.roles[9].art_index==9 and not s.roles[9].art_site,"roster images follow force selection")
	await key(KEY_1)
	await key(KEY_TAB)
	if not s.site_mode or not s.site:
		check(false,"tab opens structure viewer")
		await key(KEY_ESCAPE)
		return
	await draw(21)
	check(s.roles[2].art_site and s.roles[2].art_index==2 and not s.roles[9].visible,"only nine blueprint images are displayed")
	check(s.site_index==2 and s.site.piece.worksite!=null and s.actor.progress<1.,"motor pool starts from the foundation")
	await shot("works-raised")
	await key(KEY_C)
	await draw(15)
	check(s.site.detail_camera and game.camera.range_m<10.,"detail camera tracks the workers")
	await shot("works-crew")
	await key(KEY_SPACE)
	var frozen=[s.stream,s.actor.progress,game._elapsed]
	await draw(4)
	check(frozen==[s.stream,s.actor.progress,game._elapsed],"freeze holds the worksite and performance clocks")
	await key(KEY_SPACE)
	await key(KEY_R)
	await draw(ceili(s.site.construction_time*30.)+2)
	check(s.site.piece.worksite==null and s.actor.progress==1.,"workers clear the completed site")
	await shot("works-complete")
	await _lift_study(s)
	await click(s.steps[2].get_global_rect().get_center())
	await key(KEY_C)
	await draw(17)
	check(s.phase==2 and s.site.dressing and s.site.dressing.signs.size()==1 and s.site.room.progress<1.,"one active fortification")
	await shot("works-parapet")
	await draw(ceili(s.site.bags_time*30.))
	check(s.site.room.progress==1.,"fortification reaches full height")
	await shot("works-fortified")
	await click(s.steps[4].get_global_rect().get_center())
	await key(KEY_C)
	await draw(67)
	check(s.phase==4 and s.site.detail_camera and s.site.passage.open>.94,"entry opens the shutter during the approach")
	await shot("door-in")
	await key(KEY_SPACE)
	var stop_state=[s.site.passage_tick,s.site.passage.open,s.site.party.members[0].location]
	await draw(4)
	check(stop_state==[s.site.passage_tick,s.site.passage.open,s.site.party.members[0].location],"pause holds the doorway and the walker")
	await key(KEY_SPACE)
	await draw(96)
	check(s.site.passage.finished and s.site.passage.passed==s.site.party_unit.count and is_zero_approx(s.site.passage.open),"last member inside and shutter closed")
	await draw(70)
	check(not s.site.passage.traveling_in and s.site.passage.open>.9,"section reopens the bay on departure")
	await shot("door-out")
	await key(KEY_R)
	await draw(6)
	check(s.site.detail_camera and s.site.passage.traveling_in and s.site.passage.passed==0,"replay keeps the entrance camera")
	await key(KEY_D)
	await draw(70)
	check(s.phase==3 and s.site.rubble and s.site.rubble.visible and s.site.piece.visible,"breach leaves a partial structure")
	var cuts=game.hamlet.panels
	var haze=game.atmos.effects.billows
	check(not haze.plumes.is_empty() if haze.quality else haze.plumes.is_empty(),"panel release schedules dust at selected detail")
	check(cuts.active.size()==1 and cuts.active[0].part==cuts.SECTION and not cuts.active[0].cut.whole,"one local loss")
	await shot("works-breach")
	check(s.site.piece.mesh==cuts.prepared["station2"] and s.site.piece.has_meta(&"held_panels"),"retained motor pool uses the live piece IDs")
	await key(KEY_SPACE)
	var room_framing=Vector3(s.theta,s.zoom,game.camera.elevation)
	var instant=s.stream
	await key(KEY_C)
	await draw(2)
	check(s.stream==instant and s.site.detail_camera and game.camera.range_m<14. and game.camera.global_transform.is_finite(),"frozen room from the near camera")
	await shot("works-room")
	await key(KEY_C)
	await draw(2)
	check(not s.site.detail_camera and Vector3(s.theta,s.zoom,game.camera.elevation).is_equal_approx(room_framing),"room detail returns to previous framing")
	await key(KEY_SPACE)
	await draw(103)
	check(s.site.fallen and s.site.rubble.visible and not s.site.piece.visible,"collapse adds to the same debris")
	check(cuts.active.size()==2 and cuts.active.back().cut.whole and
		cuts.active[0].deposit==cuts.active.back().deposit,"final loss shares the deposit with the falling walls")
	await shot("works-fall")
	await draw(30)
	check(not s.site.piece.visible and cuts.active.size()==1 and cuts.active[0].node.is_visible_in_tree(),"late panels retain their visible parent")
	await draw(ceil(((cuts.Solver.COLUMNS-1)*cuts.Solver.INTERVAL-1.6)*30.)+3)
	check(not s.site.piece.visible and s.site.rubble.visible,"rubble alone remains")
	check(cuts.active.is_empty() and s.site.rubble.get_meta(&"deposit").settled==s.site.structure.graph.count,"all released panels settled once")
	await shot("works-ruins")
	await key(KEY_C)
	await key(KEY_R)
	await draw(2)
	check(haze.plumes.is_empty() and haze.mesh.visible_instance_count==0,"structure replay clears old dust")
	check(s.site.detail_camera and game.camera.range_m<14. and not s.site.piece.has_meta(&"held_panels") and s.site.rubble==null,"restart restores complete wall under the same lens")
	await click(s.steps[5].get_global_rect().get_center())
	await draw(76)
	var chips=game.hamlet.glazing
	var group=chips.active.back() if not chips.active.is_empty() else null
	check(s.phase==5 and s.site.detail_camera and s.site.piece.damage>.36 and not s.site.piece.wreck and group and group.count>0,"window inspection on the workshop releases individual chips")
	await shot("works-windows")
	await key(KEY_SPACE)
	var before_glass=[s.stream,game._elapsed,s.site.piece.damage,chips.active.size()]
	await draw(4)
	check(before_glass==[s.stream,game._elapsed,s.site.piece.damage,chips.active.size()],"freeze holds the glass, damage and release times")
	await key(KEY_C)
	await draw(2)
	check(not s.site.detail_camera and game.camera.range_m>25.,"window camera can pull back")
	await key(KEY_C)
	await key(KEY_R)
	await draw(4)
	check(s.site.detail_camera and s.site.piece.damage==0. and chips.active.is_empty(),"restarting a frozen window clears the drawing and all chips")
	await key(KEY_SPACE)
	for site_type in 4:
		await click(s.roles[site_type].get_global_rect().get_center())
		await draw(3)
		var target=s.site.mark()
		var distance=game.camera.global_position.distance_to(target)
		var actual=game.camera.unproject_position(target)
		var frame=game.get_viewport().get_visible_rect().size
		var relative=actual/frame
		check(s.phase==5 and s.site.detail_camera and distance<7. and distance>3.5 and relative.x>.51 and relative.x<.84 and absf(relative.y-.5)<.14,
			"glass in view %d at %s"%[site_type,str(relative)])
	await click(s.roles[4].get_global_rect().get_center())
	await key(KEY_V)
	check(s.steps[5].disabled and s.phase==1,"windowless site disables glass and its shortcut")
	await _living_rooms(s)
	await click(s.roles[0].get_global_rect().get_center())
	await key(KEY_V)
	await draw(98)
	check(s.phase==5 and s.site.piece.damage>.55 and s.site.piece.damage<.65 and not chips.active.is_empty(),"window shortcut shows the command facade")
	await shot("works-sash")
	await _wall_finishes(s)
	await click(s.steps[1].get_global_rect().get_center())
	for i in g.Book.BUILDINGS.size():
		await click(s.roles[i].get_global_rect().get_center())
		await draw(3)
		check(s.site.order==i and s.site.piece.preview and s.steps[2].disabled==(i>4) and s.steps[4].disabled==(i>4) and s.steps[5].disabled==(i>3) and s.steps[6].disabled==(i>3) and s.steps[7].disabled==(i not in [1,2,3]) and s.steps[0].disabled==(i==0),"structure selection and available stages %d"%i)
		if i>0:
			await click(s.steps[0].get_global_rect().get_center())
			await draw(8)
			check(s.phase==0 and s.site.piece.worksite!=null,"animated site %d"%i)
			await click(s.steps[1].get_global_rect().get_center())
	await click(s.categories[0].get_global_rect().get_center())
	await click(s.roles[10].get_global_rect().get_center())
	if s.role!=10 or s.site_mode:
		check(false,"unit tab restores all sixteen choices")
		await key(KEY_ESCAPE)
		return
	await draw(108)
	var reader=s.model.members[0].gear
	record("Map pause  %.3fs    focus %.3f   travel %.3f"%[s.stream,reader.focus,s.actor.travel])
	check(s.actor.vel.is_zero_approx() and reader.focus>.6,"scout stops and looks down")
	await shot("works-folio")
	await key(KEY_SPACE)
	var cover=reader.model.transform
	await draw(6)
	check(reader.model.transform==cover,"pause holds the open map")
	await key(KEY_SPACE)
	await draw(110)
	check(s.actor.vel.length()>0. and reader.focus<.5,"scout strides away")
	await click(s.roles[2].get_global_rect().get_center())
	for i in 4:
		await key(KEY_D)
		check(s.actor.strikes==i+1 and s.preview_wear==i+1 and s.wrecked==(i==3),"vehicle condition %d"%(i+1))
		if i==0: await _wait_for_panels(s.model,false)
		await shot("works-wear-%d"%(i+1))
		if i==1:
			var exterior=Vector3(s.theta,s.zoom,game.camera.elevation)
			await key(KEY_C)
			await draw(4)
			check(s.panel_index==1 and s._framing_range()<4. and game.camera.global_transform.is_finite(),"close moving panel follows second mark")
			await shot("works-fold")
			await key(KEY_R)
			check(s.panel_index==0 and s.actor.strikes==2,"cycle existing marks with no extra wear")
			await key(KEY_C)
			check(s.panel_index==-1 and exterior==Vector3(s.theta,s.zoom,game.camera.elevation),"close panel restores exterior framing")
		if i==2: await key(KEY_C)
	check(s.panel_index==-1,"wreck exits moving close view")
	check(haze.columns.size()==(1 if haze.quality else 0),"active wreck starts a private fire")
	var rest=s.actor.pos
	await draw(6)
	check(s.actor.pos==rest and s.actor.vel.is_zero_approx(),"wreck remains still")
	await key(KEY_D)
	check(s.actor.hp==s.actor.max_hp and not s.wrecked and s.preview_wear==0,"fresh vehicle")
	await click(s.roles[13].get_global_rect().get_center())
	await key(KEY_SPACE)
	await key(KEY_D)
	await key(KEY_C)
	var travel=s.actor.travel
	await _wait_for_panels(s.model,true)
	await key(KEY_D)
	check(s.preview_wear==2 and s.panel_index==1 and s.actor.travel==travel,"frozen close lens advances to newest mark")
	await key(KEY_R)
	check(s.panel_index==0 and s.actor.travel==travel,"frozen close lens cycles to first mark")
	await key(KEY_D)
	await key(KEY_D)
	check(s.wrecked and s.model.scatter.finished,"paused damage presents the settled vehicle")
	check(haze.columns.is_empty() and haze.plumes.is_empty(),"paused wear selection leaves a clear wreck")
	var outside=Vector3(s.theta,s.zoom,game.camera.elevation)
	await key(KEY_C)
	check(s.cabin and s._framing_range()<6. and game.camera.global_transform.is_finite(),"open-cab detail view")
	await shot("works-cab")
	await key(KEY_C)
	check(not s.cabin and outside==Vector3(s.theta,s.zoom,game.camera.elevation),"return from cab restores the lens")
	await key(KEY_R)
	await draw(3)
	check(not s.model.scatter.finished and s.model.scatter.elapsed==0.,"rewind while frozen")
	await key(KEY_SPACE)
	await draw(8)
	check(s.model.scatter.elapsed>.14 and not s.model.scatter.finished,"loose panels in motion")
	check(not haze.visible.is_empty() if haze.quality else haze.visible.is_empty(),"resume advances fire with falling cargo")
	await shot("works-trim")
	await draw(52)
	check(s.model.scatter.finished,"trim and cargo stop on the ground")
	await key(KEY_C)
	await key(KEY_D)
	check(not s.cabin and not s.wrecked,"reset from inside the cab")
	check(haze.columns.is_empty() and haze.plumes.is_empty(),"reset clears the private plume")
	await click(s.roles[5].get_global_rect().get_center())
	for i in 4: await key(KEY_D)
	check(s.actor.air and s.actor.hp==s.actor.max_hp and not s.wrecked,"air display returns to flying condition")
	await _earth_study(s)
	await key(KEY_ESCAPE)
	check(game.camera.terrain==game.terrain and not game.terrain._work_dirty,"exit from the terrain catalogue restores deployment heights")
	await draw(4)
	var after=[g.entities.keys(),g.players[0].credits,g.players[0].hectares,g.players[0].income,
		game.terrain.earth_revision,game.hamlet._excavated,game.hamlet._porches,g.quarters.version]
	check(game.mode=="brief" and g.time==0. and before==after,"preview leaves the field, fixtures, wallet and territory intact")

# [FICTIONAL] Exercise the catalogue from the real controls. Its temporary
# terrain and vehicle must never alter the deployment snapshot.
# [FICTIONAL] Exercise the live forest controls on the isolated F4 ground.
# Enter with the water study held. Leave it held for the tracks replay.
func _tree_study(f):
	var planted=game.growth.timber.pieces.size()
	var revision=game.terrain.earth_revision
	await click(f.modes[8].get_global_rect().get_center())
	await draw(3)
	if not f.wood or not f.wood.tree:
		check(false,"Trees opens a scan on the bank")
		return
	check(f.mode==8 and f.wood.tree.finished and f.wood.tree.stump.visible and f.wood.tree.cap.visible,"frozen trees open with the settled split")
	await click(f.lenses[1].get_global_rect().get_center())
	await draw(3)
	check(f.lens==1 and game.camera.range_m<5.5 and f.lenses[1].caption=="Break","break camera follows the rooted heel")
	await shot("tree-break")
	await key(KEY_SPACE)
	await key(KEY_R)
	await draw(14)
	var piece=f.wood.tree
	check(not piece.started and piece.crown==piece.planted and not f.cuts,"tree returns before any soil change")
	await draw(39)
	await key(KEY_SPACE)
	var held=[piece.time,piece.crown,piece.foot,piece.roll]
	await draw(3)
	check(held==[piece.time,piece.crown,piece.foot,piece.roll] and piece.started and not piece.grounded,"freeze holds a tree between the break and first contact")
	await shot("tree-tipping")
	await key(KEY_C)
	await key(KEY_C)
	check(f.lens==3 and f.lenses[3].caption=="Crown","C moves from break through plan to the branches")
	await key(KEY_SPACE)
	await draw(109)
	await key(KEY_SPACE)
	check(piece.finished and piece.crown.is_equal_approx(piece.resting) and f.wood.current()=="RESTING","crown finishes rebounding on the new bank")
	await shot("tree-crown")
	for i in 6:
		await key(KEY_D)
		check(f.wood.tree.finished and f.species==i+1 and f.wood.tree.kind==f.Woods.ORDER[i+1],"D advances the planted specimen %d"%(i+1))
	await click(f.next.get_global_rect().get_center())
	check(f.species==0 and f.wood.tree.stump and f.wood.pieces.size()==1,"specimen list wraps without retaining old stumps")
	await click(f.lenses[0].get_global_rect().get_center())
	check(game.growth.timber.pieces.size()==planted and game.terrain.earth_revision==revision,"review leaves the actual stand and relief alone")

func _earth_study(s):
	var haze=game.atmos.effects.billows
	var original=game.terrain
	var saved=original._stamp_table().get_data()
	var initial=original.earth_revision
	await key(KEY_T)
	var f=s.earth
	if not s.earth_mode or not f.field:
		check(false,"open terrain viewer with T")
		return
	await draw(5)
	check(game.camera.terrain==f.field and f.field!=original and f.mode==1,"private ground is bound to the camera")
	check(f.field._work_map==original._work_map and f.depth>.85 and f.high>.065,"cut and rim published through the shared surface")
	check(f.count>0 and f.chips.patches.size()==1 and s.categories[2].chosen and not s.roles[0].visible,"single crater has a debris batch and relief buttons")
	await shot("ground-single")
	var current=f.profile
	var profiles={}
	var all_match=true
	for i in 16:
		await click(f.shapes[i].get_global_rect().get_center())
		var picked=original._variant(Vector4(f.center.x,f.center.y,0.,0.))&15
		profiles[picked]=true
		all_match=all_match and picked==i and f.shapes[i].chosen and f.profile==i and f.depth>.85
	check(all_match and profiles.size()==16,"each terrain picture selects a different surface")
	await key(KEY_RIGHT)
	check(f.profile==0,"terrain keys wrap")
	await click(f.shapes[current].get_global_rect().get_center())
	await click(f.sizes[0].get_global_rect().get_center())
	var small=f.depth
	await click(f.sizes[2].get_global_rect().get_center())
	check(f.size_id==2 and f.depth>small*2 and f.depth<=1.211,"changing radius updates depression and cap")
	await click(f.sizes[1].get_global_rect().get_center())
	await click(f.modes[0].get_global_rect().get_center())
	check(is_zero_approx(f.depth) and not f.count and f.field._stamp_table().get_data()==saved,"intact view has no extra marks")
	await key(KEY_D)
	await key(KEY_D)
	await key(KEY_SPACE)
	await draw(44)
	check(s.playback==0 and f.mode==2 and not f.second and f.field.earth_revision==1,"paused overlap holds before the second cut")
	await key(KEY_SPACE)
	await draw(45)
	check(not haze.visible.is_empty() if haze.quality else haze.visible.is_empty(),"loose dust crosses the rim after the overlap")
	check(f.second and f.field.earth_revision==2 and f.chips.patches.size()==2,"second cut revises the previous deposit")
	check(f.cuts.size()==2 and absf(f.high-(f.field.height(f.rim)-original.height(f.rim)))<.001,"rim camera selects the revised high point")
	await key(KEY_C)
	check(f.lens==1 and game.camera.range_m<6.,"rim camera at the terrain")
	await shot("ground-rim")
	await key(KEY_C)
	check(f.lens==2 and game.camera.elevation>1.36,"plan lens above both cuts")
	await shot("ground-overlap")
	await key(KEY_C)
	var near_piece=f.soil_target
	var piece_index=f.soil_index
	var site=f.chips.patches.front()
	var offset=site.offsets[maxi(0,piece_index)]
	check(f.lens==3 and game.camera.range_m<2. and piece_index>=0 and near_piece.distance_to(f.center+Vector2(offset.x,offset.z))<.001,"Soil aims at a physical first deposit")
	if f.roots: check(site.turf.slots.has(piece_index),"the selected clod carries live turf")
	await shot("ground-soil")
	await key(KEY_R)
	check(f.lens==3 and f.soil_target==near_piece and f.soil_index==piece_index,"same soil close-up through replay")
	check(not f.second and f.field.earth_revision==1,"replay clears the second cut")
	await key(KEY_D)
	check(f.lens==1 and f.lenses[3].disabled,"Patrol returns to the rim camera")
	await click(f.lenses[1].get_global_rect().get_center())
	var live=f.model
	check(f.mode==3 and live and f.subject.design==13 and f.condition==0,"vehicle study on a displaced lip")
	for k in 4: await key(KEY_D)
	check(f.condition==4 and f.model.wrecked and f.subject.hp==0.,"successive wear ends at a grounded wreck")
	await shot("ground-wreck")
	await key(KEY_3)
	check(f.subject.faction==2 and f.model.wrecked and s.faction==2,"terrain vehicle follows the chosen force")
	await key(KEY_D)
	check(f.condition==0 and not f.model.wrecked,"patrol resets without leftover damage")
	var active=game.hamlet.borders.size()
	var live_pieces=game.hamlet.toppled.pieces.size()
	await click(f.modes[4].get_global_rect().get_center())
	if not f.rows:
		check(false,"open a private street boundary")
		return
	check(f.mode==4 and not f.rows.broken and f.rows.line.seen.count(0)==0,"cover starts with a complete wall")
	await draw(36)
	var wall=f.rows
	check(wall.broken and wall.line.seen.has(1) and wall.line.seen.has(0) and not wall.toppled.moving.is_empty(),"partial cut leaves both ends standing")
	await key(KEY_SPACE)
	var visible=wall.toppled.pieces[0].node
	var pose=visible.transform
	await draw(18)
	check(visible.transform==pose and not wall.toppled.moving.is_empty(),"cover motion freezes in place")
	await key(KEY_SPACE)
	await draw(23)
	check(wall.toppled.moving.is_empty() and visible.transform!=pose,"settle on resume")
	await shot("cover-wall")
	await key(KEY_D)
	await draw(54)
	check(f.edging==1 and f.rows.broken and f.rows.line.seen.has(1) and f.rows.line.seen.has(0),"hedge keeps the two unbroken returns")
	await shot("cover-hedge")
	await key(KEY_D)
	await draw(62)
	check(f.edging==2 and f.rows.line.seen.count(1)==1 and f.rows.toppled.pieces.size()>5,"gate loses only one leaf")
	await shot("cover-gate")
	await key(KEY_R)
	check(not f.rows.broken and not f.rows.toppled.pieces.size(),"cover replay clears fallen sections")
	await click(f.modes[5].get_global_rect().get_center())
	if f.mode!=5 or not f.drive:
		check(false,"the moving lane opens")
		return
	var working=f.tracks
	check(f.field.ruts==working and original.ruts!=working and f.model.belts==null,"wheel study uses its own terrain pressure atlas")
	await draw(88)
	await key(KEY_SPACE)
	var frozen=f.model.global_transform
	var laid=f.drive.path.size()
	await draw(16)
	check(s.playback==0 and f.model.global_transform==frozen and f.drive.path.size()==laid and laid>8,"pause freezes the suspension and both wheel paths")
	check(working.pages.size()>0 and original.ruts.pages.is_empty(),"vehicle travel presses the private surface")
	var follows=true
	for material in working.companions:
		follows=follows and material.get_shader_parameter("rut_pages")==working.bank and material.get_shader_parameter("rut_active")
	check(follows and working.companions.size()>0,"ground cover and loose stones follow the preview surface")
	await shot("tracks-wheels")
	await key(KEY_D)
	check(f.gear==1 and f.model.belts and f.drive.finished and absf(f.drive.left-f.drive.right)>.23,"a tracked turn leaves two different arc lengths")
	await click(f.lenses[2].get_global_rect().get_center())
	await shot("tracks-plan")
	await click(f.lenses[1].get_global_rect().get_center())
	await shot("tracks-rim")
	await click(f.modes[6].get_global_rect().get_center())
	check(f.mode==6 and f.drive.finished and f.drive.touched>=8 and f.drive.left>=3 and f.drive.right>=3,"paused walk records independent left and right landings")
	check(f.drive.soles.mesh.visible_instance_count==f.drive.touched and not working.pages.is_empty(),"sharp soles and page relief on the same trail")
	await shot("boots-rim")
	await key(KEY_D)
	check(f.gait==1 and f.drive.finished and f.drive.touched>=8,"alternate pace records the jog")
	await click(f.lenses[2].get_global_rect().get_center())
	await shot("boots-plan")
	await key(KEY_SPACE)
	await key(KEY_R)
	await draw(52)
	check(not f.drive.finished and f.drive.touched>0 and f.drive.spray.serial>0,"boots cross the active surface")
	await click(f.lenses[1].get_global_rect().get_center())
	await shot("boots-moving")
	await key(KEY_SPACE)
	var landings=f.drive.touched
	await draw(5)
	check(landings==f.drive.touched,"paused feet leave no more impressions")
	await click(f.modes[7].get_global_rect().get_center())
	var rain=f.field.rain
	check(f.mode==7 and rain and rain!=original.rain and f.water_reading>0,"paused Pools opens with a settled sheet over private terrain")
	await click(f.lenses[2].get_global_rect().get_center())
	await shot("rain-pond")
	await key(KEY_D)
	check(f.pool_case==1 and f.second and f.cuts.size()==2 and f.field.rain.basins.size()==1,"a second cut joins the same rain survey")
	await key(KEY_D)
	check(f.pool_case==2 and f.drive and f.drive.finished and f.drive.offset==0. and not f.field.rain.nearby[0].rings.is_empty(),"walking through the pool starts rings at foot contact")
	var last_ring=-1.
	for pulse in f.field.rain.nearby[0].rings: last_ring=maxf(last_ring,pulse.z)
	var wet=f.drive.walker.water_marks
	check(f.field.rain.clock>last_ring+1.6 and minf(wet.x,wet.y)>.035 and maxf(wet.z,wet.w)<game._elapsed,"settled wading keeps wet cuffs and allows the final wake to fall away")
	await shot("rain-exit")
	await key(KEY_D)
	check(f.pool_case==3 and f.drive and f.drive.finished and f.model.belts==null,"paused wheel crossing reaches the far bank")
	await key(KEY_D)
	check(f.pool_case==4 and f.drive and f.drive.finished and f.model.belts!=null,"track crossing changes the running gear")
	await key(KEY_D)
	await key(KEY_SPACE)
	await key(KEY_R)
	check(f.pool_case==0 and f.water_reading==0,"restart in motion starts from dry ground")
	await draw(76)
	var cm=f.water_reading
	await key(KEY_SPACE)
	await draw(5)
	check(cm>0 and f.water_reading>=cm and f.water_reading<39,"water rises gradually")
	var frozen_water=f.water_reading
	await draw(5)
	check(frozen_water==f.water_reading,"paused water level remains unchanged")
	await click(f.lenses[1].get_global_rect().get_center())
	await shot("rain-edge")
	await key(KEY_D)
	await key(KEY_D)
	await key(KEY_SPACE)
	await key(KEY_R)
	await draw(99)
	await key(KEY_SPACE)
	var wearer=f.drive.walker
	var crossing=[f.field.rain.clock,wearer.water_marks,f.drive.t,f.field.rain.nearby[0].rings.duplicate()]
	await draw(5)
	check(not f.drive.finished and minf(wearer.water_marks.x,wearer.water_marks.y)>.025 and not crossing[3].is_empty(),"a live walk soaks both hems at mid crossing")
	check(crossing==[f.field.rain.clock,wearer.water_marks,f.drive.t,f.field.rain.nearby[0].rings],"pausing holds the legs, water clock and contact ripples on the same frame")
	await shot("rain-wading")
	await key(KEY_D)
	await key(KEY_SPACE)
	await key(KEY_R)
	await draw(94)
	await key(KEY_SPACE)
	check(f.pool_case==3 and f.drive.front_wet>0 and f.drive.rear_wet>0,"wheels on both axles displace the water in turn")
	await shot("rain-wheels")
	await _tree_study(f)
	await click(f.modes[5].get_global_rect().get_center())
	await key(KEY_SPACE)
	await key(KEY_R)
	check(not f.drive.finished and f.drive.t<.7 and f.drive.touched==0,"replay clears the previous turn")
	await draw(40)
	await key(KEY_TAB)
	check(not f.drive and working._job<0 and working.pages.is_empty() and original.ruts.pages.is_empty(),"a switch in motion drains the private copies")
	check(original._surface.get_shader_parameter("rut_pages")==original.ruts.bank,"original wheel texture bound after exit")
	var restored=true
	for material in original.ruts.companions:
		restored=restored and material.get_shader_parameter("rut_pages")==original.ruts.bank and not material.get_shader_parameter("rut_active")
	check(restored,"ground cover restores the field texture on exit")
	check(not f.rows and active==game.hamlet.borders.size() and live_pieces==game.hamlet.toppled.pieces.size(),"private pieces leave the playable streets unchanged")
	check(not s.earth_mode and not s.site_mode and not f.field and game.camera.terrain==original,"tab restores the unit catalogue and live ground")
	await key(KEY_TAB)
	await key(KEY_TAB)
	check(s.earth_mode and f.field and not s.site_mode,"tab also reaches terrain")
	check(saved==original._stamp_table().get_data() and initial==original.earth_revision,"study cannot change the original terrain history")

# [FICTIONAL] Exercise the actual pace and orbit controls. These images show
# the same formation that the player can inspect from deployment.
func _stride():
	if "--whiteout" in args:
		await preload("res://code/inspection/whiteout.gd").new().run(self)
		return
	if "--wakes" in args:
		await preload("res://code/inspection/wakes.gd").new().run(self)
		return
	if "--shot-dust" in args:
		await preload("res://code/inspection/soil.gd").new().run(self)
		return
	if "--exhaust" in args:
		await preload("res://code/inspection/exhaust.gd").new().run(self)
		return
	if "--motors" in args:
		await preload("res://code/inspection/motors.gd").new().run(self)
		return
	if "--screen" in args:
		await preload("res://code/inspection/screen.gd").new().run(self)
		return
	if "--discovery" in args:
		await preload("res://code/inspection/discovery.gd").new().run(self)
		return
	if "--field-cover" in args:
		await preload("res://code/inspection/field.gd").new().run(self)
		return
	if "--trenches" in args:
		await preload("res://code/inspection/revetments.gd").new().run(self)
		return
	if "--deployments" in args or "--spaceport" in args:
		await preload("res://code/inspection/spaceport.gd").new().run(self)
		return
	if "--firing-line" in args:
		await preload("res://code/inspection/firing_line.gd").new().run(self)
		return
	if "--reports" in args:
		await preload("res://code/inspection/reports.gd").new().run(self)
		return
	if "--groundfall" in args:
		await preload("res://code/inspection/groundfall.gd").new().run(self)
		return
	if "--arrivals" in args:
		await preload("res://code/inspection/arrivals.gd").new().run(self)
		return
	if "--jets" in args:
		await preload("res://code/inspection/jets.gd").new().run(self)
		return
	if "--rotors" in args:
		await preload("res://code/inspection/rotors.gd").new().run(self)
		return
	if "--links" in args:
		await preload("res://code/inspection/links.gd").new().run(self)
		return
	if "--loss" in args:
		await preload("res://code/inspection/loss.gd").new().run(self)
		return
	if "--porters" in args:
		await preload("res://code/inspection/porters.gd").new().run(self)
		return
	if "--patrols" in args:
		await preload("res://code/inspection/patrols.gd").new().run(self)
		return
	if "--carriers" in args:
		await preload("res://code/inspection/carriers.gd").new().run(self)
		return
	if "--fleet" in args:
		await preload("res://code/inspection/fleet.gd").new().run(self)
		return
	if "--low-walk" in args:
		await preload("res://code/inspection/posture.gd").new().run(self)
		return
	if "--drill" in args:
		await preload("res://code/inspection/drill.gd").new().run(self)
		return
	if "--costume" in args:
		await preload("res://code/inspection/costume.gd").new().run(self)
		return
	if "--fittings" in args:
		await preload("res://code/inspection/wardrobe.gd").new().run(self)
		return
	if "--faces" in args:
		await preload("res://code/inspection/portrait.gd").new().run(self)
		return
	if "--packs" in args:
		await preload("res://code/inspection/luggage.gd").new().run(self)
		return
	await choose("Unit viewer")
	await draw(10)
	var s=game.studies
	check(s and s.shell<2 and s.stride_key.visible,"Foot study has movement controls")
	if not s: return
	await click(s.stride_key.get_global_rect().get_center())
	await draw(25)
	check(s.stride_mode==1 and absf(s.actor.vel.length()-1.26)<.02,"Walk pace from viewer button")
	await shot("pace-key")
	await key(KEY_F3)
	await shot("walk")
	if "--motion" in args: await _clip("walk",105)
	for i in 4: await click(size*.5,MOUSE_BUTTON_WHEEL_UP)
	await _orbit_lens(Vector2(-37.,-11.))
	await draw(14)
	await shot("close")
	var actor=s.model.members[0]
	await key(KEY_SPACE)
	var frozen=[actor.global_transform,actor.gear.model.transform,actor.pack_lag,actor.gear.cloth_delta]
	await key(KEY_M)
	await draw(4)
	check(s.stride_mode==2 and frozen==[actor.global_transform,actor.gear.model.transform,actor.pack_lag,actor.gear.cloth_delta],"Pace choice preserves a paused pose")
	await key(KEY_SPACE)
	await draw(23)
	check(absf(s.actor.vel.length()-3.26)<.02 and actor.speed>2.,"Running through a planted step")
	await shot("jog")
	if "--motion" in args: await _clip("jog",96)
	await _orbit_lens(Vector2(406.,8.))
	await draw(7)
	await shot("rear")
	await key(KEY_M)
	if "--motion" in args: await _clip("stop",70)
	else: await draw(70)
	check(s.stride_mode==3 and s.actor.vel.length()<.01 and actor.speed<.15,"Rest brings the section to a halt")
	await shot("rest")
	await key(KEY_C)
	await key(KEY_R)
	check(s.member_index==1 and s.stride_mode==3,"Rest holds through member changes")
	await key(KEY_C)
	await key(KEY_M)
	await draw(34)
	check(s.stride_mode==0 and s.actor.vel.length()>1.,"Return to regular viewing circuit")
	for i in range(1,4):
		await key(KEY_1+i)
		for step in 3: await click(size*.5,MOUSE_BUTTON_WHEEL_UP)
		await draw(14)
		await shot("outfit-"+str(i))
	await key(KEY_RIGHT)
	await key(KEY_RIGHT)
	check(s.shell>=2 and not s.stride_key.visible,"Pace control hidden on the vehicle page")
	await key(KEY_M)
	check(s.stride_mode==0,"Pace choice does not change vehicles")
	await key(KEY_ESCAPE)
	check(game.mode=="brief" and game.sim.time==0.,"Leave pace viewer without advancing match")

func _roster():
	await choose("Unit viewer")
	if game.mode!="study":
		check(false,"unit viewer")
		return
	await draw(16)
	await shot("field-guide")
	await key(KEY_F3)
	for faction in 4:
		await key(KEY_1+faction)
		for kind in game.sim.Book.UNITS.size():
			if kind>0: await key(KEY_RIGHT)
			await draw(10)
			var s = game.studies
			check(s.role==kind and s.actor.faction==faction and s.actor.travel>0., "viewer %d / %d in motion"%[faction,kind])
			if logic_only:
				check(game.lighting.shutter.enabled,"moving subject requests shutter")
			else:
				check(game.lighting.shutter.enabled and game.lighting.shutter.sets.is_valid(),"native shutter bound on moving subject")
			await shot("model-%d-%d"%[faction,kind])
			if "--motion" in args:
				if faction==0 and kind==4: await _clip("hover",60)
				if faction==2 and kind==7:
					await _orbit_lens(Vector2(61,-70))
					await _clip("flight",78)
				if faction==1 and kind==8: await _clip("rotor",60)
		await key(KEY_RIGHT)
	await key(KEY_SPACE)
	var p = game.studies.model.global_transform
	await draw(6)
	check(game.studies.model.global_transform.is_equal_approx(p),"unit viewer pose hold")
	check(not game.lighting.shutter.enabled,"freeze disengages the moving shutter")
	await key(KEY_F3)
	await key(KEY_1)
	await click(game.studies.modes[1].get_global_rect().get_center())
	await key(KEY_F3)
	for k in 2:
		if k==1: await key(KEY_RIGHT)
		var travel = game.studies.actor.travel
		await _orbit_lens(Vector2(-69,-27))
		for j in 5: await click(size*.5,MOUSE_BUTTON_WHEEL_UP)
		await draw(15)
		check(game.studies.playback==1 and game.studies.actor.travel>travel and game.studies.zoom<.6 and game.studies.theta>.3,"half-speed orbit and close-up for section %d"%k)
		await shot("portrait-%d"%k)
	await key(KEY_ESCAPE)
	check(game.mode=="brief" and game.sim.time==0., "exit viewer without advancing skirmish")

func _orbit_lens(offset:Vector2):
	var center = size*.5
	point(center)
	button(center,MOUSE_BUTTON_LEFT,true)
	point(center+offset,MOUSE_BUTTON_MASK_LEFT)
	button(center+offset,MOUSE_BUTTON_LEFT,false)
	await draw(6)

const Sampling=preload("res://code/sampling.gd")

func _native_profile():
	return Sampling.matches(viewport,game.gfx.quality,game.gfx.sampling)

func _journey():
	await key(KEY_F5)
	check(game.mode=="options","F5 opens options")
	await shot("03-native-options")
	for tier in [0,2,1]:
		var choice = game.menu.strips.quality.buttons[tier]
		await click(choice.get_global_rect().get_center())
		check(game.gfx.quality==tier and _native_profile(),"native detail tier %d"%tier)
	for lens in [0,1]:
		var choice = game.menu.strips.motion.buttons[lens]
		await click(choice.get_global_rect().get_center())
		check(game.gfx.motion==bool(lens),"follow lens %d"%lens)
		if lens==0:
			await choose("Done")
			var anchor = size*Vector2(.664,.593)
			var pin = game.camera.ground_at(anchor)
			point(anchor)
			button(anchor,MOUSE_BUTTON_WHEEL_UP,true)
			button(anchor,MOUSE_BUTTON_WHEEL_UP,false)
			await draw()
			var first = game.camera.ground_at(anchor)
			await draw()
			check(first.distance_to(pin)<.035 and game.camera.ground_at(anchor).distance_to(first)<.01,"off-centre still zoom holds on its first frame")
			await key(KEY_H)
			await key(KEY_F5)
	await choose("Done")
	await key(KEY_F1)
	check(game.mode=="manual","F1 field manual")
	await key(KEY_ESCAPE)
	await key(KEY_F2)
	check(game.gfx.bank==1,"F2 radio mix")
	await key(KEY_F2)
	var crew = owned(0,false)
	var vehicle = owned(2,false)
	var factory = owned(1,true)
	await select(factory)
	await draw(3)
	await desk_button("train",1)
	check(1 in factory.queue,"training new formation from the barracks")
	await select(crew)
	await key(KEY_1,true)
	await select(vehicle)
	await key(KEY_2,true)
	await key(KEY_1)
	check(game.ids==[crew.id],"control group recall")
	await select(crew)
	check(game.controls.member>=0,"individual member selected for camera follow")
	var start = crew.pos
	var to = start + Vector2(14.,-3.)
	var at = project(to)
	record("right click %s → %s"%[at,to])
	await click(at,MOUSE_BUTTON_RIGHT)
	check(crew.order=="move" and crew.dest.distance_to(to)<.5,"context order picks terrain at formation destination")
	await shot("04-command-order")
	await key(KEY_SPACE)
	await key(KEY_F3)
	await draw(42)
	check(game.camera.follows and game.hidden and crew.pos.distance_to(start)>.12,"following a moving person without instruments")
	var target = game.company.subject(crew.id,game.controls.member)
	check(game.camera.focus.distance_to(Vector2(target.x,target.z))<.001,"camera tracks the posed member in the current frame")
	await shot("05-foot")
	if "--motion" in args: await _clip("foot",78)
	var stop_time = game.sim.time
	var stop_pose = game.nodes[crew.id].global_transform
	await key(KEY_P)
	await draw(8)
	check(game.mode=="pause" and game.sim.time==stop_time and game.nodes[crew.id].global_transform.is_equal_approx(stop_pose),"P freezes simulation and presentation transform")
	await shot("06-pause")
	await choose("Resume")
	await key(KEY_F3)
	await key(KEY_H)
	await draw(4)
	await key(KEY_1)
	await select(crew)
	await click(project(start),MOUSE_BUTTON_RIGHT)
	check(crew.dest.distance_to(start)<.55,"formation can reverse its order")
	await key(KEY_SPACE)
	await key(KEY_F3)
	if "--motion" in args: await _clip("reverse",48)
	await draw(30)
	await shot("07-turn")
	await key(KEY_H)
	await key(KEY_2)
	var tank_start = vehicle.pos
	await click(project(vehicle.pos+Vector2(18.,3.)),MOUSE_BUTTON_RIGHT)
	await key(KEY_SPACE)
	await draw(40)
	await shot("08-column")
	check(vehicle.pos.distance_to(tank_start)>.12,"tracked column in motion")
	if "--motion" in args: await _clip("column",84)
	await key(KEY_F3)
	await key(KEY_H)
	await key(KEY_B)
	await key(KEY_R)
	check(game.tool=="build" and absf(game.reticle.preview_yaw)>1.,"rotated build tool")
	var built = false
	for offset in [Vector2(10,-19),Vector2(22,17),Vector2(22,-18),Vector2(-12,12)]:
		var spot = game.sim.starts[0]+offset
		if not game.sim.can_build(4,spot,game.reticle.preview_yaw): continue
		point(project(spot))
		await shot("09-blueprint")
		check(game.reticle.point.distance_to(spot)<.35,"placement preview agrees with cursor before purchase")
		await click(project(spot))
		built = owned(4,true)!=null
		break
	check(built,"placed a second site near the command house")
	await key(KEY_L)
	check(game.orbit,"spaceport operations")
	await shot("10-orbit")
	await key(KEY_L)
	for j in 18: await click(size*.5,MOUSE_BUTTON_WHEEL_DOWN)
	await draw(28)
	await shot("11-valley")
	await key(KEY_H)
	await draw(8)
	if game.sim.time>=8.4: check(owned(1,false)!=null,"barracks released support section")

func _result():
	await key(KEY_P)
	await choose("4×")
	await choose("Resume")
	check(game.speed==4 and game.mode=="play","4x match from pause screen")
	var first_contact = false
	for i in 1210:
		await draw()
		if not first_contact:
			for e in game.sim.entities.values():
				if e.team!=0 and e.visible:
					first_contact = true
					await shot("03-contact")
					break
		if game.mode=="end": break
	check(first_contact,"opposing force reached live view")
	check(game.mode=="end" and game.sim.defeated and not game.sim.players[0].alive,"unopposed computer commander resolves the match")
	await shot("04-result")
	if game.mode=="end":
		await choose("Play again")
		await draw(10)
		check(game.mode=="play" and game.sim.players[0].alive and game.sim.winner==-1 and not game.sim.defeated,"rematch starts with live headquarters")

func _clip(tag:String,n:int):
	if logic_only:
		await draw(n)
		return
	var dir = base.path_join(tag)
	DirAccess.make_dir_recursive_absolute(dir)
	var t = game.studies.stream if game.studies else game.sim.time
	var first=Engine.get_frames_drawn()
	for i in n:
		if "--costume" in args and tag.begins_with("look"):
			var idx=int(tag.right(1))
			var span=[.682,-.666,.598,-.674][idx]
			game.studies.theta=[.365,1.076,.46,1.07][idx]+span*smoothstep(.0,1.,float(i)/(n-1))
		if tag=="roots" and "--bankfall" in args:
			# A small player-equivalent orbit, independent of capture time.
			game.studies.theta=.513*smoothstep(0.,1.,float(i)/(n-1))
		await draw()
		var image = viewport.get_texture().get_image()
		var saved=image.save_jpg(dir.path_join("%04d.jpg"%i),.95)
		if saved!=OK:
			check(false,"Failed to record %s frame %d"%[tag,i])
			return
	var elapsed=(game.studies.stream if game.studies else game.sim.time)-t
	record("TAKE %s engine frames %d..%d / clock %.4f"%[tag,first,Engine.get_frames_drawn(),elapsed])
	record("%s %d frames in %.3fs %s"%[tag,n,elapsed,"viewer" if game.studies else "simulation"])
	if "--scrap" in args:
		check(absf(elapsed-n/60.)<.035,tag+" follows half speed")
	if "--bankfall" in args:
		check(absf(elapsed-n*([0.,.5,1.][game.studies.playback]/30.))<.002,tag+" follows the viewer clock")
	if "--bays" in args or "--stride" in args or "--parked" in args:
		check(absf(elapsed-n/30.)<(.002 if game.studies else .035),tag+" has a complete 30 Hz timeline")

func _overflight():
	await key(KEY_P)
	await choose("4×")
	await choose("Resume")
	await desk_button("palette",null)
	await desk_button("build",3)
	var home = game.sim.starts[0]
	var front = -home.normalized()
	var right = front.orthogonal()
	for offset in [Vector2(18,-21), Vector2(27,22), Vector2(4,-25)]:
		var site = home + front*offset.x + right*offset.y
		if not game.sim.can_build(3,site,0.): continue
		await click(project(site))
		break
	var deck = owned(3,true)
	check(deck!=null,"flight deck ordered through the construction palette")
	if not deck: return
	await draw(102)
	await select(deck)
	await draw(4)
	await desk_button("train",6)
	await draw(40)
	var scout = owned(6,false)
	check(scout!=null,"air unit released and present on the field")
	if not scout: return
	await select(scout)
	var start = scout.pos
	await click(project(home + front*48.),MOUSE_BUTTON_RIGHT)
	await key(KEY_SPACE)
	await key(KEY_F3)
	var locked = true
	for i in 22:
		await draw()
		var focus = game.nodes[scout.id].get_child(0).global_position
		var pixel = game.camera.unproject_position(focus)
		locked = locked and not game.camera.is_position_behind(focus) and pixel.distance_to(size*.5)<size.y*.22
		if i==10: await shot("03-flight")
	check(locked and game.camera.follows and scout.pos.distance_to(start)>9.,"4x close follow holds a fast-moving air unit in frame")

func _stress():
	check(game.sim.players.size()==10 and game.cfg.ffa and game.cfg.region==4,"ten-way free-for-all on snow")
	var hq = owned(0,true)
	await select(hq)
	await key(KEY_SPACE)
	for j in 10: await click(size*.5,MOUSE_BUTTON_WHEEL_UP)
	await draw(18)
	var eye = game.camera.global_position
	check(not hq.box.has_point(Vector2(eye.x,eye.z)),"close inspection stays outside selected building")
	await shot("02-court")
	await key(KEY_P)
	await choose("Restart match")
	await choose("Restart")
	await draw(26)
	check(game.mode=="play" and game.sim.players.size()==10,"restart from pause")
	await key(KEY_P)
	await choose("Change setup")
	await choose("Leave")
	await draw(20)
	check(game.mode=="brief", "leave match for deployment")
	var time_field=game.sim
	for minutes in [24,48,96,0]:
		await choose("%d min"%minutes if minutes else "Fixed")
		await draw(2)
		check(game.cfg.day_minutes==minutes and game.sim.cfg.day_minutes==minutes and game.sim==time_field,"day length %d without rebuilding"%minutes)
	await choose("Night")
	await choose("City")
	await choose("Rain")
	await key(KEY_F4)
	await draw(14)
	check(game.mode=="study" and game.sim.cfg==game.cfg and game.lighting.is_dark and game.atmos.effects.climate==2,"immediate F4 honors pending night and rain")
	await shot("03-rain-study")
	check(game.survey.lens.get_shader_parameter("gain")>.9,"night vision enabled at night")
	await key(KEY_F7)
	await draw(3)
	check(game.survey.lens.get_shader_parameter("gain")==.0 and not game.gfx.night_vision,"F7 switches to a clear lens after dark")
	await shot("03-rain-clear")
	await key(KEY_ESCAPE)
	await choose("Deploy")
	await draw(32)
	check(game.cfg.light==3 and game.cfg.region==2 and game.cfg.weather==2,"city at night in rain")
	check(is_equal_approx(game.lighting.hour,22.5) and game.sim.time>.0,"fixed sky leaves match time running")
	await shot("03-city-night")
	await key(KEY_F7)
	await draw(4)
	check(game.gfx.night_vision and game.survey.lens.get_shader_parameter("gain")>.9,"night vision in match")

func _option(field:String, index:int):
	var choice = game.menu.strips[field].buttons[index]
	await click(choice.get_global_rect().get_center())

func _lighting():
	var rays = game.lighting.rays
	check(game.cfg.day_minutes==48 and game.survey.lens.get_shader_parameter("gain")==.0,"clear daylight and a 48-minute day")
	await key(KEY_F5)
	await _option("night_vision",0)
	check(not game.gfx.night_vision,"night vision disabled")
	await _option("night_vision",1)
	check(game.gfx.night_vision and game.survey.lens.get_shader_parameter("gain")==.0,"auto waits for night")
	await shot("options")
	if rays.capable:
		check(rays.dispatched>0 and rays.active_count>0,"native ray queries light the deployment scene")
		await _option("sun_rays",0)
		var start = rays.dispatched
		await shot("bounce-only")
		check(not game.gfx.sun_rays and rays.dispatched>start,"indirect lighting independent of RT sun shadows")
		await _option("bounce",0)
		start = rays.dispatched
		await shot("raster-only")
		check(rays.dispatched==start and game.lighting.env.ssil_enabled,"both tracing passes off; screen-space bounce restored")
		var mirror = rays.glossy_frames
		await _option("reflections",2)
		await shot("hybrid-only")
		check(game.gfx.reflections==2 and game.lighting.env.ssr_enabled and game.lighting.env.ssil_enabled and rays.glossy_frames>mirror,"Hybrid reflections work without other tracing passes")
		await _option("reflections",1)
		await draw(3)
		mirror = rays.glossy_frames
		await _option("sun_rays",1)
		await shot("shadow-only")
		check(rays.glossy_frames==mirror,"Screen stops the gloss pass")
		check(game.gfx.sun_rays and rays.dispatched>start,"ray shadows independent of indirect light")
		await _option("bounce",2)
		await shot("full")
		check(game.gfx.bounce==2 and not game.lighting.env.ssil_enabled,"Full replaces screen-space bounce")
	else:
		check(not rays.enabled and game.lighting.env.ssil_enabled,"non-RT renderer uses screen-space bounce")
		await _option("reflections",2)
		check(game.gfx.reflections==1 and game.lighting.env.ssr_enabled,"unsupported Hybrid option keeps Screen")
	await _option("mist",0)
	await _option("reflections",0)
	check(not game.lighting.env.ssr_enabled and not game.lighting.env.volumetric_fog_enabled,"reflections and mist disabled")
	await _option("reflections",1)
	check(game.lighting.env.ssr_enabled and not game.lighting.env.volumetric_fog_enabled,"reflections independent of mist")
	await _option("mist",1)
	if rays.capable: await _option("reflections",2)
	await _option("quality",0)
	await shot("fast")
	check(not rays.enabled and not game.lighting.env.ssr_enabled and not game.lighting.env.volumetric_fog_enabled,"Fast bypasses optional lighting")
	await _option("quality",2)
	check(game.lighting.env.ssr_enabled and game.lighting.env.volumetric_fog_enabled and (not rays.capable or (game.gfx.bounce==2 and rays.enabled)),"Cinematic restores chosen lighting")
	if rays.capable:
		var resumed = rays.glossy_frames
		await draw(6)
		check(game.gfx.reflections==2 and rays.glossy_frames>resumed,"Hybrid returns after Fast")
	await choose("Restore defaults")
	await choose("Restore")
	await draw(6)
	check(game.gfx==game.DEFAULTS and _native_profile() and rays.enabled==rays.capable,"reset restores native profile")
	await choose("Done")
	await choose("Unit viewer")
	await key(KEY_F3)
	await key(KEY_SPACE)
	for i in 11: await click(size*.5,MOUSE_BUTTON_WHEEL_UP)
	await _orbit_lens(Vector2(-68,-8))
	var lead = game.studies.model.members[0]
	var head = lead.rig.global_transform*lead.rig.get_bone_global_pose(lead.rig.find_bone("Head")).origin
	var screen = game.camera.unproject_position(head)/size
	check(Rect2(.15,.15,.7,.7).has_point(screen) and game.studies.playback==0,"portrait zoom frames the posed head while frozen")
	await shot("close-portrait")
	await key(KEY_ESCAPE)

func _options():
	var house = owned(0,true)
	await select(house)
	await key(KEY_SPACE)
	await key(KEY_F3)
	await draw(28)
	await shot("courtyard")
	await key(KEY_F5)
	await _option("quality",0)
	await choose("Done")
	await draw(8)
	await shot("courtyard-fast")
	await key(KEY_F5)
	await _option("quality",1)
	await choose("Done")
	await draw(9)
	check(game.mode=="play" and viewport.scaling_3d_scale==1. and game.lighting.rays.capable==game.lighting.rays.enabled,"native play after live lighting reset")

func _performance():
	await key(KEY_F5)
	if "--edges" in args: await _option("sampling",Sampling.EDGES)
	if "--fidelity" in args: await _option("sampling",Sampling.FIDELITY)
	if "--fast" in args: await _option("quality",0)
	elif "--raster" in args:
		if game.lighting.rays.capable:
			await _option("sun_rays",0)
			await _option("bounce",0)
		await _option("reflections",0)
		await _option("mist",0)
	elif "--full" in args and game.lighting.rays.capable: await _option("bounce",2)
	if "--cinematic" in args: await _option("quality",2)
	if "--hybrid" in args and game.lighting.rays.capable: await _option("reflections",2)
	await _option("limit",0)
	await choose("Done")
	await draw(28)
	var expected=Sampling.EDGES if "--edges" in args else (Sampling.FIDELITY if "--fidelity" in args else Sampling.DEFAULT)
	check(game.gfx.sampling==expected,"Sampling "+Sampling.label(game.gfx.quality,game.gfx.sampling))
	check(Engine.max_fps==0 and _native_profile(),"native timing with frame cap off")
	if "--crowd" in args:
		await _crowd()
		return
	await _time_view("command")
	if "--follow" not in args: return
	for kind in [0,2]:
		var unit = owned(kind,false)
		await select(unit)
		await click(project(unit.pos+Vector2(18.,3.)),MOUSE_BUTTON_RIGHT)
		await key(KEY_SPACE)
		await key(KEY_F3)
		await draw(40)
		check(game.camera.follows and unit.vel.length()>.1,"tracking moving subject %d"%kind)
		await _time_view("on foot" if kind==0 else "column")
		await shot("follow-%d"%kind)
		await key(KEY_F3)
		await key(KEY_H)
		await draw(12)

func _time_view(label:String, intervals=96):
	if logic_only:
		await draw(intervals)
		return
	var samples = PackedFloat64Array()
	samples.resize(intervals)
	var trace
	if "--trace-live" in args:
		trace=preload("res://code/inspection/frame_trace.gd").new()
		trace.open(viewport,intervals)
		game.frame_trace=trace
		game.atmos.effects.trace=trace
		game.lighting.rays.trace=trace
	var start = game.lighting.rays.dispatched
	var begin = Time.get_ticks_usec()
	var t = begin
	for i in samples.size():
		await draw()
		var now = Time.get_ticks_usec()
		samples[i] = (now-t)*.001
		if trace: trace.capture(i,samples[i],game)
		t = now
	if trace:
		game.frame_trace=null
		game.atmos.effects.trace=null
		game.lighting.rays.trace=null
		trace.save(self,label)
	samples.sort()
	var traced = game.lighting.rays.dispatched-start
	var fps = samples.size()*1e6/(t-begin)
	record("Frame intervals ms p50 %.3f / p95 %.3f, %d frames at %s, %.2f field width, instances %d / %s, %.1f FPS, %d ray frames, %d ray instances"%[
		samples[intervals/2],samples[ceili(intervals*.95)-1],samples.size(),size,game.camera.span,game.nodes.size(),label,fps,traced,game.lighting.rays.active_count])
	var expected = game.lighting.rays.supported and game.gfx.quality>0 and (game.gfx.bounce>0 or game.gfx.sun_rays or game.gfx.reflections==2)
	check(traced==(intervals if expected else 0),"lighting path throughout "+label)

func _study_point(p:Vector2, yaw:float, pitch:float, distance:float, height:float):
	game.camera.frame_at(p,height,true)
	game.camera.bearing = yaw
	game.camera.range_m = distance
	game.camera.elevation = pitch
	game.camera._boot = true
	await draw(20)

func _sequence(tag,frames):
	if "--motion" in args: await _clip(tag,frames)
	else: await draw(frames)

func _damage():
	await key(KEY_F3)
	var sim = game.sim
	var unit = owned(2,false)
	var site = owned(1,true)
	var start = sim.starts[0]
	var front = -start.normalized()
	var side = front.orthogonal()
	var pit = start+front*37.+side*13.
	var before = game.terrain.height(pit)
	await _study_point(pit,sim.home_yaw+2.51,.51,18.,.1)
	await shot("10-ground")
	sim.blast(pit,4.)
	await _sequence("earth",60)
	check(game.terrain.height(pit)<before-.8 and sim.ground.surface(pit)<.8,"ground cut and movement agree")
	await shot("11-cut")
	sim.blast(pit+side*3.7,3.6)
	await draw(120)
	await shot("12-overlap")
	await _study_point(unit.pos,unit.yaw-1.89,.21,13.,1.37)
	await shot("20-clean")
	for i in 4:
		sim.damage(unit,unit.max_hp*.211)
		sim.events.append({type="hit",pos=unit.pos,id=unit.id})
		await _sequence("strike%d"%i,18)
	check(game.nodes[unit.id].has_meta("last_hit"),"damage follows a mobile shell")
	await shot("21-hit")
	sim.damage(unit,unit.hp)
	await _sequence("wreck",96)
	check(not game.nodes.has(unit.id) and not game.company.remains.is_empty(),"wreck persists outside live roster")
	await shot("22-wreck")
	await _study_point(site.pos,site.yaw+PI+.46,.29,24.,2.)
	await shot("30-whole")
	var rev = sim.ground.revision
	sim.damage(site,site.max_hp*.72)
	await _sequence("breach",72)
	check(site.has("breached") and sim.ground.revision>rev and game.nodes[site.id].wreck!=null,"breach changes geometry and navigation")
	await shot("31-breach")
	sim.damage(site,site.hp)
	await _sequence("collapse",105)
	check(not sim.entities.has(site.id) and not game.company.sites.has(site.id),"destroyed footprint removed")
	await shot("32-rubble")
	await draw(215)
	await shot("33-settled")
	check(absf(game.terrain.height(pit)-before)>.6,"excavation persists after camera returns")
	await _study_point(pit,sim.home_yaw+2.51,.51,18.,.1)
	await shot("13-settled")

func _crowd():
	await key(KEY_F3)
	var sim = game.sim
	var start = sim.starts[0]
	var f = -start.normalized()
	var side = f.orthogonal()
	var moving = []
	for row in 6:
		for col in 10:
			var at = start+f*(22.+row*7.)+side*((col-4.5)*7.)
			if not sim.ground.open(at): continue
			var actor = sim.create(sim.players[0],[0,1,2,3,9][(col+row)%5],false,at,sim.home_yaw)
			moving.append(actor.id)
			sim.order([actor.id],"move",at+f*66.)
	await _study_point(start+f*55.,sim.home_yaw,.69,96.,.9)
	check(moving.size()>=40,"populated moving benchmark "+str(moving.size())+" extra formations")
	await shot("populated")
	await _time_view("populated",600)
	await shot("populated-end")

# [FICTIONAL] Use the private F4 earth catalogue and the field clock.
# One half-speed inspection and one normal-speed overlap share a seed.
func _bankfall():
	var ground=game.terrain
	var history=ground.earth_revision
	await choose("Unit viewer")
	await draw(8)
	if not game.studies:
		check(false,"Open earth viewer")
		return
	var s=game.studies
	await key(KEY_T)
	var f=s.earth
	check(s.earth_mode and f.field and f.mode==1,"Temporary earth study")
	if not f.field: return
	await click(s.modes[1].get_global_rect().get_center())
	await key(KEY_F3)
	await key(KEY_C)
	await draw(9)
	var mist=game.atmos.effects.billows
	check(s.playback==1 and f.lens==1 and s.stream>0.,"Rim lens and half speed")
	s._restart()
	await _sequence("lift",35)
	var patch=f.chips.patches.front()
	var grains=mist.sift.mesh.visible_instance_count
	check(grains>0 and grains==patch.fallout.size(),"First grains peel with parent clods")
	check(patch.has("shelves"),"Undercuts on a soft rim")
	if patch.has("shelves"): record("Torn edges on first rim %d"%patch.shelves.spots.size())
	if not "--motion" in args: await shot("lift")
	await _sequence("peel",46)
	if not "--motion" in args: await shot("contact")
	var now=game._elapsed
	await key(KEY_SPACE)
	var frozen=game._elapsed
	var before=mist.plumes.size()
	await draw(6)
	check(s.playback==0 and is_equal_approx(game._elapsed,frozen) and frozen>=now and before==mist.plumes.size(),"Freeze over the bank")
	# Restore live speed at a frame boundary before recording the settle.
	s._rate(2)
	await _sequence("retire",68)
	check(mist.sift.mesh.visible_instance_count==0,"Loose grains retire")
	await shot("lip")
	await key(KEY_C)
	await key(KEY_C)
	await draw(10)
	check(f.lens==3 and f.soil_index>=0 and game.camera.range_m<2.,"Frame a resting clod")
	await shot("turf")
	await _sequence("roots",57)
	await key(KEY_C)
	await draw(9)
	f.advance()
	await _sequence("overlap",112)
	check(f.mode==2 and f.second and f.chips.patches.size()==2 and f.field.earth_revision==history+2,"Overlapping cuts retain first patch")
	await shot("overlap")
	var old=f.chips.patches.front()
	if old.has("shelves"):
		var remaining=0
		for ledge in old.shelves.spots:
			if ledge.active: remaining+=1
		check(remaining>0 and remaining<old.shelves.spots.size(),"Torn edges surviving %d of %d"%[remaining,old.shelves.spots.size()])
	await key(KEY_ESCAPE)
	check(game.mode=="brief" and game.terrain==ground and ground.earth_revision==history and mist.sift.mesh.visible_instance_count==0,"Viewer leaves the field intact")

func _soil():
	await key(KEY_F5)
	if "--fast" in args: await _option("quality",0)
	if "--cinematic" in args: await _option("quality",2)
	await _option("limit",0)
	await choose("Done")
	await key(KEY_F3)
	var sim = game.sim
	var start = sim.starts[0]
	var front = -start.normalized()
	var p = start+front*37.+front.orthogonal()*13.
	var yaw = sim.home_yaw+2.51
	var axis = Vector2(sin(yaw),cos(yaw))
	var before = game.terrain.height(p)
	await _study_point(p,yaw,.31,12.6,.0)
	await shot("before")
	sim.blast(p,4.)
	for i in 16:
		await draw()
		if game.terrain.height(p)<before-.8: break
	check(game.terrain.height(p)<before-.8,"physical crater present")
	await draw(60)
	# Inspect the same settled surface independent of render throughput.
	while sim.time < 9.8: await draw()
	await _study_point(p,yaw,.34,13.1,.77)
	await shot("rim")
	await _time_view("crater",300)
	await _study_point(p+axis*3.7,yaw-.42,.192,4.3,.04)
	await shot("clods")
	await _time_view("soil",240)
	await _study_point(p,yaw,.97,18.,.75)
	await shot("plan")
	await _study_point(p,yaw,.088,12.3,.91)
	await shot("horizon")
	record("active patches %d"%game.terrain._active)

# [FICTIONAL] Input-only walkthrough on the stock opening balance. This uses
# the live charts, buttons, picking, wallet and queue through a deployment.
func _operations():
	var g = game.sim
	var start = g.starts[0]
	var along = -start.normalized()
	var side = along.orthogonal()
	var hq = owned(0,true)
	var barracks = owned(1,true)
	var infantry = owned(0,false)
	var opening = g.players[0].hectares
	var report=game.desk._panel.ledger
	await desk_button("income",null)
	check(report.visible and report.sim==g and game.desk._panel._map.show_pockets,"resources open the live territory report")
	await click(report.global_position+report.LAND.get_center()*report.density)
	check(report.area,"land history toggle")
	await shot("08-land")
	await key(KEY_ESCAPE)
	check(not report.visible and game.mode=="play","escape returns to play")
	await key(KEY_I)
	check(report.visible and not report.area and g.earnings.received>0.,"I shows current payments")
	await shot("09-income")
	await click(report.global_position+report.EXIT.get_center()*report.density)
	check(not report.visible and not game.desk._panel._map.show_pockets,"close income without issuing a field command")
	await key(KEY_P)
	await choose("4×")
	await choose("Resume")
	await select(barracks)
	await draw(5)
	await shot("10-barracks")
	await desk_button("train",11)
	check(11 in barracks.queue,"engineers join the barracks queue")
	await shot("11-queue")
	await desk_button("palette",null)
	await draw(3)
	await shot("12-construction")
	await desk_button("build",2)
	var foundation = Vector2.INF
	for offset in [Vector2(18.,22.),Vector2(21.,-22.),Vector2(28.,24.),Vector2(1.,21.)]:
		var point_on_ground = start+along*offset.x+side*offset.y
		var pixel = project(point_on_ground)
		if g.can_build(2,point_on_ground,game.reticle.preview_yaw) and Rect2(size*.08,size*.84).has_point(pixel):
			foundation = point_on_ground
			break
	check(foundation.is_finite(),"legal field site in view")
	if not foundation.is_finite(): return
	await click(project(foundation))
	var motor = owned(2,true)
	check(motor!=null and motor.progress<1.,"construction starts from illustrated palette")
	if motor==null: return
	await select(infantry)
	await key(KEY_G)
	check(game.tool=="garrison","G selects a building")
	await click(project(hq.pos,2.))
	check(infantry.entering==hq.id or infantry.room==hq.id,"roof reserves an approach")
	await draw(19)
	var site=game.nodes.get(motor.id)
	check(site and site.worksite and site.worksite.crew.members.size()==2,"visible work team during build")
	await shot("13-workers")
	for i in 94:
		if infantry.room: break
		await draw()
	check(infantry.room==hq.id,"infantry enter on foot")
	if not infantry.room: return
	await draw(5)
	var room=g.quarters.rooms[hq.id]
	await desk_button("fortify",null)
	check(room.working and room.progress>0.,"fortification is underway")
	await shot("14-shelter")
	for i in 100:
		if room.progress==1. and motor.progress==1.: break
		await draw()
	await draw(3)
	check(infantry.fortified and game.company.garrisons.signs.has(hq.id),"fortified frontage complete")
	check(motor.progress==1. and not site.worksite,"scaffold and workers clear on completion")
	var trained = false
	for e in g.entities.values():
		if e.owner==0 and not e.building and e.design==11: trained=true
	check(trained,"engineers deployed")
	await select(hq)
	await draw(3)
	await desk_button("inspect_unit",infantry.id)
	check(game.ids==[infantry.id],"inspect garrison from production site")
	await draw(3)
	await desk_button("garrison",null)
	check(not infantry.room and not room.occupant and room.progress==1.,"exit retains fortification")
	await draw(5)
	await click(project(hq.pos,2.),MOUSE_BUTTON_RIGHT)
	check(infantry.entering==hq.id or infantry.room==hq.id,"contextual garrison order")
	await draw(10)
	await key(KEY_G)
	await draw(3)
	check(not infantry.room,"G releases the garrison")
	await select(motor)
	await draw(3)
	await shot("15-motor-pool")
	for i in 150:
		if g.players[0].credits>g.Book.unit(13,0).cost+1: break
		await draw()
	await draw(4)
	await desk_button("train",13)
	check(13 in motor.queue,"patrol training funded from territory")
	for i in 100:
		if motor.queue.is_empty(): break
		await draw()
	var patrol=null
	for e in g.entities.values():
		if e.owner==0 and not e.building and e.design==13: patrol=e
	check(patrol!=null,"patrol joins the live roster")
	if not patrol: return
	await key(KEY_H)
	await draw(7)
	await select(patrol)
	await draw(3)
	var before_zoom = game.camera.range_m
	for i in 5:
		button(size*.5,MOUSE_BUTTON_WHEEL_DOWN,true)
		button(size*.5,MOUSE_BUTTON_WHEEL_DOWN,false)
		await draw(3)
	await draw(10)
	check(game.camera.range_m>before_zoom*1.5,"wheel zooms out over open field")
	var prior = g.players[0].hectares
	var departure = patrol.pos
	var destination=start+along*101.+side*23.
	var pixel=project(destination)
	var in_view=Rect2(size*.11,size*.78).has_point(pixel)
	check(in_view,"destination is inside the unobstructed field")
	if not in_view: return
	record("Patrol at %s, click %s, previous %.3f ha"%[departure,project(destination),prior])
	await click(project(destination),MOUSE_BUTTON_RIGHT)
	check(patrol.order=="move","field order to the new patrol")
	for i in 250:
		if g.players[0].hectares>prior+.32 and patrol.pos.distance_to(departure)>24.: break
		await draw()
	var p=g.players[0]
	check(p.hectares>prior+.32 and patrol.pos.distance_to(departure)>24. and is_equal_approx(p.income,p.hectares*g.Book.rate),"advancing the front increased income")
	record("Opening %.3f ha   /   current %.3f ha   /   %.2f credits per second"%[opening,p.hectares,p.income])
	await shot("16-expanded-front")
