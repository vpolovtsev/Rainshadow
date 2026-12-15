extends SceneTree
# [FICTIONAL] Custom match economy and upgrade settings exercise live consumers.
const Book=preload("res://code/book.gd")
const Match=preload("res://code/match.gd")
const Port=preload("res://code/sim/port.gd")
const Production=preload("res://code/sim/production.gd")
const Actions=preload("res://code/sim/encounters.gd")
const Guide=preload("res://code/menu/handbook.gd")
var failures=0
func expect(ok,label):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",label)

func _initialize():
	var name=ProjectSettings.globalize_path("res://.work/rules-%d.json"%OS.get_process_id())
	var data={"_notice":"[FICTIONAL] Economy test",
		"rules":{opening_credits=1567,kit_price=8,kit_health_bonus=32,kit_strength_bonus=48,
			radio_price=12,radio_view_bonus=7,survey_price=176,relay_price=200,repair_price=29,
			fabrication_time=3,transit_time=4,launch_time=1,survey_view_bonus=27,
			support_distance=36,engineer_bonus=75,fortify_speed_bonus=150,fortification_time=5},
		"sites":{bunker={damage=4.8,reach=28.4,cooldown=67,penetration=2.9}},
		"NATO":{patrol={armor_front=2.25,armor_side=2.9,penetration=3.25,damage=1.23}}}
	var out=FileAccess.open(name,FileAccess.WRITE)
	out.store_string(JSON.stringify(data))
	out.close()
	Book.configure(name)
	DirAccess.remove_absolute(name)
	expect(Book.issues.is_empty(),"custom costs, bonuses, site points and progress times are accepted")
	var g=Match.new()
	g.setup({faction=0,region=0,weather=1,light=1,seed=17091,players=2,ffa=false})
	var p=g.players[0]
	var foot=g.entities[3]
	var original=foot.max_hp
	var view=foot.sight
	expect(g.upgrade(foot.id,"kit")=="" and is_equal_approx(foot.hp,original*1.32) and p.credits==1559.,"kit uses revised price and health")
	expect(g.upgrade(foot.id,"radio")=="" and is_equal_approx(foot.sight,view*1.07) and p.credits==1547.,"radio uses revised price and sight")
	expect(g.upgrade(foot.id,"radio")!="" and p.credits==1547.,"repeat upgrades are free of side effects")
	var wall=g.create(g.players[1],4,true,Vector2(72.,36.),0.)
	foot.linked=false
	var previous=wall.hp
	Actions._pressure(g,foot,wall.pos,wall)
	expect(is_equal_approx(previous-wall.hp,foot.spec.damage*1.48),"kit strength uses shared data")
	wall.linked=false
	previous=g.entities[1].hp
	Actions._pressure(g,wall,g.entities[1].pos,g.entities[1])
	expect(wall.ready==g.tick+67 and is_equal_approx(previous-g.entities[1].hp,4.8) and wall.spec.reach==28.4 and wall.spec.penetration==2.9,"site consumes editable ratings")
	var price_text=""
	for page in Guide.PAGES:
		for pair in page: price_text+=pair[1].format(Book.rules)
	expect("Kit costs 8" in price_text and "Radio costs 12" in price_text and "Survey costs 176" in price_text and "Relay costs 200" in price_text and "29 credits in reserve" in price_text and "{" not in price_text,"in-game guide reflects all five live prices")
	var ratings=Book.ratings(Book.unit(13,0))
	expect("2.25/2.9" in ratings and "3.25" in ratings and "1.23" in ratings,"HUD preserves fractional edits")
	var assistant=g.create(p,11,false,Vector2.ZERO,0.)
	var site=g.create(p,1,true,Vector2(32.,0.),0.)
	site.progress=0.
	for i in range(1,41):
		g.tick=i
		Actions._support(g,assistant,[site])
		Production.step(g,site)
	expect(site.elapsed==70,"custom support distance and 75 percent bonus work without time drift")
	var room=g.quarters.rooms[2]
	room.occupant=assistant.id
	assistant.room=2
	g.quarters.fortify(g,assistant)
	for i in 59: g.quarters.advance(g,assistant)
	expect(not assistant.fortified,"work remains just before two seconds")
	g.quarters.advance(g,assistant)
	expect(assistant.fortified,"fortification time consumes the engineer bonus")
	g.sectors[0].active=true
	g.sectors[0].team=0
	var wallet=p.credits
	expect(g.orbital("survey")=="" and p.credits==wallet-176,"survey price")
	for i in 89: Port.step(g)
	expect(g.orbit.phase=="fabricating","custom fabrication duration")
	Port.step(g)
	expect(g.orbit.phase=="ready" and g.orbital("dispatch")=="","dispatch is available when scheduled")
	for i in 60: Port.step(g)
	expect(g.orbit.phase=="blocked","midpoint uses custom transit length")
	p.credits=28.
	expect(g.orbital("repair")=="Need 29 credits" and p.credits==28.,"repair explains the active price")
	p.credits=229.
	expect(g.orbital("repair")=="" and p.credits==200.,"repair charged once")
	for i in 89: Port.step(g)
	expect(g.orbit.phase=="launch","new launch duration")
	Port.step(g)
	g.intel.refresh(g)
	expect(g.orbit.phase=="active" and is_equal_approx(sqrt(foot.view2),foot.sight*g.clarity*1.27),"team benefit uses the shared point bonus")
	expect(g.orbital("relay")=="" and p.credits==0.,"replacement benefit charges current relay price")
	Book.configure()
	print("END failures=",failures)
	quit(failures)
