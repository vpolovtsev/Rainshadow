extends RefCounted
# [FICTIONAL] Identical Sandbox cameras for comparing a valley through
# the day. An hour edit leaves the frozen people and terrain untouched.
const SkyClock=preload("res://code/sky_clock.gd")
var rig
var game
var selected=Vector2i(-1,-1)
var ticks=0
var elapsed=.0
var pose

func _field(region:int,weather:int):
	if selected==Vector2i(region,weather): return
	selected=Vector2i(region,weather)
	game.cfg.region=region
	game.cfg.weather=weather
	game.cfg.light=1
	game.cfg.day_minutes=0
	await game._load_field(false,true)
	game.hidden=true
	await rig.draw(5)
	game.action("lab_freeze")
	await rig.draw(4)
	ticks=game.sim.tick
	elapsed=game._elapsed
	rig.check(game.sim.sandbox.frozen and game.mode=="play","Hold "+game.Book.REGIONS[region])

func _hour(value):
	var current=SkyClock.hour(game.sim.cfg,game.sim.time)
	game._sandbox_tool("lab_hour",value-current)

func _view(name:String,value:float,bearing:float,height:float,distance:float,pitch:float,at=Vector2.ZERO):
	_hour(value)
	rig._district_view(at,height,distance,bearing,pitch)
	await rig.draw(14)
	rig.check(absf(wrapf(game.lighting.hour-value,-12.,12.))<.001 and game._elapsed==elapsed and game.sim.tick==ticks,"Clock at "+SkyClock.stamp(value)+" holds the map")
	pose=game.camera.global_transform
	rig.check(pose.is_finite(),"Clear lens "+name)
	await rig.shot(name)
	rig.record("%s eye %s forward %s"%[name,pose.origin,-pose.basis.z])

func _survey(short:bool):
	await _field(0,1)
	for item in [["blue",5.81],["first",6.39],["dawn",6.7],["east",7.25],["sun",8.73],["mid",13.2]]:
		if short and item[0] not in ["dawn","mid"]: continue
		await _view(item[0],item[1],-1.569,26.1,123.,.064,Vector2(-102.,-59.))
	for item in [["west",15.7],["long",17.64],["late",18.25],["last",18.62],["after",19.04],["dark",22.5]]:
		if short and item[0] not in ["west","late","after","dark"]: continue
		await _view(item[0],item[1],1.49,23.4,132.,.064,Vector2(-88.,27.))
	await _controls()
	if not short:
		var moon=game.lighting.skyfield.moon(game.lighting.skyfield.heading(20.35))
		await _view("lunar",20.35,atan2(-moon.x,-moon.z)+.163,9.41,119.,.057,Vector2(-54.,17.))
		await _view("low",15.7,-.313,3.,27.,.067,game.sim.starts[0])
		await _view("north",12.6,.16,98.,176.,.105)
		await _view("high",10.3,.11,18.,591.,.961)
		await _view("bluehill",18.13,-1.212,88.,167.,.079)
	await _field(1,1)
	await _view("clearing",6.7,-1.93,4.,118.,.067)
	if not short: await _view("forest",16.82,2.91,91.,224.,.107)
	await _field(2,1)
	await _view("town",18.26,1.275,12.6,122.,.081)
	if not short: await _view("street",22.5,-.62,13.,129.,.103)
	await _field(3,1)
	await _view("dust",17.61,1.487,13.,135.,.064)
	if not short: await _view("canyon",14.75,-1.982,43.,124.,.066)
	await _field(4,1)
	await _view("peak",14.35,-1.108,61.,212.,.082)
	if not short: await _view("ice",6.84,-1.72,19.,131.,.073)
	await _field(2,2)
	await _view("rain",15.71,1.08,9.4,143.,.066)
	if not short: await _view("squall",7.01,-1.327,66.,165.,.083)
	await _field(4,3)
	await _view("snow",15.41,.73,24.,167.,.084)

func _pass(name:String,begin:float,end:float,frames:int):
	var path=rig.base.path_join(name)
	if not rig.logic_only: DirAccess.make_dir_recursive_absolute(path)
	var ok=true
	var prior=pose
	for i in frames:
		var h=lerpf(begin,end,float(i)/(frames-1))
		_hour(h)
		# Wait for the incremental diffuse map to settle at each stop.
		await rig.draw(1 if rig.logic_only else 8)
		if rig.logic_only: continue
		var image=rig.viewport.get_texture().get_image()
		ok=ok and image.save_jpg(path.path_join("%04d.jpg"%i),.96)==OK
	await rig.draw(3)
	rig.check(ok and elapsed==game._elapsed and game.sim.tick==ticks and prior.is_equal_approx(game.camera.global_transform),name+" has a stationary camera and field")
	rig.check(absf(game.lighting.hour-end)<.001,name+" ends at "+SkyClock.stamp(end))

func _motion():
	await _field(0,1)
	await _view("still",5.49,-1.569,26.1,123.,.064,Vector2(-102.,-59.))
	await _pass("sunrise",5.49,8.03,108)
	await _view("turn",16.97,1.49,23.4,132.,.064,Vector2(-88.,27.))
	await _pass("evening",16.97,19.94,126)
	await _field(2,1)
	await _view("buildings",17.71,1.275,12.6,122.,.081)
	await _pass("window",17.71,19.94,99)

func _controls():
	var bar=game.daybar
	var lab=game.sim.sandbox
	var shots=lab.shots
	game.hidden=false
	game.refresh_due=.0
	await rig.draw(8)
	var keep=game.lighting.hour
	var frozen=game.sim.tick
	await rig.key(KEY_F9)
	rig.check(bar.visible and bar.is_visible_in_tree(),"F9 opens the daylight strip")
	await rig.click(bar.options[2].get_global_rect().get_center())
	await rig.draw(8)
	rig.check(bar.moment==1095 and SkyClock.stamp(game.lighting.hour)=="18:15","Dusk button")
	await rig.shot("time")
	var start=bar.global_position+Vector2(22.,63.)*bar.zoom
	var end=bar.global_position+Vector2(546.,63.)*bar.zoom
	rig.point(start)
	rig.button(start,MOUSE_BUTTON_LEFT,true)
	await rig.draw(2)
	rig.check(bar.moment==0,"First minute on the track")
	rig.point(end,MOUSE_BUTTON_MASK_LEFT)
	rig.button(end,MOUSE_BUTTON_LEFT,false)
	await rig.draw(3)
	rig.check(bar.moment==1439,"Drag through 23:59")
	await rig.key(KEY_BRACKETRIGHT)
	rig.check(bar.moment==0 and SkyClock.stamp(game.lighting.hour)=="00:00","One minute across midnight")
	await rig.key(KEY_BRACKETLEFT)
	await rig.click(start.lerp(end,.37),MOUSE_BUTTON_WHEEL_UP)
	rig.check(bar.moment==4,"Reverse one minute and roll ahead five")
	await rig.key(KEY_F3)
	rig.check(not bar.visible,"F3 hides all time tools")
	await rig.key(KEY_F3)
	await rig.click(bar.hold.get_global_rect().get_center())
	rig.check(game.sim.cfg.day_minutes==48 and bar.moment==4,"Release daylight at the same minute")
	await rig.click(bar.options[0].get_global_rect().get_center())
	rig.check(game.sim.cfg.day_minutes==0 and bar.moment==402,"A new setting holds the sun")
	await rig.key(KEY_F9)
	rig.check(not bar.visible and game.sim.tick==frozen and lab.shots==shots and game._elapsed==elapsed,"Time edits leave the scene and cursor tool intact")
	await rig.click(game.desk.lab_tools.sunlight.get_global_rect().get_center())
	rig.check(bar.visible,"Open the daylight strip from the clock")
	await rig.key(KEY_F8)
	await rig.draw(3)
	rig.check(bar.visible and lab.folded and bar.position.y<36.*bar.zoom,"Frame controls clear the folded palette")
	await rig.key(KEY_F8)
	await rig.key(KEY_F9)
	game.hidden=true
	_hour(keep)
	await rig.draw(3)

func _study():
	var before=game.sim.cfg.duplicate()
	var time=game.lighting.hour
	await rig.key(KEY_F4)
	await rig.draw(5)
	await rig.key(KEY_F9)
	var bar=game.daybar
	rig.check(game.mode=="study" and bar.visible,"Daylight in Model Studies")
	await rig.click(bar.options[0].get_global_rect().get_center())
	await rig.draw(8)
	rig.check(SkyClock.stamp(game.lighting.hour)=="06:42" and game.cfg==before,"Study does not change deployment")
	await rig.shot("study-time")
	await rig.key(KEY_F3)
	rig.check(not bar.visible,"Hide the clock for clean photos")
	await rig.key(KEY_F3)
	await rig.key(KEY_F4)
	await rig.draw(4)
	rig.check(game.mode=="brief" and not bar.visible and game.sim.cfg==before and is_equal_approx(time,game.lighting.hour),"Restore the original hour on leaving the study")

func run(inspection):
	rig=inspection
	game=rig.game
	var config=game.cfg.duplicate()
	var optics=game.gfx.optics
	var vision=game.gfx.night_vision
	game._settings({night_vision=false,optics=0})
	if "--motion" in rig.args: await _motion()
	else: await _survey("--short" in rig.args)
	game._settings({night_vision=vision,optics=optics})
	game.cfg=config
	await game._load_field(true)
	await rig.draw(5)
	if "--motion" not in rig.args: await _study()
	rig.check(game.mode=="brief" and game.sim.time==.0 and game.gfx.optics==optics,"The valley study leaves deployment intact")
