extends SceneTree
# [FICTIONAL] One cut can take a single bay out of a long run or one
# leaf from a gate. Check the drawn gaps separately from the active cells.
const Hamlet=preload("res://code/hamlet.gd")
const Ground=preload("res://code/sim/ground.gd")
const Scene=preload("res://code/rays/scene.gd")
const Field=preload("res://code/terrain.gd")
const Cover=preload("res://code/hamlet/cover_study.gd")
const Match=preload("res://code/match.gd")
const Book=preload("res://code/book.gd")
var failures=0
var level=0.

func height(p): return level+.041*p.x-.029*p.y
func expect(ok,label):
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures+=1
func _initialize(): call_deferred("exercise")

func product():
	var site=Hamlet.new()
	site._material.shader=Hamlet.Masonry
	site._sim={ground=Ground.new()}
	site._terrain=self
	root.add_child(site)
	return site

func triangles(mesh):
	var data=mesh.surface_get_arrays(0)
	var points=data[Mesh.ARRAY_VERTEX]
	var ix=data[Mesh.ARRAY_INDEX]
	var normals=data[Mesh.ARRAY_NORMAL]
	if ix.size()<3 or ix.size()%3 or not normals: return false
	for j in range(0,ix.size(),3):
		var p=points[ix[j]]
		var q=points[ix[j+1]]
		var last=points[ix[j+2]]
		var n=(last-p).cross(q-p)
		if not n.is_finite() or n.length_squared()<.0000000001: return false
		if n.normalized().dot(normals[ix[j]])<.2: return false
	return true

func lowest(entry):
	var node=entry.node
	var bottom=INF
	for v in node.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		var at=node.global_transform*v
		bottom=minf(bottom,at.y-height(Vector2(at.x,at.z)))
	return bottom

func standing(wall):
	var data=wall.node.mesh.surface_get_arrays(0)
	var points=data[Mesh.ARRAY_VERTEX]
	var idx=data[Mesh.ARRAY_INDEX]
	var s=wall.strip
	var used={}
	for i in range(0,idx.size(),3):
		var at=(points[idx[i]]+points[idx[i+1]]+points[idx[i+2]])/3.
		var delta=Vector2(at.x,at.z)-s.a
		var bay=clampi(floori(delta.dot(s.axis)/s.pitch),0,wall.seen.size()-1)
		used[bay]=true
	for k in wall.seen.size():
		if used.has(k)!=bool(wall.seen[k]): return false
	return true

func run(stone):
	var site=product()
	var streets=Hamlet.Streets.new()
	streets._village=site
	streets._land=self
	streets._dressing.seed=424
	var ground=site._sim.ground
	var start=Vector2(-8.53,-14.61)
	var end=start+Vector2(18.8,11.5)
	streets._border(start,end,.61 if stone else .89,stone)
	var wall=site.borders[0]
	var s=wall.strip
	var label="stone" if stone else "hedge"
	var n=wall.seen.size()
	var per_bay=5 if stone else 1
	var trim="stone_far" if stone else "hedge_wood"
	var original=wall.node.get_node(trim).multimesh.visible_instance_count
	var a=start+s.axis*s.pitch*(n/2+.5)
	var b=start+s.axis*s.pitch*1.5
	var r=s.pitch*.23
	var far=start+s.axis*s.pitch*(n-1.5)
	var gather=Scene.new()
	gather._eye=Vector3(a.x,1.9,a.y)
	gather._bind(site)
	gather._neighborhood(site)
	var key=gather._street[0].key
	var shading=Scene.HARD if stone else Scene.SOFT
	expect(gather._street[0].category==shading,"intact shadow class "+label)
	expect(ground.protection(a)<1. and ground.protection(b)<1. and ground.protection(far)<1.,"entire run active "+label)
	ground.mark(a,r)
	expect(ground.protection(a)==1. and ground.protection(b)<1. and s.spans.count(0)==1 and wall.seen.count(0)==0,"one hidden bay "+label)
	ground.mark(b,r)
	site.impact(b,r,false,{})
	expect(ground.protection(b)==1. and wall.seen.count(0)==1 and wall.seen[1]==0 and wall.seen[n/2]==1,"reveal order is local "+label)
	expect(site.rubble.size()==1 and site.toppled.moving.size()==per_bay and standing(wall),"only displaced span leaves the mesh "+label)
	expect(gather._old_edges==[key] and not gather._keys.has(wall.source),"retire intact lighting mesh "+label)
	var mesh=wall.node.mesh
	var piece=site.toppled.pieces[0]
	var capped=wall.node.get_node(trim).multimesh.visible_instance_count
	var valid=triangles(mesh)
	for shard in site.toppled.pieces:
		valid=valid and triangles(shard.node.mesh)
		if shard.node.has_node(trim): capped+=shard.node.get_node(trim).multimesh.visible_instance_count
	expect(valid and capped==original,"outward faces, each scan passes to just one fragment "+label)
	site.toppled.update(.19)
	var halfway=piece.node.transform
	site.toppled.update(.19)
	expect(halfway!=piece.start and piece.node.transform==halfway,"pause within fall "+label)
	gather._neighborhood(site)
	gather._edges(site.toppled)
	expect(gather._street[0].category==shading and gather.instances[0].category==shading,"cut shadow class "+label)
	expect(gather._street.size()==1 and gather.instances.size()==per_bay and gather.instances[0].pose==piece.node.global_transform,"one moving shadow per loose section "+label)
	site.impact(a,r,true,{})
	expect(wall.seen==s.spans and wall.seen.count(0)==2 and site.toppled.moving.size()==per_bay and standing(wall),"quiet history arrives already settled "+label)
	site.impact(a,r,false,{})
	expect(site.toppled.pieces.size()==2*per_bay and site.rubble.size()==2 and ground.protection(far)<1.,"no duplicates or damage at the far end "+label)
	site.toppled.update(1.1)
	expect(site.toppled.moving.is_empty() and lowest(piece)<.01 and lowest(piece)>-.65,"pieces make ground contact "+label)
	var earlier=piece.node.transform
	level-=.31
	site.toppled.resettle(self,b,r)
	expect(absf(piece.node.transform.origin.y-earlier.origin.y+.31)<.0003,"settled piece follows changed grade "+label)
	level+=.31
	ground.mark(a,48.)
	site.impact(a,48.,false,{})
	expect(not s.intact and ground.protection(far)==1. and site.borders.is_empty() and site._wall_by_strip.is_empty() and site.toppled.pieces.size()==n*per_bay,"every section breaks once "+label)
	site.toppled.clear_plot(a,Vector2(72.,55.),.53)
	expect(site.toppled.pieces.is_empty() and site.toppled.moving.is_empty(),"rebuilding removes loose sections "+label)
	site.free()

func gate():
	var site=product()
	var ground=site._sim.ground
	var near=Vector2(125.,82.)
	var door=site.furnish("picket",near,.937,height(near))
	var s=site.borders[0].strip
	var at=near+s.axis*2.74
	var other=near-s.axis*2.54
	ground.mark(near,.27)
	site.impact(near,.27,false,{})
	var along=s.axis*(s.opening-.01)
	var side=s.axis.orthogonal()*1.1
	expect(ground.protection(near)==1. and ground.protection(near+along+side)==1. and ground.protection(near-along-side)==1.,"no benefit in the empty walk")
	expect(ground.protection(near+s.axis*(s.opening+.01))<1. and ground.protection(near-s.axis*(s.opening+.01))<1.,"both posts count")
	expect(s.opening>1. and site.toppled.pieces.is_empty() and s.spans.count(1)==2,"opening stays clear")
	ground.mark(at,.75)
	site.impact(at,.75,false,{})
	expect(ground.protection(at)==1. and ground.protection(other)<1. and door.mesh.get_aabb().end.x<0.,"rotated gate leaves are independent")
	var ordered=true
	var faces=door.mesh.get_faces().size()
	for shard in site.toppled.pieces:
		ordered=ordered and shard.node.mesh.get_aabb().position.x>0. and shard.node.global_transform==door.global_transform
		faces+=shard.node.mesh.get_faces().size()
	expect(ordered and faces==site.borders[0].source.get_faces().size() and site.toppled.pieces.size()==17,"each original gate triangle appears once")
	site.toppled.update(1.)
	var resting=true
	for shard in site.toppled.pieces:
		var low=lowest(shard)
		resting=resting and low<.012 and low>-.27
	expect(resting,"both posts, both rails and all planks touch the slope")
	ground.mark(other,1.)
	site.impact(other,1.,true,{})
	expect(not s.intact and site.borders.is_empty() and site.toppled.pieces.size()==34 and site.toppled.moving.is_empty(),"second leaf can be lost quietly")
	site.free()

func capacity():
	var site=product()
	var gather=Scene.new()
	gather._eye=Vector3.ZERO
	gather._bind(site)
	var fallen=site.toppled
	var retired=0
	var stale=false
	var peak=0
	var start=0
	for i in 7:
		var center=Vector2(12.*i,3.)
		var gate=site.furnish("picket",center,.12,height(center))
		var before=Time.get_ticks_usec()
		site._sim.ground.mark(center,6.)
		site.impact(center,6.,false,{})
		peak=maxi(peak,Time.get_ticks_usec()-before)
		if i==0: start=peak
		gather.instances=[]
		gather._edges(fallen)
		retired+=gather._old_edges.size()
		gather._old_edges=[]
		gather.additions=[]
		stale=stale or not gate.is_queued_for_deletion() or gather._keys.size()!=fallen.pieces.size()
		for x in fallen.moving:
			stale=stale or x.node.is_queued_for_deletion() or not fallen.pieces.has(x)
	print("pair of leaves, first ",start," us, peak ",peak," us")
	expect(fallen.pieces.size()==fallen.LIMIT and fallen.moving.size()==fallen.LIMIT and not stale,"bounded visible pieces and shadow geometry")
	expect(retired==7*34-fallen.LIMIT,"evicted geometry retires once")
	fallen.update(.25)
	fallen.clear_plot(Vector2(38.,0.),Vector2(132.,24.),0.)
	fallen.update(2.)
	expect(fallen.moving.is_empty() and fallen.pieces.is_empty() and gather._old_edges.size()==fallen.LIMIT and gather._keys.is_empty(),"rebuilding clears active and settled shadow keys")
	site.free()

func slopes():
	Book.configure()
	var sim=Match.new()
	sim.setup({faction=0,region=0,weather=1,light=1,seed=17091,players=2,ffa=false})
	var original=Field.new()
	root.add_child(original)
	original.setup(sim)
	var front=-sim.starts[0].normalized()
	var p=sim.starts[0]+front*37.+front.orthogonal()*13.
	var gather=Scene.new()
	gather._eye=Vector3(p.x,2.,p.y)
	var proxies=true
	var claimed=true
	var rng=RandomNumberGenerator.new()
	rng.seed=1813
	for kind in 3:
		var contacts=PackedFloat32Array()
		var off=0
		var buried=0
		for i in 18:
			var field=Field.new()
			root.add_child(field)
			field.study_from(original)
			var at=p+Vector2(rng.randf_range(-.82,.82),rng.randf_range(-.82,.82))
			var radius=[2.,4.,6.][i%3]
			var scene=Cover.new()
			root.add_child(scene)
			scene.arrange(field,null,at,radius,rng.randf_range(-PI,PI),kind)
			if i%3==0:
				gather.instances=[]
				gather._preview_edges(scene)
				proxies=proxies and gather.instances.size()==1
			field.stamp(at,radius,minf(1.21,.228*radius))
			scene.break_line(at,radius,0.,true)
			claimed=claimed and scene.line.seen==scene.line.strip.spans and scene.line.seen.has(1)
			if i%3==0:
				gather.instances=[]
				gather._preview_edges(scene)
				proxies=proxies and gather.instances.size()==scene.toppled.pieces.size()+1
				var n=gather._study_edges.size()
				var old=gather.retired.size()
				gather._preview_edges(null)
				proxies=proxies and n>0 and gather._study_edges.is_empty() and gather.retired.size()==old+n
			for e in scene.toppled.pieces:
				var low=INF
				var high=-INF
				for v in e.node.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
					var pt=e.node.global_transform*v
					var d=pt.y-field.height(Vector2(pt.x,pt.z))
					low=minf(low,d)
					high=maxf(high,d)
				if low>.01: off+=1
				if high<.01: buried+=1
				contacts.append(low)
			field.free()
			scene.free()
		contacts.sort()
		print(kind, " samples ",contacts.size()," air ",off," buried ",buried," min ",contacts[0]," median ",contacts[contacts.size()/2]," max ",contacts[-1])
		expect(contacts.size()>160 and off==0 and buried==0,"grounded on crater slopes "+Cover.TYPES[kind])
	expect(proxies,"street preview releases unique shapes even at large map coordinates")
	expect(claimed and original._work.is_empty(),"actual masks match the displayed gaps without live edits")
	original.free()

func _cells():
	var area=Ground.new()
	var a=area.register_border(Vector2(-62.,-21.),Vector2(71.,27.),false,32)
	var b=area.register_border(Vector2(-35.,-12.),Vector2(47.,-12.),true,10)
	var c=area.register_border(Vector2(-159.,-3.),Vector2(-130.,-9.),false,7)
	var nearby=area.borders_in(Vector2(-12.,-12.),28.)
	expect(nearby.size()==2 and nearby.has(a.serial) and nearby.has(b.serial) and not nearby.has(c.serial),
		"One copy of each crossing strip over negative cell edges")
	var visible=a.spans.duplicate()
	area.mark(Vector2.ZERO,94.)
	var late=area.borders_in(Vector2.ZERO,94.)
	expect(not a.intact and late.has(a.serial) and visible.has(1) and c.intact,
		"A delayed view can still find the entire retired strip")

func exercise():
	_cells()
	run(true)
	run(false)
	gate()
	capacity()
	slopes()
	print("END failures=",failures)
	quit(failures)

