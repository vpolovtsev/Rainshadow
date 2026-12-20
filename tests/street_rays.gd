extends SceneTree
# [FICTIONAL] Compare the contents of the real-time street cache against
# a new walk over all visible geometry, including in-flight and held cuts.
const Field=preload("res://code/terrain.gd")
const Match=preload("res://code/match.gd")
const Hamlet=preload("res://code/hamlet.gd")
const Scene=preload("res://code/rays/scene.gd")
var field=Field.new()
var town=Hamlet.new()
var viewer=Camera3D.new()
var rays=Scene.new()
var failures=0
var checks=0
var edited=0
var shards=0

func _initialize(): call_deferred("exercise")

func expect(ok,label):
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures+=1

func _snapshot():
	var records=PackedInt64Array()
	for draw in rays._street: records.append(hash(draw))
	for item in rays._ranged: records.append(hash(item))
	for item in rays._fronts: records.append(hash([item.node.get_instance_id(),item.rest]))
	for pile in rays._ruins: records.append(hash(pile.get_instance_id()))
	records.sort()
	return records

func _frame(at:float,label:String):
	town.clock=at
	town.update_view(viewer,.0)
	var local=rays._street_eye.is_finite()
	var pending=rays._edits.size()
	rays._streets(town)
	var snapshot=_snapshot()
	var first=rays.additions.size()
	var stale=false
	for item in rays._ranged:
		if rays._old_edges.has(item.draw.key): stale=true
	for draw in rays._street:
		if rays._old_edges.has(draw.key): stale=true
	# The outer 202 m neighbourhood follows a 16 m anchor. Compare
	# against a rebuild at that anchor, including after small pans.
	var current=rays._eye
	rays._eye=rays._street_eye
	rays._neighborhood(town)
	rays._eye=current
	if not local or stale or _snapshot()!=snapshot or rays.additions.size()!=first:
		print("CACHE ",label," at ",at," local ",local," stale ",stale," pending ",pending,
			" entries ",snapshot.size(),"/",_snapshot().size()," extra uploads ",rays.additions.size()-first)
		failures+=1
	checks+=1
	edited+=pending
	rays._old_edges.clear()
	rays.additions.clear()

func _visit(p:Vector2,clock:float,r:float,quiet=false):
	viewer.position=Vector3(p.x,8.,p.y+8.)
	rays._eye=viewer.position
	rays._streets(town)
	town.clock=clock
	field.stamp(p,r,r*.228)
	town.impact(p,r,quiet,{})
	_frame(clock,"start")
	_frame(clock,"hold")
	_frame(clock+.47,"fall")
	_frame(clock+1.61,"landing")
	_frame(clock+4.27,"rest")
	for piece in town.toppled.pieces:
		var mesh=piece.node.mesh
		var data=mesh.surface_get_arrays(0)
		var cpu=mesh.get_meta(&"street_surface")
		if not (data[Mesh.ARRAY_VERTEX]==cpu[0] and data[Mesh.ARRAY_INDEX]==cpu[1]):
			failures+=1
		shards+=1

func exercise():
	var sim=Match.new()
	sim.setup({faction=0,region=2,seed=17091,players=2,ffa=false,light=1,weather=1},true)
	root.add_child(field)
	field.setup(sim)
	root.add_child(town)
	town.setup(sim,field)
	root.add_child(viewer)
	rays._bind(town)
	var cold=rays.additions.is_empty() and not rays._deposits.is_empty()
	for mesh in town.panels.openings.values():
		cold=cold and rays._plans.has(mesh) and rays._plans[mesh].has(1)
		for course in rays._plans[mesh][1]:
			cold=cold and not course.key and course.indices.size()>0
	for streams in rays._deposits.values():
		cold=cold and streams[0].size()>0 and streams[1].size()>0 and streams[1].size()%3==0
	expect(cold,"Breach and rubble geometry is ready before the first cut without a ray upload")
	# [FICTIONAL] Doors, broken corners and surviving upper floors must
	# give the same silhouette with the native filter and portable loop.
	var filter_ok=true
	for model in ["estate","station0","station2","shop"]:
		var mesh=town.panels.prepared[model]
		var mask=PackedByteArray()
		mask.resize(preload("res://code/sim/contacts.gd").fetch(model).count)
		for i in mask.size(): mask[i]=int((i*37)%11<7)
		var filtered=rays._plan(mesh,false,false,mask)
		var regular=rays._plan(mesh,false,false,mask,true)
		filter_ok=filter_ok and filtered.size()==regular.size() and filtered.size()>0
		for i in mini(filtered.size(),regular.size()):
			var a=filtered[i]
			var b=regular[i]
			filter_ok=filter_ok and a.vertices==b.vertices and a.indices==b.indices and a.group==b.group and a.top==b.top
	expect(filter_ok,"All visible faces and moving doors agree after a local cut")
	var stamp=.0
	for y in [156.5449,3.611,-141.4317]:
		for d in [Vector2.ZERO,Vector2(2.108,-.068)]:
			_visit(Vector2(160.9447,y)+d,stamp,4.)
			stamp+=5.
	var post
	for item in town.furniture.items.values():
		if not item.down and item.damage:
			post=item
			break
	_visit(post.spot,stamp,1.23)
	_visit(post.spot,stamp+5.,1.94,true)
	var wall=town.borders[0].strip
	var middle=wall.a.lerp(wall.b,.47)
	_visit(middle,stamp+10.,2.51)
	_visit(middle,stamp+15.,.86,true)
	expect(not failures and checks==50 and edited>0 and post.landed and town.aprons.changed>0,
		"Local lighting agrees with a full walk of %d frames, %d dirty placements"%[checks,edited])
	expect(shards>0,"CPU and drawn geometry agree for %d sampled loose pieces"%shards)
	var layer=MeshInstance3D.new()
	layer.mesh=BoxMesh.new()
	layer.set_meta(&"shader_debris",true)
	town.add_child(layer)
	var intact=rays._street_eye.is_finite()
	rays._neighborhood(town)
	expect(intact and not rays._keys.has(layer.mesh),"A moving glass batch casts no frozen shadow")
	layer.free()
	var extra=MeshInstance3D.new()
	extra.mesh=BoxMesh.new()
	extra.position=viewer.position
	town.add_child(extra)
	expect(not rays._street_eye.is_finite(),"An unrelated new building still invalidates the neighbourhood")
	rays._streets(town)
	expect(rays._keys.has(extra.mesh),"The new building enters the ray scene")
	town.free()
	field.free()
	viewer.free()
	print("END failures=",failures)
	quit(1 if failures else 0)
