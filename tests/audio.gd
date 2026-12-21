extends SceneTree
# [FICTIONAL] Match sound pools must release their voices before the replay exits.
const Mixer=preload("res://code/atmos/mixer.gd")
const Field=preload("res://code/rainshadow.gd")

class Puddle:
	var level=.0
	var pavement=.0
	func road(_point): return pavement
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

func held_edit(sound):
	var where=Vector3(.15,1.,-2.)
	var edit={type="blast",radius=5.}
	var target={building=false,kind=2}
	sound.pause_world(true)
	sound.event(edit,where,null)
	var ok=sound.held_impacts.is_empty()
	sound.sim.sandbox={frozen=true}
	for i in 50: sound.event(edit,where+Vector3.LEFT*i,null)
	sound.event(edit,where,null)
	sound.event({type="hit"},-where,target)
	ok=ok and sound.held_impacts.size()==2 and sound.held_impacts.blast.point==where
	for voice in sound.strikes: ok=ok and not voice.playing
	sound.sim.time+=.167
	sound.pause_world(false)
	var a=sound.strikes[0]
	var b=sound.strikes[1]
	ok=ok and a.stream==sound.clips.settle and a.global_position==where and a.playing
	ok=ok and b.stream==sound.clips.metal and b.global_position==-where and b.playing
	ok=ok and sound.held_impacts.is_empty() and not sound.strikes[2].playing
	for i in 3: await physics_frame
	ok=ok and a.get_playback_position()>.10
	for voice in sound.strikes: voice.stop()
	sound.pause_world(true)
	sound.event(edit,where,null)
	sound.sim.time+=8.
	sound.pause_world(false)
	ok=ok and not a.playing and sound.held_impacts.is_empty()
	sound.pause_world(true)
	sound.event(edit,where,null)
	sound.settings({volume=.0,bank=0})
	sound.settings({volume=1.,bank=0})
	sound.pause_world(false)
	ok=ok and not a.playing and sound.held_impacts.is_empty()
	sound.sim.sandbox=null
	print("PASS " if ok else "FAIL ","held edit silence, latest pair, cursor, expiry and mute")
	return ok

func outdoor(sound):
	var voices=sound.landings
	var at=Vector3(.6,.009,-3.)
	var field=Puddle.new()
	var original=sound.terrain
	var ok=voices.size()==10
	sound.terrain=field
	for test in [["shift","fall_shift"],["sleeve","fall_sleeve"],["metal","fall_metal"],
			["buckle","fall_buckle"],["weight","fall_weight"],["heel","wet"],["knees","wet"],
			["weight","fall_firm",.0],["weight","edge",.065],["sleeve","wade",.187]]:
		field.pavement=1. if test.size()==3 else .0
		field.level=test[2] if test.size()==3 else .0
		var bank=sound.clips[test[1]]
		var last
		for i in 4:
			sound.landing(at,test[0],1.82)
			var voice=voices[0]
			ok=ok and voice.stream in bank and voice.stream!=last and voice.global_position==at
			ok=ok and voice.bus==sound.buses.Motion and voice in sound.world
			last=voice.stream
			sound.stop_landings()
	sound.pause_world(true)
	sound.landing(at,"weight",3.)
	sound.pause_world(false)
	sound.muted=true
	sound.landing(at,"metal",3.)
	sound.muted=false
	for v in voices: ok=ok and not v.playing
	for i in 15: sound.landing(at,"shift",1.)
	for v in voices: ok=ok and v.playing
	for v in sound.steps: ok=ok and not v.playing
	sound.stop_landings()
	sound.terrain=original
	print("PASS " if ok else "FAIL ","kit, cloth, hard road, dirt, puddle, non-repeat and ten world voices")
	return ok

func workshop(sound):
	var voices=sound.benches
	var point=Vector3(2.,1.04,-1.)
	var ok=voices.size()==6
	sound.stop_work()
	for take in ["nail","plank","cradle","sack","sacking"]:
		var bank=sound.clips[take]
		ok=ok and bank.size()==(2 if take.begins_with("sack") else 3)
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

func fires(sound):
	var fire=preload("res://code/atmos/fire.gd")
	var layers=sound.burning
	var voices=layers.voices
	var eye=Vector3(3.,2.,1.)
	var at=Vector3(7.,1.,2.)
	var s=fire.source(at,1.,24.)
	var state=sound.rng.state
	var ok=voices.size()==8 and sound.clips.hearth.loop and sound.clips.crackle.loop
	for key in ["hearth","crackle"]:
		ok=ok and sound.clips[key] is AudioStreamOggVorbis and sound.clips[key].get_length()>=12.8
	layers.update(sound,[s],[],.92,eye)
	var v=voices.front()
	sound.update_air(eye,3.)
	var dawn=sound.air.dawn.volume_db
	var night=sound.air.night.volume_db
	var wind=sound.air.air.volume_db
	ok=ok and not v.low.playing and not v.high.playing
	layers.update(sound,[s],[],2.5,eye)
	ok=ok and v.low.playing and v.high.playing and v.low.global_position==at
	ok=ok and v.high.global_position==at+Vector3.UP*.46 and v.low.bus==sound.buses.Encounters
	sound.update_air(eye,3.)
	ok=ok and sound.air.dawn.volume_db<dawn-23.9 and sound.air.night.volume_db<night-16.9
	ok=ok and absf(sound.air.air.volume_db-wind)<.01
	var bed=v.low.get_stream_playback()
	var db=v.high.volume_db
	layers.update(sound,[s],[],14.,eye)
	ok=ok and v.high.volume_db<db-2. and v.low.get_stream_playback()==bed
	layers.update(sound,[s],[],14.1,eye+Vector3.LEFT*53.)
	ok=ok and v.low.get_stream_playback()==bed and v.low.playing and not v.high.playing
	sound.update_air(eye,3.)
	ok=ok and absf(sound.air.dawn.volume_db-dawn)<.01 and absf(sound.air.night.volume_db-night)<.01
	layers.update(sound,[s],[],14.5,eye+Vector3.LEFT*126.)
	ok=ok and v.src==null and not v.low.playing and not v.high.playing
	layers.update(sound,[],[{burning=false},{burning=true,fire=s}],3.,eye)
	ok=ok and v.low.playing and v.high.playing
	layers.update(sound,[s],[],22.,eye)
	ok=ok and v.src==null and not v.low.playing and not v.high.playing
	var crowd=[]
	for i in 11: crowd.append(fire.source(at+Vector3.RIGHT*i,1.,24.))
	layers.update(sound,crowd,[],2.5,eye)
	var seen=[]
	for slot in voices:
		ok=ok and slot.high.playing and slot.low.playing and slot.high.volume_db<db
		if slot.src!=null: seen.append(slot.src.point.x)
	seen.sort()
	ok=ok and seen==[7.,8.,9.,10.,11.,12.,13.,14.]
	crowd.reverse()
	var pinned=v.src
	layers.update(sound,crowd,[],2.9,eye)
	ok=ok and is_same(pinned,v.src)
	sound.pause_world(true)
	layers.update(sound,[],[],3.,eye)
	ok=ok and layers.nearby>.9
	for key in ["Ambience","Motion","Encounters"]:
		ok=ok and AudioServer.is_bus_mute(sound._index(key))
	ok=ok and not AudioServer.is_bus_mute(sound._index("Interface"))
	for i in 4: await physics_frame
	ok=ok and sound.pending_pause.is_empty() and not sound.is_physics_processing()
	ok=ok and v.low.stream_paused and v.high.stream_paused and is_same(pinned,v.src)
	sound.pause_world(false)
	ok=ok and not v.low.stream_paused and not v.high.stream_paused and not AudioServer.is_bus_mute(sound._index("Encounters"))
	sound.muted=true
	layers.update(sound,crowd,[],3.1,eye)
	sound.muted=false
	ok=ok and layers.nearby==.0
	for slot in voices: ok=ok and slot.src==null and not slot.high.playing and not slot.low.playing
	layers.update(sound,[s,s.duplicate()],[],3.3,eye)
	ok=ok and v.high.playing and voices[1].high.playing and not is_same(v.src,voices[1].src)
	layers.stop()
	layers.update(sound,crowd,[],3.4,eye)
	ok=ok and state==sound.rng.state
	print("PASS " if ok else "FAIL ","two fire layers, local quiet, range, Fast, phase continuity, cooling, priority, pause and mute")
	return ok

func patrol(sound):
	var car=Node3D.new()
	sound.add_child(car)
	car.position=Vector3(7.,2.,-3.)
	var actors={80:car}
	var e={id=80,hp=20.,visible=true,air=false,kind=9,design=13,faction=0,pace=8.,vel=Vector2.ZERO}
	sound.sim.entities={80:e}
	sound.pause_world(false)
	var ok=sound.clips.patrol_low.loop and sound.clips.patrol_high.loop
	for i in 3:
		var cue=sound.clips["roof%d"%i]
		ok=ok and cue.get_length()>.45 and cue.get_length()<.67
	for side in 4:
		e.hp=20.
		e.faction=side
		e.vel=Vector2.ZERO
		sound.begin_audition()
		sound.audition(e,4.)
		sound.finish_audition(actors)
		var voice=sound.engines[0]
		sound.update_motors(Vector3.ZERO,.3,actors)
		ok=ok and voice.patrol and voice.intake and voice.motor.stream==sound.clips.patrol_low
		ok=ok and voice.intake.stream==sound.clips.patrol_high and voice.motor.volume_db>voice.intake.volume_db+13.
		var idle=voice.motor.pitch_scale
		e.vel=Vector2(-8.,.0)
		for j in 30:
			car.position.x+=.01
			sound.update_motors(Vector3.ZERO,.032,actors)
		ok=ok and voice.intake.volume_db>voice.motor.volume_db+11. and voice.motor.pitch_scale>idle
		ok=ok and voice.intake.global_position.distance_to(voice.motor.global_position)>.88
		var old=voice.intake.pitch_scale
		e.vel=-e.vel
		sound.update_motors(Vector3.ZERO,.34,actors)
		ok=ok and voice.intake.pitch_scale<old
		for j in 2: await physics_frame
		sound.pause_world(true)
		for j in 2: await physics_frame
		ok=ok and voice.intake.stream_paused and voice.motor.stream_paused
		sound.pause_world(false)
		e.hp=.0
		sound.update_motors(Vector3.ZERO,.1,actors)
		ok=ok and not voice.patrol and not voice.intake.playing and not voice.motor.playing
	sound.begin_audition()
	sound.audition(e,.0)
	ok=ok and sound.short_list.is_empty()
	car.free()
	print("PASS " if ok else "FAIL ","Four moving patrol mixes, idle, pass, hold and loss")
	return ok

func rotorcraft(sound):
	var air=preload("res://code/flight.gd").Airframe.new()
	air.crown=Node3D.new()
	air.add_child(air.body)
	air.body.add_child(air.crown)
	air.crown.position=Vector3(.0,1.87,-1.31)
	sound.add_child(air)
	air.position=Vector3(7.,3.2,-3.)
	var actors={81:air}
	var e={id=81,visible=true,air=true,hp=22.,kind=8,faction=0,pace=18.,vel=Vector2.ZERO}
	sound.sim.entities={81:e}
	var ok=sound.clips.shaft.loop
	for side in 4:
		e.hp=22.
		e.faction=side
		air.spool=.0
		air.lift=.0
		sound.begin_audition()
		sound.audition(e,4.)
		sound.finish_audition(actors)
		var v=sound.engines[0]
		var cue=sound.clips["blade%d"%side]
		ok=ok and cue.loop and cue.get_length()>3. and v.motor.stream==cue and v.ground.stream==sound.clips.shaft
		sound.update_motors(Vector3.ZERO,.37,actors)
		ok=ok and v.motor.volume_db<-80. and v.ground.volume_db<-80.
		air.spool=.12
		sound.update_motors(Vector3.ZERO,.37,actors)
		ok=ok and v.motor.volume_db<v.ground.volume_db-12.
		var early=v.ground.pitch_scale
		air.spool=.981
		air.lift=.86
		sound.update_motors(Vector3.ZERO,.37,actors)
		ok=ok and v.motor.volume_db>v.ground.volume_db+6. and v.ground.pitch_scale>early
		ok=ok and v.motor.global_position.distance_to(v.ground.global_position)>1.3
		for i in 2: await physics_frame
		sound.pause_world(true)
		for i in 2: await physics_frame
		ok=ok and v.motor.stream_paused and v.ground.stream_paused
		sound.pause_world(false)
		e.hp=.0
		sound.update_motors(Vector3.ZERO,.1,actors)
		ok=ok and not v.motor.playing and not v.ground.playing
	air.free()
	print("PASS " if ok else "FAIL ","Four rotor mixes, cold, spool, lift, hold and loss")
	return ok


func jets(sound):
	var craft=preload("res://code/flight.gd").Airframe.new()
	craft.jet=preload("res://code/flight/surfaces.gd").new()
	craft.add_child(craft.body)
	sound.add_child(craft)
	craft.pilots=[{hips=Vector3(.0,.132,-3.),size=.92}]
	var roots={84:craft}
	var e={id=84,visible=true,air=true,hp=22.,kind=7,faction=0,pace=58.,vel=Vector2(.0,-58.)}
	sound.sim.entities={84:e}
	var ok=true
	for side in 4:
		craft.jet.engine=craft.jet.DATA.get_meta("engine%d"%side)
		craft.spool=.94
		e.hp=42.
		e.faction=side
		sound.begin_audition()
		sound.audition(e,4.)
		sound.finish_audition(roots)
		var v=sound.engines[0]
		var cue=sound.clips["reheat%d"%side]
		ok=ok and v.motor.stream==cue and cue.loop and cue.get_length()>3.3 and v.ground.stream.loop
		craft.position=Vector3(.0,1.,44.)
		var at=Vector3.UP
		sound.update_motors(at,.32,roots)
		var idle=v.motor.pitch_scale
		var approach=v.motor.volume_db
		var whistle=v.ground.volume_db
		ok=ok and v.jet.shift==.0 and v.motor.global_position.distance_to(v.ground.global_position)>8.
		for i in 16:
			craft.position.z-=5.
			sound.update_motors(at,.1,roots)
			if i==6: ok=ok and v.motor.pitch_scale>idle+.102
		ok=ok and v.motor.pitch_scale<idle-.102 and v.motor.volume_db>approach+3. and v.ground.volume_db<whistle-6.
		for i in 5:
			craft.position.z-=5.
			sound.update_motors(craft.position+Vector3(.0,.739,-3.11),.1,roots)
		ok=ok and v.intake and v.intake.playing and v.intake.volume_db>v.motor.volume_db+7. and absf(v.jet.shift)<.001
		for i in 2: await physics_frame
		sound.pause_world(true)
		for i in 2: await physics_frame
		ok=ok and v.intake.stream_paused and v.motor.stream_paused and v.ground.stream_paused
		sound.pause_world(false)
		sound.update_motors(at,.48,roots)
		ok=ok and not v.intake.playing
		sound.update_motors(craft.position+Vector3(.0,.739,-3.11),.28,roots)
		sound.descending({unit_id=84})
		ok=ok and not v.ground.playing and not v.intake.playing and v.motor.playing
		sound.stop_air()
		ok=ok and not v.motor.playing and not v.jet and v.intake.panning_strength>.8
	craft.pilots.clear()
	craft.free()
	print("PASS " if ok else "FAIL ","Jet mixes, tracking, crossing, canopy, hold and transfer")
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
		sound.setup({cfg={seed=39,region=2,light=1},time=1.},null,2)
		if not wet_steps(sound): failures+=1
		if not outdoor(sound): failures+=1
		if not panes(sound): failures+=1
		if not workshop(sound): failures+=1
		if not await fires(sound): failures+=1
		if not await held_edit(sound): failures+=1
		if not await patrol(sound): failures+=1
		if not await rotorcraft(sound): failures+=1
		if not await jets(sound): failures+=1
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
		var ok=voices.size()>=34 and not alive and AudioServer.bus_count==buses
		print("PASS " if ok else "FAIL ","paused ",paused,"   voices ",voices.size(),"   surviving ",alive,"   frames ",Engine.get_process_frames()-start)
		if not ok: failures+=1
	holder.free()
	print("END failures=",failures)
	quit(int(failures>0))
