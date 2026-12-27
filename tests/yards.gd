extends SceneTree
# [FICTIONAL] Check the twelve stock objects, every detachable group, and
# the shared landscape, navigation and visual clocks during successive cuts.
const Game=preload("res://code/match.gd")
const Hamlet=preload("res://code/hamlet.gd")
const Terrain=preload("res://code/terrain.gd")
const Cards=preload("res://code/desk/cards.gd")
const Yards=preload("res://code/hamlet/yards.gd")
var failures=0
var changed=0
var depression=0.

func check(ok,label:String):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",label)

func height(p:Vector2): return p.x*.021+p.y*.016-depression
func _initialize(): call_deferred("run")

func _entrances(town):
	var plots=town.yards.plots
	town.yards.plots=[]
	var former=preload("res://code/terrain/kerb.gd").new()
	former.setup(town)
	town.yards.plots=plots
	var current=town.kerb
	var expected={}
	var n=0
	for batch in former.groups.values():
		if batch.kind==former.K.COVER:
			expected[batch.bin]=batch.coords
			n+=batch.coords.size()
	var valid=n>60 and current.counts[current.K.COVER]==n
	valid=valid and current.counts[current.K.CURB]<former.counts[former.K.CURB]
	for batch in current.groups.values():
		if batch.kind==current.K.COVER:
			valid=valid and expected.get(batch.bin)==batch.coords
			expected.erase(batch.bin)
		elif batch.kind==current.K.CURB:
			for p in batch.coords:
				if current._dropped(Vector2(p.x,p.z)): valid=false
	check(valid and expected.is_empty(),"Open parking entrances preserve all %d road covers"%n)

func _survey(region:int,players:int,seed_value:int):
	var sim=Game.new()
	sim.setup({faction=0,players=players,ffa=players>2,light=1,weather=1,seed=seed_value,region=region},true)
	var field=Terrain.new()
	root.add_child(field)
	field.setup(sim)
	var town=Hamlet.new()
	root.add_child(town)
	town.setup(sim,field)
	if region==2: _entrances(town)
	var yard=town.yards
	var fits=true
	var surface=field._surface
	var seen={}
	var cars=0
	var stalls=0
	var signature=0
	var table=surface.get_shader_parameter("gardens")
	var img=table.get_image() if table and DisplayServer.get_name()!="headless" else null
	for plot in yard.plots:
		var rect:Rect2=plot.box
		if plot.use==region: signature+=1
		fits=fits and plot.items.size()>0 and rect.has_area()
		if plot.use==2: stalls+=plot.lines
		for other in seen:
			if other.intersects(rect): fits=false
		seen[rect]=true
		for start in sim.starts:
			if rect.grow(40.).has_point(start): fits=false
		for item in plot.items:
			if not rect.encloses(item.box) or not item.node.transform.is_finite(): fits=false
			if item.id and not sim.ground.stock.has(item.id): fits=false
			if item.key=="stops": stalls-=1
			if field.verge(item.spot)<1.89: fits=false
		if img:
			var cell=Vector2i((plot.p/16.).floor())+Vector2i(64,64)
			var i=cell.x+cell.y*128
			var header=img.get_pixel(i&255,i>>8)
			if header.r>=header.g: fits=false
	for i in town._lots.size():
		var area:Rect2=town.obstacles[i]
		for rect in seen:
			if not area.intersects(rect): continue
			if region==2 and town._lots[i].car and rect.encloses(area): cars+=1
			else: fits=false
	var ok=signature>=6 and fits and seen.size()==yard.clearings.size() and stalls==0
	ok=ok and (cars>8 if region==2 else cars==0) and surface.get_shader_parameter(&"has_gardens")
	check(ok,"Map %d / %d, %d plots, %d items, %d cars inside bays"%[region,players,seen.size(),yard.items.size(),cars])
	town.free()
	field.free()

func _mesh(item) -> bool:
	var source=item.mesh
	var slices=item.slices
	var faces=source.surface_get_array_index_len(0)
	var n=0
	var v=0
	if slices.size()<2 or slices.size()>48 or not source.has_meta(&"yard_data"): return false
	var data=source.get_meta(&"yard_data")
	if data[Mesh.ARRAY_VERTEX].size()!=source.surface_get_array_len(0): return false
	var stream:PackedInt32Array=data[Mesh.ARRAY_INDEX]
	if stream.size()!=faces: return false
	for s in slices:
		if s.indices!=n or s.vertices!=v or (s.last-n)%3 or not s.bounds.has_volume(): return false
		var local:PackedInt32Array=s.local
		if local.size()!=s.last-n or local.is_empty(): return false
		for i in local.size():
			if local[i]<0 or local[i]>=s.end-v or stream[n+i]!=v+local[i]: return false
		n=s.last
		v=s.end
	return faces==n and v==source.surface_get_array_len(0)

func _settled(town,key:String,quiet:bool) -> Array:
	var p=Vector2(-48.,-32.)
	var yard=town.yards
	var sim=town._sim
	var item=yard.install(town,key,p,.36)
	var count=item.slices.size()
	var at=p-Vector2(.12,.43)
	var cuts=sim.ground.strike(sim,at,5.)
	yard.impact(town,at,5.,quiet,cuts)
	var bodies=town.toppled
	var ok=bodies.pieces.size()==count and not item.standing
	var n=0
	if not quiet:
		for j in range(0,15):
			var t=town.clock+j*.067
			bodies.update(t)
			for entry in bodies.moving:
				var state=entry.node.transform
				if entry.has("awning"):
					var fabric=entry.awning
					var knots=fabric.knots.duplicate()
					fabric.pose(t)
					ok=ok and knots.size()==75 and knots==fabric.knots
					for point in knots: ok=ok and point.is_finite()
				if entry.has("drum"):
					entry.batch.advance(t)
					ok=ok and state.is_finite() and state==entry.node.transform
		bodies.update(town.clock+1.89)
	var results=[]
	for entry in bodies.pieces:
		if entry.has("awning"):
			var cloth=entry.awning
			var piece=item.slices[entry.part]
			var points=cloth.mesh.get_meta(&"street_surface",[])
			ok=ok and cloth.done and points.size()==2 and points[0].size()==piece.end-piece.vertices
			results.append(cloth.knots.duplicate())
			n+=1
		elif entry.has("drum"):
			results.append(entry.node.transform)
			n+=1
	ok=ok and bodies.moving.is_empty()
	bodies.clear_plot(p,Vector2(38.,38.),.0)
	check(ok and n>1 and bodies.moving.is_empty(),"%s / %d finite settled surfaces, quiet %s"%[key,n,quiet])
	return results

func _test_items():
	var sim=Game.new()
	sim.setup({faction=0,players=2,ffa=false,light=1,weather=1,seed=17091,region=0},true)
	var town=Hamlet.new()
	root.add_child(town)
	town._sim=sim
	town._terrain=self
	var lab=sim.sandbox
	var yard=town.yards
	yard.prepare(false)
	var variants=0
	for key in Yards.KEYS:
		for suffix in ([""] if key=="stops" else ["","_b"]):
			var mesh=town._model("yards/"+key+suffix)
			if _mesh({mesh=mesh,slices=mesh.get_meta(&"slices")}): variants+=1
	check(variants==23,"All 23 original and alternate indexed meshes can split on the CPU")
	for key in ["silage","bales","canopy"]:
		var visible=_settled(town,key,false)
		check(visible==_settled(town,key,true),key+" held and quiet landings agree")
	lab.props.setup(town)
	lab.category=lab.YARDS
	var cards={}
	town.boundary_changed.connect(func(_mesh,_object): changed+=1)
	for i in lab.props.slots.size():
		lab.props.choice=i
		var key=lab.props.chosen()
		var p=Vector2(-142.+61.*(i%6),-83.+115.*(i/6))
		var yaw=(i%4)*PI*.5
		var space=lab.footprint(p,yaw)
		var turned=lab.footprint(p,yaw+PI*.5)
		var frame=Cards.scenery_frame(lab.props.atlas(key))
		cards[frame]=true
		var valid=Rect2(0,0,1200,1024).encloses(frame) and turned.size.is_equal_approx(Vector2(space.size.y,space.size.x))
		valid=valid and lab.place(sim,p,yaw).is_empty() and lab.blocked(sim,p,yaw)!=""
		if not valid:
			check(false,"Cannot place or reserve "+key)
			continue
		var item=yard.items.back()
		var id=item.id
		valid=valid and _mesh(item) and (id<0)==(key in Yards.SOLID)
		valid=valid and (id==0 or not sim.ground.open(p))
		if id:
			var parts=yard._parts.get(item.mesh,{})
			valid=valid and parts.size()==item.slices.size()
			for j in item.slices.size():
				var cut=parts.get(1<<j)
				valid=valid and cut and cut==yard._mesh(item,1<<j)
		var parent=item.node.transform
		var first=item.slices[0].bounds
		var corner=parent*first.get_center()
		if key=="greens":
			# The bracket and two nails make the AABB centre land in air.
			# Check that gap first, then hit the plank itself.
			var gap={eye=corner+Vector3.UP*12.,dir=Vector3.DOWN,nearest=324.,pos=Vector2.INF}
			yard.pick(gap)
			check(not gap.pos.is_finite(),"Open space beside the raised bed stays pickable as ground")
			corner=parent*Vector3(.06,.26,-.602)
		var near=Vector2(corner.x,corner.z)
		var eye=corner+Vector3.UP*12.
		var ray={eye=eye,dir=Vector3.DOWN,nearest=324.,pos=Vector2.INF}
		yard.pick(ray)
		if key in ["bales","silage","greens","stops","skids"]: valid=valid and ray.pos.is_finite()
		yard.impact(town,near,1.15,false,{})
		valid=valid and _mesh(item)
		if item.standing and item.node.mesh!=item.mesh:
			var collision=yard._collision(item.node.mesh)
			valid=valid and collision.get_faces().size()==item.node.mesh.surface_get_array_index_len(0)
		var thrown=town.toppled.moving
		valid=valid and not thrown.is_empty() and (not id or (item.standing>0 and not sim.ground.open(p)))
		if thrown.is_empty():
			check(false,"Initial split "+key)
			continue
		var entry=thrown[0]
		town.toppled.update(town.clock)
		valid=valid and entry.node.transform.is_equal_approx(parent)
		town.toppled.update(town.clock+.281)
		var moving=entry.node.transform
		town.toppled.update(town.clock+.281)
		valid=valid and moving.is_finite() and moving!=parent and moving==entry.node.transform
		depression=.457
		town.toppled.resettle(self,p,6.)
		town.clock+=2.
		town.toppled.update(town.clock)
		var done=entry.node.transform
		valid=valid and thrown.is_empty() and done.is_finite() and done!=moving
		depression=0.
		town.toppled.resettle(self,p,6.)
		valid=valid and absf(entry.node.position.y-done.origin.y-.457)<.002
		var cuts=sim.ground.strike(sim,p,8.)
		yard.impact(town,p,8.,true,cuts)
		valid=valid and sim.ground.open(p) and not sim.ground.stock.has(id) and not yard.items.has(item)
		var n=0
		var parts=0
		for body in town.toppled.pieces:
			n+=body.node.mesh.surface_get_array_index_len(0)
			parts+=1
		valid=valid and n==item.mesh.surface_get_array_index_len(0) and parts==item.slices.size()
		town.toppled.clear_plot(p,Vector2(27.,27.),yaw)
		valid=valid and town.toppled.pieces.is_empty() and thrown.is_empty()
		check(valid,"%s, %d parts, %d triangles, two edits, paused and settled"%[key,parts,n/3])
	check(cards.size()==12 and changed>40 and yard.items.is_empty() and sim.ground.plots.is_empty(),"Independent cards and local mesh notifications")
	lab.category=lab.STREETS
	lab.props.choice=4
	lab.category=lab.YARDS
	check(lab.props.chosen()=="reels","Keep last yard card")
	lab.category=lab.STREETS
	check(lab.props.chosen()=="light","Keep last street card")
	town.free()

func run():
	_test_items()
	for i in 5: _survey(i,2,17091)
	_survey(2,10,73066)
	print("END failures=",failures)
	quit(1 if failures else 0)
