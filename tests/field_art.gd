extends SceneTree
# [FICTIONAL] Collisions, frozen positions, distance assets and restored
# observations must agree with the same public player, without a GPU.
const Match=preload("res://code/match.gd")
const Terrain=preload("res://code/terrain.gd")
const Hamlet=preload("res://code/hamlet.gd")
const Dressing=preload("res://code/field/dressing.gd")
const Cover=preload("res://code/sim/field_cover.gd")
const Preview=preload("res://code/desk/preview.gd")
const Cards=preload("res://code/desk/cards.gd")
const Book=preload("res://code/book.gd")
var sim
var land
var town
var lab
var features
var failures=0
var identifiers={}
var point=Vector2(-74.,92.)

func check(ok,message):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",message)


func _initialize(): call_deferred("exercise")


func _setup():
	sim=Match.new()
	sim.setup({faction=0,players=2,ffa=false,light=1,weather=1,seed=17091,region=0},true)
	land=Terrain.new()
	root.add_child(land)
	land.setup(sim)
	town=Hamlet.new()
	root.add_child(town)
	town.setup(sim,land)
	sim.set_obstacles([])
	features=Dressing.new()
	town.outdoors=features
	root.add_child(features)
	features.setup(sim,land,town.yards.clearings)
	lab=sim.sandbox
	lab.props.setup(town)
	lab.category=lab.COVER
	check(features.entries.size()==sim.ground.field.records.size(),"Visible survey agrees with the live field")
	check(features.hard.size()==sim.ground.field.blocks.size(),"Camera obstacles all have a hard footprint")
	var photos=features.material.get_shader_parameter("base_map")
	var rough=features.material.get_shader_parameter("grain_map")
	check(photos.get_width()==2048 and rough.get_width()==1024 and photos.get_layers()==18 and rough.get_layers()==18,"BC7 paint and vector layers")
	var cuts=0
	for zone in 5:
		var ok=true
		lab.props.select_region(zone)
		for kind in 3:
			lab.props.choice=kind
			var idx=lab.props.atlas(lab.props.chosen())
			identifiers[idx]=true
			if lab.title()!=Cover.LABELS[zone][kind] or idx!=47+zone*3+kind: ok=false
			for i in 5:
				var mesh=features._model(zone,kind,i)
				var bounds=mesh.get_aabb()
				var pieces=mesh.get_meta("members")
				if mesh.get_surface_count()!=1 or bounds.size.y<.55 or bounds.size.y>4.5: ok=false
				if kind==0 and not pieces.is_empty(): ok=false
				if kind>0 and pieces.size()<3: ok=false
				if pieces.size()>32: ok=false
				if kind!=1 and not mesh.has_meta("ray_surfaces"): ok=false
				cuts+=pieces.size()
			var ghost=features.preview(zone,kind)
			root.add_child(ghost)
			features.project(ghost,point,.93,land.height(point))
			if ghost.get_child_count()!=Cover.length_of(kind,zone): ok=false
			ghost.free()
		check(ok,"Distinct field series and preview for "+Book.REGIONS[zone])
	check(cuts>300 and identifiers.size()==15,"%d moving groups, 15 distinct cards"%cuts)
	lab.category=lab.YARDS
	lab.props.choice=5
	lab.category=lab.COVER
	var carry=lab.props.choice
	lab.category=lab.SCENERY
	lab.category=lab.YARDS
	check(carry==2 and lab.props.choice==5 and lab.props.yards,"Independent cover and yard selections")
	lab.category=lab.COVER
func _breakage():
	var x=sim.ground.crossing
	var okay=true
	var all_rows=[]
	for zone in 5:
		for kind in [Cover.HEDGE,Cover.FENCE]:
			var offset=Vector2(22.*zone,15.*kind)
			var rows=sim.ground.field.place(sim.ground,point+offset,zone*.49,kind,zone,5)
			features.install(rows)
			all_rows.append_array(rows)
			for item in rows:
				var p=item.spot
				var ray=sim.ground.field.pick(land,Vector3(p.x,land.height(p)+5.,p.y),Vector3.DOWN,5.6)
				okay=okay and ray!=null and ray.item.id==item.id
				item.active=false
				x.retire(item.collider)
				var hit={key=item.id,pos=p+item.axis*.26,direction=item.rear,speed=5.43,blast=item.bay%2==0}
				features.impact(hit,1.)
				features.impact(hit,1.)
	check(okay,"Ray through the rendered soil contact selects the intended section")
	features.update(1.)
	check(features.live_rows==all_rows.size() and features.pixels.get_height()==64,"Multiple cuts grow the pose map, duplicate events are harmless")
	var first=features.pixels.get_data()
	features.update(1.+1./30.)
	var second=features.pixels.get_data()
	features.update(1.+1./30.)
	check(first!=second and second==features.pixels.get_data(),"Single step advances, held clock is unchanged")
	var total=0
	var lowest=INF
	var greatest=.0
	var at_mid=0
	for tick in range(2,68):
		features.update(1.+tick/30.)
		if tick==12:
			for held in features.motion.values():
				for part in held.pieces:
					if part.base.distance_squared_to(part.center)>.009: at_mid+=1
	for id in features.settled:
		var pack=features.settled[id]
		for part in pack.pieces:
			total+=1
			okay=okay and part.center.is_finite() and part.mass_basis.determinant()>.001
			if not pack.plant:
				var delta=part._clearance(land)
				lowest=minf(lowest,-delta)
				greatest=maxf(greatest,absf(delta))
	check(features.motion.is_empty() and features.settled.size()==50 and at_mid>267,"Moving members %d/%d, all 50 bays settle"%[at_mid,total])
	check(okay and greatest<.006,"Settled rail contact error %.6f, deepest %.6f"%[greatest,lowest])
	var sample=all_rows[7]
	var previous=features.pixels.get_data()
	land.stamp(sample.spot,3.53,.67)
	check(features.touched.has(sample.id) and features.touched.size()<15,"One cut revisits just its local supports")
	features.update(3.3)
	check(features.touched.is_empty() and features.settled[all_rows[-1].id].revision!=land.earth_revision,"Distant settled work remains asleep")
	check(not previous==features.pixels.get_data(),"Old wreckage follows a later terrain change")
	var root_drop=features.entries[sample.id].node.get_instance_shader_parameter("roots")
	check(root_drop is Vector2 and root_drop.x<-.031,"Anchored post foot descends into the crater")
	var prior=features.pixels.get_data()
	var members=features.live_rows
	features.disturb(sample.spot,4.2,3.4,false)
	features.update(3.73)
	check(features.motion.has(sample.id) and prior!=features.pixels.get_data() and not sample.active and members==features.live_rows,"A second hit lifts old wood without restoring cover or allocating new pieces")
	features.update(5.5)
	check(features.motion.is_empty(),"A second rest after renewed pressure")
	features.clear_plot({box=sample.box.grow(.1)})
	check(not features.settled.has(sample.id) and not features.entries[sample.id].node.visible,"Redevelopment removes old fallen members")
	var quiet=sim.ground.field.place(sim.ground,point,.13,2,2,1)
	features.install(quiet)
	var later=quiet[0]
	var spent=sim.ground.field.impact(sim.ground,point,1.2,Vector3.LEFT)
	for event in spent: features.impact(event,5.76,true)
	features.update(5.76)
	check(features.settled.has(later.id),"A quiet reveal displays already settled geometry")


class Slope:
	var grade=Vector2.ZERO
	func tread_height(p:Vector2):
		return grade.dot(p)


func _balance():
	var rough=Slope.new()
	var worst=.0
	var falling=.0
	var prior=.0
	for angle in 9:
		for pitch in [.0,.236,.489,.719]:
			rough.grade=Vector2.from_angle(angle*.571)*pitch
			var plate=preload("res://code/field/fall.gd").Body.new()
			plate.center=Vector3.ZERO
			plate.corner=Vector3(.962,.024,.931)
			plate.mass_basis=Basis(Vector3.UP,.45)
			for a in [-.962,.962]:
				for b in [-.024,.024]:
					for c in [-.931,.931]:
						plate.supports.append(Vector3(a,b,c))
			prior=maxf(prior,plate._clearance(rough))
			plate.seat(rough)
			for v in plate.supports:
				if v.y>.0: continue
				var point3=plate.center+plate.mass_basis*v
				var clearance=point3.y-rough.tread_height(Vector2(point3.x,point3.z))
				worst=maxf(worst,absf(clearance-.004))
			plate.center=Vector3(.0,1.621,.0)
			plate.mass_basis=Basis(Vector3.UP,.45)
			plate.weight=.571
			plate.settle=.258
			plate.speed=Vector3(.715,-.31,.12)
			plate.omega=Vector3(.21,-.02,.37)
			plate.grade=Vector3.ZERO
			plate.sleeps=false
			plate.increment=.079
			for tick in 118:
				plate.step(rough,1./60.,tick==117)
				if plate.sleeps: break
			for v in plate.supports:
				if v.y>.0: continue
				var point3=plate.center+plate.mass_basis*v
				var clearance=point3.y-rough.tread_height(Vector2(point3.x,point3.z))
				falling=maxf(falling,absf(clearance-.004))
	print("Plate gap before ",prior," after ",worst," moving ",falling)
	check(falling<.047,"Released plates settle with the low face against the hillside")
	check(prior>.9 and worst<.043,"A sheet tipped onto an incline finds more than one point of support")


func exercise():
	_balance()
	_setup()
	_breakage()
	town.free()
	features.free()
	land.free()
	print("END failures=",failures)
	quit(1 if failures else 0)
