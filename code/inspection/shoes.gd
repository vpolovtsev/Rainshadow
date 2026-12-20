extends "res://code/inspection/tyres.gd"
# [FICTIONAL] Two ordinary edits on a frozen road, selected through
# the game camera. Follow the same driven end until it comes to rest.
func _select(unit,side:int,heading:int,kind:int):
	var belt=unit.band
	var cursor=game.camera
	var candidates=[]
	var row=unit.hubs.size()/2
	var outward=1. if side==1 else -1.
	var z=unit.hubs[row-(1 if heading>0 else 2)].z
	if kind==1:
		var index=side*row+row-(1 if heading>0 else 2)
		var pose=unit._hub_transform(unit.hubs[index])
		for offset in [Vector3(.471,.0,.0),Vector3(.42,.17,.22),Vector3(.44,-.36,.39)]:
			candidates.append([.0,index,pose*offset])
	else:
		for j in belt.count:
			var pose=belt.sample(unit,side,j)
			if (pose.origin.z-z)*heading<-.17 or pose.origin.y<.069: continue
			for rise in [.0,-.022,.019]:
				var p=pose*Vector3(outward*belt.span.x*.456,rise,.0)
				candidates.append([-p.z*heading,side*belt.count+j,p])
		candidates.sort_custom(func(a,b): return a[0]<b[0])
	for c in candidates:
		var pt=cursor.unproject_position(unit.carriage.to_global(c[2]))
		if not rig.viewport.get_visible_rect().has_point(pt): continue
		var pick=Pick.mark(game,pt,cursor.ground_at(pt),false)
		if pick.id==unit.unit_id and pick.get("running")==Vector2i(kind,c[1]):
			return [pt,pick]
	return []

func _stamp(unit,side:int,heading:int,kind:int,impact:int):
	var a=_select(unit,side,heading,kind)
	rig.check(not a.is_empty(),"Visible triangles for "+["","end wheel","shoe"][kind])
	if a.is_empty(): return -1
	var tick=game.sim.tick
	lab.impact=impact
	await rig._frozen_click(a[0])
	rig.check(unit.band.target==a[1].running and game.sim.tick==tick,"Strike on held metal")
	return a[1].running.y

func _strip(scene):
	lab.force=scene.force
	lab.role=scene.role
	var plot=_road(scene)
	var tag=scene.tag
	rig.check(not plot.is_empty(),"Separate road for "+tag)
	if plot.is_empty(): return
	used.append(plot.at)
	var problem=lab.place(game.sim,plot.at,plot.yaw)
	rig.check(problem.is_empty(),"Place "+tag+" "+problem)
	if not problem.is_empty(): return
	await _turn(tag,16)
	var id=lab.last
	var unit=game.nodes[id]
	var sign_x=signf(sin(plot.view-plot.yaw))
	var side=1 if sign_x>0 else 0
	var heading=scene.end_dir
	var station=unit.hubs.size()/2-(1 if heading>0 else 2)
	var centre=Vector3(sign_x*unit.half_width,unit.hubs[station].y,unit.hubs[station].z)
	await _look(plot,centre,3.27,.136)
	await _still(tag+"-whole")
	var hub=await _stamp(unit,side,heading,1,0)
	if hub<0: return
	await _turn(tag,16)
	await _still(tag+"-hub")
	var idx=await _stamp(unit,side,heading,2,1)
	if idx<0: return
	await _turn(tag,12)
	rig.check(unit.band.data(idx).a<.62 and not unit.wrecked,"Scuffed link remains in run")
	await _still(tag+"-chip")
	await _look(plot,centre+Vector3(sign_x*.368,.136,heading*.36),6.18,.269)
	var hit=await _stamp(unit,side,heading,2,2)
	if hit<0: return
	rig.check(unit.wrecked and unit.broken and unit.broken.elapsed==.0,"Release on the held frame")
	if not unit.wrecked: return
	var piece=unit.broken
	rig.check(piece.mode==2 and piece.anchor_index==hub and hit in piece.slot,"The selected end opens")
	await _turn(tag,15)
	var held=piece.poses.duplicate()
	await rig.draw(4)
	rig.check(piece.running and held==piece.poses,"Hold a thrown length over the road")
	await _still(tag+"-flight")
	await _turn(tag,42)
	await _still(tag+"-land")
	await _turn(tag,102)
	rig.check(not piece.running and piece.split.settled,"Road contact")
	await _still(tag+"-rest")

func run(test):
	rig=test
	game=rig.game
	var before=game.cfg.duplicate()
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
	await _strip({tag="rear",role=2,force=0,frame=10.,side=1.174,end_dir=1})
	await _strip({tag="front",role=3,force=2,frame=10.,side=1.996,end_dir=-1})
	rig.check(lab.shots==6 and lab.placed==2,"Driver, track and loss on two roads")
	game.cfg=before
	await game._load_field(true)
	await rig.draw(5)
