extends SceneTree
# [FICTIONAL] Check the game scan, the torn interface and repeated contacts.
const Book=preload("res://code/book.gd")
const Match=preload("res://code/match.gd")
const Land=preload("res://code/terrain.gd")
const Growth=preload("res://code/growth.gd")
const Grove=preload("res://code/growth/stands.gd")
const Timber=preload("res://code/growth/windfall.gd")
const Woods=preload("res://code/growth/tree_study.gd")
const Powder=preload("res://code/atmos/billows.gd")
var failures=0
var samples=0
var contacts=0
var min_contact=INF
var max_gap=.0

func expect(ok,note):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",note)

func _initialize(): call_deferred("exercise")

func _section(key:String):
	var mesh=Timber.Wood.get_item_mesh(Timber.Wood.find_item_by_name(key))
	var a=mesh.surface_get_arrays(0)
	var v=a[Mesh.ARRAY_VERTEX]
	var q=a[Mesh.ARRAY_TEX_UV2]
	var indices=a[Mesh.ARRAY_INDEX]
	var faces=PackedVector3Array()
	for k in indices:
		if q[k].x>21.5: faces.append(v[k])
	return faces

func _seams():
	var count=0
	var gap=.0
	var aligned=true
	for k in Woods.ORDER.slice(0,5):
		var prefix=Grove.KINDS[k]
		var inside=_section(prefix+"_heel")
		var outside=_section(prefix+"_cap")
		aligned=aligned and inside.size()==outside.size() and inside.size()>2000
		for i in range(0,inside.size(),3):
			for j in 3: gap=maxf(gap,inside[i+j].distance_to(outside[i+2-j]))
		count+=inside.size()/3
	expect(aligned and gap<.0001,"all five tear faces mate with opposite winding across %d triangles, gap %.4f mm"%[count,gap*1000.])

func _rim(faces:PackedVector3Array):
	var edges={}
	for i in range(0,faces.size(),3):
		for j in 3:
			var a=faces[i+j]
			var b=faces[i+(j+1)%3]
			if b<a:
				var tmp=a
				a=b
				b=tmp
			var edge=[a,b]
			if edges.has(edge):
				edges.erase(edge)
			else: edges[edge]=true
	return edges

func _mesh(name): return Timber.Wood.get_item_mesh(Timber.Wood.find_item_by_name(name))

func _range_meshes():
	var full=0
	var medium=0
	var seams=0
	var matched=true
	for k in Woods.ORDER.slice(0,5):
		var prefix=Grove.KINDS[k]
		var high=_section(prefix+"_cap")
		var low=_section(prefix+"_cap_mid")
		var back=_section(prefix+"_heel_mid")
		for suffix in ["_cap","_heel"]:
			full+=_mesh(prefix+suffix).surface_get_array_index_len(0)/3
			medium+=_mesh(prefix+suffix+"_mid").surface_get_array_index_len(0)/3
		var rim=_rim(low)
		matched=matched and low.size()==back.size() and _rim(high)==rim and _rim(back)==rim and not rim.is_empty()
		for i in range(0,low.size(),3):
			for j in 3: matched=matched and low[i+j]==back[i+2-j]
		seams+=rim.size()
	expect(matched and medium<full*.125,"mid range uses %d of %d triangles with %d tear edges shared across both levels"%[medium,full,seams])

func _circle(g):
	var grove=g.stands
	var key=Vector3i(0,Grove.FIR,0)
	var before=grove.blocks.get(key)
	var group=Grove.Batch.new()
	group.kind=Grove.FIR
	group.center=Vector3(4,0,4)
	var index=grove.shade.instance_count-1
	var reset=[]
	for p in [Vector3(4,0,4),Vector3(6,0,4),Vector3(5.9,0,5.9),Vector3(4,0,1.9)]:
		group.poses.append(Transform3D(Basis.IDENTITY,p))
		group.shades.append(Color(.31,.77,.26,.33))
		group.contacts.append(index)
		reset.append(grove.shade.get_instance_custom_data(index))
		index-=1
	grove.blocks[key]=group
	var area=Rect2(2.,2.,4.,4.)
	var removed=grove.cut(area,true)
	expect(removed.size()==2 and group.poses.size()==2 and group.poses[0].origin.x>5.89 and group.contacts.size()==2 and group.shades.size()==2,"circular impact includes the edge and leaves the square corner intact")
	grove.cut(area)
	expect(group.poses.size()==1 and is_equal_approx(group.poses[0].origin.z,1.9),"construction takes the full rectangular footprint")
	for j in reset.size(): grove.shade.set_instance_custom_data(grove.shade.instance_count-1-j,reset[j])
	if before: grove.blocks[key]=before
	else: grove.blocks.erase(key)

func _run(app,field):
	var slopes=true
	var stable=true
	var once=true
	var correct=true
	var revisions=true
	var moved=0
	var bridged=0
	var cloud=app.atmos.effects.billows
	for i in Woods.ORDER.size():
		for k in 3:
			var shot=Woods.new()
			root.add_child(shot)
			var c=Vector2(-71.1+4.6*i,88.81-17.*k)
			var radius=(k+1)*2.
			var patch=Land.new()
			root.add_child(patch)
			patch.study_from(field)
			shot.prepare(app,patch,c,radius,k*1.31+1.62,i)
			var b=shot.tree
			cloud.clear()
			patch.stamp(c,radius,minf(1.21,radius*.228))
			shot.start(2.,false)
			var start=b.planted
			var mid=b.planted
			var end=b.planted
			var t0=b.born+b.delay
			var t1=t0+b.duration
			var contact=-1
			var puffs=-1
			var last=b.crown
			for frame in range(234):
				var sec=t0+.021*frame
				shot.update_at(sec,Vector3.ZERO)
				if frame==1: start=b.crown
				if sec<t1:
					once=once and not b.grounded and cloud.plumes.is_empty()
					if sec<t0+b.duration*.51: mid=b.crown
					end=b.crown
				elif contact<0:
					contact=frame
					puffs=cloud.plumes.size()
					once=once and b.grounded and puffs==(4 if b.tree else 0)
					for p in cloud.plumes: once=once and p.start>=t1
				else: once=once and cloud.plumes.size()==puffs
				if b.tree and frame>0:
					correct=correct and b.stump.visible and b.cap.visible and b.cap.transform==b.crown and b.stump.transform==b.foot
				if frame%27==0:
					var freeze=[b.crown,b.foot,b.recoil,b.time,b.roll,cloud.plumes.size()]
					shot.update_at(sec,Vector3.ZERO)
					stable=stable and freeze==[b.crown,b.foot,b.recoil,b.time,b.roll,cloud.plumes.size()]
				stable=stable and b.crown.is_finite() and b.crown.basis.determinant()>0. and b.shell.transform==b.crown
				last=b.crown
				samples+=1
			stable=stable and b.finished and b.crown==last and last==b.resting and is_zero_approx(b.recoil)
			if b.tree:
				var a0=start.basis.y.angle_to(mid.basis.y)
				var a1=mid.basis.y.angle_to(end.basis.y)
				slopes=slopes and a1>a0*1.6 and b.anchor().distance_to(b.cut_end())>b.radius
				var least=INF
				for j in 4:
					var pt=b.cut_end().lerp(b.top(),float(j)/3.)
					var dif=pt.y-patch.height(Vector2(pt.x,pt.z))
					var skin=b.radius*(1.-j*.64/3.) if j in [1,2] else (b.radius*.935 if j==0 else maxf(b.radius*.56,b.height*.032))
					var gap=dif-skin
					least=minf(least,gap)
					min_contact=minf(min_contact,gap)
					contacts+=1
				slopes=slopes and not b.beam.is_empty()
				for joint in b.beam:
					var pt=b.settle+b.resting.basis*joint
					var gap=pt.y-patch.height(Vector2(pt.x,pt.z))-.003
					least=minf(least,gap)
					min_contact=minf(min_contact,gap)
					contacts+=1
				max_gap=maxf(max_gap,absf(least))
				if absf(least)>.022: print("Seat ",b.kind," R ",radius," gap ",least)
			elif b.kind==Grove.STONE:
				var least=INF
				for pt:Vector3 in Timber.Wood.get_meta(&"stone"):
					var rock=b.resting*pt
					var gap=rock.y-patch.height(Vector2(rock.x,rock.z))-.003
					least=minf(least,gap)
					min_contact=minf(min_contact,gap)
					contacts+=1
				max_gap=maxf(max_gap,absf(least))
			var before=b.resting
			var terrain_before=b.curve
			var hit=b.cut_end()
			var hit2=Vector2(hit.x,hit.z)
			patch.stamp(hit2,1.5,.39)
			shot.accept([],hit2,1.5,13.)
			shot.update_at(13.,Vector3.ZERO)
			# A straight stem can bridge a new hole. Even then the ground
			# under the branches and the root must follow the new surface.
			if b.resting!=before: moved+=1
			elif b.curve!=terrain_before: bridged+=1
			var changed=b.curve!=terrain_before and is_equal_approx(b.curve[0],patch.height(hit2))
			revisions=revisions and changed and b.finished and b.crown==b.resting and cloud.plumes.size()==puffs
			var previous=shot.pieces.size()
			shot.clear_plot(Rect2(b.location()-Vector2.ONE,2.*Vector2.ONE))
			revisions=revisions and previous==1 and shot.pieces.is_empty()
			shot.free()
			patch.free()
	expect(slopes and max_gap<.022 and min_contact>-.022,"fall accelerates then fits all %d terrain stations with worst contact %.2f mm"%[contacts,max_gap*1000.])
	expect(stable and correct,"%d motion frames, stable transforms through pause and attached cap through rebound"%samples)
	expect(once,"landing lifts dust exactly once and never before contact")
	expect(revisions and moved>=12 and moved+bridged==21,"rechecked all 21 later depressions, %d reseated, %d bridging a hole. New plots remove wood"%[moved,bridged])

func _play(g):
	var block
	for batch in g.stands.blocks.values():
		if batch.kind!=Grove.STONE and batch.kind!=Grove.HEDGE and batch.poses.size()>2:
			block=batch
			break
	if not block:
		expect(false,"vegetation on seeded map")
		return
	var piece=block.poses.back()
	var place=Vector2(piece.origin.x,piece.origin.z)
	var eye=piece.origin+Vector3.UP*4.
	var count=block.poses.size()
	g.stands.update(eye)
	g.land.stamp(place,2.,.46)
	g.impact(place,2.,19.,true)
	g.timber.update_at(19.,eye)
	var all=g.timber.pieces.size()
	var exact=false
	for p in g.timber.pieces:
		if p.planted==piece: exact=p.finished and p.shell.visible and p.stump.visible and p.lod==0
	expect(exact and block.poses.size()<count and g.timber.powder.plumes.is_empty(),"quiet discovery restores the exact tree at rest without fresh dust")
	g.timber.update_at(20.,eye+49.*Vector3.RIGHT)
	var distant=true
	for p in g.timber.pieces:
		if not p.tree: continue
		var key=Grove.KINDS[p.kind]
		distant=distant and p.lod==1 and p.stump.mesh==_mesh(key+"_heel_mid") and p.cap.mesh==_mesh(key+"_cap_mid")
		distant=distant and p.cap.visible and p.stump.visible and p.cap.transform==p.resting and p.stump.transform==p.start
	g.timber.update_at(21.,eye+100.*Vector3.RIGHT)
	for p in g.timber.pieces: distant=distant and p.lod==2 and (not p.stump or not p.stump.visible)
	g.timber.update_at(21.,eye+500.*Vector3.RIGHT)
	for p in g.timber.pieces: distant=distant and not p.group and p.lod==3
	g.timber.update_at(22.,eye)
	for p in g.timber.pieces: distant=distant and p.shell and p.lod==0 and p.shell.transform==p.resting and (not p.tree or (p.trim==0 and p.cap.mesh==_mesh(Grove.KINDS[p.kind]+"_cap")))
	g.impact(place,2.,27.)
	expect(distant and g.timber.pieces.size()==all,"sleep, LOD and return preserve fallen trees. Repeat impacts cannot duplicate them")
	g.building_pad(place,9.)
	expect(g.timber.pieces.is_empty(),"construction clears the stand without causing a second fall")

func exercise():
	Book.configure()
	var game=Match.new()
	game.setup({faction=0,region=1,weather=1,light=1,seed=172873,players=2,ffa=false})
	var field=Land.new()
	root.add_child(field)
	field.setup(game)
	var growth=Growth.new()
	root.add_child(growth)
	growth.setup(game,field,[])
	var effects=Powder.new()
	growth.timber.powder=effects
	var app={growth=growth,atmos={effects={billows=effects}},gfx={quality=1}}
	_seams()
	_range_meshes()
	_circle(growth)
	_run(app,field)
	effects.clear()
	_play(growth)
	growth.free()
	field.free()
	await process_frame
	print("END failures=",failures)
	quit(int(failures>0))
