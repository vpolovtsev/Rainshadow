extends Node3D
# [FICTIONAL] Only the presentation owns the fallen performers. They
# consume no orders, occupancy slots, sight, income or collision checks.
const Fall=preload("res://code/people/groundfall.gd")
# Keep the closest uniforms in full detail. The budget limits skinning,
# never how long the cast remains on the map.
const NEAR_LIMIT=36
const Space=preload("res://code/people/landing_space.gd")
var moving=[]
var refresh=true
var levels={}
const Recovery=preload("res://code/people/recover.gd")
const Startle=preload("res://code/people/startle.gd")
signal contact(at:Vector3,cue:String,rate:float)
var entries=[]
var lens=Vector3.INF
var serial=0
var promised=[]
var ranks={}
var nearby=false
const DISCOVER_LIMIT=2


func _detail(entry,level:int):
	if entry.detail==level: return
	var person=entry.actor
	if level>=1:
		var faction=person.gear.costume
		if not levels.has(faction):
			levels[faction]=load("res://assets/units/people/repose%d.res"%faction)
		var crowd=levels[faction]
		person.body.mesh=crowd.get_meta(&"Walker")[level-1]
		if person.rucksack: person.rucksack.mesh=crowd.get_meta(person.rucksack.name)[level-1]
	else:
		person.body.mesh=entry.uniform
		if person.rucksack: person.rucksack.mesh=entry.pack
	entry.detail=level


func _by_distance(a,b):
	return a.range_sq<b.range_sq


func _ranges(eye:Vector3):
	lens=eye
	refresh=false
	var nearest=[]
	for entry in entries:
		var d=entry.center().distance_squared_to(eye)
		entry.range_sq=d
		var actor=entry.actor
		var shown=d<(408.*408. if actor.visible else 376.*376.)
		if actor.visible!=shown: actor.visible=shown
		entry.quiet=d>82.*82.
		if d<(56.*56. if entry.detail==0 else 48.*48.):
			nearest.append(entry)
		elif d<(132.*132. if entry.detail<=1 else 116.*116.): _detail(entry,1)
		else: _detail(entry,2)
	if nearest.size()>NEAR_LIMIT: nearest.sort_custom(_by_distance)
	for i in nearest.size(): _detail(nearest[i],0 if i<NEAR_LIMIT else 1)


func _nearest(group,live:int,at:Vector3,salt:int,doorway=null):
	var best=INF
	var found=-1
	for i in mini(live,group.members.size()):
		var member=group.members[i]
		if member.waiting or not member.is_visible_in_tree(): continue
		if doorway and (member.location-doorway.door).dot(doorway.outward)<-.06: continue
		# Sandbox supplies a picked point, including its world X and Z.
		# For an abstract match contact vary the individual by section.
		var score=float(posmod(i+salt,live))
		if at.is_finite():
			var origin:Vector3=member.global_position
			score=Vector2(at.x-origin.x,at.z-origin.z).length_squared()
		if score<best:
			best=score
			found=i
	return found


# The nearest displayed member can keep their feet when the health
# change leaves section strength intact. Others recoil from a nearby
# loss after the affected figures have left the active formation.
func struck(frame,record,clock:float):
	var drop=frame.wear_health-record.hp
	frame.wear_health=record.hp
	if drop<=.0 or not frame.active or (frame.room and not frame.sample.get("dug_in",false)) or frame.passage: return
	var group=frame.node
	if not group.is_visible_in_tree(): return
	var at=record.get("foot_contact",Vector3.INF)
	var salt=record.id*191+int(record.hp*7.)+serial
	var who=_nearest(group,frame.present,at,salt)
	if who<0: return
	var actor=group.members[who]
	var direction=record.get("foot_direction",Vector3.ZERO)
	if not direction.is_finite() or direction.length_squared()<.0001:
		direction=actor.global_position-at if at.is_finite() else Vector3.ZERO
	var force=clampf(.247+drop*5.31/record.max_hp,.29,1.)
	Recovery.react(actor,clock,direction,force,salt)


func reduce(frame,count:int,record,field,clock=.0):
	var before=frame.present
	frame.present=count
	if before<=count or not frame.active: return
	var doorway=frame.passage
	if frame.room and not frame.sample.get("dug_in",false) and not doorway: return
	var group=frame.node
	if not group.is_visible_in_tree(): return
	var contact_at=record.get("foot_contact",Vector3.INF)
	var direction=record.get("foot_direction",Vector3.ZERO)
	var retreat=Vector2.INF
	for live in range(before,count,-1):
		var salt=record.id*107+live*57+serial*13
		var pick=_nearest(group,live,contact_at,salt,doorway)
		if pick<0: break
		if doorway: doorway.withdraw(pick)
		var actor=group.members.pop_at(pick)
		# Remember which identities survived each observed loss. Hidden
		# hits use the trailing slots, but may be found out of time order.
		if live>1:
			var slots=PackedInt32Array()
			for j in live-1: slots.append(group.members[j].carriage)
			var unit=frame.sample.id
			if not ranks.has(unit): ranks[unit]={}
			ranks[unit][live-1]=slots
		# Transfer the actual skeleton with the displayed sub-frame pose,
		# including the gait, material overrides and all attachments.
		if not retreat.is_finite(): retreat=actor.location
		actor.reparent(self,true)
		actor.remove_meta(&"member")
		serial+=1
		salt+=actor.carriage*197
		var passage=group.crossing if frame.sample.get("dug_in",false) else null
		var surface=doorway.steps if doorway else field
		var injury=Fall.new().begin(actor,surface,frame.sample.vel,direction,salt,-1,-1,passage,doorway!=null)
		Space.plan(injury,entries)
		_keep(injury)
	if retreat.is_finite() and count>0:
		for other in group.members:
			if Startle.cue(other,retreat,clock,4.7,.723) and other.posture:
				other.posture.react_at=other.startle.start+.386/other.startle.rate
	# A held click may arrive again before the next presentation sample.
	frame.sample.count=count


func _keep(injury):
	var actor=injury.actor
	if not injury.quiet: injury.touch.connect(contact.emit)
	injury.uniform=actor.body.mesh
	if actor.rucksack: injury.pack=actor.rucksack.mesh
	entries.append(injury)
	if not injury.finished: moving.append(injury)
	refresh=true


# [FICTIONAL] Wait until a discovered patch actually comes within
# drawing range. A long flight over a battlefield need not instantiate
# an entire platoon in a single frame.
func reveal(record,source,field):
	promised.append({event=record,source=source,field=field,next=record.left})
	nearby=true


func _remember(piece,last:int):
	var e=piece.event.duplicate()
	e.spec=preload("res://code/book.gd").unit(e.design,e.faction)
	var slots=PackedInt32Array()
	var history=ranks.get(e.id,{})
	for k in range(e.count,e.spec.count):
		if history.has(k):
			slots=history[k]
			break
	var wanted=PackedInt32Array()
	for j in range(piece.next,last):
		wanted.append(slots[j] if not slots.is_empty() else j)
	var group=piece.source.spawn(e,wanted)
	piece.next=last
	add_child(group)
	var cut={inside=true,center=e.pos,yaw=e.yaw} if e.channel else null
	for performer in group.members:
		var slot=performer.carriage
		var point=performer.offset
		if cut: point=preload("res://code/terrain/trench.gd").station(slot,e.spec.count)
		var origin=e.pos+point.rotated(-e.yaw)
		performer.advance(origin,e.yaw,e.vel.length(),piece.field,.0,.0,1.)
		performer.reparent(self,true)
		performer.remove_meta(&"member")
		var salt=e.id*107+slot*197+83
		var injury=Fall.new().begin(performer,piece.field,e.vel,e.direction,salt,-1,-1,cut)
		Space.plan(injury,entries)
		injury.discover()
		_keep(injury)
	group.members.clear()
	group.free()


func _discover(eye:Vector3):
	var budget=DISCOVER_LIMIT
	nearby=false
	var p=Vector2(eye.x,eye.z)
	for i in range(promised.size()-1,-1,-1):
		var piece=promised[i]
		if p.distance_squared_to(piece.event.pos)>376.*376.: continue
		var count=mini(budget,piece.event.count-piece.next)
		_remember(piece,piece.next+count)
		if piece.next==piece.event.count: promised.remove_at(i)
		budget-=count
		if budget<=0:
			nearby=not promised.is_empty()
			break


func settle(point:Vector2,radius:float):
	var extent=(radius*1.54+4.5)*(radius*1.54+4.5)
	for entry in entries:
		var p=entry.center()
		if point.distance_squared_to(Vector2(p.x,p.z))<extent:
			if entry.finished: moving.append(entry)
			entry.settle()


func advance(dt:float,eye:Vector3):
	var moved=eye.distance_squared_to(lens)>1.44
	if not promised.is_empty() and (nearby or moved): _discover(eye)
	if refresh or moved: _ranges(eye)
	if dt<=.0: return
	# Sleep costs no pose steps. Only a nearby soil edit can wake a
	# resting performer, including when the camera is across the map.
	for i in range(moving.size()-1,-1,-1):
		var entry=moving[i]
		entry.advance(dt)
		if entry.finished:
			moving.remove_at(i)
			refresh=true
