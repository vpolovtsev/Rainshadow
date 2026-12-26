extends RefCounted
# [FICTIONAL] One continuous walk through a hinged opening, rolling shutter
# or recessed porch. The match keeps ownership of orders, costs and cover.
# Only visible members are posed and the original rig carries its own load.
const OUTSIDE=1.38
const WAIT=.51
const SHUT=.64
const SPACING=.421
var frame
var unit
var node
var site
var floor
var steps
var door:Vector2
var outward:Vector2
var right:Vector2
var heading:float
var inside:float
var landing:float
var level:float
var traveling_in=false
var elapsed=0.
var closing=-1.
var finished=false
var open=0.
var previous_open=.0
var openings={}
var passed=0
var line=[]
var wide=false
var gate_depth=OUTSIDE
var from_wall=false
var admit_at=.12
var expiry=9.

static func aligned(room,p:Vector2):
	var d=p-room.threshold
	return d.dot(room.front)>1. and absf(d.cross(room.front))<3.4

func begin(room,section,actor,building,support,enter:bool,carry=-1.,apron=.0):
	frame=room
	unit=actor
	node=section
	site=building
	# Overlapping appointments can share the front. The last motion to
	# finish closes it, even when a replacement has already arrived.
	if not site.has_meta(&"entry_motions"): site.set_meta(&"entry_motions",{})
	openings=site.get_meta(&"entry_motions")
	previous_open=maxf(0.,carry)
	floor=support
	door=room.threshold
	outward=room.front
	right=Vector2(-outward.y,outward.x)
	wide=room.bay or room.facility==4
	heading=room.yaw+(PI if enter else .0)
	inside=1.41 if room.bay else (1.39 if room.facility==4 else 1.27)
	level=building.global_position.y
	landing=level+(.18 if room.facility==4 else (.29 if room.bay else .314))
	steps=Steps.new(self)
	traveling_in=enter
	if not enter: node.alignment=room.yaw
	var start:Vector2=actor.door
	# The return from the end of a parapet must clear the entire front
	# before approaching the doorway. Other passages retain their steps.
	from_wall=apron>OUTSIDE and enter
	gate_depth=apron if from_wall else OUTSIDE
	var gate=door+outward*gate_depth
	var first_out=WAIT
	for k in node.members.size():
		var person=node.members[k]
		var visible=k<unit.count
		if not visible:
			person.hide()
			continue
		var source=start+person.offset.rotated(-heading)
		var active=not person.waiting and person.visible
		if carry>=0. and enter and not active:
			# Still inside when a leave order was cancelled.
			passed+=1
			continue
		if (enter or carry>=0.) and active: source=person.location
		var ahead=(source-door).dot(outward)
		var short_path=enter and carry>=0. and ahead<OUTSIDE
		var route=maxf(.08,ahead) if short_path else source.distance_to(gate)+gate_depth
		var corner=source
		if from_wall and room.bay:
			# Reach the clear side of an angled wall before crossing the
			# apron. A straight line from the end bag cuts its neighbour.
			var extend=maxf(.0,gate_depth-ahead)
			corner+=outward*extend+right*signf((gate-source).dot(right))*.43*extend
			route=source.distance_to(corner)+corner.distance_to(gate)+gate_depth
		var drift=-.051+sin(3.4*k+unit.id*.471)*(.125 if wide else .032)
		var turn_back=not enter and carry>=0. and active
		line.append({person=person,k=k,source=source,corner=corner,across=drift,route=route,done=false,
			started=turn_back,turn_back=turn_back,short_path=short_path,ahead=ahead})
		if turn_back:
			# Make room to turn under the lintel before the people already
			# inside start to emerge behind those still on the steps.
			if ahead<.93: first_out=maxf(first_out,.99-maxf(.0,ahead)*.36)
		elif not enter:
			person.visible=false
			person.waiting=true
	if enter:
		line.sort_custom(func(a,b): return a.route<b.route if a.route!=b.route else a.k<b.k)
	var previous=0.
	for i in line.size():
		var item=line[i]
		if enter:
			item.time=maxf(.69+item.route/2.89,previous+SPACING)
			if from_wall:
				item.time=.16+item.route/1.86
				item.delay=maxf(.0,previous+.937-item.time)
				if i==0: admit_at=maxf(.0,item.time-1.37)
				expiry=maxf(expiry,item.time+item.delay+3.)
		elif item.turn_back:
			item.time=.0
		else:
			item.time=first_out
			first_out+=SPACING
		previous=item.time+item.get("delay",.0)
	_set_open(previous_open)

static func open_at(building) -> float:
	if not is_instance_valid(building) or not building.has_meta(&"entry_motions"): return .0
	var amounts=building.get_meta(&"entry_motions")
	var value=.0
	for key in amounts: value=maxf(value,amounts[key])
	return value

func _set_open(value:float):
	open=clampf(value,0.,1.)
	if is_instance_valid(site) and not site.is_queued_for_deletion():
		openings[get_instance_id()]=open
		site.set_instance_shader_parameter(&"entry",open_at(site))

func stop():
	if finished: return
	_set_open(.0)
	openings.erase(get_instance_id())
	if openings.is_empty() and is_instance_valid(site) and site.has_meta(&"entry_motions"):
		site.remove_meta(&"entry_motions")
	finished=true

# [FICTIONAL] The detached floor sample keeps no section, order, door
# animation or building controller alive after the passage closes.
class Steps:
	var floor
	var site
	var door:Vector2
	var outward:Vector2
	var right:Vector2
	var level:float
	var landing:float
	var wide:bool
	var facility:int

	func _init(track):
		floor=track.floor
		site=track.site
		door=track.door
		outward=track.outward
		right=track.right
		level=track.level
		landing=track.landing
		wide=track.wide
		facility=track.frame.facility

	func height(point:Vector2):
		# Same level as the authored steps, with a short ramp between risers.
		var d=point-door
		var ahead=d.dot(outward)
		var edge=1.48 if not wide else 1.85
		var blend=1.-smoothstep(edge-.54,edge,absf(d.dot(right)))
		var ground=floor.height(point)
		if not is_instance_valid(site) or site.is_queued_for_deletion(): return ground
		if wide:
			var pad=landing-(.12 if facility!=4 else .05)*smoothstep(.33,.74,ahead)
			return lerpf(ground,pad,blend*(1.-smoothstep(.744,1.11,ahead)))
		# The outer walk, drain and stepped porch are built by compound.py.
		# Civilian houses have the two risers and a sill without the drain.
		var support=ground
		if facility in [0,1]:
			var grate=.032*(1.-smoothstep(.056,.114,absf(ahead-1.162)))
			support=lerpf(ground,level+.047+grate,1.-smoothstep(1.62,1.81,ahead))
		support=lerpf(support,level+.145,1.-smoothstep(.807,.977,ahead))
		support=lerpf(support,level+.27,1.-smoothstep(.528,.702,ahead))
		support=lerpf(support,level+.354,1.-smoothstep(.258,.426,ahead))
		support=lerpf(level+.29,support,smoothstep(-.237,-.084,ahead))
		return lerpf(ground,support,blend)


func height(point:Vector2):
	return steps.height(point)


# Preserve the remaining people's slots in the staggered queue. A person
# who has fallen must never be moved or hidden by the next doorway tick.
func withdraw(index:int):
	for i in range(line.size()-1,-1,-1):
		var item=line[i]
		if item.k==index: line.remove_at(i)
		elif item.k>index: item.k-=1

func _into(item):
	# Parallel approaches converge on the path through the middle of the
	# doorway. Stagger the arrivals by distance, with room for each pack.
	if item.short_path:
		return door+outward*maxf(-inside-.34,item.ahead-elapsed*2.56)+right*item.across
	var rate=item.route/item.time
	var remain=item.route-rate*maxf(.0,elapsed-item.get("delay",.0))
	var gate=door+outward*gate_depth+right*item.across
	if remain>gate_depth:
		var elbow=item.source.distance_to(item.corner)
		var travel=item.route-remain
		if travel<elbow: return item.source.move_toward(item.corner,travel)
		var progress=clampf((travel-elbow)/maxf(.001,item.route-gate_depth-elbow),0.,1.)
		return item.corner.lerp(gate,progress)
	return door+outward*maxf(-inside-.34,remain)+right*item.across

func _formation(item):
	# A follow-up move can take the simulation centre around a corner
	# while the last member is still in the doorway. Clear the porch first.
	var target=unit.pos+item.person.offset.rotated(-frame.yaw)
	var ahead=(target-door).dot(outward)
	if ahead<OUTSIDE+.62:
		target=door+outward*(OUTSIDE+.62)+right*clampf((target-door).dot(right),-1.5,1.5)
	return target

func _outside(item):
	var depth=(elapsed-item.time)*2.59-inside
	if item.turn_back:
		if item.ahead>=OUTSIDE: return item.source.move_toward(_formation(item),elapsed*2.59)
		depth=item.ahead+elapsed*2.59
	if depth<=OUTSIDE: return door+outward*depth+right*item.across
	var start=door+outward*OUTSIDE+right*item.across
	return start.move_toward(_formation(item),depth-OUTSIDE)

func advance(dt:float,clock:float,distance:float):
	if finished or not is_instance_valid(site) or site.is_queued_for_deletion():
		stop()
		return
	elapsed+=dt
	var through=true
	var all_done=true
	for item in line:
		var person=item.person
		if item.k>=unit.count:
			person.hide()
			person.waiting=true
			item.done=true
			continue
		if item.done and traveling_in: continue
		if not traveling_in and elapsed<item.time:
			through=false
			all_done=false
			continue
		var goal:Vector2=_into(item) if traveling_in else _outside(item)
		if not item.started:
			item.started=true
			person.show()
			if person.waiting: person.advance(goal,heading,2.25,self,0.,clock,distance)
		var pace=2.61 if traveling_in else minf(2.57,goal.distance_to(person.location)*9.7)
		person.advance(goal,heading,pace,self,dt,clock,distance)
		if dt==0.: person.anchor()
		var depth=(person.location-door).dot(outward)
		if traveling_in:
			if depth<=-inside:
				person.visible=false
				person.waiting=true
				passed+=1
				item.done=true
			else:
				through=false
		else:
			if depth<.81: through=false
			if not item.done and depth>OUTSIDE+.21:
				item.done=true
				passed+=1
			# Finish fanning out under the same distance controller. Passing
			# straight to a distant idle formation causes a brief sprint.
			var target=_formation(item)
			if unit.vel.length_squared()<.01 and person.location.distance_to(target)>.2:
				all_done=false
		all_done=all_done and item.done
	if through and closing<0.: closing=elapsed
	var progress=elapsed if not traveling_in else elapsed-admit_at
	var remaining=(1.-smoothstep(0.,SHUT,elapsed-closing)) if closing>=0. else 1.
	_set_open(lerpf(previous_open,1.,smoothstep(0.,.61,progress))*remaining)
	if (all_done and closing>=0. and elapsed>=closing+SHUT) or elapsed>expiry:
		stop()
