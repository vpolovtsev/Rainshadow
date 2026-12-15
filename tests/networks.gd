extends SceneTree
# [FICTIONAL] Authored landscape topology, player approach and model checks.
const Match=preload("res://code/match.gd")
const Field=preload("res://code/terrain.gd")
const Hamlet=preload("res://code/hamlet.gd")
const Book=preload("res://code/book.gd")
const Ground=preload("res://code/sim/ground.gd")
const Routes=preload("res://code/sim/routes.gd")
var failures=0
var counts=[0,0,0,0,0]
var samples=0
var accesses=0

func check(ok,label):
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures+=1

func _initialize(): call_deferred("_test")

func _hash(plan):
	return hash([plan.paving,plan.lanes,plan.villages])

func _topology():
	var stable=true
	var different=true
	var valid=true
	var shoulders=true
	var approaches=true
	var plans={}
	for seed_value in [0,73,17091,913731,999999]:
		for n in [2,4,6,8,10]:
			for free in [false,true]:
				for region in 5:
					var game=Match.new()
					game.setup({faction=0,players=n,ffa=free,light=1,weather=1,seed=seed_value,region=region})
					var roads=game.ground.roads
					var copy=Routes.new()
					copy.layout(game.half,game.starts,region,seed_value)
					var stamp=_hash(roads)
					stable=stable and stamp==_hash(copy)
					var group=Vector2i(n,int(free))
					if not plans.has(group): plans[group]={}
					different=different and not plans[group].has(stamp)
					plans[group][stamp]=true
					valid=valid and roads.lanes.size()>=6 and roads.course.size()==roads.paving.size()
					for v in game.ground.spokes:
						var a=Vector2(v.x,v.y)
						var b=Vector2(v.z,v.w)
						if a.distance_to(b)<.08 or not a.is_finite() or not b.is_finite(): valid=false
						for t in [.1,.5,.9]:
							var p=a.lerp(b,t)
							var entire=Ground.paved_distance(p,roads.paving,game.ground.yards)
							var subset=Ground.paved_distance(p,roads.near(p),game.ground.yards)
							if not is_equal_approx(entire,subset): shoulders=false
							samples+=1
					for edge in roads.lanes:
						for i in range(1,edge.size()):
							if edge[i].distance_to(edge[i-1])<.08: valid=false
					for home in game.starts:
						var delta=home.normalized()
						for t in [-55.,-42.,42.,55.]:
							var p=home+t*delta
							if game.ground.surface(p)<1.1: approaches=false
	check(stable,"250 deterministic road plans")
	check(different,"All landscapes and seeds vary within each match format")
	check(valid,"Finite lengths, continuous paint metadata and local lanes")
	check(shoulders,"Spatial road index agrees with full plan at %d samples"%samples)
	check(approaches,"All bases have paved approaches on both sides")

func _site(region:int,n:int,free:bool,seed_value:int):
	var game=Match.new()
	game.setup({faction=0,players=n,ffa=free,light=1,weather=1,seed=seed_value,region=region},true)
	var field=Field.new()
	root.add_child(field)
	field.setup(game)
	var hamlet=Hamlet.new()
	root.add_child(hamlet)
	hamlet.setup(game,field)
	game.set_obstacles([])
	var buildings=0
	var fits=0
	var clear=true
	var names={}
	var target
	for lot in hamlet._lots:
		if lot.car: continue
		var node=lot.node
		names[node.mesh.resource_path]=true
		if node.has_node("Exterior"):
			fits+=1
			target=node
		buildings+=1
		for home in game.starts:
			var p=Vector2(node.position.x,node.position.z)
			if home.distance_to(p)<40.: clear=false
	if n==2: counts[region]=buildings
	var okay=clear and fits>0 and names.size()>=3 and game.ground.plots.size()==hamlet._lots.size()
	var chart=true
	for v in game.ground.spokes:
		var at=Vector2(v.x,v.y).lerp(Vector2(v.z,v.w),.5)
		if game.ground.surface(at)>1. and field.road(at)<.999: chart=false
	var access=true
	for home in game.starts:
		var from=game.ground._nearest(home*.94,Vector2.ZERO)
		var end=game.ground._nearest(Vector2.ZERO,home)
		if game.ground.grid.get_id_path(from,end).is_empty(): access=false
		accesses+=1
	check(okay and chart and access,"%s %d players, %d buildings, %d attachments, %d families. Setbacks %s / roads %s / connected %s"%[Book.REGIONS[region],n,buildings,fits,names.size(),clear,chart,access])
	if target:
		var trim=target.get_node("Exterior")
		hamlet.clock=3.
		hamlet._fall(target,false,false)
		check(is_equal_approx(trim.get_instance_shader_parameter("distress"),.91) and trim.get_instance_shader_parameter("fall_time")==3.,"Broken roof on %s"%Book.REGIONS[region])
		hamlet.clock=5.
		hamlet._fall(target,true,false,true)
		check(trim.get_instance_shader_parameter("demolish") and trim.get_instance_shader_parameter("fall_time")==5.,"Rear trim detaches with its shell")
	hamlet.free()
	field.free()

func _test():
	_topology()
	for region in 5:
		_site(region,2,false,17091)
		_site(region,10,true,73066)
	check(counts[2]>counts[0] and counts[2]>counts[3] and counts[0]>counts[1] and counts[3]>counts[4],"Distinct occupied density across %s. %d tested routes"%[counts,accesses])
	print("END failures=",failures)
	quit(1 if failures else 0)
