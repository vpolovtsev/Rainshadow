extends SceneTree
# [FICTIONAL] Exercise the authored scenery in a flat field with no street
# generator. Occupation, collapse and movement use the real simulation.
const Match=preload("res://code/match.gd")
const Hamlet=preload("res://code/hamlet.gd")
const Cards=preload("res://code/desk/cards.gd")
const Catalog=preload("res://code/hamlet/scenery.gd")
var failures=0
var slope=0.
var earth_revision=0

func expect(ok,label):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",label)

func height(p): return slope*p.x
func _initialize(): call_deferred("exercise")

func all_present(town):
	var db=town.pointer
	var count=0
	for key in db.addresses:
		var record=db.addresses[key]
		var branch=record[2]
		if not is_instance_valid(branch.node): return false
		var box:AABB=branch.node.global_transform*branch.node.mesh.get_aabb()
		for i in 8:
			var goal=box.get_endpoint(i)
			var origin=goal+Vector3(32.,22.,-49.)
			var reach=origin.distance_to(goal)
			var seen=db.along(origin,origin.direction_to(goal),reach)
			if seen[record[1]].count(branch)!=1: return false
		var actual=db.along(box.get_center()+Vector3.UP*20.,Vector3.DOWN,25.)
		if branch not in actual[record[1]]: return false
		count+=1
	var plots={}
	for plot in town._sim.ground.plots: plots[plot.id]=plot
	for i in town._lots.size():
		var lot=town._lots[i]
		var plot=plots.get(lot.key)
		# The pointer keeps the full upper envelope even after the low
		# obstruction and the path grid have shrunk to the live footprint.
		if not plot or plot.region!=lot.area or plot.box!=town.obstacles[i]: return false
		if lot.breached!=plot.breached or (lot.breached and lot.blocks!=plot.blocks): return false
	return count==town._lots.size()+town.borders.size()+town.yards.items.size()+town.furniture.items.size()

func exercise():
	var setup={faction=0,region=3,weather=1,light=1,seed=17091,players=2,ffa=false}
	var sim=Match.new()
	sim.setup(setup,true)
	var village=Hamlet.new()
	root.add_child(village)
	village._terrain=self
	village._sim=sim
	village.pointer=preload("res://code/hamlet/pointer.gd").new()
	village._material.shader=Hamlet.Masonry
	village.footing.setup(self)
	village.glazing.prepare()
	village.windows.prepare(village._material,1)
	var lab=sim.sandbox
	lab.props.setup(village)
	lab.category=lab.SCENERY
	lab.hold(true)
	expect(lab.props.page==3 and lab.props.slots.has("adobe"),"Palette opens on the current map")
	var items={}
	var slots={}
	for region in 5:
		lab.props.select_region(region)
		var ok=lab.props.slots.size()<=12
		for key in Catalog.Streets.COLLECTIONS[region]:
			ok=ok and lab.props.slots.count(key)==1
		for i in lab.props.slots.size():
			lab.props.choice=i
			var key=lab.props.chosen()
			var atlas=Catalog.atlas(key)
			var index=Cards.scenery_frame(atlas)
			ok=ok and (not slots.has(index) or slots[index]==key) and not lab.title().is_empty()
			slots[index]=key
			if items.has(key): continue
			var n=items.size()
			var p=Vector2(-150.+60.*(n%6),-125.+60.*(n/6))
			var yaw=PI*.5*(n%4)
			var box=lab.footprint(p,yaw)
			var turned=lab.footprint(p,yaw+PI*.5)
			ok=ok and box.size.is_equal_approx(Vector2(turned.size.y,turned.size.x))
			var error=lab.place(sim,p,yaw)
			if not error.is_empty():
				expect(false,"Could not place "+key+" "+error)
				continue
			items[key]=p
			ok=ok and not lab.blocked(sim,p,yaw).is_empty() and not lab.last
			if key in ["wall","hedge","picket"]:
				ok=ok and village.borders.back().strip.intact and sim.ground.open(p)
				continue
			var lot=village._lots.back()
			var plot=sim.ground.plots.back()
			ok=ok and plot.id==lot.key and plot.box.is_equal_approx(box) and not sim.ground.open(p)
			if key in Catalog.Streets.CARS:
				ok=ok and lot.car and not lot.room and lot.node.has_meta(&"street_car")
			else:
				ok=ok and village.panels.prepared.has(key) and village.entrances.get(lot.room)==lot.node
				ok=ok and sim.quarters.rooms[lot.room].front.is_equal_approx(plot.face)
		expect(ok,"Rotated footprints, links, unique cards and collision for region "+str(region))
	expect(items.size()==23 and slots.size()==23 and lab.placed==23 and sim.tick==0,"All 23 distinct pieces work at a frozen instant")
	expect(village._lots.size()==20 and village.obstacles.size()==20 and village.borders.size()==3 and sim.entities.size()==4,"Three cars, 17 shells, three covers and no extra formations")
	expect(all_present(village),"Every added roof, vehicle and fence survives diagonal and vertical queries")
	slope=.2
	lab.props.select_region(0)
	lab.props.choice=lab.props.slots.find("chapel")
	var spot=Vector2(-31.,152.)
	expect(lab.blocked(sim,spot,0.)=="Find flatter ground","Unsupported foundations require flatter soil")
	slope=.0
	if items.size()==23:
		var p=items.chapel
		var room=sim.quarters.rooms[sim.quarters.at(p)]
		var start=room.threshold+room.front*7.
		lab.category=lab.UNITS
		lab.role=0
		expect(lab.place(sim,start,.0).is_empty(),"Place a group by the entrance")
		var group=sim.entities[lab.last]
		expect(not sim.intel.observes(p,0) and sim.shelter(group.id,"enter",room.id)=="","Civilian entry uses sandbox visibility")
		for i in 220:
			if group.room: break
			sim.step(1./30.)
		var cash=sim.players[0].credits
		expect(group.room==room.id and sim.shelter(group.id,"fortify")=="" and sim.players[0].credits==cash,"Sandbox fortification without spending")
		for i in 1200:
			if group.fortified: break
			sim.step(1./30.)
		expect(group.fortified and room.progress==1.,"Normal work timeline")
		var house=village.entrances[room.id]
		var span=house.mesh.get_meta("plot")
		var at=house.to_global(Vector3(span.x*.31,1.4,-span.y*.476))
		var target=sim.ground.plots.filter(func(l): return l.room==room.id)[0]
		for i in 2:
			lab.impact=2 if i else 1
			sim.events.clear()
			lab.fire(sim,Vector2(at.x,at.z),0,0,at,target.id)
			for event in sim.events:
				if event.type=="blast": village.impact(event.pos,event.radius,true,event.plots)
			expect(all_present(village),"Indexed street and obstruction list agree after cut "+str(i))
			if i==0:
				expect(not group.room and not group.fortified and not sim.quarters.rooms.has(room.id) and not village.entrances.has(room.id) and village._lots.size()==20 and target.breached and house.has_meta(&"held_panels"),"Breach evacuates the room and leaves a damaged shell")
		expect(sim.ground.open(p) and village._lots.size()==19 and village.obstacles.size()==19,"Ruin opens the plot")
		var border=village.borders.front()
		var site=items.wall
		sim.ground.mark(site,1.1)
		village.impact(site,1.1,true,{})
		expect(border.strip.intact and border.seen==border.strip.spans and border.seen.has(0) and sim.ground.protection(site)==1.,"Cover cut agrees with its remaining visible bays")
		expect(all_present(village),"The opened fence stays reachable")
		village.impact(site,17.,true,{})
		expect(not village.borders.has(border) and all_present(village),"Cleared spans leave every occupied cell")
	village.free()
	sim.setup(setup)
	var unknown=Vector2(102.,88.)
	var id=sim.quarters.register_room(Rect2(unknown-Vector2.ONE*4,Vector2.ONE*8),0.)
	expect(sim.shelter(3,"enter",id)=="Survey the building first","Normal play still checks visibility after leaving the sandbox")
	print("END failures=",failures)
	quit(1 if failures else 0)
