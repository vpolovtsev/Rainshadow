extends "res://code/inspection/scrap.gd"
# [FICTIONAL] One Sandbox wreck under several angles and times of day.
# The light strip and the field clock remain independent through all cuts.
const SkyClock=preload("res://code/sky_clock.gd")
const SIDE=[.28,.16,2.08,12.32,-1.86,.192]
const COLUMN=[3.51,1.43,10.92,52.85,-1.46,.123]
const STREET=[.18,.05,2.81,18.82,-2.72,.081]
const ABOVE=[2.4,.91,5.1,54.,-.873,1.21]
const CLOSE=[.42,.19,2.58,7.58,-1.928,.086]
const CROSS=[3.71,1.68,8.34,40.27,-.238,.162]
var plot={}
var effects
var started=.0
var span=.0
var short=false
var timed=false

func _lens(frame:Array):
	var p=plot.at+Vector2(frame[0],frame[1])
	rig._district_view(p,frame[2],frame[3],frame[4],frame[5])

func _compose(frame:Array,hour:float):
	var clock=rig._frame_clock()
	var current=SkyClock.hour(game.sim.cfg,game.sim.time)
	if absf(current-hour)>.0001:
		game._sandbox_tool("lab_hour",hour-current)
	_lens(frame)
	await rig.draw(17)
	rig.check(rig._frame_clock()==clock and absf(wrapf(game.lighting.hour-hour,-12.,12.))<.001,
		"Clock edit and camera motion leave the held column alone")

func _view(tag:String,frame:Array,hour:float=14.75):
	await _compose(frame,hour)
	var eye=game.camera.global_transform
	rig.record("%s eye %s forward %s"%[tag,eye.origin,-eye.basis.z])
	rig.record("%s smoke age %.4f hour %.3f"%[tag,effects.now-started,game.lighting.hour])
	await rig.shot(tag)

func _flow(tag:String,n:int):
	var point=effects.now
	lab.hold(false)
	if movie: await rig._clip(tag,n)
	else: await rig.draw(n)
	lab.hold(true)
	await rig.draw(3)
	rig.check(absf(effects.now-point-n/30.)<.0002,tag+" follows the effect clock")

func _truck()->bool:
	lab.force=2
	lab.role=9
	plot=_road({side=1.282,frame=11.74})
	if plot.is_empty(): return false
	var reason=lab.place(game.sim,plot.at,plot.yaw)
	rig.check(reason.is_empty(),"Place truck "+str(plot)+" "+reason)
	if not reason.is_empty(): return false
	await rig.draw(13)
	lab.hold(true)
	var id=lab.last
	var root=game.nodes[id]
	effects=game.atmos.effects
	await _compose(SIDE,14.75)
	var pixel=rig.project(plot.at,1.38)
	var mark=Pick.mark(game,pixel,game.camera.ground_at(pixel),false)
	rig.check(mark.id==id,"Single accessible vehicle")
	if mark.id!=id: return false
	if game.gfx.night_vision: await rig.key(KEY_F7)
	if movie: await rig.shot("wait")
	lab.impact=2
	var held=rig._frame_clock()
	await rig._frozen_click(pixel)
	rig.check(lab.shots==1 and root.wrecked and rig._frame_clock()==held,"Ruin at a held frame")
	if effects.billows.columns.size()!=1: return false
	var s=effects.billows.columns[0]
	started=s.started
	span=s.span
	rig.record("Source %s span %.3f"%[s.point,span])
	return true

# [FICTIONAL] Test the camera through actual UI clicks even though
# all main comparisons use clean views with their own matched angles.
func _controls():
	var camera=game.camera
	var bar=game.desk.lab_tools.playback
	var pose=camera.global_transform
	var before=rig._frame_clock()
	await rig.key(KEY_F3)
	await rig.draw(5)
	var rect=bar.lens.get_global_rect()
	rig.check(bar.lens.is_visible_in_tree() and bar.lens.caption=="Inspect" and
		bar.get_global_rect().encloses(rect),"Last edit has an accessible camera button")
	await rig.click(rect.get_center())
	await rig.draw(14)
	var pt=lab.last_contact
	var focus=Vector2(pt.x,pt.z)
	rig.check(lab.lens==1 and bar.lens.caption=="Wide" and camera.focus.is_equal_approx(focus)
		and camera.optical_axis.distance_to(pt)<.01,"Zoom to the recorded point on a retired subject")
	await rig.shot("inspect")
	await rig.key(KEY_C)
	await rig.draw(15)
	rig.check(lab.lens==2 and bar.lens.caption=="Return" and camera.focus_height>9. and
		camera.range_m>48.,"Second press frames the windward street and smoke together")
	var stem=effects.billows.columns.front()
	var wind=Vector2(.394,.126)*(.954+.232*sin(fposmod(stem.seed*.015183,TAU)))
	var crown=camera.unproject_position(stem.point+Vector3(wind.x,1.,wind.y)*24.8)
	var base=camera.unproject_position(stem.point)
	var curtain=bar.get_global_rect().end.y
	rig.record("Wide framing covers %.1f to %.1f px below the playback rail at %.1f"%[crown.y,base.y,curtain])
	rig.check(crown.y>curtain+rig.size.y*.014 and base.y<rig.size.y*.949,
		"Both ends of the column clear the clock and the frame edge")
	await rig.shot("wide")
	await rig.key(KEY_F3)
	await rig.key(KEY_C)
	await rig.draw(14)
	rig.check(lab.lens==0 and camera.global_transform.is_equal_approx(pose) and before==rig._frame_clock()
		and lab.shots==1 and game.hidden,"C restores the first lens while the controls are hidden")

# [FICTIONAL] With the clock held, measure the shadow against the same
# opaque street. Disable only its layer for a diagnostic readback. No
# diagnostic frame enters the player comparison or the movie.
func _morning():
	await _view("morning",ABOVE,9.65)
	if rig.logic_only: return
	var clock=rig._frame_clock()
	var patch=effects.billows.volume.projections[0]
	if not patch.is_visible_in_tree():
		rig.check(false,"High renders a projection")
		return
	var shaded=rig.viewport.get_texture().get_image()
	var layers=patch.layers
	patch.layers=0
	await rig.draw(9)
	var lit=rig.viewport.get_texture().get_image()
	patch.layers=layers
	await rig.draw(9)
	var back=rig.viewport.get_texture().get_image()
	var hits=0
	var recovered=0
	var total=0
	var peak=.0
	for iy in range(0,lit.get_height(),6):
		for ix in range(0,lit.get_width(),6):
			var value=shaded.get_pixel(ix,iy).get_luminance()
			var drop=lit.get_pixel(ix,iy).get_luminance()-value
			peak=maxf(peak,drop)
			total+=1
			if drop<.043: continue
			hits+=1
			if absf(back.get_pixel(ix,iy).get_luminance()-value)<.02: recovered+=1
	rig.record("Morning shadow covers %d of %d probes, recovered %d, peak %.4f"%[hits,total,recovered,peak])
	rig.check(hits>.002*total and hits<.29*total and recovered>.87*hits and
		clock==rig._frame_clock(),"Local shadow falls on the held street")

func _survey():
	await _flow("first",13)
	await _view("first",SIDE)
	await _flow("roof",43)
	if not short:
		await _view("near",CLOSE)
		await _view("rim",[-.51,.17,1.73,6.12,-2.13,.211])
	await _view("roof",SIDE)
	await _flow("rise",41)
	await _view("rise",STREET)
	if not short:
		await _view("glare",STREET,18.47)
		await _view("below",[.53,.66,2.62,13.54,-.661,.109],6.38)
	await _flow("head",87)
	await _view("column",COLUMN)
	await _view("above",ABOVE)
	await _controls()
	await _morning()
	if not short:
		await _view("turn",CROSS)
		await _view("toward",[3.3,1.24,7.41,34.96,1.278,.369])
		await _view("crown",[5.7,1.68,14.5,19.,-.119,.162])
		await _view("inside",[2.4,.82,2.71,4.02,.323,1.092])
		await _view("bank",COLUMN,18.19)
		await _view("blue",SIDE,18.76)
		await _view("lane",STREET,21.61)
	await _view("night",SIDE,21.61)
	rig.check(game.survey.lens.get_shader_parameter(&"gain")==.0,"Natural colour after dark")
	await rig.key(KEY_F7)
	await _view("green",SIDE,21.61)
	rig.check(game.survey.lens.get_shader_parameter(&"gain")>.9,"The active night lens still has gain")
	await rig.key(KEY_F7)
	if not short:
		await _view("window",CLOSE,21.61)
		await _view("halo",CROSS,21.61)
		await _view("lamp",ABOVE,21.61)
		await _view("dawn",CROSS,6.67)
		await _view("field",[.0,.0,.0,92.62,-1.23,.805])
		await _view("far",[.0,.0,.0,214.,-.766,.98])
		await _view("back",COLUMN)
		await _flow("cool",roundi(span*.595*30.)-184)
		await _view("cool",COLUMN)
		await _view("dim",SIDE,21.61)
		await _flow("ash",roundi(span*.29*30.))
		await _view("ash",SIDE)
		await _view("drift",CROSS)
		await _flow("clear",roundi(span*.13*30.)+241)
		await _view("cold",SIDE)
		rig.check(effects.billows.columns.is_empty(),"Column expired")

func _orbit():
	var frames=124
	var folder=rig.base.path_join("orbit")
	var held=rig._frame_clock()
	var saved=true
	if not rig.logic_only: DirAccess.make_dir_recursive_absolute(folder)
	for i in frames:
		var u=smoothstep(.0,1.,float(i)/(frames-1))
		_lens([1.65,.55,4.34,23.72,-2.78+2.74*u,.272+.313*u])
		await rig.draw()
		if not rig.logic_only:
			var image=rig.viewport.get_texture().get_image()
			saved=saved and image.save_jpg(folder.path_join("%04d.jpg"%i),.96)==OK
	rig.check(saved and held==rig._frame_clock(),"Camera circles a single instant")

func _film():
	await _flow("day",117)
	await _compose(CROSS,14.75)
	await _flow("lift",101)
	await _orbit()
	await _compose(COLUMN,18.32)
	await _flow("dusk",79)
	await _compose(STREET,21.61)
	await _flow("night",96)

func _measure(tag:String,frame:Array,live:bool=false):
	await _compose(frame,14.75)
	var held=rig._frame_clock()
	await rig.draw(45)
	var values=PackedFloat64Array()
	values.resize(180)
	if live: lab.hold(false)
	var stamp=Time.get_ticks_usec()
	for i in values.size():
		await rig.draw()
		var end=Time.get_ticks_usec()
		values[i]=(end-stamp)*.001
		stamp=end
	values.sort()
	if live:
		lab.hold(true)
		rig.check(game.sim.tick>held[0] and effects.now>held[3] and Engine.max_fps==0,"Live field, uncapped renderer")
	else:
		rig.check(held==rig._frame_clock() and Engine.max_fps==0,"Paused field, uncapped renderer")
	rig.record("PLUME %s age %.3f / median %.2f / mean %.2f / p95 %.2f / peak %.2f"%[
		tag,effects.now-started,values[90],Array(values).reduce(func(a,b): return a+b)/values.size(),values[171],values[-1]])

# [FICTIONAL] Fill the existing effect budget with ordinary Sandbox
# edits. Nothing here allocates extra smoke nodes or skips world events.
func _several():
	var near=[plot.at]
	var ids=[]
	var furthest=.0
	for move in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
		for i in range(1,5):
			if ids.size()==7: break
			var at=plot.at+move*(11.57*i)
			lab.force=ids.size()%4
			lab.role=9
			if not lab.place(game.sim,at,plot.yaw+move.x*PI*.5).is_empty(): continue
			near.append(at)
			ids.append(lab.last)
			furthest=maxf(furthest,at.distance_to(plot.at))
	if ids.size()<7:
		for i in range(24):
			var at=plot.at+Vector2.from_angle(2.4*i)*(14.+i*1.46)
			if near.any(func(p):return p.distance_squared_to(at)<116.): continue
			if not lab.place(game.sim,at,plot.yaw).is_empty(): continue
			near.append(at)
			ids.append(lab.last)
			furthest=maxf(furthest,at.distance_to(plot.at))
			if ids.size()==7: break
	rig.check(ids.size()==7,"Seven more subjects within %.1f m"%furthest)
	if ids.size()<7: return
	await rig.draw(18)
	var ready=true
	for id in ids:
		var unit=game.sim.entities.get(id)
		ready=ready and unit!=null and game.nodes.has(id) and lab.fire(game.sim,unit.pos,id).is_empty()
	rig.check(ready,"Seven ordinary Ruin edits on a held frame")
	for i in 167: lab.step_once()
	await rig.draw(170)
	rig.check(effects.billows.columns.size()==8 and lab.shots==8,"Eight wrecks in one city block")
	var frame=[.0,.0,5.9,109.2,-.56,.764]
	await _compose(frame,14.75)
	await rig.shot("eight")
	if timed and "--layer-probe" in rig.args:
		await _age(139)
	elif timed:
		await _measure("block",frame,true)
		await _compose([.0,.0,5.21,56.2,-3.08,.204],14.75)
		await rig.shot("downstreet")
		await _measure("downstreet",[.0,.0,5.21,56.2,-3.08,.204],true)

# [FICTIONAL] A hidden facade and a clear one in the fixed row shot.
# Measure after readback, outside the GPU samples. The key, field, sky,
# smoke and lens stay fixed. A surface-only correction must disappear in
# the dark column while remaining apparent on a visible wall.
func _probes():
	if rig.logic_only: return []
	var image=rig.viewport.get_texture().get_image()
	var size=image.get_size()
	var result=[]
	for region in [Rect2i(516,690,746,410), Rect2i(2400,320,750,450)]:
		var values=PackedFloat32Array()
		for y in range(region.position.y,region.end.y,8):
			for x in range(region.position.x,region.end.x,8):
				values.append(image.get_pixel(x*size.x/3840,y*size.y/2160).get_luminance())
		result.append(values)
	return result

func _check_surface(tag:String,view:Array,raster:Array):
	if view.is_empty() or raster.is_empty() or not game.lighting.rays.capable: return
	var changed=[]
	for j in view.size():
		var different=0
		for i in view[j].size():
			if absf(view[j][i]-raster[j][i])>4./255.: different+=1
		changed.append(100.*different/view[j].size())
	rig.record("%s differs from raster on %.2f%% behind smoke, %.2f%% clear"%[tag,changed[0],changed[1]])
	rig.check(changed[0]<1.5 and changed[1]>.89,"Preserve visible surface light and occlude hidden light in "+tag)

# [FICTIONAL] Freeze the effect timeline between steps. Unlike the live
# run, each layer check gets the same billow phase on every machine.
func _age(n:int):
	for i in n: lab.step_once()
	await rig.draw(n+4)

# [FICTIONAL] Hold a single view and isolate the cost of each transparent
# pass. Cycle through all conditions in both directions to spread transient
# load across the trials. This readback only runs under --layer-probe.
func _layers():
	var v=effects.billows.volume
	var list=[v.volumes,v.projections,v.streaks]
	var saved={}
	for group in list:
		for mesh in group: saved[mesh]=mesh.layers
	var frame=[.0,.0,5.21,56.2,-3.08,.204]
	await _compose(frame,14.75)
	await rig.shot("held-row")
	var high=_probes()
	var clock=rig._frame_clock()
	var masks=[["all",7],["colour",1],["shade",2],["heat",4],["base",0]]
	var port=rig.viewport.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(port,true)
	var wall=[[],[],[],[],[]]
	var gpu=[[],[],[],[],[]]
	for tour in 6:
		for j in masks.size():
			var index=posmod(int(tour/2)+(j if tour%2==0 else 4-j),5)
			for i in list.size():
				for part in list[i]:
					part.layers=saved[part] if (masks[index][1] & (1<<i)) else 0
			await rig.draw(12)
			var stamp=Time.get_ticks_usec()
			for sample in 30:
				await rig.draw()
				var end=Time.get_ticks_usec()
				wall[index].append((end-stamp)*.001)
				gpu[index].append(RenderingServer.viewport_get_measured_render_time_gpu(port))
				stamp=end
	RenderingServer.viewport_set_measure_render_time(port,false)
	for part in saved: part.layers=saved[part]
	for i in masks.size():
		wall[i].sort()
		gpu[i].sort()
		rig.record("Layers %s age %.3f / wall median %.2f p95 %.2f / gpu median %.2f p95 %.2f"%[
			masks[i][0],effects.now-started,wall[i][90],wall[i][171],gpu[i][90],gpu[i][171]])
	rig.check(clock==rig._frame_clock() and Engine.max_fps==0,"Holds the same pose through layer samples")
	var old={reflections=game.gfx.reflections,bounce=game.gfx.bounce,sun_rays=game.gfx.sun_rays}
	game._settings({reflections=2})
	await rig.draw(19)
	await rig.shot("hybrid")
	var hybrid=_probes()
	game._settings({bounce=0,sun_rays=false})
	await rig.draw(19)
	await rig.shot("gloss")
	game._settings({reflections=1})
	await rig.draw(19)
	await rig.shot("raster")
	var raster=_probes()
	_check_surface("High",high,raster)
	_check_surface("Hybrid",hybrid,raster)
	game._settings(old)
	await rig.draw(19)
	await rig.shot("restored")
	rig.check(clock==rig._frame_clock(),"Hardware and raster passes share the frame")

func run(review):
	rig=review
	game=rig.game
	movie="--motion" in rig.args
	short="--short" in rig.args
	timed="--time-plumes" in rig.args
	var original=game.cfg.duplicate()
	if timed:
		await rig.choose("Sandbox")
		await rig._field_ready("play")
		await rig.key(KEY_F5)
		await rig._option("limit",0)
		await rig.choose("Done")
		await rig.draw(23)
	game.cfg.region=2
	game.cfg.weather=1
	game.cfg.light=1
	game.cfg.day_minutes=0
	await game._load_field(false,true)
	game.hidden=true
	lab=game.sim.sandbox
	game.action("lab_rate",3)
	await rig.draw(10)
	await rig.key(KEY_F)
	if not await _truck():
		rig.check(false,"Ignite a single column")
	elif timed:
		for i in 184: lab.step_once()
		await rig.draw(187)
		rig.check(absf(effects.now-started-184./30.)<.0002,"Same fixed age as the 4K still")
		if "--layer-probe" in rig.args:
			await _age(78)
		else:
			await _measure("side",SIDE)
			await _measure("column",COLUMN)
			await _measure("street",STREET)
			await _measure("above",ABOVE)
			await _measure("near",CLOSE)
			await _measure("moving",SIDE,true)
	elif movie: await _film()
	else: await _survey()
	if lab.shots==1 and (timed or short): await _several()
	if timed and "--layer-probe" in rig.args and lab.shots==8: await _layers()
	if not game.gfx.night_vision: await rig.key(KEY_F7)
	game.cfg=original
	await game._load_field(true)
	await rig.draw(5)
