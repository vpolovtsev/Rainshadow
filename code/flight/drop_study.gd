extends RefCounted
# [FICTIONAL] Keep the exact pose on the last live frame. A replay starts
# from that frame without asking a new aircraft to repeat its approach.
const Drop=preload("res://code/sim/drop.gd")
var start:Transform3D
var cabin:Transform3D
var phase:Vector2
var rate:Vector3
var spool:float
var lift:float
var turn:float
var tilt:Vector3
var demand:Vector4
var glance:float
var attitude:Vector3
var sweep:float
var main:Basis
var tail:Basis
var clock:float
var vary=0
var tripod=false
var piece=-1
var selected=-1
var order=[]
var field_pitch=.0
var lens=preload("res://code/flight/field_lens.gd").new()
var yaw:float
var first_yaw:float
var lift_mode=false
var saved_zoom=1.


func record(v):
	var air=v.model
	start=air.global_transform
	cabin=air.body.transform
	phase=air.phase
	spool=air.spool
	lift=air.lift
	tilt=air.tilt
	rate=air.rate
	turn=air.turn
	sweep=air.sweep
	if air.rotary:
		main=air.crown.basis
		tail=air.fin.basis
	else:
		demand=air.jet.demand
		glance=air.jet.focus
		attitude=air.attitude
	clock=v.stream
	first_yaw=v.actor.yaw
	lift_mode=v.lifting
	saved_zoom=v.zoom
	begin(v)


func again(v,variation=false):
	if piece>=0: v.game.camera.elevation=field_pitch
	order.clear()
	selected=-1
	if variation: vary+=1
	v.model.hide()
	v.model.queue_free()
	v.model=v.provider.spawn(v.actor)
	var air=v.model
	v.add_child(air)
	v.stream=clock
	air.global_transform=start
	air.body.transform=cabin
	air.phase=phase
	air.spool=spool
	air.lift=lift
	air.tilt=tilt
	air.rate=rate
	air.turn=turn
	air.sweep=sweep
	if air.rotary:
		air.crown.basis=main
		air.fin.basis=tail
	else:
		air.jet.clock=clock
		air.jet.move(demand,spool)
		air.jet.focus=glance
		air.attitude=attitude
	v.provider._board(air,v.actor,clock)
	v.game.atmos.present(v.stage,{v.actor.id:air})
	v.game.camera.cut()
	piece=-1
	begin(v)


func begin(v):
	var ground=v.game.terrain
	var level=maxf(.0,start.origin.y-ground.height(v.actor.pos))
	var drop=Drop.new().launch(v.actor,v.stage.half,level,vary)
	var plots=preload("res://code/flight/barriers.gd").new().gather(v.game.hamlet,drop.stop)
	var crash=v.provider.release(v.model,v.actor,ground,v.game.company.damage,drop,false,true,plots)
	v.game.atmos.watch_air(crash)
	frame(v)
	v._choices()
	controls(v)
	v.did_pose=true
	v._reframe=true


func controls(v):
	v.help.visible=false
	v.drill_key.visible=true
	v.drill_key.caption="Vary"
	v.drill_key.accessibility_name="Change the loss and replay"
	v.drill_key.tooltip_text="Repeat at this speed and height with a different loss of control."
	v.drill_key.set_choice(false)
	var actions=[v.windscreen_key,v.lamp_key,v.tyre_key,v.action_key]
	var labels=["Follow" if tripod else "Field","Replay","Part" if piece<0 else "Next","Reset"]
	var hints=["C","R","Y","D"]
	var tips=["Change between the field camera and the airframe.",
		"Repeat the loss from the same pose.",
		"Follow the next loose part. The last returns to the aircraft.",
		"Return to an intact aircraft."]
	for i in actions.size():
		var a=actions[i]
		a.visible=true
		a.caption=labels[i]
		a.accessibility_name=labels[i]
		a.tooltip_text=tips[i]
		a.hint=hints[i]
	var detail=""
	if piece>=0: detail="    PART %d"%[piece+1]
	v.panel.fit_line(v.pace_line,"IMPACT %02d    V  VARY    SPACE  HOLD%s"%[vary+1,detail])


func frame(v):
	yaw=lens.find(v,v.model.descent,first_yaw+2.431,tripod,selected)


func camera(v):
	if piece<0: tripod=not tripod
	else: v.game.camera.elevation=field_pitch
	piece=-1
	selected=-1
	order.clear()
	frame(v)
	controls(v)
	v._reframe=true
	v.game.camera.cut()


func next(v):
	var loss=v.model.descent
	var count=loss.scatter.parts.size()
	if count==0: return
	if piece<0:
		field_pitch=v.game.camera.elevation
		order.clear()
	for i in count:
		if i not in order: order.append(i)
	# Start with the least obstructed part. Keep the same numbering as
	# more parts come to rest, even if the user picked one in mid-flight.
	if piece<0 and loss.finished:
		order.sort_custom(func(a,b):
			return loss.scatter.parts[a].body.point.distance_squared_to(loss.body.point)>loss.scatter.parts[b].body.point.distance_squared_to(loss.body.point))
	piece+=1
	if piece>=count:
		piece=-1
		selected=-1
		v.game.camera.elevation=field_pitch
	else:
		selected=order[piece]
		v.game.camera.elevation=clampf(field_pitch,.317,.616)
	tripod=false
	frame(v)
	controls(v)
	v._reframe=true
	v.game.camera.cut()


func view(v):
	var loss=v.model.descent
	var cam=v.game.camera
	var target=v.model.global_position
	var aim=target
	var angle=yaw+v.theta
	var right=Vector3(sin(angle),.0,cos(angle))
	var eye=Vector3.ZERO
	var width=21.66
	if tripod:
		var p=loss.drop.stop+Vector2(right.x,right.z)*31.729
		eye=Vector3(p.x,v.game.terrain.height(p)+maxf(.58,2.379+11.63*cam.elevation),p.y)
		width+=minf(29.,maxf(.0,(eye.distance_to(aim)-31.)*.314))
	else:
		var reach=35.18
		if selected>=0 and selected<loss.scatter.parts.size():
			var debris=loss.scatter.parts[selected]
			aim=debris.body.point
			width=maxf(2.67,debris.body.distance*2.93)
			reach=width*1.281
		var el=cam.elevation
		eye=aim+(right*cos(el)+Vector3.UP*sin(el))*reach
		eye.y=maxf(eye.y,v.game.terrain.height(Vector2(eye.x,eye.z))+.39)
	if not v.clean:
		var shift=eye.direction_to(aim).cross(Vector3.UP).normalized()*width*v.zoom*.101
		aim-=shift
		if not tripod: eye-=shift
	cam.mounted(Transform3D.IDENTITY,eye,aim,width*v.zoom,.982)
