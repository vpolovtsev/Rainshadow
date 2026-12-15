extends Node3D
# [FICTIONAL] Temporary job site. Only the building is a game entity.
const Props = preload("res://code/fieldwork.gd")
const Book = preload("res://code/book.gd")
const Motion=preload("res://code/people/joinery.gd")
# [FICTIONAL] Both stations have 52 mm bearers. Keep the 65 mm
# plank seated on the mesh top at pickup and release.
const STOCK_Y=.9445+.052+.0325
const FITTED_Y=.884+.052+.0325
signal contact(point:Vector3,take:String,level:float)
var last_sound=-INF
var crew
var hoist
var props = []
var span:Vector2
var previous = -1.
var origin:Vector2
var angle:float
var wall:float
var cycle:float
var step_time = 0.
var pickup:float
var delivery:float
var stock
var fitted
var bench
var revision = -1

func _part(name:String,at:Vector3,turn=0.):
	var node = Props.attach(self,name,215.)
	node.position = at
	node.rotation.y = turn
	props.append(node)
	return node

func setup(people,e):
	angle = e.yaw
	origin = e.pos
	span = Book.BUILDINGS[e.kind].size
	wall = -span.y*.5
	cycle = fposmod(e.id*.901,TAU)
	var bays = 2 if e.kind in [1,2,3] else (1 if e.kind==4 else 0)
	if bays:
		for i in bays:
			var x = (i-(bays-1)*.5)*5.25
			var bay = _part("platform",Vector3(x,0.,wall-.29))
			if i==0 and bays==2: bay.scale.x=-1.
		if e.kind<=3:
			_part("platform",Vector3(-span.x*.5-.11,0.,.56),PI*.5)
			_part("platform",Vector3(span.x*.5+.11,0.,-.56),-PI*.5)
		pickup=-minf(span.x*.5-1.34,3.38)
		delivery=.27
		var stack = _part("pallet",Vector3(pickup-1.98,0.,wall-2.04),PI+.169)
		stack.scale = Vector3(.9,.9,.9)
		bench=_part("bench",Vector3(delivery,0.,wall-1.875))
		_part("rack",Vector3(pickup,0.,wall-1.875))
		stock=_part("timber",Vector3(pickup,STOCK_Y,wall-1.989))
		fitted=_part("timber",Vector3(delivery,FITTED_Y,wall-1.989))
	var size = 2 if bays else 1
	crew = people.spawn({id=e.id+1702,faction=e.faction,kind=0,design=-1 if bays else -2,yaw=e.yaw,count=size,spec={count=size}})
	add_child(crew)
	if bays==2:
		hoist=preload("res://code/hamlet/hoist.gd").new()
		add_child(hoist)
		hoist.setup(people,e,wall)

func _grade(terrain):
	var serial = terrain.earth_revision if "earth_revision" in terrain else 0
	if serial==revision: return
	revision=serial
	if hoist: hoist.grade(terrain)
	for node in props:
		var xz = Vector2(node.global_position.x,node.global_position.z)
		var y = terrain.height(xz)
		if node==stock: y=terrain.height(origin+Vector2(pickup,wall-1.875).rotated(-angle))+STOCK_Y
		if node==fitted: y=terrain.height(origin+Vector2(delivery,wall-1.875).rotated(-angle))+FITTED_Y
		node.global_position.y=y

# Contact is an edge crossing on the animation clock. There is no
# accumulated timer to catch up after a jump, a long pause or a seek.
func _contacts(time:float,dt:float,distance:float,was:float):
	var since=time-last_sound
	last_sound=time
	if not bench or distance>65. or dt<=.0 or since<=.0 or since>.254: return
	var phase=fposmod(time,Motion.CYCLE)
	var before=phase-since
	for j in Motion.STRIKES.size():
		if before<Motion.STRIKES[j] and phase>=Motion.STRIKES[j]:
			var head=Vector3(Motion.fixing(j/3),Motion.SURFACE+Motion.HEIGHTS[j%3],Motion.AXIS)
			contact.emit(bench.global_transform*head,"nail",[-10.6,-12.2,-11.5][j%3])
			break
	if before<Motion.PICKUP and phase>=Motion.PICKUP: contact.emit(stock.global_position,"plank",-20.7)
	if before<Motion.RELEASE and phase>=Motion.RELEASE: contact.emit(fitted.global_position,"plank",-11.9)
	if hoist and was>=.0 and was<hoist.SEATED and previous>=hoist.SEATED and previous-was<.088:
		contact.emit(hoist.bundle.global_position,"cradle",-10.2)

# [FICTIONAL] A short start, an even walk and a soft stop. Integrate
# the eased speed so the position and velocity cues agree during turns.
static func _walk(t:float,begin:float,end:float) -> Vector2:
	var p=clampf((t-begin)/(end-begin),.0,1.)
	var ramp=.167
	var edge=minf(p,1.-p)
	var x=minf(1.,edge/ramp)
	var d=ramp*x*x*x*(1.-.5*x)+maxf(.0,edge-ramp)
	var travel=d/(1.-ramp)
	return Vector2(travel if p<=.5 else 1.-travel,x*x*(3.-2.*x)/((end-begin)*(1.-ramp)))

func advance(e,terrain,delta,clock,eye):
	var was=previous
	if e.progress!=previous:
		for item in props: item.set_instance_shader_parameter("work",e.progress)
		previous=e.progress
	_grade(terrain)
	var distance = global_position.distance_to(eye)
	if hoist: hoist.advance(e.progress,clock,distance)
	_contacts(clock+cycle,delta,distance,was)
	var shown = distance<172.
	if shown!=crew.visible: crew.visible = shown
	if not shown: return
	step_time+=delta
	if distance>65. and step_time<.065 and not crew.members[0].waiting: return
	var t = clock+cycle
	for i in crew.members.size():
		var actor = crew.members[i]
		var station = Vector2.ZERO
		var heading = PI
		var speed = 0.
		if crew.members.size()==1:
			# Compact fieldworks have a single worker with a tool case.
			var travel = sin(t*1.16)
			var extent = minf(1.86,span.x*.257)
			station = Vector2(travel*extent-.21,wall-1.06)
			heading = -PI*.5 if cos(t*1.16)>0. else PI*.5
			speed = absf(cos(t*1.16))*extent*1.16
		elif i==0:
			# There is one board per trip. Hand off at the bottom of a lift,
			# with time to face each trestle before bending the knees.
			var job=actor.gear.job
			var phase=fposmod(t,job.CYCLE)
			var outward=_walk(phase,1.353,3.955)
			var back=_walk(phase,5.642,7.881)
			var path=outward.x-back.x
			# Keep the trailing hand clear while pivoting away from the bench.
			station = Vector2(lerpf(pickup,delivery,path),wall-2.584-.234*sin(path*PI))
			# Turn into the next path once the timber has cleared the rack.
			var depart=smoothstep(1.052,1.51,phase)*(1.-smoothstep(3.76,4.172,phase))
			var returning=smoothstep(5.439,5.806,phase)*(1.-smoothstep(7.445,7.967,phase))
			heading+=PI*.5*(depart-returning)
			var lift=smoothstep(.204,.723,phase)*(1.-smoothstep(.809,1.228,phase))
			var lower=smoothstep(4.304,4.809,phase)*(1.-smoothstep(4.953,5.421,phase))
			job.hands=smoothstep(.048,.449,phase)*(1.-smoothstep(5.185,5.553,phase))
			job.slide=1.-smoothstep(.438,.723,phase)+smoothstep(4.946,5.179,phase)
			actor.gear.lean=lift+lower
			actor.gear.station = stock if phase<2.55 else fitted
			actor.gear.handling=phase>=Motion.PICKUP and phase<Motion.RELEASE
			stock.visible=phase<Motion.PICKUP or phase>3.7
			fitted.visible=phase>=Motion.RELEASE or phase<.46
			speed=(delivery-pickup)*(outward.y+back.y)
		else:
			station=Vector2(delivery-.093,wall-1.298)
			heading=.026*sin(t*.89)
			var job=actor.gear.job
			job.pace(t)
			actor.gear.station=bench
			actor.gear.lean=.47-.109*job.weight+.042*job.rebound+.034*job.lead
		var point = origin+station.rotated(-angle)
		actor.advance(point,angle+heading,speed,terrain,step_time,clock,distance)
	step_time=0.

