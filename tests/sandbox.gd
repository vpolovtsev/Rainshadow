extends SceneTree
# [FICTIONAL] Sandbox isolation, placement and destructive edit regressions.
const Match=preload("res://code/match.gd")
const Book=preload("res://code/book.gd")
const START={faction=2,players=4,ffa=false,region=0,weather=1,seed=17091,light=1,day_minutes=48}
var failures=0

func check(passed,label):
	if not passed:
		failures+=1
		print("FAIL ",label)
	else:
		print("PASS ",label)

func _initialize():
	var game=Match.new()
	game.setup(START,true)
	var lab=game.sandbox
	var local=game.players[0]
	var cash=local.credits
	check(lab.stopwatch(0)=="00:00.000" and lab.stopwatch(1)=="00:00.033" and
			lab.stopwatch(29)=="00:00.967" and lab.stopwatch(1800)=="01:00.000" and
			lab.stopwatch(108001)=="60:00.033","frame readout remains accurate through the hour")
	for i in 11: lab.step_once()
	var consumed=0
	while lab.consume_step(): consumed+=1
	check(lab.frozen and consumed==11 and not lab.queued,"rapid steps each produce a frame exactly once")
	lab.step_once()
	lab.hold(false)
	check(not lab.frozen and not lab.queued and not lab.consume_step(),"play discards pending steps")
	check(game.entities.size()==4 and lab.force==START.faction and game.visible_at(game.starts[2]),"Unopposed, unrestricted view")
	var okay=true
	for faction in 4:
		lab.force=faction
		for i in 16:
			lab.role=i
			var at=Vector2(-132.+(i%8)*35.,-164.+(i/8+2*faction)*31.)
			var error=lab.place(game,at,.0)
			var actor=game.entities[lab.last]
			okay=okay and error.is_empty() and actor.owner==0 and actor.faction==faction and actor.design==i
	check(okay and lab.placed==64 and game.entities.size()==68,"Four complete player-controlled rosters")
	lab.structures=true
	for i in Book.BUILDINGS.size():
		lab.site=i
		var at=Vector2(-160.+40.*i,171.)
		check(lab.place(game,at,PI*.5).is_empty() and not lab.blocked(game,at,.0).is_empty(),"Place once at clear site %d"%i)
	check(not lab.blocked(game,Vector2.INF,.0).is_empty() and not lab.blocked(game,Vector2(game.half,0),.0).is_empty(),"Reject sky and outside map")
	lab.building_up=true
	lab.site=1
	check(lab.place(game,Vector2(209.,187.),.0).is_empty(),"Start test construction")
	var works=game.entities[lab.last]
	var store=game.entities[2]
	var model=game.entities[4]
	var hq=game.entities[1]
	var n=game.entities.size()
	game.step(1./30.)
	check(works.progress>0. and works.progress<1. and works.elapsed==1,"Construction starts with simulation time")
	for frame in 299: game.step(1./30.)
	check(game.entities.size()==n and game.winner<0 and local.credits==cash and local.income==0.,"No spontaneous combat, CPU deployment, income or defeat")
	check(works.progress>=.1 and works.hp>works.max_hp*.2,"Construction continues with simulation time")
	lab.impact=0
	for i in 3: lab.fire(game,model.pos,model.id)
	check(model.strikes==3 and model.hp<model.max_hp and model.hp>0,"Test shots drive progressive visible damage")
	lab.impact=1
	for i in 2: lab.fire(game,store.pos,store.id,model.id)
	check(store.hp>0. and store.has("breached"),"Partial building and navigation change")
	lab.impact=2
	for target in [hq,store,model]: lab.fire(game,target.pos,target.id)
	var held_time=game.time
	check(game.flush_sandbox() and game.time==held_time and game.entities.size()==n-3,"frozen destruction publishes its events immediately")
	game.step(1./30.)
	check(game.entities.size()==n-3 and game.winner<0 and local.alive and not game.defeated,"Losing command house leaves every other model alive")
	var place=Vector2(217.,-157.)
	var rect=Rect2(place-Vector2(6,5),Vector2(12,10))
	game.ground.register_plot(rect,Vector2.UP,rect.size,0,false)
	game.ground.rebuild(game.entities)
	lab.impact=0
	lab.fire(game,place)
	check(game.ground.plots.size()==1 and not game.ground.plots[0].breached,"Light surface damage preserves a civilian shell")
	lab.impact=1
	lab.fire(game,place)
	var hit=game.ground.plots[0]
	check(hit.breached and hit.structure.left>0 and hit.structure.left<hit.structure.graph.count and hit.box==hit.structure.box,"Partial civilian shell uses surviving physical supports")
	lab.impact=2
	lab.fire(game,place)
	check(game.ground.plots.is_empty() and game.ground.open(place) and not game.ground.scars.is_empty() and game.unseen_cuts.is_empty(),"Ruin clears the remaining plot and publishes terrain damage immediately")
	var count=lab.shots
	check(not lab.fire(game,Vector2.INF).is_empty() and lab.shots==count,"Shooting into sky does not make a crater")
	game.setup(START)
	check(not game.sandbox and game.entities.size()==START.players*4 and game.players[0].faction==2 and game.ground.scars.is_empty(),"Normal play restores all starts and no damage")
	game.damage(game.entities[1],game.entities[1].max_hp)
	check(not game.flush_sandbox() and game.entities.has(1),"normal losses wait for the match clock")
	game.step(1./30.)
	check(not game.entities.has(1) and not game.players[0].alive,"Normal command house rules remain active")
	print("END failures=",failures)
	quit(1 if failures else 0)
