extends RefCounted
# [FICTIONAL] A short-lived obstruction shared by the local player, the
# chart, direct combat and CPU controllers. The shader never changes play.
const Book=preload("res://code/book.gd")
const Motion=preload("res://code/sim/motion.gd")
const BREEZE=Vector2(1.,.32)
const CONTACT=2.25
const COAST=142
const REAR=.436
var charges=[]
var banks=[]
var serial=0
var swept=Rect2()


func reset():
	charges.clear()
	banks.clear()
	swept=Rect2()
	serial=0


static func equipped(unit):
	return unit and not unit.building and unit.kind in [0,1,2] and unit.hp>.0


static func available(unit):
	return equipped(unit) and (not unit.room or unit.dug_in) and not unit.entering


static func seconds(unit):
	return Book.rules.tank_smoke_cooldown if unit.kind==2 else Book.rules.foot_smoke_cooldown


static func remaining(unit,tick:int):
	return maxi(0,unit.get("canister_due",0)-tick)


static func choice(game,ids:Array):
	var offer={ready=0,total=0,wait=0,active=0,eligible=0,progress=.0}
	var soon=INF
	for id in ids:
		var unit=game.entities.get(id)
		if not equipped(unit) or unit.owner!=0: continue
		offer.total+=1
		if not available(unit): continue
		offer.eligible+=1
		var ticks=remaining(unit,game.tick)
		if ticks==0: offer.ready+=1
		elif ticks<soon:
			soon=ticks
			offer.wait=ceili(soon/30.)
			offer.progress=1.-soon/(30.*seconds(unit))
		if game.tick<unit.get("screen_until",0): offer.active+=1
	return offer


# [FICTIONAL] Test the portion of the sight line inside opaque banks.
# Small gaps between adjacent clouds are real. Contact at touching range
# remains possible and no screen grants a damage bonus to either side.
func obscures(a:Vector2,b:Vector2) -> bool:
	if banks.is_empty(): return false
	var line=b-a
	var d2=line.length_squared()
	if d2<=CONTACT*CONTACT: return false
	if not swept.intersects(Rect2(a,line).abs(),true): return false
	for bank in banks:
		var delta=bank.center-a
		var weight=clampf(delta.dot(line)/d2,.0,1.)
		if (delta-line*weight).length_squared()<bank.range2: return true
	return false


static func _nearest(game,unit):
	# A concealed attack never supplies a direction or a map location.
	var best=null
	var near=128.*128.
	var mask=1<<unit.team
	for other in game.intel.nearby(unit.pos,128.):
		if other.team==unit.team or not (other.seen&mask) or other.hp<=.0: continue
		if other.building and other.kind!=4: continue
		var d=unit.pos.distance_squared_to(other.pos)
		if d>=near or game.smoke.obscures(unit.pos,other.pos): continue
		best=other
		near=d
	return best


static func _heading(game,unit):
	if unit.order=="engage":
		var enemy=game.entities.get(unit.target)
		if enemy and (enemy.seen&(1<<unit.team)) and enemy.hp>.0:
			return unit.pos.direction_to(enemy.pos)
	var threat=_nearest(game,unit)
	if threat: return unit.pos.direction_to(threat.pos)
	return Motion.forward(unit.yaw)


static func _clear(game,unit,point:Vector2):
	# Use a short open path on the board. Avoid depositing the centre
	# inside a building or beyond the playable boundary.
	var bound=Vector2.ONE*(game.half-1.2)
	var end=point.clamp(-bound,bound)
	var last=unit.pos
	for i in range(1,8):
		var test=unit.pos.lerp(end,float(i)/7.)
		if not game.ground.open(test):
			if unit.dug_in and i<4: continue
			break
		last=test
	return last


func deploy(game,unit,face:Vector2):
	if not available(unit) or remaining(unit,game.tick)>0: return false
	if face.is_zero_approx(): face=Motion.forward(unit.yaw)
	var tank=unit.kind==2
	var radius=Book.rules.tank_smoke_radius if tank else Book.rules.foot_smoke_radius
	var width=clampf(radius*.96,2.97,8.23)
	var spread=face.orthogonal()*radius*.92
	var first=unit.pos+face*(width if tank else width*.71)
	var slot=0
	serial+=1
	for side in ([0.,-1.,1.] if tank else [.0]):
		var seed=hash([serial,slot,unit.id,game.cfg.seed,game.tick])
		var offset=Vector2.from_angle(seed*.179)*radius*.087
		var end=first+spread*side+offset
		if tank and side!=.0: end-=face*.91
		end=_clear(game,unit,end)
		var fuse=(.04+slot*.057 if tank else .462)
		var travel=(.475 if tank else .61)+absf(side)*.14+absf(sin(seed))*0.066
		var life=float(Book.rules.smoke_time)
		var heading=unit.pos.direction_to(end)
		var source=unit.visible or unit.team==0
		var item={key=serial*4+slot,seed=seed,armor=tank,side=side,start=game.tick,from=unit.pos,
			pos=end,face=heading if not heading.is_zero_approx() else face,slot=slot,age=-fuse-travel,
			fuse=fuse,travel=travel,life=life,radius=float(radius),center=end,range2=.0,opacity=.0,
			team=unit.team,seen=source,launch=source,who=unit.id if source else 0}
		charges.append(item)
		slot+=1
	unit.cast_yaw=Motion.bearing(face)
	unit.canister_started=game.tick
	unit.canister_due=game.tick+roundi(seconds(unit)*30.)
	unit.screen_until=game.tick+roundi(Book.rules.smoke_time*30.)
	return true


# A short clear retreat can use the tracks in reverse. A waypoint
# around an obstacle or a fresh order returns to ordinary navigation.
static func pulling_back(game,unit,goal:Vector2):
	if unit.kind!=2 or not unit.has("canister_started") or game.tick-unit.canister_started>75: return
	if unit.pos.distance_to(goal)>maxf(38.,Book.rules.fallback_distance+1.): return
	if Motion.forward(unit.yaw).dot(unit.pos.direction_to(goal))>-REAR: return
	if game.ground.clear_path(unit.pos,goal,true): unit.backing=true


# [FICTIONAL] Movement is a separate choice. A commander cannot force
# a friendly player's selection to disengage just by damaging it.
static func _fallback(game,unit,face:Vector2):
	var away=-face
	var home=unit.pos.direction_to(game.starts[unit.owner])
	if home.dot(away)>.12: away=away.lerp(home,.36).normalized()
	var bound=Vector2.ONE*(game.half-5.)
	var span=float(Book.rules.fallback_distance)
	# First try for open tracks. A slight change in direction is better
	# than slewing the entire hull around an obstacle under fire.
	var goal=Vector2.INF
	var best=-INF
	var forward=Motion.forward(unit.yaw)
	for size in [1.,.68,.39]:
		for turn in [.0,.397,-.397,.921,-.921,1.38,-1.38]:
			var p=(unit.pos+away.rotated(turn)*span*size).clamp(-bound,bound)
			if p.distance_squared_to(unit.pos)<16. or not game.ground.open(p,unit.kind==2): continue
			var course=unit.pos.direction_to(p)
			var rear=-course.dot(face)
			if rear<.05: continue
			var score=rear+course.dot(away)*.6+unit.pos.distance_to(p)/span
			if unit.kind==2 and course.dot(forward)<=-REAR: score+=1.6
			if score<=best: continue
			if not game.ground.clear_path(unit.pos,p,unit.kind==2): score-=6.
			if score>best:
				goal=p
				best=score
	if goal==Vector2.INF: return false
	if unit.room and not game.quarters.leave(game,unit): return false
	game.quarters.cancel(unit)
	Motion.assign(unit,"move",goal,0,game.tick)
	pulling_back(game,unit,goal)
	unit.falling_back=game.tick+COAST
	return true


func order(game,ids:Array,withdraw:bool):
	if not game._playing(): return "Command unavailable"
	var state=choice(game,ids)
	if not state.total: return "Select infantry or a tank"
	if not state.eligible: return "Leave the building or finish entering first"
	if not state.ready: return "Smoke ready in %d s"%state.wait
	var blocked=false
	for id in ids:
		var unit=game.entities.get(id)
		if not available(unit) or unit.owner!=0 or remaining(unit,game.tick)>0: continue
		var face=_heading(game,unit)
		if deploy(game,unit,face) and withdraw:
			if not _fallback(game,unit,face): blocked=true
	return "Smoke deployed   /   Exit blocked" if blocked else ""


# A deliberate move away while under fire can use a ready canister.
# Avoid spending multiple charges in an existing friendly screen.
func disengage(game,unit,goal:Vector2,cpu=false):
	if not available(unit) or remaining(unit,game.tick)>0 or not unit.has("last_hit"): return false
	if game.sandbox or game.tick-unit.last_hit.tick>108 or (cpu and unit.hp>unit.max_hp*.52): return false
	if not cpu and unit.pos.distance_squared_to(goal)<36.: return false
	for item in charges:
		if item.team==unit.team and item.pos.distance_squared_to(unit.pos)<49.: return false
	var enemy=_nearest(game,unit)
	if not enemy: return false
	var face=unit.pos.direction_to(enemy.pos)
	if not cpu and unit.pos.direction_to(goal).dot(face)>-.24: return false
	if not deploy(game,unit,face): return false
	if cpu: _fallback(game,unit,face)
	return true


func advance(game):
	banks.clear()
	swept=Rect2()
	for i in range(charges.size()-1,-1,-1):
		var item=charges[i]
		var age=(game.tick-item.start)/30.-item.fuse-item.travel
		item.age=age
		if age>=item.life:
			charges.remove_at(i)
			continue
		if age<.0: continue
		var opening=smoothstep(.0,1.87,age)
		var decay=1.-smoothstep(item.life*.698,item.life,age)
		item.opacity=smoothstep(.0,.98,age)*decay
		item.center=item.pos+BREEZE*(age*.13+smoothstep(1.,item.life,age)*.73)
		var extent=item.radius*(.133+.867*opening)*sqrt(decay)
		item.range2=extent*extent
		if item.opacity<.167: continue
		var rect=Rect2(item.center,Vector2.ZERO).grow(extent)
		swept=rect if banks.is_empty() else swept.merge(rect)
		banks.append(item)
	for item in charges:
		if item.seen or item.age<.0: continue
		# Reveal an existing cloud from its nearest edge. No launch or
		# formation is reconstructed from a late observation.
		if game.intel.sees_bank(item.center,sqrt(item.range2)): item.seen=true
