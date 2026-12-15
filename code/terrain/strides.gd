extends RefCounted
# [FICTIONAL] One member on an isolated stretch of terrain for F4. The
# regular walking rig decides when and where each sole reaches the ground.
const Sole=preload("res://code/terrain/sole.gd")
const Weather=preload("res://code/atmos/weather.gd")
const Piles=preload("res://code/hamlet/rubble.gd")
const Splash=preload("res://code/atmos/spray.gd")
const HZ=60
const LABELS=["Walk","Jog"]
const ROLE=10
var t=0.
var step=0
var duration:float
var finished=false
var field
var actor
var model
var company
var walker
var climate:int
var center:Vector2
var axis:Vector2
var out:Vector2
var reach:float
var offset:float
var origin_time:float
var touched=0
var left=0
var right=0
var soles
var chips
var spray
var sound
var last=[0,0]
var path=[]
var support=Piles.new()

func point(d:float):
	return center+axis*d+out*(offset+.024*d*d)

func _orient(heading:Vector2):
	# Keep the sample out of paved courts when the patch offers another
	# side of the same rim. Prefer a gradual climb for the close camera.
	var best=-INF
	var selected=heading.normalized()
	for i in 10:
		var direction=heading.normalized().rotated(i*TAU/10.)
		axis=direction
		out=axis.orthogonal()
		var score=-i*.016
		var prev=field.height(point(-reach))
		for k in range(1,17):
			var p=point(lerpf(-reach,reach,k/16.))
			var h=field.height(p)
			score+=field.soft_ground(p)-maxf(0.,absf(h-prev)-.13)*6.1
			prev=h
		if score>best:
			best=score
			selected=direction
	axis=selected
	out=axis.orthogonal()

func arrange(terrain,subject,section,artist,p:Vector2,heading:Vector2,r:float,weather:int,pace:int,clock:float,cast:bool,crossing=false):
	field=terrain
	support.setup(field)
	company=artist
	actor=subject
	model=section
	center=p
	climate=weather
	origin_time=clock
	duration=7.5 if pace==0 else 5.
	reach=4.58 if pace==0 else 6.24
	offset=.0 if crossing else r*1.065+.12
	_orient(heading)
	actor.count=1
	walker=model.members[0]
	walker.offset=Vector2.ZERO
	walker.sync_performance(1.22)
	soles=Weather.Batch.new(field,192,BoxMesh.new(),Sole.material())
	if cast:
		spray=Splash.new()
		field.add_child(spray)
	_move(0.,0.)

func _move(at_time:float,dt:float):
	# Reach the walking pace over the first half-second. Use the exact
	# integral of the ramp to avoid a lurch between phases.
	var v=minf(at_time,duration)
	var pad=.56
	var speed=2.*reach/(duration-pad)
	var run=v-pad*.5
	if v<pad: run=.5*v*v/pad
	elif v>duration-pad: run=duration-pad-.5*(duration-v)*(duration-v)/pad
	var d=clampf(run*speed-reach,-reach,reach)
	var tangent=axis+.048*d*out
	var p=point(d)
	actor.yaw=atan2(-tangent.x,-tangent.y)
	actor.pos=p
	actor.vel=tangent*speed*minf(1.,minf(v,duration-v)/pad)
	actor.travel=run*speed
	model.position=Vector3(p.x,field.tread_height(p),p.y)
	model.rotation.y=actor.yaw
	company.pose(model,actor,support,dt,at_time,3.5)
	walker.wade(field.rain,origin_time+at_time)
	for k in 2:
		var leg=walker.left if k==0 else walker.right
		if chips: chips.crumbs.boot(chips,leg,walker.height_scale,origin_time+at_time)
		if leg.strikes==last[k]: continue
		last[k]=leg.strikes
		var point=Vector2(leg.contact.x,leg.contact.z)
		if field.rain: field.rain.touch(point,.72)
		if sound: sound.contact(leg.contact,field.road(point),leg.side<0.,field,climate)
		var footprint=Sole.new()
		var printed=footprint.plant_leg(field,leg,walker.height_scale,climate)
		if spray: spray.cast_step(field,footprint,origin_time+at_time)
		if not printed: continue
		footprint.project(soles,origin_time+at_time)
		path.append([at_time,footprint])
		if k==0: left+=1
		else: right+=1
		touched+=1
		field.ruts.publish()

# [FICTIONAL] Pausing before selecting a study jumps to its end. Advance
# this private clock along with the steps, including the interval spent
# beyond the bank. The final pose should retain damp hems, not new waves.
func settle():
	origin_time-=duration+.9
	var eye=Vector3(center.x,field.height(center)+2.,center.y)
	for k in roundi((duration+.9)*HZ):
		if field.rain: field.rain.advance(eye,1./HZ)
		advance(1./HZ)

func advance(dt:float):
	if finished or dt<=0.: return
	t=minf(t+dt,duration+.9)
	var target=floori(t*HZ+.000001)
	while step<target:
		step+=1
		_move(step/float(HZ),1./HZ)
	finished=step>=roundi((duration+.9)*HZ)
	if spray: spray.retire(origin_time+t)

func behind():
	# Linger on the freshest pair after the walker steps out of the shot.
	var actor_d=(walker.location-center).dot(axis)
	var lag=.22+1.16*smoothstep(duration-1.18,duration+.46,t)
	return point(clampf(actor_d-lag,-reach,reach))
