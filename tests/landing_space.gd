extends "res://tests/groundfall.gd"
# [FICTIONAL] The same group falls with and without advance placement.
# Compare actual projected skeletons, independently of the forecast.
const Planner=preload("res://code/people/landing_space.gd")
const JOINTS=[0,1,2,4,5,6,13,10,17,11,18]
const REACH=[.18,.19,.205,.149,.193,.121,.121,.096,.096,.086,.086]
var planning=0
var tested=0
var assists=0
var max_shift=.0
var valid=true


func _distance(a,b):
	var bad=.0
	for i in JOINTS.size():
		var p=a.support.frame[JOINTS[i]].origin
		for j in JOINTS.size():
			var q=b.support.frame[JOINTS[j]].origin
			var overlap=REACH[i]+REACH[j]-p.distance_to(q)
			if overlap>.0: bad+=overlap*overlap
	return bad


func _batch(unit,n:int,choose:bool,deferred:bool):
	var model=art.spawn(unit)
	root.add_child(model)
	var angle=unit.yaw
	var direction=Vector3.ZERO if n%3==0 else Vector3.FORWARD.rotated(Vector3.UP,n*1.237)
	var falls=[]
	for actor in model.members:
		var origin=actor.offset.rotated(-angle)
		actor.advance(origin,angle,unit.vel.length(),self,.0,.0,2.)
		var fall=Fall.new().begin(actor,self,unit.vel,direction,n*553+actor.carriage*79+86)
		if choose:
			var before=fall.center()
			var mirror=fall.flipped
			var bearing=fall.bearing
			var started=Time.get_ticks_usec()
			Planner.plan(fall,falls)
			planning+=Time.get_ticks_usec()-started
			valid=valid and fall.center()==before and fall.time==.0
			if fall.flipped!=mirror or fall.bearing!=bearing or not fall.space.is_zero_approx(): assists+=1
			max_shift=maxf(max_shift,fall.space.length())
			tested+=1
		falls.append(fall)
		if deferred: fall.discover()
	if not deferred:
		for fall in falls: fall.advance(6.)
	var sum=.0
	var pairs=0
	for i in falls.size():
		var fall=falls[i]
		valid=valid and fall.finished and fall.gear.asleep() and gaps(fall)>-.045
		for j in i:
			var cost=_distance(fall,falls[j])
			sum+=cost
			if cost>.002: pairs+=1
	model.free()
	return Vector2(sum,pairs)


func _run():
	Book.configure()
	var game=Match.new()
	game.setup(CONFIG,true)
	var player=game.players[0]
	for deferred in [false,true]:
		var prior=Vector2.ZERO
		var now=Vector2.ZERO
		var amount=52 if deferred else 20
		for n in amount:
			player.faction=n%4
			var unit=game.create(player,0 if n%7 else 1,false,Vector2.ZERO,n*1.711)
			unit.vel=Vector2.UP.rotated(-unit.yaw)*(.0 if n%3==0 else 1.1+.71*(n%4))
			map=[0,1,3,4][(n/2)%4]
			prior+=_batch(unit,n,false,deferred)
			now+=_batch(unit,n,true,deferred)
		print("Discovery " if deferred else "Live ",amount," sections, proximity and pairs ",prior," -> ",now)
		expect(now.x<prior.x*.52 and now.y<prior.y*.66,"Heads, packs and clothing leave more space in the same sections")
	print(tested," people / ",assists," adjusted / peak lateral change ",max_shift," / microseconds per plan ",planning/maxi(tested,1))
	expect(valid and assists>0 and assists<tested and max_shift<.345,"No opening snap, unplanned motion or persistent loose prop")
	await process_frame
	print("END failures=",failures)
	quit(int(failures>0))
