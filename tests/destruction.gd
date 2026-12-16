extends SceneTree
# [FICTIONAL] Unseen damage must affect gameplay once, without revealing it.
const Match=preload("res://code/match.gd")
const Hamlet=preload("res://code/hamlet.gd")
const Quarters=preload("res://code/hamlet/quarters.gd")
var failures=0
var level=0.
var earth_revision=0
func height(_p): return level
func expect(ok,label):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",label)
func _initialize(): call_deferred("exercise")
func exercise():
	var g=Match.new()
	g.setup({faction=0,region=0,weather=1,light=1,seed=17091,players=2,ffa=false})
	var city=Hamlet.new()
	city._terrain=self
	city.footing.setup(self)
	city.panels.prime("lodge")
	city._sim=g
	city._material.shader=Hamlet.Masonry
	root.add_child(city)
	var bags=Quarters.new()
	root.add_child(bags)
	var pos=Vector2(142.,147.)
	var house=city.furnish("lodge",pos,0.,0.)
	var size=house.mesh.get_meta("plot")
	var initial=Rect2(pos-size*.5,size)
	city.register_lot(house,initial,Vector2.UP,false)
	var address=city._lots[0].room
	var room=g.quarters.rooms[address]
	var second_pos=pos+Vector2(41.,1.)
	var block=city.furnish("lodge",second_pos,PI*.5,0.)
	var footprint=Vector2(size.y,size.x)
	city.register_lot(block,Rect2(second_pos-footprint*.5,footprint),Vector2.LEFT,false)
	var vehicle=city.furnish("saloon",pos+Vector2(21.,0.),0.,0.)
	var parked=vehicle.mesh.get_meta("plot")
	city.register_lot(vehicle,Rect2(pos+Vector2(21.,0.)-parked*.5,parked),Vector2.UP,true)
	var wall=city.furnish("picket",pos,0.,0.)
	var fixed=Rect2(Vector2(-28.,55.),Vector2(9.,12.))
	g.set_obstacles([fixed])
	expect(g.ground.houses.size()==4 and not g.ground.open(pos) and not g.ground.open(fixed.get_center()),"three parcels and permanent works block paths")
	var leaf=Vector2(2.85,0.)
	expect(g.ground.protection(pos)==1.,"the central walk starts open")
	expect(g.ground.protection(pos-leaf)<.95 and g.ground.protection(pos+leaf)<.95,"both gate leaves give cover")
	var section=g.create(g.players[1],11,false,pos,0.)
	section.room=address
	section.door=pos+Vector2(0.,12.)
	section.fortified=true
	room.occupant=section.id
	room.progress=1.
	g.quarters.projects[address]=room
	g.quarters.version+=1
	section.visible=true
	bags.sync(g,self)
	var previous=bags.signs[address].parts[0].position.y
	level=-.29
	earth_revision+=1
	bags.sync(g,self)
	expect(is_equal_approx(bags.signs[address].parts[0].position.y,previous-.29),"fortification follows changed ground")
	section.visible=false
	g.events.clear()
	expect(not g.visible_at(pos),"lot initially unseen")
	g.blast(pos,2.)
	expect(g.ground.protection(pos-leaf)==1. and g.ground.protection(pos+leaf)==1.,"offscreen impact removes both leaves from the cover grid immediately")
	expect(g.unseen_cuts.size()==1 and g.events.is_empty(),"hidden damage is silent")
	expect(section.room==0 and not section.fortified and g.ground.open(section.pos),"garrison evacuated immediately")
	expect(not g.quarters.rooms.has(address) and not g.quarters.projects.has(address),"room and work order withdrawn")
	var sectioned=g.ground.plots[0]
	expect(sectioned.breached and sectioned.box==g.ground.houses[0] and sectioned.structure.left>0 and sectioned.structure.left<sectioned.structure.graph.count,"only grounded material supports the remaining plan")
	bags.sync(g,self)
	expect(bags.signs.has(address) and not city._lots[0].breached,"no remote visual change under fog")
	g.blast(pos+Vector2(0.,1.),8.)
	g.blast(pos+Vector2(21.,0.),1.)
	expect(g.ground.open(pos) and g.ground.open(pos+Vector2(21.,0.)),"street opens after the remaining shell and parked car clear")
	expect(g.ground.houses.size()==2 and not g.ground.open(second_pos),"adjacent lot survives")
	g.intel._observe({pos=pos,team=0},30.)
	g.step(0.)
	bags.sync(g,self)
	expect(bags.signs.is_empty() and g.unseen_cuts.is_empty() and g.events.size()==3,"three deferred cuts shown together")
	for ev in g.events:
		expect(ev.type=="blast" and ev.get("quiet",false),"quiet history event")
		city.impact(ev.pos,ev.radius,ev.quiet,ev.plots)
	expect(city._lots.size()==1 and city.borders.is_empty() and city.falling.is_empty(),"no replayed collapse and only untouched lot left")
	expect(city.panels.active.is_empty(),"no loose panels released for deferred events")
	expect(wall.is_queued_for_deletion() and house.is_queued_for_deletion() and vehicle.is_queued_for_deletion(),"unseen damage now visible")
	g.events.clear()
	g.step(0.)
	expect(g.events.is_empty(),"no repeat publication")
	g.intel._observe({pos=second_pos,team=0},30.)
	g.blast(second_pos,1.5)
	var visible=g.events[0]
	city.impact(visible.pos,visible.radius,false,visible.plots)
	var broken=g.ground.plots[0]
	expect(city._lots[0].breached and city.obstacles[0]==g.ground.houses[0] and broken.blocks==broken.structure.blocks,"rotated visible breach agrees with the grid")
	var first=city.panels.active[0]
	expect(block.mesh==city.panels.prepared["lodge"] and block.get_meta("held_panels")==first.cut.remaining and first.motion.get_height()==first.graph.count*2,"visible room and motion use the exact graph cut")
	var deposit=first.deposit
	g.blast(second_pos,8.)
	visible=g.events[1]
	city.impact(visible.pos,visible.radius,false,visible.plots)
	expect(city.obstacles.is_empty() and city.falling.size()==1 and g.ground.houses==[fixed],"live collapse falls and retains spaceport paths")
	var last=city.panels.active.back()
	var exclusive=last.cut.whole and first.cut.remaining!=last.cut.remaining and first.deposit==last.deposit
	for j in first.graph.count:
		if int(last.cut.delay[j]>=.0)!=first.cut.remaining[j]: exclusive=false
	expect(city.panels.active.size()==2 and exclusive,"consecutive visible cuts release complementary geometry on one pile")
	city.panels.update(5.)
	expect(city.panels.active.is_empty() and deposit.settled==deposit.joined and deposit.settled==first.graph.count,"both batches settle and surrender their moving draws")
	bags.free()
	city.free()
	print("END failures=",failures)
	quit(failures)
