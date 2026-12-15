extends SceneTree
# [FICTIONAL] Match sound pools must release their voices before the replay exits.
const Mixer=preload("res://code/atmos/mixer.gd")
const Field=preload("res://code/rainshadow.gd")

class Puddle:
	var level=.0
	var rain: Puddle:
		get: return self
	func depth_at(_point): return level
	func height(_point): return .0

func wet_steps(sound):
	var field=Puddle.new()
	var p=Vector3(1.,0.,-1.)
	var ok=true
	for data in [[.0,1.,2,"hard"],[.0,.0,2,"wet"],[.0,.0,1,"dry"],[.0,.0,3,"frost"],
			[.015,1.,2,"edge"],[.126,.0,2,"edge"],[.14,1.,2,"wade"],[.392,.0,1,"wade"]]:
		field.level=data[0]
		var key=sound.step_bank(p,data[1],field,data[2])
		ok=ok and key==data[3]
		if key not in ["edge","wade"]: continue
		var heard=[]
		for i in 32:
			var clip=sound.step_take(key)
			if not heard.is_empty() and clip==heard.back(): ok=false
			heard.append(clip)
		for clip in sound.clips[key]:
			if clip not in heard or clip.get_length()<.35 or clip.stereo: ok=false
	ok=ok and sound.step_bank(p+Vector3.UP,.0,field,2)=="wet"
	sound.contact(p,1.,true,field,2)
	field.level=.049
	sound.contact(p,.2,false,field,2)
	ok=ok and sound.steps[0].stream in sound.clips.wade and sound.steps[1].stream in sound.clips.edge
	sound.stop_steps()
	for player in sound.steps: ok=ok and not player.playing
	print("PASS " if ok else "FAIL ","dry, paved, snow, wet, edge and deep steps on the same voices")
	return ok

func workshop(sound):
	var voices=sound.benches
	var point=Vector3(2.,1.04,-1.)
	var ok=voices.size()==6
	sound.stop_work()
	for take in ["nail","plank","cradle"]:
		var bank=sound.clips[take]
		ok=ok and bank.size()==3
		var previous=null
		for i in 12:
			sound.construction(point,take,-11.)
			var voice=voices[0]
			var clip=voice.stream
			ok=ok and clip in bank and not clip.stereo and clip.get_length()>.35
			ok=ok and clip!=previous and voice.global_position==point and voice.bus==sound.buses.Motion
			previous=clip
			sound.stop_work()
	sound.pause_world(true)
	sound.construction(point,"cradle",-12.)
	sound.pause_world(false)
	sound.muted=true
	sound.construction(point,"nail",-10.)
	sound.muted=false
	for v in voices: ok=ok and not v.playing
	for i in 8: sound.construction(point,"plank",-11.)
	for v in voices: ok=ok and v.playing
	for v in sound.steps: ok=ok and not v.playing
	sound.stop_work()
	print("PASS " if ok else "FAIL ","construction voices, spatial placement, distinct takes, mute, pause and exhaustion")
	return ok

func panes(sound):
	var listener=Vector3(1.6,1.1,-2.66)
	var landing=Vector3(.11,.08,-3.76)
	var ok=sound.panes.size()==6
	for style in ["pane","splinter","slivers"]:
		for clip in sound.clips[style]:
			if not clip is AudioStreamWAV or clip.stereo or clip.get_length()<.2: ok=false
	var fx=sound.panes
	sound.glass(listener,1.,5,false,false)
	ok=ok and fx[0].stream in sound.clips.pane and fx[0].global_position==listener
	sound.glass(listener,1.02,19,false,false)
	ok=ok and not fx[1].playing
	sound.glass(landing,1.45,5,true,true)
	ok=ok and fx[1].stream in sound.clips.slivers and fx[1].global_position==landing
	sound.glass(listener,1.5,19,false,false)
	ok=ok and fx[2].stream in sound.clips.splinter
	sound.pause_world(true)
	sound.glass(listener,2.5,6,false,false)
	ok=ok and not fx[3].playing
	sound.pause_world(false)
	sound.muted=true
	sound.glass(listener,2.5,8,false,false)
	ok=ok and not fx[3].playing
	sound.muted=false
	sound.stop_glass()
	for voice in fx: ok=ok and not voice.playing
	sound.glass(listener,.2,2,false,false)
	sound.glass(landing,.79,12,true,false)
	ok=ok and fx[0].playing and fx[1].playing
	print("PASS " if ok else "FAIL ","window onset, rate limit, contact, mute, pause and replay")
	return ok

func _initialize(): call_deferred("exercise")

func exercise():
	var holder=Node3D.new()
	root.add_child(holder)
	var camera=Camera3D.new()
	holder.add_child(camera)
	camera.current=true
	var failures=0
	var buses=AudioServer.bus_count
	for paused in [false,true]:
		var sound=Mixer.new()
		holder.add_child(sound)
		sound.setup({cfg={seed=39,region=2}},null,2)
		if not wet_steps(sound): failures+=1
		if not panes(sound): failures+=1
		if not workshop(sound): failures+=1
		for i in 6:
			sound._place(sound.engines[i].motor,sound.clips.diesel,Vector3(1.,2.,3.),5.,-2.,1.,true)
			sound._place(sound.engines[i].ground,sound.clips.tracks,Vector3(1.,2.,3.),5.,-2.,1.,true)
		sound._desk("ui",20,-10.)
		for i in 2: await physics_frame
		if paused: sound.pause_world(true)
		var voices=[]
		for player in sound.world+sound.desk:
			if player.has_stream_playback():
				voices.append(weakref(player.get_stream_playback()))
		holder.remove_child(sound)
		sound.queue_free()
		var start=Engine.get_process_frames()
		await Field._drain_sound(self)
		var alive=0
		for voice in voices:
			if voice.get_ref(): alive+=1
		var ok=voices.size()>=18 and not alive and AudioServer.bus_count==buses
		print("PASS " if ok else "FAIL ","paused ",paused,"   voices ",voices.size(),"   surviving ",alive,"   frames ",Engine.get_process_frames()-start)
		if not ok: failures+=1
	holder.free()
	print("END failures=",failures)
	quit(int(failures>0))
