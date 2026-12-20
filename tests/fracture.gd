extends SceneTree
# [FICTIONAL] Local structural failures, trajectory playback, material
# contacts and the transition from one impact to the next.
const Match=preload("res://code/match.gd")
const Frame=preload("res://code/sim/structure.gd")
const Graph=preload("res://code/sim/contacts.gd")
const Solver=preload("res://code/hamlet/solver.gd")
const Seams=preload("res://code/hamlet/seams.gd")
const Hamlet=preload("res://code/hamlet.gd")
const Pick=preload("res://code/sandbox_pick.gd")
const Blocks=preload("res://code/rays/falling.gd")
var failures=0
var native=false
var blocks=Blocks.new()
var eyes=0
var triangles=0
var panels=0
var masses=0
var contacts=0
var joints=0
var worst=.0
var scenes=0

func _initialize(): call_deferred("exercise")

func expect(ok,label):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",label)

func height(p:Vector2):
	return sin(p.x*.375)*.274+.21*sin(.271*p.y)

func height_at(p:Vector2,_time:float): return height(p)

func _art(key:String,graph):
	var loose=load("res://assets/structures/loose/"+key+".res")
	var arrays=loose.surface_get_arrays(0)
	var vertices=arrays[Mesh.ARRAY_VERTEX]
	var pivots=arrays[Mesh.ARRAY_CUSTOM0]
	var slots=arrays[Mesh.ARRAY_CUSTOM2]
	var faces=arrays[Mesh.ARRAY_INDEX]
	var tags=arrays[Mesh.ARRAY_TEX_UV2]
	if not slots or slots.size()!=vertices.size(): return false
	var count=graph.count
	if count!=loose.get_meta(&"groups") or graph.order.size()!=count: return false
	for v in range(0,vertices.size(),7):
		var j=int(slots[v])
		var p=Vector3(pivots[v*4],pivots[v*4+1],pivots[v*4+2])
		if j<0 or j>=count or graph.points[j]!=p: return false
	# Every pick triangle belongs to its own piece exactly once. Skip
	# temporary works and surfaces from the archived model viewer.
	var seen=PackedByteArray()
	seen.resize(faces.size()/3)
	for j in count:
		for i in range(graph.ranges[j],graph.ranges[j+1],2):
			for k in range(graph.ranges[i],graph.ranges[i+1],3):
				if k<0 or k>=faces.size() or seen[k/3]: return false
				if slots[faces[k]]!=j or slots[faces[k+2]]!=j: return false
				seen[k/3]=1
	for i in seen.size():
		var flag=roundi(tags[faces[i*3]].y)
		if bool(seen[i])==(flag in [7,26]): return false
	var shadows:PackedFloat32Array=blocks.shapes[key]
	for i in range(0,shadows.size(),Blocks.STRIDE):
		if not graph.location.has(Vector3(shadows[i],shadows[i+1],shadows[i+2])): return false
	var edges:PackedFloat32Array=Seams.read(key)
	for i in range(0,edges.size(),Seams.STRIDE):
		var a=int(edges[i+12])
		var b=int(edges[i+13])
		if a==b or mini(a,b)<0 or maxi(a,b)>=count: return false
	joints+=edges.size()/Seams.STRIDE
	panels+=count
	triangles+=seen.size()
	contacts+=graph.bonds
	return true

func _geometry(key:String,graph):
	var home=load("res://assets/structures/"+key+".res")
	var span=home.get_meta(&"plot")
	var wear=PackedFloat32Array()
	wear.resize(graph.count)
	var ok=true
	for repeat in 4:
		for i in graph.count:
			var r=posmod(hash([key,i,repeat]),100)
			wear[i]=1. if repeat and r<repeat*15 else r*.007
		var result=graph.load_path(wear)
		var check=graph.load_path(wear,true)
		ok=ok and result.path==check.path and result.depth==check.depth and result.load==check.load
		masses+=1
	if not ok: return false
	var body=Frame.new(key,Vector3.ZERO,.0,span,1593)
	var copy=Frame.new(key,Vector3.ZERO,.0,span,1593)
	var total=0
	for whole in [false,true]:
		var p=Vector3(-span.x*.3,.49,-span.y*.42)
		var cut=body.cut(p,4.,whole,97)
		var rewind=copy.cut(p,4.,whole,97)
		if cut.is_empty():
			if not rewind.is_empty(): return false
			continue
		if cut.travel!=rewind.travel or cut.delay!=rewind.delay or cut.remaining!=rewind.remaining: return false
		if cut.travel.size()!=cut.direct+cut.secondary: return false
		var reachable=graph.load_path(body.wear,true)
		if reachable.path.size()!=body.left: return false
		total+=cut.travel.size()
		var data=Solver.sample(graph,cut,body.base,self,1.,.31)
		var movie=Solver.solve(graph,cut,data)
		if movie.get_width()!=Solver.COLUMNS or movie.get_height()!=graph.count*2: return false
		var n=movie.get_width()-1
		for j in graph.count:
			var first=movie.get_pixel(0,j*2+1)
			var last=movie.get_pixel(n,j*2+1)
			if cut.delay[j]<.0:
				if first.a!=.0 or last.a!=.0: return false
				continue
			if first!=Color(.0,.0,.0,1.) or last.a<.471: return false
			var before=movie.get_pixel(n-1,j*2+1)
			var drift=Vector3(before.r-last.r,before.g-last.g,before.b-last.b)
			worst=maxf(worst,drift.length())
			var q=movie.get_pixel(n,j*2)
			if absf(Quaternion(q.r,q.g,q.b,q.a).length()-1.)>.002: return false
			var point=graph.points[j]+Vector3(last.r,last.g,last.b)
			if not point.is_finite() or point.y<height(Vector2(point.x,point.z))-.47: return false
		scenes+=1
	return total==graph.count and body.left==0 and body.blocks.is_empty()

func _sample(note:String,key:String,point:Vector3):
	var home=load("res://assets/structures/"+key+".res")
	var body=Frame.new(key,Vector3.ZERO,.0,home.get_meta(&"plot"),17)
	var cut=body.cut(point,4.,false,37)
	var data=Solver.sample(body.graph,cut,body.base,self,1.,.0)
	var movie=Solver.solve(body.graph,cut,data)
	var again=Solver.solve(body.graph,cut,data)
	var soft=Solver.solve(body.graph,cut,data,true)
	var hash1=hash(movie.get_data())
	var missing=false
	for i in body.graph.count:
		if (soft.get_pixel(0,i*2+1).a>.0)!=(movie.get_pixel(0,i*2+1).a>.0): missing=true
	expect(not missing and hash1==hash(again.get_data()),note+" reproducible, same membership on portable build")
	return cut

func _house(delay:float):
	var game=Match.new()
	game.setup({faction=0,region=0,weather=1,light=1,seed=17091,players=2,ffa=false},true)
	var town=Hamlet.new()
	town._terrain=self
	town.footing.setup(self)
	town.panels.prime("lodge")
	town._sim=game
	town._material.shader=Hamlet.Masonry
	root.add_child(town)
	var pos=Vector2(137.,143.)
	var angle=PI*.5
	var house=town.furnish("lodge",pos,angle,height(pos))
	var span=house.mesh.get_meta(&"plot")
	town.register_lot(house,Rect2(pos-Vector2(span.y,span.x)*.5,Vector2(span.y,span.x)),Vector2.LEFT,false)
	town.clock=.37
	game.ground.rebuild(game.entities)
	game.events.clear()
	var lab=game.sandbox
	var lot=town._lots.back()
	var world=house.global_transform
	var graph=Graph.fetch("lodge")
	var a=Vector3(.0,13.,-2.21)
	var b=Vector3(.0,-2.,-2.21)
	var ridge=graph.aim(a,b,PackedByteArray())
	expect(ridge!=null and ridge.y>6.4,"Roof picked above the attic floor")
	if ridge==null:
		town.free()
		return
	var at=world*ridge
	var location=Vector2(at.x,at.z)
	lab.fire(game,location,0,0,at,lot.key)
	var event=game.events.back()
	expect(event.type=="blast" and event.street==.0 and event.contact==at and game.ground.scars.is_empty(),"Rotated roof contact leaves street and scar field alone")
	town.impact(location,event.street,false,event.plots)
	var first=town.panels.active.back()
	var deposit=first.deposit
	var cover=deposit.cover
	var pile=house.get_meta(&"pieces_pile")
	var grit=pile.get_node_or_null("Aggregate")
	var ends=first.node.get_node_or_null("BrokenEnds")
	var edge=pile.get_node_or_null("BrokenEnds")
	expect(edge and ends and ends.multimesh==edge.multimesh and
		ends.material_override.get_shader_parameter(&"movement")==first.node.material_override.get_shader_parameter(&"movement") and
		edge.material_override.get_shader_parameter(&"movement")==deposit.final,
		"Moving and settled jagged edges use their own matching piece transforms")
	expect(grit and grit.material_override.get_shader_parameter(&"landing")==cover and
		cover.get_width()==65 and cover.get_height()==159,"The fine rubble layer follows the three contact strips")
	var roof=deposit.upstairs.size()
	var fallen=first.drawn.size()
	var held=first.cut.remaining
	var follow=graph.aim(a,b,held)
	expect(follow==null or follow.y<ridge.y-1.,"Cursor through the hole ignores the lost roof")
	var sample={eye=world*a,dir=world.basis*Vector3.DOWN,nearest=225.,id=0,contact=Vector3.INF}
	Pick._building(sample,house)
	expect(follow==null and not sample.contact.is_finite() or follow!=null and sample.contact.is_equal_approx(world*follow),"Triangle picker matches rotated support frame")
	expect(roof>1 and first.cut.weight>.53 and house.get_node_or_null("TornCourses")!=null,"Broken edges above %d pieces caught on intact floors"%roof)
	var found=house.get_meta(&"held_panels")
	var saved=found.duplicate()
	town.clock+=delay
	town.panels.update(town.clock)
	var supporting=deposit.upstairs.keys()
	var poses={}
	for j in supporting:
		var row=j*2+1
		var last=deposit.stored.get_pixel(0,row)
		if last.a<1.:
			var tick=delay*50.
			var step=int(tick)
			last=first.motion.get_pixel(step,row).lerp(first.motion.get_pixel(step+1,row),tick-step)
		poses[j]=Vector3(last.r,last.g,last.b)
	lab.impact=2
	var p=world*Vector3(.81,1.3,-span.y*.5)
	lab.fire(game,Vector2(p.x,p.z),0,0,p,lot.key)
	event=game.events.back()
	town.impact(event.pos,event.street,false,event.plots)
	var second=town.panels.active.back()
	expect(second.deposit.cover==cover and pile.get_node("Aggregate")==grit and
		Array(deposit.grade).max()>.19,"Follow-up impacts update a single contact surface")
	var more=second.cut.get("dislodged",PackedInt32Array())
	var continuous=true
	for j in more:
		var d=second.motion.get_pixel(0,j*2+1)
		if not poses.has(j) or poses[j].distance_to(Vector3(d.r,d.g,d.b))>.008: continuous=false
		if delay<4. and first.drawn.has(j): continuous=false
	expect(continuous and more.size()==roof,"Removing a floor %.2fs later resumes its pieces exactly once"%delay)
	expect(held==saved and second.cut.whole and fallen+second.cut.travel.size()==graph.count,"Separate event snapshots remain complementary")
	town.panels.update(town.clock+4.1)
	expect(deposit.upstairs.is_empty() and deposit.settled==graph.count and deposit.joined==graph.count and
		town.footing.current.size()==1,"One settled draw after the lower floor gives way")
	var top=.0
	for i in graph.count:
		var d=deposit.stored.get_pixel(0,2*i+1)
		top=maxf(top,d.g+graph.points[i].y)
	expect(top<1.72 and top>.07 and not game.ground.scars.is_empty(),"No high fragments left floating after final collapse")
	town.free()

func exercise():
	native=ClassDB.class_exists(&"RainshadowSurface") and not "--script-ground" in OS.get_cmdline_user_args()
	if native:
		var host=ClassDB.instantiate(&"RainshadowSurface")
		var short=PackedByteArray([0,3,1])
		expect(host.has_method("fallen_panels") and host.has_method("floor_load") and host.fallen_panels(short,short,short).is_empty() and
			host.floor_load(short,short).is_empty(),"Optional extension checks input sizes")
	blocks.open()
	var art=[]
	var steps=[]
	for key in blocks.shapes:
		var graph=Graph.fetch(key)
		if not _art(key,graph): art.append(key)
		if not _geometry(key,graph): steps.append(key)
	expect(art.is_empty() and panels==11348 and blocks.shapes.size()==23,"Coverage of %d pieces, %d triangles, %d bonds, %d chipped edges %s"%[panels,triangles,contacts,joints,art])
	expect(steps.is_empty() and masses==92 and scenes>=45,"All models keep rooted components, consistent loads and contact poses %s"%[steps])
	expect(worst<.072,"Final displacement below threshold, max %.5f"%worst)
	var left=_sample("Corner","lodge",Vector3(-4.,1.2,-4.4))
	var right=_sample("Opposite","lodge",Vector3(4.,1.2,-4.4))
	var roof=_sample("Upper","lodge",Vector3(.0,8.,-2.27))
	expect(left.remaining!=right.remaining and left.blocks!=right.blocks and left.secondary>0 and right.secondary>0 and
		roof.weight>maxf(left.weight,right.weight),"Three contacts have distinct connected losses")
	_house(.58)
	_house(4.31)
	print("END failures=",failures)
	quit(failures)
