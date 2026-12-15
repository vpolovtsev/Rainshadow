extends Node3D
# [FICTIONAL] Temporary job site. Only the building is a game entity.
const Props = preload("res://code/fieldwork.gd")
const Book = preload("res://code/book.gd")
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
		stock=_part("timber",Vector3(pickup,.977,wall-1.989))
		fitted=_part("timber",Vector3(delivery,.917,wall-1.989))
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
		if node==stock: y=terrain.height(origin+Vector2(pickup,wall-1.875).rotated(-angle))+.977
		if node==fitted: y=terrain.height(origin+Vector2(delivery,wall-1.875).rotated(-angle))+.917
		node.global_position.y=y

func advance(e,terrain,delta,clock,eye):
	if e.progress!=previous:
		for item in props: item.set_instance_shader_parameter("work",e.progress)
		previous=e.progress
	_grade(terrain)
	var distance = global_position.distance_to(eye)
	if hoist: hoist.advance(e.progress,clock,distance)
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
			var phase = fposmod(t,8.35)
			var outward = smoothstep(1.34,4.02,phase)
			var back = smoothstep(5.44,7.94,phase)
			station = Vector2(lerpf(pickup,delivery,outward-back),wall-2.486-.234*sin((outward-back)*PI))
			if phase>1.17 and phase<3.96: heading=-PI*.5
			elif phase>5.26 and phase<7.82: heading=PI*.5
			var lift = smoothstep(.39,.76,phase)*(1.-smoothstep(.78,1.22,phase))
			var lower = smoothstep(4.45,4.86,phase)*(1.-smoothstep(4.87,5.25,phase))
			actor.gear.lean=lift+lower
			actor.gear.station = stock if lift>lower else fitted
			actor.gear.handling=phase>=.77 and phase<4.865
			stock.visible=phase<.77 or phase>3.7
			fitted.visible=phase>=4.865 or phase<.46
			speed=1.83*(sin(outward*PI)+sin(back*PI))
		else:
			station = Vector2(delivery+.091,wall-1.24)
			heading = .041*sin(t*.91)
			actor.gear.station=bench
			actor.gear.lean=.39+.09*sin(t*5.41)
		var point = origin+station.rotated(-angle)
		actor.advance(point,angle+heading,speed,terrain,step_time,clock,distance)
	step_time=0.

