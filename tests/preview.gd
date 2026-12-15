extends SceneTree
# [FICTIONAL] A blueprint may animate its local display rig but it must
# not place an actor, dig a trench, mark the map or reserve a room.
const Book=preload("res://code/book.gd")
const Match=preload("res://code/match.gd")
const Hamlet=preload("res://code/hamlet.gd")
const Preview=preload("res://code/desk/preview.gd")
var failures=0

func expect(ok,label):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",label)

func height(p): return p.x*.012+p.y*.003
func _initialize(): call_deferred("exercise")

func _visit(app,actor):
	var at=Vector2(18.,14.)
	actor.project(app,at,0.,true)
	var obj=actor.subject
	if not obj or not obj.is_inside_tree() or not actor.visible or not actor.allowed: return false
	var id=obj.get_instance_id()
	actor.project(app,at+Vector2.ONE,PI*.5,false)
	if actor.allowed or actor.subject.get_instance_id()!=id: return false
	if actor.position.x!=19. or actor.position.z!=15. or not actor.basis.is_finite(): return false
	if actor.basis.x.z>-.998: return false
	var draws=actor.find_children("*","GeometryInstance3D",true,false)
	if draws.is_empty(): return false
	for draw in draws:
		if draw.material_override!=actor.material or draw.cast_shadow or not draw.global_transform.is_finite(): return false
	return true

func exercise():
	var config={faction=0,region=0,weather=1,light=1,seed=17091,players=2,ffa=false}
	var sim=Match.new()
	sim.setup(config,true)
	var lab=sim.sandbox
	var village=Hamlet.new()
	root.add_child(village)
	village._terrain=self
	village._sim=sim
	village.parking.setup(sim,self)
	lab.props.setup(village)
	var people=preload("res://code/people.gd").new()
	var column=preload("res://code/column.gd").new()
	var drones=preload("res://code/drones.gd").new()
	var flight=preload("res://code/flight.gd").new()
	var company={sources=[people,people,column,column,drones,drones,drones,flight,flight,column]}
	var app={hamlet=village,sim=sim,terrain=self,company=company,tool="place"}
	var preview=Preview.new()
	root.add_child(preview)
	var next=sim._next_id
	var rooms=sim.quarters.rooms.size()
	var revision=sim.ground.revision
	for faction in 4:
		lab.force=faction
		var valid=true
		for i in Book.UNITS.size():
			lab.role=i
			if not _visit(app,preview): valid=false
		expect(valid,"Reusable formation previews for "+Book.FACTIONS[faction])
	lab.category=lab.SCENERY
	var seen={}
	for page in 5:
		lab.props.select_region(page)
		for i in lab.props.slots.size():
			lab.props.choice=i
			var key=lab.props.chosen()
			if not seen.has(key): seen[key]=_visit(app,preview)
	expect(seen.size()==23 and not seen.values().has(false),"All street previews rotate without replacing the mesh")
	lab.category=lab.STREETS
	for i in lab.props.slots.size():
		lab.props.choice=i
		var key=lab.props.chosen()
		var clean=_visit(app,preview)
		if key in Hamlet.Furniture.HEADS:
			var run=preview.preview_line
			clean=clean and run!=null and run.draw.multimesh.instance_count==3*run.count
			for j in 2:
				var post=preview.subject.get_child(j)
				var pos=post.global_position
				clean=clean and absf(pos.y-height(Vector2(pos.x,pos.z)))<.0001
				var mounts=Hamlet.Furniture.points(key,post.global_transform)
				for k in 3:
					var end=preview.to_global(run.sample(run.strokes[k],j*run.count))
					clean=clean and end.distance_to(mounts[k])<.0001
		seen[key]=clean
	expect(seen.size()==35 and not seen.values().has(false) and village.furniture.items.is_empty() and
		village.furniture.spans.is_empty() and village._lamps.is_empty(),"Street previews fit a slope and reserve no lamp or cable")
	lab.category=lab.YARDS
	for i in lab.props.slots.size():
		lab.props.choice=i
		var key=lab.props.chosen()
		seen[key]=_visit(app,preview)
	expect(seen.size()==47 and not seen.values().has(false) and village.yards.items.is_empty() and
		sim.ground.stock.is_empty(),"Twelve yard previews follow the slope without reserving it")
	lab.category=lab.STRUCTURES
	var sites=true
	for i in Book.BUILDINGS.size():
		lab.site=i
		if not _visit(app,preview): sites=false
	expect(sites,"All nine structure previews")
	expect(sim._next_id==next and sim.entities.size()==4 and sim.quarters.rooms.size()==rooms and sim.ground.revision==revision and
		sim.ground.scars.is_empty() and sim.ground.plots.is_empty() and sim.ground.shelter.is_empty() and
		village._lots.is_empty() and village.borders.is_empty() and village._excavated.is_empty() and sim.events.is_empty(),
		"Preview leaves IDs, navigation, plots, events, terrain and cover alone")
	sim.setup(config)
	app.tool="build"
	app.blueprint=5
	expect(_visit(app,preview) and village._excavated.is_empty(),"Normal play trench preview makes no dig")
	preview.free()
	village.free()
	print("END failures=",failures)
	quit(1 if failures else 0)
