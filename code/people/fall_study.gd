extends RefCounted
# [FICTIONAL] Review a fall from the precise stride selected on the circuit.
# R keeps the incoming pose and camera. M restores the normal section.
const Fall=preload("res://code/people/groundfall.gd")
const NAMES=["SLIP","FORWARD","SEATED","FOLD","KNEE","ROLL","SIDE","STRIDE"]
const RANGES=[5.27,1.19,1.91,2.31]
var state
var lens=0
var focus=Vector3.INF
var salt=0
var selected=0


func open(view,take=0):
	if not view.did_pose: view.update_view(.0)
	selected=maxi(0,view.member_index)
	view.model.isolate(selected)
	view.member_index=selected
	view.pack_mode=false
	view.gear_mode=false
	view.model.observation.clear()
	salt=view.actor.id*119+selected*7+view.faction*41
	view.theta=0.
	view.zoom=1.
	view.crop=Vector2.ZERO
	view.game.camera.elevation=.171
	_start(view,take)
	return self


func _start(view,take:int):
	if state:
		view.game.atmos.mix.stop_landings()
		state.rewind()
	var person=view.model.members[selected]
	state=Fall.new().begin(person,view.game.company.footing,view.actor.vel,
		Vector3.ZERO,salt+take*19,take,posmod(view.faction+selected,2))
	state.touch.connect(view.game.atmos.landing)
	view.game.camera.cut()
	view._reframe=true
	view.game.camera.follow_min=.596 if lens else .915
	focus=Vector3.INF
	_labels(view)


func _labels(view):
	view.fall_key.caption="Exit" if state.take==7 else "Next"
	view.fall_key.set_choice(true)
	view.brace_key.disabled=true
	view.member_key.caption="Play"
	view.stride_key.caption="Exit"
	view.stride_key.tooltip_text="Return to the section on its route."
	view.drill_key.set_choice(false)
	view.low_key.set_choice(false)
	view.stride_key.set_choice(false)
	view.portrait_key.caption="Out" if lens==1 else "Face"
	view.pack_key.caption="Out" if lens==2 else "Pack"
	view.gear_key.caption="Out" if lens==3 else "Kit"
	view.panel.fit_line(view.ratings,"FALL   %d / 8    %s    R REPLAY"%[state.take+1,NAMES[state.take]])
	view.panel.fit_line(view.pace_line,"D NEXT    M EXIT    SPACE HOLD    F3 CLEAN" if state.take<7 else "D EXIT    R REPLAY    SPACE HOLD    F3 CLEAN")


func step(view):
	if state.take==7: view._change()
	else: _start(view,state.take+1)


func replay(view):
	_start(view,state.take)


func angle(view,choice:int):
	lens=0 if choice==lens else choice
	view.gear_mode=lens==3
	view.pack_mode=lens==2
	view.theta=[.0,.416,PI,.23][lens]
	view.game.camera.elevation=[.171,.22,.24,.29][lens]
	view.zoom=1.
	view.crop=Vector2.ZERO
	view._reframe=true
	view.game.camera.follow_min=.596 if lens else .915
	view.game.camera.cut()
	focus=Vector3.INF
	_labels(view)


func frame(view,dt:float,wall:float):
	var game=view.game
	var camera=game.camera
	state.advance(dt)
	var person=state.actor
	var rig=state.support
	var aim=state.center()
	if lens==1:
		aim=person.eye_line()
	elif lens==2:
		aim=person.pack_focus()
	elif lens==3:
		var kit=state.gear
		aim=kit.body.point if kit.free else rig.frame[2]*kit.mount*kit.body.centre
	else:
		var core=aim.lerp(rig.frame[4].origin,.206)
		var feet=rig.frame[11].origin.lerp(rig.frame[18].origin,.5)
		aim=core.lerp(feet,.234)
		aim.y=maxf(aim.y,game.terrain.height(Vector2(aim.x,aim.z))+.241)
	if not focus.is_finite(): focus=aim
	else: focus=focus.lerp(aim,1.-exp(-dt*(34. if lens else 24.)))
	camera.range_m=maxf(camera.follow_min,view.zoom*RANGES[lens])
	camera.bearing=person.heading+1.917+view.theta
	var shadow=Vector3(sin(camera.bearing),.0,cos(camera.bearing))
	var right=Vector3(shadow.z,.0,-shadow.x)
	var up=Vector3.UP*cos(camera.elevation)-shadow*sin(camera.elevation)
	var mark=focus+right*view.crop.x+up*view.crop.y
	var motion=game.gfx.motion and view.playback>0
	if not view.clean: mark-=right*camera.next_range(wall,motion)*.105
	var target=Vector2(mark.x,mark.z)
	camera.frame_at(target,mark.y-game.terrain.height(target),false)
	camera.view(wall,false,motion,false,game.gfx.quality)
