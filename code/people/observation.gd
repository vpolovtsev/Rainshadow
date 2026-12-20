extends RefCounted
# [FICTIONAL] A section can look towards a visible mark. The match resolves
# the click or order independently, even if no performer can face the camera.
var point=Vector3.INF
var remaining=.0
var pending=Callable()
var destination=Vector3.INF
var next=0
var flashes=0
var last=Vector3.INF
var index=-1
var pointing=false
var age=.0

func clear():
	remaining=.0
	point=Vector3.INF
	pending=Callable()
	destination=Vector3.INF
	pointing=false
	age=.0

func look(where:Vector3):
	# Give a held click priority over a wandering pointer.
	if pending.is_valid(): return
	remaining=.39
	point=where

func cue(where:Vector3,effect:Callable):
	remaining=2.86
	point=where
	destination=where
	pending=effect

func update(dt:float):
	if dt<=.0: return
	age+=dt
	remaining=maxf(.0,remaining-dt)
	if remaining<=.0: clear()
	pointing=remaining>.0

# Keep the presentation clear of a neighbour's silhouette. This only
# controls the upper body and effects. It never tests or awards damage.
func clear_view(group,who,at:Vector2):
	var gap=Vector2(point.x,point.z)-at
	if gap.length_squared()<2.25: return false
	var end=at+gap.limit_length(3.84)
	for other in group.members:
		if other==who or other.waiting or not other.visible: continue
		var near=Geometry2D.get_closest_point_to_segment(other.location,at,end)
		if near.distance_squared_to(other.location)<.418*.418: return false
	return true

func present(group,dt:float):
	if dt<=.0 or not pending.is_valid(): return
	var count=group.members.size()
	for k in count:
		var i=posmod(next+k,count)
		var actor=group.members[i]
		var p=actor.posture
		if not p or not actor.visible or not p.carry: continue
		if not p.focus.is_finite() or actor.waiting or actor.speed>.71: continue
		if p.caution<.975 or p.action<.99: continue
		if not clear_view(group,actor,actor.location): continue
		var transform=p.frame(actor)
		var position=transform*p.ENDS[actor.gear.costume]
		var axis=-transform.basis.x.normalized()
		var towards=position.direction_to(destination)
		# A visible streak must leave in the direction of the model.
		# On a wide turn, wait for the shoulder to catch up.
		if axis.dot(towards)<.9995: continue
		var effect=pending
		pending=Callable()
		last=position
		flashes+=1
		index=i
		next=i+1
		p.rebound=.0
		# Sample the socket on the exact displayed pose before the recoil.
		effect.call(position,axis,destination)
		return
