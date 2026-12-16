extends RefCounted
# [FICTIONAL] Sample a slow pan with the field clock held still. Same lens,
# world-space eye and field for every image. Write basis vectors alongside
# the crops to undo just the camera rotation in the offline measurement.
const Sampling=preload("res://code/sampling.gd")
const MODES=["edges","temporal","fidelity"]
var rig
var game
var short=false

func _options():
	await rig.key(KEY_F5)
	rig.check(game.mode=="options" and rig._native_profile(),"Options open on the selected native profile")
	await rig.shot("options")
	for mode in [0,2,1]:
		await rig._option("sampling",mode)
		rig.check(game.gfx.sampling==mode and rig._native_profile() and
			game.menu.labels.sampling.text==Sampling.label(game.gfx.quality,mode),
			"Switch at constant detail to "+Sampling.TITLES[mode])
	await rig._option("quality",0)
	await rig._option("sampling",0)
	rig.check(rig._native_profile() and game.gfx.sampling==1 and
		game.menu.labels.sampling.text=="FXAA","Fast remembers the prior sampling mode")
	await rig._option("quality",2)
	rig.check(rig._native_profile() and game.gfx.sampling==1,"Cinematic restores the temporal mode")
	await rig._option("sampling",0)
	rig.check(rig._native_profile() and game.menu.labels.sampling.text=="4× MSAA","Cinematic offers four edge samples")
	await rig.choose("Restore defaults")
	await rig.choose("Restore")
	rig.check(game.gfx==game.DEFAULTS and rig._native_profile() and Sampling.saved(-1)==game.gfx.sampling
		and Sampling.saved("2")==game.gfx.sampling,"Reset and handle invalid stored modes")
	await rig.choose("Done")

func _pan(card:String,aim:Vector3,r:float,bearing:float,tilt:float):
	var lens=game.camera
	var at=Vector2(aim.x,aim.z)
	rig._district_view(at,aim.y-game.terrain.height(at),r,bearing,tilt)
	await rig.draw(12)
	var eye=lens.global_position
	var locked=rig._frame_clock()
	var row=Vector2i(rig.size)
	var size=row.min(Vector2i(1440,810))
	var rect=Rect2i((row-size)/2,size)
	var focal=.5*rig.size.y/tan(deg_to_rad(lens.fov)*.5)
	var actual=eye.distance_to(lens.optical_axis)
	var pitch=asin((eye.y-lens.optical_axis.y)/actual)
	var turn=.736/(focal*cos(pitch))
	var hold=4 if short else 10
	var length=9 if short else 40
	var sharp=true
	var samples=[]
	var ok=true
	var output
	if not rig.logic_only:
		output=FileAccess.open(rig.base.path_join(card+".rgb"),FileAccess.WRITE)
		if not output:
			rig.check(false,"Create frame stream")
			return
	for i in length:
		var yaw=bearing+turn*maxi(i-hold+1,0)
		var center=eye-Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))*actual
		at=Vector2(center.x,center.z)
		rig._district_view(at,center.y-game.terrain.height(at),r,yaw,tilt)
		await rig.draw()
		var view=lens.get_camera_transform()
		var d=view.origin.distance_to(eye)
		if d>.002 and sharp: rig.record("%s eye change %.6f"%[card,d])
		sharp=sharp and d<.002
		if output:
			var picture:Image=rig.viewport.get_texture().get_image()
			ok=ok and picture.get_size()==row
			if i==0 or i==length-1:
				var side="-still" if i==0 else "-moving"
				ok=ok and picture.save_png(rig.base.path_join(card+side+".png"))==OK
			var cut=picture.get_region(rect)
			cut.convert(Image.FORMAT_RGB8)
			output.store_buffer(cut.get_data())
			var b=view.basis
			samples.append([b.x.x,b.y.x,-b.z.x,b.x.y,b.y.y,-b.z.y,b.x.z,b.y.z,-b.z.z])
	if output:
		ok=ok and output.get_position()==size.x*size.y*3*length
		output.close()
		var table=FileAccess.open(rig.base.path_join(card+".json"),FileAccess.WRITE)
		if not table:
			rig.check(false,"Create view data")
			return
		table.store_string(JSON.stringify({width=size.x,height=size.y,focal=focal,frames=samples,hold=hold}, "",true,true))
		table.close()
	rig.check(sharp and locked==rig._frame_clock() and ok and rig._native_profile(),"Held field and locked eye for "+card)

func run(inspection):
	rig=inspection
	game=rig.game
	short="--short" in rig.args
	var old=game.cfg.duplicate()
	var profile=game.gfx.duplicate()
	await _options()
	game._settings({night_vision=false,motion=false,optics=0})
	game.cfg.region=4
	game.cfg.weather=1
	game.cfg.light=1
	game.cfg.day_minutes=0
	await game._load_field(false,true)
	game.sim.sandbox.hold(true)
	game.hidden=true
	await rig.draw(6)
	var point=Vector3.INF
	for lot in game.hamlet._lots:
		if lot.car or not lot.node.mesh.resource_path.ends_with("/lodge.res"): continue
		var p=lot.node.global_position
		if p.length_squared()<point.length_squared(): point=p
	rig.check(point.is_finite(),"Find the lodge")
	if point.is_finite():
		for mode in 3:
			game._settings({sampling=mode})
			await rig.draw(12)
			var tag=MODES[mode]
			rig.check(rig._native_profile() and game.survey.lens.get_shader_parameter(&"restore_detail")==rig.viewport.use_taa,"Live "+tag)
			await _pan(tag+"-roof",point+Vector3.UP*4.2,42.56,2.54,.396)
			if not short: await _pan(tag+"-field",point+Vector3.UP*2.,118.29,.714,.83)
	game._settings(profile)
	game.cfg=old
	await game._load_field(true)
	await rig.draw(5)
	rig.check(game.mode=="brief" and rig._native_profile(),"Return to deployment and the original sampling mode")
