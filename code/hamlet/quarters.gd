extends Node3D
# [FICTIONAL] Only active or completed fortification jobs own visual elements.
const Delivery=preload("res://code/hamlet/delivery.gd")
const Props = preload("res://code/fieldwork.gd")
var signs = {}
var version = -1
var unseen = {}

func _place(room,terrain):
	var pieces = []
	var base = room.box.get_center()
	var span = room.span
	for side in [-1.,1.]:
		var length = minf(3.4,span.x*.38)
		var direction = room.yaw+.035*side
		var offset = Vector2(side*(length*.5+.89),-span.y*.5-.25)
		if room.facility in [2,3] or room.get("workshop",false):
			# Leave both motor bays and the flight deck apron unobstructed.
			length = 2.43
			direction = room.yaw-side*.94
			offset = Vector2(side*(span.x*.5-.43),-span.y*.5-1.08)
		var q = base+offset.rotated(-room.yaw)
		var node = Props.attach(self,"parapet",206.)
		node.position = Vector3(q.x,terrain.height(q),q.y)
		node.rotation.y = direction
		node.scale = Vector3(length/3.4,1.,1.)
		pieces.append(node)
		var flank = Props.attach(self,"parapet",166.)
		q = base+Vector2(side*(span.x*.5+.19),-span.y*.23).rotated(-room.yaw)
		flank.position = Vector3(q.x,terrain.height(q),q.y)
		flank.rotation.y = room.yaw-side*PI*.5
		flank.scale = Vector3(.813,.885,1.)
		pieces.append(flank)
	for piece in pieces: piece.set_instance_shader_parameter(&"handoff",-1.)
	signs[room.id] = {parts=pieces,stage=-1.,earth=-1,center=base,delivery=null}

func _grade(piece,terrain):
	var at = Vector2(piece.position.x,piece.position.z)
	var run = Vector2.from_angle(-piece.rotation.y)*piece.scale.x*1.34
	var first = terrain.height(at-run)
	var last = terrain.height(at+run)
	piece.position.y = minf(terrain.height(at),(first+last)*.5)-.035
	piece.rotation.z = clampf(atan2(last-first,run.length()*2.),-.38,.38)

func _withdraw(decor):
	if decor.delivery:
		for piece in decor.parts: piece.set_instance_shader_parameter(&"handoff",-1.)
		decor.delivery.hide()
		decor.delivery.queue_free()
		decor.delivery=null

func supply(room,people,terrain,house:int,members:int,dt:float,clock:float,eye:Vector3):
	var decor=signs[room.id]
	var gap=decor.center.distance_to(Vector2(eye.x,eye.z))
	var size=mini(2,members)
	if not people or size<=0 or room.progress>=1. or gap>156.:
		_withdraw(decor)
		return
	if decor.delivery and (decor.delivery.faction!=house or decor.delivery.crew.members.size()!=size):
		_withdraw(decor)
	if not decor.delivery:
		decor.delivery=Delivery.new()
		add_child(decor.delivery)
		decor.delivery.setup(people,room.id,house,size)
		for k in size: decor.parts[k*2].set_instance_shader_parameter(&"handoff",Props.HANDOFF[k])
	decor.delivery.pose(decor.parts,terrain,room.progress,dt,clock,gap)

func sync(sim,terrain,people=null,dt=0.,clock=0.,eye=Vector3.ZERO,frames=null):
	var projects = sim.quarters.projects
	var serial = terrain.earth_revision if "earth_revision" in terrain else 0
	if version!=sim.quarters.version:
		for key in signs.keys():
			if not projects.has(key):
				_withdraw(signs[key])
				unseen[key]=signs[key].center
		version = sim.quarters.version
	if not unseen.is_empty():
		for key in unseen.keys():
			if not sim.visible_at(unseen[key]): continue
			for piece in signs[key].parts: piece.queue_free()
			signs.erase(key)
			unseen.erase(key)
	for key in projects:
		var room = projects[key]
		var occupant = sim.entities.get(room.occupant)
		var observed = (occupant and occupant.visible) or sim.visible_at(room.box.get_center())
		if not observed:
			if signs.has(key): _withdraw(signs[key])
			continue
		show_work(room,terrain,serial)
		# The same people should not be both crossing the steps and carrying supplies.
		var frame=frames.get(room.occupant) if frames!=null else null
		var arriving=occupant and frame and frame.passage and frame.passage.passed<mini(2,occupant.count)
		if people and occupant and occupant.visible and room.working and not arriving:
			supply(room,people,terrain,occupant.faction,occupant.count,dt,clock,eye)
		else:
			_withdraw(signs[key])

func show_work(room,terrain,serial):
	if not signs.has(room.id): _place(room,terrain)
	var decor = signs[room.id]
	if decor.earth!=serial:
		for piece in decor.parts: _grade(piece,terrain)
		decor.earth=serial
	if decor.stage==room.progress: return
	for piece in decor.parts: piece.set_instance_shader_parameter("work",room.progress)
	decor.stage=room.progress
