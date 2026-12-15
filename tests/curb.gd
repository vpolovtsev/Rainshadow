extends SceneTree
# [FICTIONAL] The street height lookup, detailed road geometry and delayed
# updates must agree before and after another cut into the same sidewalk.
const Field=preload("res://code/terrain.gd")
const Match=preload("res://code/match.gd")
const Hamlet=preload("res://code/hamlet.gd")
const Forge=preload("res://code/terrain/foundry.gd")
const Plan=preload("res://code/terrain/city_plan.gd")
const K=Forge.Kind
var failures=0
var field
var village
var k

func expect(ok,label):
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures+=1

func _initialize(): call_deferred("exercise")

func _network():
	var spokes=PackedVector4Array([Vector4(41.,89.,147.,89.),Vector4(86.,14.,86.,89.)])
	var lanes:Array[PackedVector2Array]=[]
	var plan=Plan.new()
	plan.prepare(spokes,lanes)
	var p=Vector2(86.,89.)
	var t=plan.at(p)
	expect(plan.crossings.size()==1 and int(t.z/4)==3 and int(t.w/4)==1 and
			plan.ramp(p+Vector2(3.946,5.52))==.0 and plan.ramp(p+Vector2(3.946,-5.52))>.99,
			"Missing arm of a T keeps its full kerb")
	var data=field._network.get_image()
	var valid=true
	for joint in field.city.crossings:
		var center=Vector2(joint.x,joint.y)
		for side in [-1.,1.]:
			var spot=center+Vector2(5.5,4.01)*side
			var j=Plan._index(spot)+4096
			var packed=data.get_pixel(j&255,j>>8)
			valid=valid and Vector4(packed.r,packed.g,packed.b,packed.a)==field.city.at(spot)
	expect(valid and field.city.crossings.size()==44,"The city shader and CPU see the same 44 junctions")

func _shapes():
	var ok=true
	for shape in Forge.Kind.size():
		var mesh=Forge.shape(shape)
		var data=mesh.surface_get_arrays(0)
		var points=data[Mesh.ARRAY_VERTEX]
		var indices=data[Mesh.ARRAY_INDEX]
		var normals=data[Mesh.ARRAY_NORMAL]
		var worst=1.
		for i in range(0,indices.size(),3):
			var a=points[indices[i]]
			var b=points[indices[i+1]]
			var c=points[indices[i+2]]
			var n=(c-a).cross(b-a)
			if n.length_squared()<1.e-13 or not n.is_finite(): ok=false
			worst=minf(worst,n.normalized().dot(normals[indices[i]]))
		print("CAST ",shape," triangles ",indices.size()/3," worst ",worst)
		ok=ok and worst>.31 and indices.size()>=60
	return ok

func _grounded():
	var count=0
	var worst=-INF
	var contacts=0
	var intersect=0
	var amount=0
	for g in k.groups.values():
		var mesh_data=g.mm.mesh.surface_get_arrays(0)
		var vertices=mesh_data[Mesh.ARRAY_VERTEX]
		for i in g.coords.size():
			var v=g.coords[i]
			if k.disabled.has(k._key(g,i)): continue
			if g.paint[i].a<.1: continue
			var a=g.poses[i]
			a.origin+=g.base
			if a.origin.distance_to(v)>.003 or not a.is_finite():
				print("COORD ",g.kind," ",i," expected ",v," read ",a.origin," game ",g.paint[i])
				return false
			count+=1
			var low=INF
			var high=-INF
			for j in vertices.size():
				if mesh_data[Mesh.ARRAY_TEX_UV2][j].x>5.5: continue
				var q=a*vertices[j]
				var d=q.y-field.height(Vector2(q.x,q.z))
				low=minf(low,d)
				high=maxf(high,d)
			worst=maxf(low,worst)
			if low<.012: contacts+=1
			if high>.018: intersect+=1
			if low>.014: print("GAP ",g.kind," at ",v," low ",low)
			amount+=vertices.size()
	print("SEAT ",count," near ",contacts," top ",intersect," worst ",worst," sampled ",amount)
	return count>10 and worst<.004 and contacts==count and intersect>=count*.84

func _hit(at:Vector2,r:float,quiet:bool):
	field.stamp(at,r,r*.228)
	var micro=Time.get_ticks_usec()
	k.impact(at,r,-1. if quiet else village.clock)
	var part=Time.get_ticks_usec()
	village.aprons.impact(village,at,r)
	var apron=Time.get_ticks_usec()-part
	print("CUT ",at," curb ",part-micro," us paths ",apron," us edits ",village.aprons.edits)

func _ribbon():
	var view=village.aprons
	var path=Hamlet.Streets.new()
	path._land=field
	path._village=village
	path._region=2
	var door=Vector2(116.,161.)
	path._dressing.seed=123
	path._drive(door,Vector2.UP,door+Vector2.UP*2.9,Vector2(116.,152.9339),3.5,1.89,field.height(door))
	var site=path._finish()
	var before=site.mesh
	var n=before.surface_get_array_len(0)
	var p=Vector2(116.,158.785)
	_hit(p,1.97,true)
	var after=site.mesh
	var m=after.surface_get_array_len(0)
	var entry=view.batches[-1]
	if after==before: return false
	var ok=m>n and entry.source[Mesh.ARRAY_VERTEX].size()==n
	_hit(p,1.97,true)
	var data=site.mesh.surface_get_arrays(0)
	var verts=data[Mesh.ARRAY_VERTEX]
	var inside=0
	var worst=-INF
	var untouched=0
	for i in data[Mesh.ARRAY_INDEX]:
		var v=verts[i]
		var point=Vector2(v.x,v.z)
		var d=p.distance_to(point)
		if d<1.41:
			worst=maxf(worst,v.y-field.height(point))
			inside+=1
		elif d>3.: untouched+=1
	print("RIBBON initial ",n," first ",m," final ",verts.size()," below ",inside," worst ",worst," untouched ",untouched)
	return ok and m==verts.size() and m<5500 and worst<-.058 and inside>64 and entry.source[Mesh.ARRAY_VERTEX].size()==n

func _migrated() -> bool:
	# Place a single moved casting beyond the range of its starting cell
	# as if several ejections had carried it over that boundary.
	var p=Vector2(55.84,93.3)
	var start=Transform3D(Basis.IDENTITY,k._v(p,field.height(p)))
	var item=k._place(p,K.COVER,start,Color(.1,.23,.62,.63),true)
	var next=p+Vector2(7.614,.0)
	var pose=start
	pose.origin=k._v(next,field.height(next)+.013)-item.g.base
	k._relocate(item.g,item.i,item.local_pose,pose,-1.,1.)
	var old=item.g.coords[item.i]
	field.stamp(next,1.55,.76)
	k.impact(next,1.55,-1.)
	return k.extra>7. and item.g.coords[item.i].distance_to(old)>.16 and k.moving.is_empty()

func exercise():
	var sim=Match.new()
	sim.setup({faction=0,region=2,seed=17091,players=2,ffa=false,light=1,weather=1},true)
	field=Field.new()
	root.add_child(field)
	field.setup(sim)
	village=Hamlet.new()
	root.add_child(village)
	village.setup(sim,field)
	k=village.kerb
	_network()
	expect(_shapes(),"Finite castings, beveled curbs and solid paving fragments")
	var clear=true
	for entry in village.furniture.items.values():
		if field.city.ramp(entry.spot)>.014: clear=false
	expect(clear and k.counts[0]>8000 and k.counts[1]>240 and k.counts[2]>68 and k.groups.size()<320,
		"Landing strips are free of posts and the castings share instanced batches")
	var center=Vector2(151.1297,152.9339)
	var p=center+Vector2(9.815,3.611)
	_hit(p,4.,false)
	expect(k.moving.size()>4 and k.cracks.size()>=3,"A kerb, paving and grate release together")
	k.update(.159)
	var frozen={}
	for job in k.moving.values(): frozen[k._key(job.g,job.i)]=job.g.poses[job.i]
	for i in 3: k.update(.159)
	var stable=true
	for job in k.moving.values():
		if frozen[k._key(job.g,job.i)]!=job.g.poses[job.i]: stable=false
	k.update(3.)
	expect(stable and k.moving.is_empty() and _grounded(),"Paused poses hold, each piece settles against the ground")
	_hit(p+Vector2(2.108,-.068),4.,true)
	expect(k.moving.is_empty() and _grounded(),"A delayed second cut leaves the castings supported")
	expect(_ribbon(),"Retessellated driveway follows repeated cuts without indefinite subdivision")
	expect(_migrated(),"Crossing a batch boundary retains support on later cuts")
	village.free()
	field.free()
	print("END failures=",failures)
	quit(1 if failures else 0)
