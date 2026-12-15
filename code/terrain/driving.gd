extends RefCounted
# [FICTIONAL] One curving pass along the edge of a cut. The carriage uses
# the regular suspension and contact code. No deployment unit moves.
const Ruts=preload("res://code/terrain/ruts.gd")
const ROLES=[13,2]
const LABELS=["Wheels","Tracks"]
const DURATION=5.25
var state={}
var path=[]
var left=0.
var right=0.
var center:Vector2
var axis:Vector2
var out:Vector2
var offset:float
var reach:float
var span:float
var field
var actor
var model
var climate:int
var chips
var spray
var origin_time=0.
var finished=false
var touched=0
var front_wet=0
var rear_wet=0
var t=0.

func arrange(terrain,subject,vehicle,p:Vector2,heading:Vector2,r:float,weather:int,crossing=false):
	field=terrain
	model=vehicle
	actor=subject
	center=p
	axis=heading.normalized()
	out=axis.orthogonal()
	offset=r*.853
	# Cross a small pool with one side. A larger one can take both.
	if crossing: offset=-model.half_width*(1. if r<3. else (.63 if r<5. else .08))
	reach=maxf(5.82,1.39*r)
	span=reach*2.
	climate=weather
	_move(0.,0.)

func point(d:float):
	return center+axis*d+out*(offset+.028*d*d)

func _move(value:float,dt:float):
	var phase=clampf(value/DURATION,0.,1.)
	var d=span*(smoothstep(0.,1.,phase)-.5)
	var tangent=axis+.056*d*out
	var at=point(d)
	actor.pos=at
	actor.yaw=atan2(-tangent.x,-tangent.y)
	actor.vel=tangent*span*(6.*phase*(1.-phase)/DURATION)
	model.position=Vector3(at.x,field.height(at),at.y)
	model.rotation.y=actor.yaw
	model.place(actor,field,dt,4.)
	var strokes=Ruts.trace(field,model,state,climate,true,.18)
	model.gather(strokes,climate,field._region)
	for stroke in strokes:
		var on_dry=true
		if field.rain:
			var wet=field.rain.roll(model,stroke[2],actor.vel,spray,origin_time+t)
			if wet&field.Rain.FRONT: front_wet+=1
			if wet&field.Rain.REAR: rear_wet+=1
			on_dry=not (wet&(field.Rain.REAR|field.Rain.ABOVE))
		if on_dry:
			if chips: chips.crumbs.wheel(chips,stroke,model.imprint_width,origin_time+t)
			if spray: spray.cast_soil(field,stroke,state,actor.vel,climate,origin_time+t)
		path.append(stroke)
		var length=stroke[0].distance_to(stroke[1])
		if stroke[2]<0: left+=length
		else: right+=length
	touched=path.size()

func advance(dt:float,wait=false,settle_water=false):
	if finished or dt<=0.: return
	var end=minf(t+dt,DURATION+.7)
	# Small integration intervals avoid snapping the springs when a paused
	# selection jumps to the final pose or the frame rate varies.
	var n=maxi(1,ceili((end-t)*48.-.0000001))
	var step=(end-t)/n
	for i in n:
		t=end if i+1==n else t+step
		if settle_water and field.rain:
			field.rain.advance(Vector3(center.x,model.position.y+2.,center.y),step)
		_move(t,step)
	if wait or t>=DURATION+.7:
		field.ruts.publish()
	else: field.ruts.pump()
	finished=t>=DURATION+.7
	if spray: spray.retire(origin_time+t)

func behind():
	# Near the end let the lens linger on the print, after the rear axle
	# has left the frame. Freeze works throughout the move.
	return point(clampf((actor.pos-center).dot(axis)-model.back_station-1.54,-reach,0.))
