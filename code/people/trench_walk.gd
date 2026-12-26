extends RefCounted
# [FICTIONAL] Follow the ground through an open end. Assign the deepest
# vacant station first, keep each survivor's actual slot after a loss,
# and let the same joint animation and foot contacts walk both ways.
const Cut=preload("res://code/terrain/trench.gd")
var center:Vector2
var yaw:float
var side:float
var inside:bool
var posts={}
var queue=[]
var released={}
var entered={}
var staging={}
var ramp_reached={}


func start(group,at:Vector2,angle:float,door:Vector2,arrive:bool,count:int):
	center=at
	yaw=angle
	inside=arrive
	side=-1. if (door-center).rotated(yaw).x<.0 else 1.
	var stations=[]
	var n=mini(count,group.members.size())
	for i in n:
		var actor=group.members[i]
		queue.append(actor)
		stations.append(Cut.station(i,n))
	var gate=world(Vector2(side*5.07,Cut.bend(side*5.07)))
	queue.sort_custom(func(a,b): return a.location.distance_squared_to(gate)<b.location.distance_squared_to(gate))
	stations.sort_custom(func(a,b): return a.x*side<b.x*side)
	for i in n:
		var actor=queue[i]
		posts[actor.carriage]=stations[i]
		if actor.waiting: entered[actor.carriage]=true


func world(p:Vector2):
	return center+p.rotated(-yaw)


func update(group):
	for i in range(queue.size()-1,-1,-1):
		var a=queue[i]
		if not is_instance_valid(a) or a not in group.members or a.waiting or entered.has(a.carriage):
			queue.remove_at(i)
	staging.clear()
	for i in queue.size():
		var a=queue[i]
		if released.has(a.carriage): continue
		if i:
			var prev=queue[i-1]
			var local=(prev.location-center).rotated(yaw)
			if inside:
				if local.x*side>4.14 or absf(local.y)>.72:
					# Close the queue as the lead soldier moves down the
					# ramp. No waiting for the entire file to come to rest.
					for j in range(i,queue.size()):
						var stop=5.118+(j-i)*1.012+maxf(.0,local.x*side-4.14)
						var soldier=queue[j]
						if (soldier.location-center).rotated(yaw).x*side>stop+.15:
							staging[soldier.carriage]=world(Vector2(stop*side,Cut.bend(stop*side)))
					break
			elif local.x*side-(a.location-center).rotated(yaw).x*side<1.092: break
		released[a.carriage]=true
	return not inside and queue.is_empty()


func aim(actor,normal:Vector2):
	var key=actor.carriage
	if actor.waiting or entered.has(key) or not posts.has(key):
		return world(posts[key]) if inside and posts.has(key) else normal
	if not released.has(key): return staging.get(key,actor.location)
	var q=(actor.location-center).rotated(yaw)
	var x=q.x*side
	var where=posts[key] if inside else Vector2(side*5.341,.0)
	var depart=where.x*side
	if (inside and x<depart+.34 and ramp_reached.has(key)) or (not inside and x>depart-.136):
		entered[key]=true
		return world(where) if inside else normal
	var ramp=Vector2(side*5.083,Cut.bend(side*5.083))
	if inside and not ramp_reached.has(key):
		if q.distance_squared_to(ramp)>.237:
			return world(ramp)
		ramp_reached[key]=true
	# A short look-ahead follows the two offsets in the path.
	var lead=move_toward(x,depart,1.069)*side
	var z=Cut.bend(lead)
	if inside: z=lerpf(where.y,z,smoothstep(.0,1.482,absf(lead-where.x)))
	return world(Vector2(lead,z))


func active(actor):
	return (released.has(actor.carriage) or staging.has(actor.carriage)) and not entered.has(actor.carriage)
