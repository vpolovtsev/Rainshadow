extends SceneTree
# [FICTIONAL] Jobs, materials and effects use the same game-only rules as
# the production and Sandbox interfaces. No camera required.
const Commanders=preload("res://code/sim/commanders.gd")
const Match=preload("res://code/match.gd")
const Book=preload("res://code/book.gd")
const Field=preload("res://code/terrain.gd")
const Form=preload("res://code/terrain/trench.gd")
const Combat=preload("res://code/sim/encounters.gd")
var failures=0


func _initialize(): call_deferred("check")


func expect(ok,label):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",label)


func create(lab=true):
	var sim=Match.new()
	sim.setup({faction=0,region=0,seed=17091,players=2,ffa=false,light=1,weather=1},lab)
	return sim


func shaping():
	var f=Field.new()
	root.add_child(f)
	f.setup(create())
	var center=Vector2(-32.21,64.11)
	var ok=true
	var first=.0
	var yaw=.873
	for i in 5:
		f.dig(center,yaw,.2)
		var depth=f.cut_depth(center)
		ok=ok and depth<first-.19
		first=depth
	var front=f.cut_depth(center+Vector2(1.6,-1.374).rotated(-yaw))
	var ramp=f.cut_depth(center+Vector2(-4.29,-.09).rotated(-yaw))
	var end=f.cut_depth(center+Vector2(-5.26,-.076).rotated(-yaw))
	var shoulders=f.cut_depth(center+Vector2(.0,2.584).rotated(-yaw))
	expect(ok and first< -1.08 and front>.08 and ramp<-.132 and ramp>-.76 and end==.0 and shoulders==.0,"Progressive channel with earth on the bank, open slope, untouched ground")
	var tops=0
	for count in [3,5]:
		for key in count:
			var p=center+Form.station(key,count).rotated(-yaw)
			if f.cut_depth(p)<-.793 and f.cut_depth(p)>first+.12: tops+=1
	expect(tops==8,"All three- and five-member posts on the recessed step")
	var rev=f.earth_revision
	f.dig(center,yaw,1.)
	expect(absf(f.cut_depth(center)-first)<.061 and f.earth_revision==rev+1,"Rebuilding cannot stack another full trench on top")
	for i in 13: f.stamp(center+Vector2(2.3,1.2),1.1,.22)
	f.stamp(center,1.4,.68)
	var mesh=f._stamp_table()
	expect(f.cut_depth(center)<first-.312 and f.cut_depth(center)>= -1.85 and mesh.get_width()>0 and f._subwork.size()>0,"Blasts add craters over an existing cut and use dense cells")
	f.free()


func positions(lab:bool,side:float):
	var sim=create(lab)
	var p=sim.players[0]
	var at=sim.starts[0]+Vector2(22.,25.)
	var yaw=-.52
	var axis=Vector2.RIGHT.rotated(-yaw)
	var trench=sim.create(p,5,true,at,yaw)
	sim.ground.add(trench)
	var unit=sim.create(p,0,false,at+axis*side*8.776,yaw)
	var reserve=sim.create(p,1,false,at-axis*side*8.771,yaw)
	var vehicle=sim.create(p,2,false,at+axis*12.,yaw)
	var id=trench.id
	var room=sim.quarters.rooms.get(id)
	if not room:
		expect(false,"Trench is a room")
		return
	var outsider=sim.create(sim.players[1],0,false,sim.starts[1],.0)
	expect(not sim.quarters.request(sim,outsider,id).is_empty() and not room.reserved,"Enemy cannot reserve the trench")
	trench.progress=.993
	expect(not sim.shelter(unit.id,"enter",id).is_empty(),"Wait for construction")
	trench.progress=1.
	expect(not sim.shelter(vehicle.id,"enter",id).is_empty() and sim.shelter(unit.id,"enter",id).is_empty() and
			room.reserved==unit.id and (unit.dest-at).dot(axis)*side>5. and
			not sim.shelter(reserve.id,"enter",id).is_empty(),"Only one foot section, nearest open end")
	for i in 270:
		sim.step(1./30.)
		if unit.room: break
	var protection=Book.BUILDINGS[5].occupied_multiplier
	expect(unit.room==id and room.occupant==unit.id and unit.dug_in and unit.pos.distance_to(at)<.01 and
			is_equal_approx(unit.cover,protection),"Occupancy grants trench-specific resistance")
	if unit.room!=id: return
	var credits=p.credits
	expect(sim.shelter(unit.id,"fortify").is_empty() and p.credits==credits-(.0 if lab else Book.rules.fortification_price),"Fortification uses the match wallet only")
	for i in 41: sim.step(1./30.)
	expect(room.progress>.0 and unit.cover<protection and not unit.fortified,"Partial protection during work")
	var was=room.progress
	sim.shelter(unit.id,"leave")
	for i in 12: sim.step(1./30.)
	expect(not unit.room and not unit.dug_in and unit.cover>.53 and was==room.progress,"Leaving frees the position and pauses work")
	expect(sim.shelter(reserve.id,"enter",id).is_empty(),"Another section can take over")
	for i in 490:
		sim.step(1./30.)
		if reserve.fortified: break
	expect(reserve.room==id and reserve.fortified and is_equal_approx(reserve.cover,Book.BUILDINGS[5].fortified_multiplier),"Replacement finishes the same defences")
	var opponent=sim.players[1]
	var attacker=sim.create(opponent,0,false,at+Vector2(1.,-17.),.0)
	attacker.visible=true
	reserve.visible=true
	sim.events.clear()
	Combat._pressure(sim,reserve,attacker.pos,attacker)
	expect(sim.events.any(func(e):return e.type=="discharge" and e.id==reserve.id),"Open garrison can return visible fire")
	var healthy=reserve.hp
	Combat._pressure(sim,attacker,reserve.pos,reserve)
	var loss=healthy-reserve.hp
	var bare=sim.create(p,1,false,at+Vector2(5.,.0),yaw)
	Combat._pressure(sim,attacker,bare.pos,bare)
	expect(loss>0. and loss<.44*(bare.max_hp-bare.hp),"An actual incoming encounter uses the shelter factor")
	sim.damage(trench,trench.max_hp+1.)
	sim._purge()
	expect(not reserve.room and not reserve.dug_in and not sim.quarters.rooms.has(id) and not sim.quarters.projects.has(id) and
			not reserve.fortified and reserve.cover==1. and reserve.pos.distance_to(at)>4.45,"Losing the revetment releases its occupant and clears the job")


# [FICTIONAL] Exercise real poses. A contact from the sim alone
# does not prove that an on-screen muzzle is clear of the earth.
func firing():
	var sim=create()
	var field=Field.new()
	root.add_child(field)
	field.setup(sim)
	var people=preload("res://code/people.gd").new()
	var at=sim.starts[0]
	var yaw=-1.786
	field.dig(at,yaw,1.)
	var point=at+Vector2(1.4,-42.).rotated(-yaw)
	var target=Vector3(point.x,field.height(at)-field.cut_depth(at)+.46,point.y)
	for side in 4:
		var player=sim.players[0].duplicate()
		player.faction=side
		var e=sim.create(player,0,false,at,yaw)
		e.dug_in=true
		e.door=at+Vector2(-5.68,0.).rotated(-yaw)
		e.cover=.24
		var group=people.spawn(e)
		root.add_child(group)
		group.position=Vector3(at.x,field.height(at),at.y)
		group.rotation.y=yaw
		for i in 28: people.pose(group,e,field,1./30.,i/30.,4.)
		var sight=group.observation
		sight.cue(target,func(_p,_axis,_to): pass)
		for i in 74:
			people.pose(group,e,field,1./30.,(i+28)/30.,4.)
			if sight.flashes: break
		var height=.0
		if sight.last.is_finite(): height=sight.last.y-field.height(Vector2(sight.last.x,sight.last.z))
		expect(sight.flashes==1 and height>.045,"House %d raises a weapon over the earthwork   /   %.3f"%[side,height])
		group.free()
	field.free()


func defenders():
	var sim=create(false)
	var rival=sim.players[1]
	var held=sim.sectors[2]
	held.team=rival.team
	held.active=true
	rival.credits=5000.
	var formations=[]
	for i in 6:
		formations.append(sim.create(rival,0,false,held.pos+Vector2(i-3.,.0),.0))
	sim.intel.refresh(sim)
	var wallet=rival.credits
	Commanders._defend(sim,rival,{},formations)
	var found=sim.entities.values().filter(func(e): return e.building and e.kind==5)
	expect(found.size()==1 and rival.credits==wallet-Book.BUILDINGS[5].cost,"Rival pays for a field trench at a held point")
	if found.is_empty(): return
	var site=found[0]
	var room=sim.quarters.rooms[site.id]
	var sites={5:site}
	Commanders._defend(sim,rival,sites,formations)
	expect(not room.reserved,"No entry orders until the builders finish")
	site.progress=1.
	Commanders._defend(sim,rival,sites,formations)
	var guard=sim.entities.get(room.reserved)
	expect(guard and guard.entering==site.id,"Rival assigns one nearby section")
	if not guard: return
	Commanders._direct(sim,rival,formations,null)
	guard.pos=guard.dest
	sim.quarters.advance(sim,guard)
	Commanders._defend(sim,rival,sites,formations)
	var credit=rival.credits
	Commanders._defend(sim,rival,{},formations)
	expect(guard.dug_in and room.working and credit==rival.credits and formations.filter(func(u):return u.room or u.entering).size()==1,
		"Guard stays, fortifies once and does not call another trench immediately")


func check():
	firing()
	defenders()
	shaping()
	positions(false,1.)
	positions(true,-1.)
	print("END failures=",failures)
	quit(1 if failures else 0)
