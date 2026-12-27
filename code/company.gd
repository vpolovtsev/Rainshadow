extends Node3D
# [FICTIONAL] Poses, appearance, damage and motion use authored game behavior.

const Book = preload("res://code/book.gd")
const ALTITUDE = [0.,0.,0.,0.,34.,22.,5.5,82.,19.5,0.]
const INSPECT = [1.03,1.05,1.41,1.7,.17,.13,.14,.95,1.22,1.34]
const MAX_REMAINS = 34
signal wreck_ready(scatter)
signal flight_lost(arrival)
signal site_sound(point:Vector3,take:String,level:float)
var sandbox_paint=false
var sim
var hamlet
var terrain
var footing
var sources = []
var roots = {}
var frames = {}
var sites = {}
var remains = []
var fallen=preload("res://code/people/field_falls.gd").new()
var damage = preload("res://code/aftermath.gd").new()
var rigged = 0
const Passage=preload("res://code/hamlet/passage.gd")
const Construction = preload("res://code/hamlet/worksite.gd")
var inhabited=preload("res://code/hamlet/inhabited.gd").new()
var garrisons = preload("res://code/hamlet/quarters.gd").new()

func setup(game, buildings, field, artists):
	sim = game
	hamlet = buildings
	terrain = field
	footing = buildings.footing if buildings else field
	if buildings and not footing.field: footing.setup(field)
	sources = artists
	add_child(garrisons)
	add_child(fallen)
	snapshot()
	# [FICTIONAL] Starting sections assemble at the command post.
	for f in frames.values():
		if not f.sample.building and f.sample.design==0 and f.node.members.size()==5:
			f.node.muster=f.pos

func _exit_tree(): damage.close()

func _spawn(e):
	var grade = terrain.height(e.pos) if e.building else 0.
	var source = hamlet if e.building else sources[e.kind]
	var root = source.spawn(e)
	if e.building and e.kind==5: grade=root.cut_grade
	root.name = ("Site_" if e.building else "Group_") + str(e.id)
	roots[e.id] = root
	add_child(root)
	if not e.building and e.kind>=2:
		if sandbox_paint and not e.air: damage.prepare(root.body.mesh,e.design*10+e.faction)
		damage.apply(root,e)
	if e.building and e.kind<5: sites[e.id] = e.get("breached",e.box)
	frames[e.id] = {node=root,grade=grade,previous=e.pos,angle=e.yaw,pace=e.travel,sample=e.duplicate(),present=e.get("count",0),
		pos=e.pos,yaw=e.yaw,travel=e.travel,room=e.room,passage=null,room_view=null,prev_vel=e.vel,vel=e.vel,delta=0.,fresh=true,active=true,stale=false,
		strikes=e.get("strikes",0),wear_health=e.hp}
	return frames[e.id]

# [FICTIONAL] Pose a dust reaction on visible outdoor walkers only. A
# presentation event never issues orders, changes a route or moves a unit.
func startle(at:Vector2,clock:float,scale:float):
	var reach=13.45+minf(scale,6.)*1.71
	var power=clampf(.61+scale*.11,.0,1.)
	var gate=(reach+6.)*(reach+6.)
	for frame in frames.values():
		if not frame.active or (frame.room and not frame.sample.get("dug_in",false)) or frame.passage: continue
		if frame.sample.building or frame.sample.kind>=2: continue
		if frame.pos.distance_squared_to(at)>gate: continue
		for person in frame.node.members:
			if preload("res://code/people/startle.gd").cue(person,at,clock,reach,power):
				if person.posture and person.startle.strength>.32:
					# A separate, slower weight transfer follows the involuntary duck.
					person.posture.react_at=person.startle.start+.584/person.startle.rate

func settle(p:Vector2, radius:float):
	fallen.settle(p,radius)
	for root in remains:
		var at = Vector2(root.position.x,root.position.z)
		# A tail, blade or wing can settle some distance from the fuselage.
		if at.distance_to(p)>radius*1.54+8.:
			if not ("descent" in root and root.descent): continue
			root.descent.scatter.settle_near(footing,p,radius)
			if not root.descent.scatter.finished: root.descent.finished=false
			continue
		if root.has_method("rest_on"):
			root.rest_on(footing)
			continue
		var floor_y = footing.height(at)
		var spread = root.get_meta("spread")
		for axis in [Vector2.RIGHT,Vector2.DOWN]:
			for sign_value in [-1.,1.]:
				floor_y = maxf(floor_y,footing.height(at+axis.rotated(-root.rotation.y)*spread*sign_value)-.13)
		root.position.y = floor_y+root.get_meta("sink")

func refit_flights():
	for node in remains:
		if "descent" in node and node.descent: node.descent.settle(footing)


func _casualties(frame,count:int,event,clock=.0):
	# A paused spawn and impact can share a display tick. Place that
	# initial section once before taking members out of the formation.
	if frame.fresh and frame.active and (not frame.room or frame.sample.get("dug_in",false)) and not frame.passage:
		var point=frame.pos
		frame.node.position=Vector3(point.x,footing.height(point),point.y)
		frame.node.rotation.y=frame.yaw
		sources[frame.sample.kind].pose(frame.node,frame.sample,footing,.0,clock,1.)
		frame.fresh=false
	fallen.reduce(frame,count,event,footing,clock)


# A newly observed field loss is a presentation record, never a new
# formation, selectable actor, report, effect or live damage notification.
func discover(event):
	# A held Sandbox edit can have a fully posed section on its birth
	# tick. In that case the original skeleton still takes precedence.
	if event.get("immediate",false) and frames.has(event.id) and frames[event.id].active: return
	fallen.reveal(event,sources[event.kind],footing)


func lost(event,quiet=false,refit_next=false):
	if event.building:
		hamlet.ruin(event,null if quiet else roots.get(event.id))
		return
	if event.kind<2:
		if not quiet and frames.has(event.id): _casualties(frames[event.id],0,event)
		return
	var root = roots.get(event.id)
	var new_root=not root
	if not root:
		root = sources[event.kind].spawn(event)
		root.name = "Remains_"+str(event.id)
		add_child(root)
	root.visible = true
	var pos = event.pos
	var e = event
	root.set_meta("spread",.13 if e.air and e.kind<7 else 2.92)
	root.set_meta("sink",(.08 if e.kind<7 else .55) if e.air else -.065)
	if e.air and e.kind in [7,8]:
		var arc=e.get("drop")
		if e.has("landing"): arc=preload("res://code/sim/drop.gd").new().discovered(e,sim.half)
		if not arc:
			var stationary=e.duplicate()
			stationary.vel=Vector2.ZERO
			arc=preload("res://code/sim/drop.gd").new().launch(stationary,sim.half,.0)
		if new_root or quiet or not root.initialized:
			root.position=Vector3(pos.x,terrain.height(pos)+arc.height,pos.y)
			root.rotation=Vector3(.0,event.yaw,.0)
			root.body.transform=Transform3D.IDENTITY
		var plots=preload("res://code/flight/barriers.gd").new().gather(hamlet,arc.stop,sites,roots)
		var arrival=sources[e.kind].release(root,e,footing,damage,arc,quiet,false,plots)
		if not quiet: flight_lost.emit(arrival)
	else:
		root.position = Vector3(pos.x,footing.height(pos),pos.y)
		root.rotation = Vector3(.04+sin(event.id*3.18)*.12,event.yaw,.13*cos(event.id*2.6)) if e.air else Vector3(0.,event.yaw,0.)
		if not e.air and root.first: root.place({vel=Vector2.ZERO},footing,0.,4.)
		damage.wreck(root,e)
	root.process_mode = Node.PROCESS_MODE_DISABLED
	remains.push_back(root)
	if not refit_next or quiet: settle(pos,0.)
	if root.has_method("fall"):
		if quiet: root.fall(10.)
		elif root.scatter: wreck_ready.emit(root.scatter)
	if remains.size()>MAX_REMAINS: remains.pop_front().queue_free()
	roots.erase(event.id)
	frames.erase(event.id)

func refresh_damage(frame,e):
	if frame.strikes==e.get("strikes",0) and frame.wear_health==e.hp: return
	frame.strikes=e.get("strikes",0)
	frame.wear_health=e.hp
	damage.apply(frame.node,e)

func _vacate(frame):
	if frame.get("room_view"):
		frame.room_view.close()
		frame.room_view=null

func _release(frame):
	_vacate(frame)
	if frame.passage:
		frame.passage.stop()
		frame.passage=null

func _cross(frame,e):
	var next:int=e.room
	var prev:int=frame.room
	frame.room=next
	var old=frame.passage
	if old and prev>0 and not sim.quarters.rooms.has(prev) and is_instance_valid(old.site):
		# Remember the hinge pose until the matching damaged shell is drawn.
		old.site.set_meta(&"entry_snapshot",Passage.open_at(old.site))
	var carry=old.open if old and old.frame.id==(next if next else prev) else -1.
	_release(frame)
	if not hamlet or not frame.active or not e.visible or e.kind>=2: return
	# Indoor poses use their own reach targets. Leave the outside
	# reaction behind even when the room has lost its door.
	frame.node.observation.clear()
	frame.node.muster=Vector2.INF
	for person in frame.node.members:
		person.clear_startle()
		person.toss_age=-1.
		if person.posture: person.posture.reset(person)
	var id:int=next if next else prev
	var room=sim.quarters.rooms.get(id)
	if e.get("dug_in",false) or frame.sample.get("dug_in",false) or (room and room.facility==5):
		var entering=next!=0
		var pos=e.pos if entering else frame.pos
		var angle=e.yaw if entering else frame.yaw
		frame.node.crossing=preload("res://code/people/trench_walk.gd").new()
		frame.node.crossing.start(frame.node,pos,angle,e.door,entering,e.count)
		frame.node.alignment=angle
		frame.delta=.0
		frame.fresh=true
		return
	frame.node.crossing=null
	if not room or not Passage.aligned(room,e.door):
		if not next:
			for person in frame.node.members: person.waiting=true
		return
	var site=roots.get(id) if id>0 else hamlet.entrances.get(id)
	if not is_instance_valid(site) or not site.is_visible_in_tree(): return
	frame.passage=Passage.new()
	frame.passage.begin(room,frame.node,e,site,footing,next!=0,carry)
	frame.delta=0.
	frame.fresh=true

func snapshot(advance_endpoints=true,clock=.0):
	# Advance endpoints only on a simulation step. Art gets its own shallow
	# view so interpolated motion can never affect a later simulation tick.
	for id in frames.keys():
		if not sim.entities.has(id):
			_release(frames[id])
			roots[id].queue_free()
			roots.erase(id)
			frames.erase(id)
			sites.erase(id)
	for e in sim.entities.values():
		# [FICTIONAL] Load only the next aircraft while production runs.
		if e.building and not e.queue.is_empty():
			preload("res://code/flight/hangar.gd").prepare(Book.CHASSIS[e.queue[0]],e.faction)
		var frame = frames.get(e.id)
		if not e.visible:
			if frame != null:
				_release(frame)
				frame.room=e.room
				frame.present=e.get("count",0)
				frame.wear_health=e.hp
				frame.node.visible = false
				frame.active = false
				frame.fresh = true
				frame.delta = 0.
				sites.erase(e.id)
			continue
		if frame == null:
			_spawn(e)
			continue
		if frame.room!=e.room:
			_cross(frame,e)
			frame.active=false
		if not e.building and e.kind<2:
			if frame.present!=e.count:
				_casualties(frame,e.count,e,clock)
				frame.wear_health=e.hp
			elif e.hp!=frame.wear_health: fallen.struck(frame,e,clock)
		if not e.building and e.kind>=2: refresh_damage(frame,e)
		# A frozen placement or impact must not move unrelated actors
		# from the displayed pose to the next simulation endpoint.
		if advance_endpoints or not frame.active or frame.pos!=e.pos:
			var between=advance_endpoints and frame.active
			frame.previous = frame.pos if between else e.pos
			frame.angle = frame.yaw if between else e.yaw
			frame.pace = frame.travel if between else e.travel
			frame.prev_vel = frame.vel if between else e.vel
			frame.vel = e.vel
			frame.pos = e.pos
			frame.yaw = e.yaw
			frame.travel = e.travel
		frame.stale = true
		if e.building and e.kind<5: sites[e.id] = e.get("breached",e.box)
		frame.node.visible = true
		frame.active = true

func place(alpha:float):
	for frame in frames.values():
		if not frame.active: continue
		var e = frame.sample
		if frame.stale:
			e.merge(sim.entities[e.id],true)
			frame.stale = false
		var root = frame.node
		e.pos = frame.previous.lerp(frame.pos,alpha)
		e.yaw = lerp_angle(frame.angle,frame.yaw,alpha)
		e.travel = lerpf(frame.pace,frame.travel,alpha)
		e.vel = frame.prev_vel.lerp(frame.vel,alpha)
		var height = frame.grade if e.building else (terrain.height(e.pos) if e.air else footing.height(e.pos))+ALTITUDE[e.kind]
		root.position = Vector3(e.pos.x,height,e.pos.y)
		if e.building and e.kind==5: root.basis=root.cut_basis
		else: root.rotation.y = e.yaw

# [FICTIONAL] One real member can be seen beyond the near window while
# the rest of the section stays hidden. The two delivery roles are reserved
# as a pair while work is underway, even before their first bag arrives.
func _indoors(frame,e,dt:float,clock:float,distance:float):
	var view=frame.get("room_view")
	var room=sim.quarters.rooms.get(e.room)
	var index=2 if room and (room.working or garrisons.reserved(e.room)) else 0
	var use_room=hamlet and room and room.facility!=4 and room.occupant==e.id and index<e.count
	if use_room and distance>(inhabited.FAR if view else inhabited.NEAR): use_room=false
	var site
	if use_room:
		site=roots.get(e.room) if e.room>0 else hamlet.entrances.get(e.room)
		use_room=is_instance_valid(site) and site.is_visible_in_tree() and not site.is_queued_for_deletion()
	if view and (not use_room or view.site!=site or view.member!=frame.node.members[index]):
		_vacate(frame)
	if use_room and not frame.room_view:
		frame.room_view=inhabited.open(hamlet,site,frame.node.members[index])
	for child in frame.node.members:
		if frame.room_view and child==frame.room_view.member: continue
		child.visible=false
		child.waiting=true
	if frame.room_view: frame.room_view.pose(hamlet,minf(dt,.25),clock,distance)

func _pose(frame, dt:float, clock:float, distance:float):
	var e = frame.sample
	if frame.passage:
		var path=frame.passage
		if distance<154. and sim.quarters.rooms.has(path.frame.id):
			path.advance(frame.delta if dt>0. else 0.,clock,distance)
			if dt>0.: frame.delta=0.
			frame.fresh=false
			if not path.finished: return
		elif not e.room:
			for person in frame.node.members: person.waiting=true
		_release(frame)
	if e.room and not e.dug_in:
		_indoors(frame,e,frame.delta if dt>0. else 0.,clock,distance)
		frame.fresh=false
		frame.delta = 0.
		return
	if e.kind<2:
		e.toss_age=(sim.tick-e.canister_started)/30. if e.has("canister_started") else -1.
		e.line=Vector2.ZERO
		e.rim=.0
		var index=e.get("screen",-1)
		if index>=0 and not e.room and not e.entering and e.pos.distance_squared_to(e.dest)<1.66:
			var item=sim.ground.field.records[index]
			if item.active:
				e.rim=item.size.y
				e.line=e.dest.direction_to(item.spot)
				if item.kind or item.region==2:
					e.line=item.rear if e.line.dot(item.rear)>.0 else -item.rear
	if sim.sandbox and e.kind<2 and not e.room and dt>.0:
		# The laboratory skips encounters. Read the same shelter into
		# the presentation copy only, including cuts and missing bays.
		var ground=sim.ground
		e.cover=minf(.85 if ground.surface(e.pos)<1. else 1.,ground.protection(e.pos))
	sources[e.kind].pose(frame.node,e,footing,frame.delta if dt>0. else 0.,clock,distance)
	if dt>0.: frame.delta = 0.
	frame.fresh = false

# The camera follows a moving child (a person or suspended cabin), not
# yesterday's local offset transformed by the new parent pose.
func pose_subject(id:int, dt:float, clock:float, distance:float) -> int:
	var frame = frames.get(id)
	if not frame or not frame.active or frame.sample.building: return 0
	frame.delta += dt
	_pose(frame,dt,clock,distance)
	return id

func pose_site(root,e,dt:float,clock:float,lens:Vector3):
	hamlet.pose(root,e,dt)
	if e.progress<1.:
		if not root.worksite:
			var site = Construction.new()
			root.add_child(site)
			site.scale = Vector3.ONE/root.scale
			site.contact.connect(site_sound.emit)
			site.setup(sources[0],e)
			if root.preview: site.cycle=0.
			root.worksite = site
		root.worksite.advance(e,terrain,dt,clock,lens)
	elif root.worksite:
		root.worksite.queue_free()
		root.worksite = null

func _doorway(id:int):
	if id>0: return roots.get(id)
	return hamlet.entrances.get(id) if hamlet else null

func animate(camera,dt:float,clock:float,posed:int,trace=null):
	fallen.advance(dt,camera.global_position)
	for root in remains:
		if dt>0. and root.has_method("fall"): root.fall(dt)
		elif dt>0. and "descent" in root and root.descent: root.descent.advance(dt)
		if root.has_method("track_shadows") and root.belts:
			root.track_shadows(root.global_position.distance_squared_to(camera.global_position))
	garrisons.sync(sim,terrain,sources[0],dt,clock,camera.global_position,frames,_doorway)
	var lens = camera.global_position
	var axis = -camera.global_basis.z
	var cosine = cos(atan(tan(deg_to_rad(camera.fov*.5))*sqrt(1.+pow(camera.get_viewport().get_visible_rect().size.aspect(),2.))))
	rigged = 1 if posed else 0
	for frame in frames.values():
		if not frame.active: continue
		var root = frame.node
		var e = frame.sample
		if e.id == posed: continue
		if e.building:
			if trace: trace.section()
			pose_site(root,e,dt,clock,lens)
			if trace: trace.split(2)
			continue
		var ray = root.position - lens
		var distance = ray.length()
		frame.delta += dt
		if not frame.fresh and dt > 0.:
			if ray.dot(axis)+18. < distance*cosine and frame.delta<.24: continue
			if distance>275. and frame.delta<.048: continue
		if trace: trace.section()
		_pose(frame,dt,clock,distance)
		if trace: trace.split(0 if e.kind<2 else (3 if e.air else 1))
		rigged += 1

func subject(id:int,member_index:int) -> Vector3:
	var e = frames[id].sample
	var root = roots[id]
	if e.building or (e.room and not e.dug_in): return root.position+Vector3.UP*1.95
	if e.air:
		return root.get_child(0).global_position + (Vector3.UP*.48 if e.kind==8 else Vector3.ZERO)
	if e.kind < 2 and member_index>=0:
		# A loss can change child order. The follow camera stays with
		# the selected survivor and falls back to the section if lost.
		for person in root.members:
			if person.carriage==member_index and person.visible:
				return person.global_position + Vector3.UP*1.06
	return root.position+Vector3.UP*INSPECT[e.kind]
