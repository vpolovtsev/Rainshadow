extends SceneTree
# [FICTIONAL] Exercise ordinary observation, direct orders and CPU choices
# without a viewport. Nothing in these tests can consult a render volume.
const Match=preload("res://code/match.gd")
const Book=preload("res://code/book.gd")
const Contact=preload("res://code/sim/encounters.gd")
const CONFIG={faction=0,region=0,weather=1,light=1,seed=17091,players=2,ffa=false}
var failures=0


func expect(ok,what):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",what)


func _meet(kind=0):
	var game=Match.new()
	game.setup(CONFIG)
	game.entities.clear()
	game._sites.clear()
	game.intel.reset()
	game.events.clear()
	for sector in game.sectors: sector.active=false
	var line=Vector2(-11.,39.)
	for i in 21:
		if game.ground.open(line) and game.ground.open(line+Vector2(11.,.0)) and game.ground.open(line+Vector2(5.,.0)): break
		line.y+=11.
	var a=game.create(game.players[0],kind,false,line,-PI*.5)
	var b=game.create(game.players[1],0,false,line+Vector2(23.,.0),PI*.5)
	for k in 11:
		game.tick+=6
		game.intel.refresh(game)
	game.events.clear()
	return [game,a,b]


func _time(game,frames:int):
	for i in frames:
		game.tick+=1
		game.smoke.advance(game)
		if game.tick%6==0: game.intel.refresh(game)


func _sight(kind):
	var items=_meet(kind)
	var game=items[0]
	var a=items[1]
	var b=items[2]
	var smoke=game.smoke
	var n=3 if kind==2 else 1
	var due=game.tick+roundi(30.*smoke.seconds(a))
	var had=game.players[0].credits
	expect(b.visible and (a.seen&2) and game.visible_at(b.pos),"Initial observation in both directions")
	expect(smoke.order(game,[a.id],false)=="" and smoke.charges.size()==n and smoke.banks.is_empty(),"Release has a physical flight")
	expect(not smoke.order(game,[a.id],false).is_empty() and smoke.charges.size()==n and a.canister_due==due,"A held click does not duplicate smoke")
	var when=smoke.charges.front().age
	game.step(.0)
	expect(when<.0 and smoke.charges.front().age==when and smoke.choice(game,[a.id]).ready==0,"A frozen tick preserves the fuse and reload")
	_time(game,9)
	expect(b.visible and not smoke.obscures(a.pos,b.pos),"A travelling canister is not cover")
	_time(game,87)
	expect(smoke.banks.size()==n and smoke.obscures(a.pos,b.pos) and smoke.obscures(b.pos,a.pos),"Opaque across the complete line at ground level")
	expect(not game.visible_at(b.pos) and not b.visible and not (a.seen&2) and not game.intel.hints.has(b.id),"No map contact, enemy identification or retained hint through smoke")
	var p=smoke.banks.back().center
	expect(not smoke.obscures(p,p+Vector2.RIGHT) and not smoke.obscures(a.pos+Vector2(.0,31.),b.pos+Vector2(.0,31.)),"Touching distance and a parallel clear view still work")
	var spot=game.create(game.players[0],0,false,b.pos+Vector2(7.,-1.),.0)
	_time(game,60)
	var hp=b.hp
	a.ready=0
	Contact.consider(game,a)
	expect(b.visible and b.hp==hp and not a.hold,"An observer can reacquire but the obscured shooter cannot select across the bank")
	var chosen=game.order([a.id],"engage",b.pos,b.id)
	# Even when the detached group is out of link range, allow the
	# order to reach it before checking whether it can fire.
	_time(game,maxi(0,a.delay-game.tick))
	Contact.consider(game,a)
	expect(not chosen and b.hp==hp and a.hold,"An explicit direct order also respects smoke")
	spot.ready=0
	Contact.consider(game,spot)
	expect(b.hp<hp,"The observer on the other side can still fire")
	game.entities.erase(spot.id)
	_time(game,roundi(Book.rules.smoke_time*30.))
	expect(smoke.charges.is_empty() and smoke.banks.is_empty() and b.visible and game.visible_at(b.pos),"After dispersal the ordinary contact clock returns")
	_time(game,due-game.tick-1)
	expect(smoke.remaining(a,game.tick)==1 and not smoke.choice(game,[a.id]).ready,"One tick left is still cooling")
	_time(game,1)
	expect(smoke.choice(game,[a.id]).ready and not smoke.order(game,[a.id],true) and a.order=="move" and a.dest.x<a.pos.x and game.players[0].credits==had,"A deliberate withdrawal moves away without buying another unit")
	game.setup(CONFIG,true)
	expect(smoke.charges.is_empty() and smoke.banks.is_empty(),"Restart clears the obstruction")


func _orders():
	var items=_meet()
	var game=items[0]
	var a=items[1]
	var b=items[2]
	var smoke=game.smoke
	var position=a.pos
	var extra=game.create(game.players[0],4,false,a.pos+Vector2(3.,9.),.0)
	expect(smoke.choice(game,[b.id,extra.id,41456]).total==0 and smoke.order(game,[b.id,extra.id],false)!="","No enemy, drone or missing formation can deploy")
	a.room=37
	expect(smoke.order(game,[a.id],false)!="","Enclosed units never throw from the roof")
	a.room=0
	game.order([a.id],"move",position-Vector2(20.,.0))
	expect(smoke.charges.is_empty(),"Routine movement costs no charge")
	a.last_hit={tick=game.tick}
	game.order([a.id],"move",position+Vector2(10.,.0))
	expect(smoke.charges.is_empty(),"Advancing under fire keeps smoke reserved")
	game.order([a.id],"move",position-Vector2(20.,.0))
	expect(smoke.charges.size()==1 and a.order=="move" and a.dest==position-Vector2(20.,.0),"A retreat under fire keeps the exact clicked destination")
	b.last_hit={tick=game.tick}
	b.hp=b.max_hp*.38
	game.Commanders._direct(game,game.players[1],[b],a)
	var end=b.dest
	game.Commanders._direct(game,game.players[1],[b],a)
	expect(smoke.charges.size()==2 and b.dest==end and end.x>b.pos.x and b.order=="move","CPU uses the same item and lets the withdrawal complete")
	var one=smoke.charges.front()
	a.hp=.0
	game.entities.erase(a.id)
	_time(game,118)
	expect(one in smoke.banks,"Smoke remains after the source is gone")


func _hidden():
	var items=_meet()
	var game=items[0]
	var observer=items[1]
	var enemy=items[2]
	observer.pos+=Vector2(-151.,37.)
	game.intel.refresh(game)
	game.smoke.deploy(game,enemy,Vector2.LEFT)
	var bank=game.smoke.charges.front()
	_time(game,93)
	expect(not bank.seen and not bank.launch and not bank.who,"A concealed use makes no launch cue or marker")
	observer.pos=enemy.pos-Vector2(25.,.0)
	_time(game,12)
	expect(bank.seen and not bank.launch and not bank.who and not enemy.visible,"The observer finds the cloud without identifying its owner")


func _brakes():
	var group=_meet(2)
	var game=group[0]
	var tank=group[1]
	var heading=Vector2.RIGHT
	var goal=tank.pos-heading*13.
	for j in 12:
		heading=Vector2.from_angle(TAU*j/12.)
		goal=tank.pos-heading*13.
		if game.ground.clear_path(tank.pos,goal,true): break
	tank.yaw=game.Motion.bearing(heading)
	tank.linked=true
	var start=tank.pos
	game.smoke.deploy(game,tank,heading)
	game.order([tank.id],"move",goal)
	for i in 30:
		game.tick+=1
		game.Motion.step(game,tank,1./30.)
	var old=tank.vel.length()
	expect(tank.get("backing",false) and tank.pos.distance_to(start)>.52 and tank.vel.dot(heading)<-.48 and
		heading.dot(game.Motion.forward(tank.yaw))>.95,"A short open retreat moves backward without pivoting")
	game.order([tank.id],"move",start+heading*4.)
	game.tick+=1
	game.Motion.step(game,tank,1./30.)
	expect(not tank.get("backing",false) and tank.vel.dot(heading)<.0 and tank.vel.length()<old,
		"A fresh order brakes before changing direction")
	for i in 30:
		game.tick+=1
		game.Motion.step(game,tank,1./30.)
	expect(tank.vel.dot(heading)>.0,"Tracks turn forward after braking")
	game.tick+=93
	game.order([tank.id],"move",goal)
	expect(not tank.get("backing",false),"A stale launch never changes the next normal movement")


func _initialize():
	Book.configure()
	_sight(0)
	_sight(2)
	_orders()
	_hidden()
	_brakes()
	print("END failures=",failures)
	quit(int(failures>0))
