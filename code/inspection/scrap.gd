extends RefCounted
# [FICTIONAL] Three vehicles on intact roads in the same seeded field.
# Each edit is an ordinary Sandbox click. The fixtures only place the
# subjects, select the lenses and choose a half-speed playback clock.
const Pick=preload("res://code/sandbox_pick.gd")
const MODELS=[
	{tag="tracked",role=2,force=0,frame=16.5,eye=1.42,side=.783},
	{tag="carrier",role=9,force=2,frame=13.6,eye=1.19,side=2.19},
	{tag="service",role=15,force=1,frame=17.5,eye=1.35,side=2.09}]
var rig
var game
var lab
var used=[]
var movie=false

func _road(scene):
	var chosen={}
	var best=-INF
	for line in game.sim.ground.spokes:
		var a=Vector2(line.x,line.y)
		var b=Vector2(line.z,line.w)
		if a.distance_to(b)<8.: continue
		var along=a.direction_to(b)
		var angle=atan2(-along.x,-along.y)
		for u in [.25,.5,.75]:
			var p=a.lerp(b,u)
			if p.length()>236. or not lab.blocked(game.sim,p,angle).is_empty(): continue
			var prior=false
			for x in used:
				if x.distance_to(p)<76.: prior=true
			if prior: continue
			for flip in [0.,PI]:
				for direction in [1.,-1.]:
					var yaw=angle+flip
					var theta=yaw+scene.side*direction
					var axis=Vector2(sin(theta),cos(theta))
					var eye=p+scene.frame*axis
					var light=axis.dot(Vector2(-.84,-.54))
					var score=light*3.-absf(p.length()-149.)*.003
					for rect in game.camera.obstacles:
						var near=Geometry2D.get_closest_point_to_segment(rect.get_center(),p,eye)
						score-=maxf(0.,5.-near.distance_to(near.clamp(rect.position,rect.end)))
					if score>best:
						best=score
						chosen={at=p,yaw=yaw,view=theta}
	return chosen

func _hold(name:String,n:int):
	if movie: await rig._clip(name,n)
	else: await rig.draw(n)

func _tap(point:Vector2,power:int,trace=null):
	lab.impact=power
	rig.point(point)
	if trace: trace.mark()
	rig.button(point,MOUSE_BUTTON_LEFT,true)
	if trace: trace.mark()
	rig.button(point,MOUSE_BUTTON_LEFT,false)
	if trace: trace.mark()

func _subject(scene:Dictionary):
	lab.force=scene.force
	lab.role=scene.role
	var plot=_road(scene)
	var tag=scene.tag
	rig.check(not plot.is_empty(),"Separated test road for "+tag)
	if plot.is_empty(): return
	used.append(plot.at)
	var problem=lab.place(game.sim,plot.at,plot.yaw)
	rig.check(problem.is_empty(),"Spawn "+tag+" "+str(plot)+" "+problem)
	if not problem.is_empty(): return
	await rig.draw(13)
	var id=lab.last
	var root=game.nodes[id]
	rig._district_view(plot.at,scene.eye,scene.frame,plot.view,.215)
	await rig.draw(21)
	var spin=Vector2(-sin(plot.yaw),-cos(plot.yaw))
	var one=rig.project(plot.at+spin*.76,scene.eye)
	var two=rig.project(plot.at-spin*.89,scene.eye+.11)
	var seen=Pick.mark(game,one,game.camera.ground_at(one),false)
	rig.check(seen.id==id,"Outer surface reachable on "+tag)
	if seen.id!=id: return
	var prepared=game.company.damage.surfaces.get(root.body.mesh)
	rig.check(prepared and prepared.job<0 and (prepared.joints.size()==3 if root.mount else prepared.tree!=null),"Picked the prepared paint surface on "+tag)
	if not movie: await rig.shot("intact-"+tag)
	await _hold("arrival-"+tag,16)
	lab.hold(true)
	_tap(one,0)
	await rig.draw(3)
	await rig._wait_for_panels(root,scene.role!=2)
	var state=root.get_meta(&"surface_wear")
	var first=state.marks[0]
	var distance=game.camera.unproject_position(game.company.damage.contact(root)).distance_to(one)
	rig.record("First mark "+tag+" screen error "+str(distance)+" px")
	rig.check(seen.skin.is_finite() and distance<.25,"First mark follows the chosen surface on "+tag)
	lab.hold(false)
	await _hold("crease-"+tag,18)
	_tap(two,1)
	await _hold("fold-"+tag,18)
	rig.check(state.marks[0]==first and state.marks[1]!=first,"Earlier surface mark survives on "+tag)
	var next=game.camera.unproject_position(game.company.damage.contact(root)).distance_to(two)
	rig.record("Second mark "+tag+" screen error "+str(next)+" px")
	rig.check(next<.25,"Fresh mark stays under the pointer on "+tag)
	if not movie: await rig.shot("marks-"+tag)
	_tap(one,2)
	if movie:
		await rig._clip("fall-"+tag,112)
	else:
		await rig.draw(11)
		await rig.shot("release-"+tag)
		await rig.draw(26)
		await rig.shot("drop-"+tag)
		await rig.draw(71)
	rig.check(root.wrecked and root.scatter.finished and not game.sim.entities.has(id),"All trim settled on "+tag)
	var pin=root.get_meta(&"pinned_paint",{}).get(2)
	rig.check(pin and state.marks[2]==pin and state.local==Vector3(pin.x,pin.y,pin.z),"Final painted position carries to the wreck on "+tag)
	if not movie: await rig.shot("settled-"+tag)

func run(review):
	rig=review
	game=rig.game
	movie="--motion" in rig.args
	var original=game.cfg.duplicate()
	game.cfg.region=2
	game.cfg.weather=1
	game.cfg.light=1
	game.cfg.day_minutes=0
	await game._load_field(false,true)
	game.hidden=true
	lab=game.sim.sandbox
	game.action("lab_rate",1)
	await rig.draw(10)
	await rig.key(KEY_F)
	for scene in MODELS: await _subject(scene)
	rig.check(lab.shots==9 and lab.placed==3,"Three complete sets of surface edits")
	game.cfg=original
	await game._load_field(true)
	await rig.draw(5)
