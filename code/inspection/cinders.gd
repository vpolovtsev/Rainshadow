extends "res://code/inspection/plumes.gd"
# [FICTIONAL] Standard Sandbox, one source, one continuous clock.
# Isolate tiny foreground changes after saving the ordinary player view.
const SPARK=[.21,-.18,3.64,9.84,-2.32,.087]
const LEE=[3.21,1.31,3.57,7.73,-1.124,.126]
const DUST=[4.46,1.31,.073,4.46,1.19,.287]
const EDGE=[3.92,1.73,.11,4.41,.026,.319]
const PAVING=[4.91,.98,.11,4.36,1.695,.154]
const GRADE=[3.81,1.73,.09,6.18,-2.27,1.191]
const AIR=[1.29,.82,4.71,9.31,-1.982,.14]

func _isolate(tag:String,item):
	var clock=rig._frame_clock()
	var prior=item.layers
	rig.check(prior!=0 and item.is_visible_in_tree(),"Active "+tag)
	if rig.logic_only: return
	item.layers=0
	await rig.draw(11)
	await rig.shot(tag+"-without")
	item.layers=prior
	await rig.draw(11)
	await rig.shot(tag+"-restored")
	rig.check(rig._frame_clock()==clock,"Layer isolation leaves the clock held")

func _survey():
	var ash=effects.billows.ash
	var batch=ash.pool[0]
	var v=effects.billows.volume
	var mix=game.atmos.mix
	var voice=mix.burning.voices[0]
	await _flow("early",56)
	await _view("near",CLOSE)
	rig.check(batch.node.visible and batch.offsets.size()==ash.FLAKES and
		is_same(batch.src,effects.billows.columns[0]),"Fresh terrain survey from the active column")
	rig.check(voice.high.stream_paused and voice.low.stream_paused and is_same(voice.src,batch.src),
		"Both fire layers are held with the picture")
	await _view("rim",[-.51,.17,1.73,6.12,-2.13,.211])
	await _view("hot",SPARK,20.48)
	await _isolate("hot",v.sparks[0])
	await _view("wake",AIR,17.02)
	await _flow("lift",128)
	await _view("blue",SIDE,18.76)
	await _view("night",SIDE,21.61)
	await _view("stream",AIR,21.61)
	await _isolate("stream",v.sparks[0])
	await _view("crosswind",LEE,16.26)
	await _isolate("crosswind",batch.node)
	await _view("rise",SPARK,14.75)
	await _view("drain",DUST,18.67)
	await _view("along",[5.18,1.12,1.16,5.72,-.764,.086],17.15)
	var clock=rig._frame_clock()
	var rest=batch.offsets.duplicate()
	var alpha=v.sparks[0].get_instance_shader_parameter(&"plume")
	await _compose(COLUMN,8.61)
	await _compose([.0,.0,.0,118.,-.963,.691],8.61)
	rig.check(not v.sparks[0].is_visible_in_tree() and not batch.node.visible,
		"Distant view releases spark and ash draws")
	await _view("night-again",SIDE,21.61)
	rig.check(rig._frame_clock()==clock and rest==batch.offsets and
		alpha==v.sparks[0].get_instance_shader_parameter(&"plume"),"Honour the release across camera cuts")
	if "--brief-cinders" in rig.args: return
	await _flow("spent",roundi(span*.8*30.)-184)
	await _view("bed",SIDE,18.76)
	rig.check(not v.sparks[0].is_visible_in_tree() and voice.src==null,"Cooling stops the fire bed and sparks")
	await _flow("still",roundi(span*.24*30.))
	await _view("low",EDGE,14.35)
	await _view("paving",PAVING,17.2)
	await _view("rest",DUST,16.19)
	await _isolate("rest",batch.node)
	await _view("fold",GRADE,16.19)
	rig.check(effects.billows.columns.is_empty() and batch.node.visible and rest==batch.offsets,
		"Wind-blown ash remains after the last smoke")
	var raw=rig.size*Vector2(.5,.5)
	var site=game.camera.ground_at(raw)
	var elevation=game.terrain.height(site)
	var held=rig._frame_clock()
	lab.impact=1
	await rig._frozen_click(raw,true)
	rig.check(lab.shots==2 and held==rig._frame_clock() and game.terrain.height(site)<elevation-.15,
		"Deform the slope beneath the deposit while held")
	await _flow("loose",142)
	await _view("cut",GRADE,16.19)
	rig.check(batch.node.visible and rest==batch.offsets,"The same pieces settle on the new grade")
	await _isolate("cut",batch.node)

func _take(tag:String,n:int,a:Array,b:Array,hour:float):
	await _compose(a,hour)
	var dir=rig.base.path_join(tag)
	if not rig.logic_only: DirAccess.make_dir_recursive_absolute(dir)
	var t=effects.now
	var saved=true
	var mix=game.atmos.mix
	var playing=0
	var first=Engine.get_frames_drawn()
	lab.hold(false)
	for i in n:
		var u=smoothstep(.0,1.,float(i)/(n-1))
		var pose=[]
		for j in a.size(): pose.append(lerpf(a[j],b[j],u))
		_lens(pose)
		await rig.draw()
		var pair=mix.burning.voices[0]
		if pair.high.playing and pair.low.playing and not pair.low.stream_paused: playing+=1
		if not rig.logic_only:
			var image=rig.viewport.get_texture().get_image()
			saved=saved and image.save_jpg(dir.path_join("%04d.jpg"%i),.971)==OK
	lab.hold(true)
	rig.record("TAKE %s engine frames %d..%d / tone %d / clock %.4f"%[tag,first,Engine.get_frames_drawn(),playing,effects.now-started])
	await rig.draw(4)
	rig.check(saved and absf(effects.now-t-n/30.)<.0004 and playing>=n-3,tag+" camera, sound and settled clock")

func _film():
	await _flow("start",31)
	await _take("edge",124,SPARK,[.52,.02,3.08,7.38,-1.862,.119],19.45)
	await _take("gust",113,[.41,.83,3.16,10.84,-1.174,.136],LEE,16.42)
	await _take("coals",124,[.88,.42,3.3,8.83,-1.72,.184],[1.4,.68,4.51,10.21,-2.16,.099],21.46)
	await _take("ground",126,[4.59,.97,.49,5.91,1.693,.191],DUST,17.02)
