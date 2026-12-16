extends SceneTree
# [FICTIONAL] Monitor only the match's Encounters bus on the dummy driver.
const Fire=preload("res://code/atmos/fire.gd")
const Mixer=preload("res://code/atmos/mixer.gd")
func _initialize(): call_deferred("test")

func test():
	var export_sample="save-audio" in OS.get_cmdline_user_args()
	var sound=Mixer.new()
	root.add_child(sound)
	var eye=Camera3D.new()
	eye.current=true
	root.add_child(eye)
	sound.setup({cfg={seed=39,region=2}},null,1)
	var bus=sound._index("Encounters")
	var output=AudioEffectCapture.new()
	output.buffer_length=4.
	AudioServer.add_bus_effect(bus,output)
	var age=1.95
	var src=Fire.source(Vector3(.0,1.,.0),.0,30.)
	var ok=true
	var wave=AudioStreamWAV.new()
	var samples=PackedVector2Array()
	var levels=[]
	for shot in [[0.,7.5],[0.,47.],[0.,7.5],[-5.,8.],[5.,8.],[0.,8.],[0.,119.]]:
		eye.position=Vector3(shot[0],1.86,shot[1])
		var release=levels.size()!=2
		sound.pause_world(not release)
		sound.burning.update(sound,[src],[],age,eye.global_position)
		var first=Time.get_ticks_msec()
		while Time.get_ticks_msec()-first<195: await physics_frame
		output.clear_buffer()
		var want=roundi(AudioServer.get_mix_rate()*(1.2 if export_sample else .48))
		while output.get_frames_available()<want and Time.get_ticks_msec()-first<3200:
			await physics_frame
		var total=Vector2.ZERO
		var peak=.0
		var count=mini(want,output.get_frames_available())
		if count<1:
			print("Driver provided no output")
			ok=false
			break
		var data=output.get_buffer(count)
		for sample in data:
			total+=sample*sample
			peak=maxf(peak,sample.abs()[sample.abs().max_axis_index()])
		if export_sample: samples.append_array(data)
		var rms=Vector2(sqrt(total.x/count),sqrt(total.y/count))
		levels.append(rms)
		print("Eye ",shot," held ",not release," frames ",count," rms ",rms," peak ",peak)
		ok=ok and count==want and peak<.99
		if release: age+=1.4
	if levels.size()==7:
		ok=ok and levels[0].length()>levels[1].length()*2. and levels[1].x>1.e-5
		ok=ok and levels[2].length()<1.e-5 and levels[6].length()<1.e-5
		ok=ok and levels[3].x<levels[3].y and levels[4].x>levels[4].y and levels[5].length()>.001
	if export_sample and ok:
		wave.mix_rate=int(AudioServer.get_mix_rate())
		wave.stereo=true
		wave.format=AudioStreamWAV.FORMAT_16_BITS
		var vals=PackedByteArray()
		vals.resize(samples.size()*4)
		for i in samples.size():
			vals.encode_s16(i*4,roundi(samples[i].x*32767.))
			vals.encode_s16(i*4+2,roundi(samples[i].y*32767.))
		wave.data=vals
		var dir=ProjectSettings.globalize_path("res://.work/embers76")
		DirAccess.make_dir_recursive_absolute(dir)
		ok=ok and wave.save_to_wav(dir.path_join("field.wav"))==OK
	AudioServer.remove_bus_effect(bus,0)
	sound.burning.stop()
	sound.free()
	eye.free()
	for k in 40: await physics_frame
	print("PASS" if ok else "FAIL"," sound field")
	print("END failures=",int(not ok))
	quit(int(not ok))
