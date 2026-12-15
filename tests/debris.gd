extends SceneTree
# [FICTIONAL] Shared terrain lookup, loose fragments, and repeat edits.
const Field=preload("res://code/terrain.gd")
const Match=preload("res://code/match.gd")
const Book=preload("res://code/book.gd")
const Chips=preload("res://code/atmos/fragments.gd")
var failures=0

# The dummy display cannot read MultiMesh buffers back. Observe the same
# poses used for both first placement and later ground contact updates.
class Scatter extends Chips:
	var poses:Array[Transform3D]=[]
	var tracks=PackedColorArray()
	var hops=[]
	func _kick(mm:MultiMesh,i:int,pose:Transform3D,cue:Color):
		hops.append([i,pose,cue])
		super._kick(mm,i,pose,cue)
	func _rest(sample:Vector2,offset:Vector3,base:float,basis:Basis,soil:bool) -> Transform3D:
		var pose=super._rest(sample,offset,base,basis,soil)
		poses.append(pose)
		return pose
	func _put(mm:MultiMesh,i:int,pose:Transform3D,color:Color,trajectory:Color):
		tracks.append(trajectory)
		super._put(mm,i,pose,color,trajectory)

func expect(ok,label):
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures+=1

func _initialize(): call_deferred("exercise")

func exercise():
	Book.configure()
	var sim=Match.new()
	sim.setup({faction=0,region=0,weather=1,light=1,seed=17091,players=2,ffa=false})
	var field=Field.new()
	root.add_child(field)
	field.setup(sim)
	fragments(field)
	crossings(field)
	paving(field)
	lookup(field)
	field.free()
	quit(failures)

func fragments(t):
	var chips=Scatter.new()
	root.add_child(chips)
	chips.setup(t)
	var center=Vector2(-231.,-13.)
	t.stamp(center,4.,.912)
	for family in ["earth","timber","stone","metal"]:
		var ok=true
		var counts=[]
		for quality in 3:
			chips.poses.clear()
			chips.tracks.clear()
			chips.scatter(center,4.,family,12.,quality,true)
			var patch=chips.patches.back()
			var n=patch.node.multimesh.instance_count
			counts.append(n)
			ok=ok and n==chips.poses.size() and n==chips.tracks.size() and n==patch.offsets.size() and n==patch.bases.size()
			var angled=0
			for i in n:
				var pose=chips.poses[i]
				var off=patch.offsets[i]
				var q=center+Vector2(off.x,off.z)
				var difference=pose.origin.y+patch.node.position.y-t.height(q)-off.y
				var original:Basis=patch.bases[i]
				var span=original.y.length()
				ok=ok and pose.is_finite() and pose.basis.determinant()>0. and is_equal_approx(pose.basis.y.length(),span)
				ok=ok and pose.origin.x==off.x and pose.origin.z==off.z and patch.node.custom_aabb.has_point(pose.origin)
				var min_flight=.294 if patch.soil else .429
				var max_flight=1.137 if patch.soil else 1.251
				ok=ok and chips.tracks[i].a>=min_flight and chips.tracks[i].a<=max_flight
				if patch.soil:
					ok=ok and difference<=.00002 and difference>-(span*.421+.0171)
					if not original.is_equal_approx(pose.basis): angled+=1
				else:
					ok=ok and absf(difference)<.00002 and original==pose.basis
			if family=="earth":
				ok=ok and angled>0 and n==[73,327,489][quality]
		expect(ok and counts[0]<counts[1] and counts[1]<counts[2],family+" landed transforms, scale, motion and quality counts "+str(counts))
	chips.poses.clear()
	chips.resettle(center+Vector2(29.,0.),4.)
	expect(chips.poses.is_empty(),"remote edits leave fragments alone")
	chips.resettle(center,6.)
	var old=chips.poses.duplicate()
	chips.poses.clear()
	t.stamp(center+Vector2(3.,0.),3.,.9)
	chips.resettle(center,6.)
	var moved=0
	var steady=0
	for i in old.size():
		var dy=absf(chips.poses[i].origin.y-old[i].origin.y)
		if dy>.12: moved+=1
		if dy<.0001: steady+=1
	var second=chips.poses.duplicate()
	chips.poses.clear()
	chips.resettle(center,6.)
	expect(moved>20 and steady>20 and second==chips.poses,"another cut moves only local debris and repeating settlement adds no tilt")
	chips.free()

func crossings(field):
	var chips=Scatter.new()
	root.add_child(chips)
	chips.setup(field)
	var center=Vector2(-231.,-13.)
	chips.scatter(center,4.,"earth",5.,2,false)
	var batch=chips.patches.back()
	var loose=chips.crumbs
	var id=30
	var anchor:Vector3=batch.offsets[id]
	var p=center+Vector2(anchor.x,anchor.z)
	var strip=[p-Vector2(.34,.0),p+Vector2(.34,.0)]
	loose.wheel(chips,strip,.66,5.5)
	loose.sweep(chips,strip[0],strip[1],.47,.61,6.6)
	loose.sweep(chips,p+Vector2(0.,28.),p+Vector2(.0,28.6),.47,.0,6.7)
	expect(chips.hops.is_empty(),"unsettled, raised and remote contacts never move loose material")
	var original=chips.poses.duplicate()
	loose.wheel(chips,strip,.66,6.8)
	var count=loose.kicked
	var good=count>0
	var moved=false
	for hop in chips.hops:
		var i=hop[0]
		var cue:Color=hop[2]
		var pose:Transform3D=hop[1]
		moved=moved or i==id
		var shift=Vector3(cue.r,cue.g,cue.b)
		good=good and pose.is_finite() and pose.basis.determinant()>0. and is_equal_approx(cue.a,-7.8)
		good=good and (pose.origin+shift).distance_to(original[i].origin)<.00002
		good=good and is_equal_approx(pose.basis.y.length(),.72*original[i].basis.y.length())
		good=good and absf(pose.origin.z+center.y-p.y)>.33
	loose.wheel(chips,strip,.66,7.)
	expect(good and moved and count==loose.kicked,"wheels push each contacted clod to the shoulder once, preserving its launch position")
	chips.poses.clear()
	chips.resettle(center,9.)
	for hop in chips.hops: good=good and chips.poses[hop[0]].is_equal_approx(hop[1])
	expect(good,"re-settlement retains all secondary landings")
	field.stamp(p,1.6,.7)
	chips.poses.clear()
	chips.resettle(center,9.)
	var new_y=chips.poses[id].origin.y
	var new_p=center+Vector2(batch.offsets[id].x,batch.offsets[id].z)
	expect(absf(new_y+batch.node.position.y-field.height(new_p))<.14,"new terrain cuts follow the displaced resting points")
	loose.instant=true
	loose.sweep(chips,center-Vector2(7.,.5),center+Vector2(7.,.5),1.5,0.,8.)
	expect(loose.kicked>count and chips.hops.back()[2].a==-.25,"paused previews retain the landing without playing the bounce")
	loose.retire(batch)
	expect(loose.cells.is_empty(),"retiring the last patch releases the spatial index")
	chips.free()

func texel(table:Image,i:int) -> Color:
	return table.get_pixel(i&255,i>>8)

func paving(field):
	var chips=Chips.new()
	root.add_child(chips)
	chips.setup(field)
	var center=Vector2(14.8,.0)
	expect(field.soft_ground(center)<.01,"center of the shared paved ring")
	field.stamp(center,3.2,.51)
	var counts=[]
	var lips=[]
	var seated=true
	var safe=true
	var stable=true
	var first=Time.get_ticks_usec()
	for tier in 3:
		chips.scatter(center,3.2,"metal",13.,tier,tier==2)
		var patch=chips.patches.back()
		if not tier:
			safe=safe and not patch.has("paving") and not patch.has("seal")
			continue
		if not patch.has("paving"):
			safe=false
			continue
		if patch.has("seal"):
			var lip=patch.seal
			var n=lip.spots.size()
			lips.append(n)
			seated=seated and lip.layer.multimesh.instance_count==n and lip.layer.get_parent()==patch.node
			seated=seated and lip.layer.multimesh.mesh.surface_get_array_len(0)>3000
			for slab in lip.spots:
				var basis=chips.asphalt.seal.seat(field,patch.node.position,slab)
				var nose=(basis*Vector3(.0,.0,.377))+patch.node.position
				var heel=(basis*Vector3(.0,-.14,-.211))+patch.node.position
				seated=seated and basis.is_finite() and basis.basis.determinant()>.01
				seated=seated and nose.y>field.height(Vector2(nose.x,nose.z))-.08 and heel.y<field.height(Vector2(heel.x,heel.z))+.03
				seated=seated and lip.layer.custom_aabb.has_point(basis.origin) and field.soft_ground(slab.at)<.19
		var layer=patch.paving.layer
		var spots=patch.paving.spots
		counts.append(spots.size())
		var geometry=layer.multimesh.mesh
		safe=safe and layer.multimesh.instance_count==spots.size() and layer.get_parent()==patch.node
		safe=safe and geometry.surface_get_array_len(0)==18*8*3
		var large=0
		for piece in spots:
			var pose=chips.asphalt._seat(field,patch.node.position,piece)
			safe=safe and pose.is_finite() and pose.basis.determinant()>.000001
			var delta=patch.node.position.y+pose.origin.y-field.height(piece.at)
			safe=safe and delta>-.062 and delta<.032 and layer.custom_aabb.has_point(pose.origin)
			if piece.extent.z>.2: large+=1
		safe=safe and large>=9
	var last=chips.patches.back()
	print("Vehicle and road scatter in all tiers took ",Time.get_ticks_usec()-first," us")
	expect(safe and counts.size()==2 and counts[1]>counts[0] and counts[0]>73,"sealed road carries closed, tilted cap pieces on both higher tiers "+str(counts))
	expect(seated and lips.size()==2 and lips.min()>1,"A broken course projects past the road edge on High and Cinematic "+str(lips))
	if last.has("paving"):
		var spots=last.paving.spots
		var here=spots[0].at
		var far=[]
		for piece in spots:
			if piece.at.distance_to(here)>3.2: far.append([piece,chips.asphalt._seat(field,last.node.position,piece)])
		field.stamp(here,1.55,.76)
		chips.resettle(here,1.55)
		var sunk=0
		for piece in spots:
			if not piece.active: sunk+=1
		for pair in far:
			stable=stable and pair[0].active and chips.asphalt._seat(field,last.node.position,pair[0])==pair[1]
		expect(not spots[0].active and sunk>1 and stable and far.size()>19,"later cut retires %d unsupported pieces and preserves %d remote poses"%[sunk,far.size()])
	if last.has("seal"):
		var old=last.seal.spots
		var slab=old.back()
		field.stamp(slab.at,1.45,.81)
		chips.resettle(slab.at,1.45)
		var live=old.filter(func(s): return s.active)
		expect(not slab.active and live.size()<old.size() and not live.is_empty(),"Only the surviving lip stays seated after a repeat cut")
	var meadow=Vector2.INF
	for x in 53:
		var spot=Vector2(184.+x*1.81,161.)
		if field.soft_ground(spot)<.9: continue
		var bare=true
		for j in 20:
			if field.soft_ground(spot+Vector2.from_angle(j*TAU/20.)*4.)<.8: bare=false
		if bare:
			meadow=spot
			break
	if meadow.is_finite():
		field.stamp(meadow,2.,.5)
		chips.scatter(meadow,2.,"earth",23.,2,true)
	expect(meadow.is_finite() and not chips.patches.back().has("paving") and not chips.patches.back().has("seal"),"rural soil has no asphalt cap")
	chips.free()

func lookup(t):
	var rng=RandomNumberGenerator.new()
	rng.seed=7901
	var samples=PackedVector2Array()
	for center in [Vector2(-16.,-16.),Vector2(16.,16.),Vector2(32.,-32.)]:
		for i in 58:
			var p=center+Vector2(rng.randf_range(-16.,16.),rng.randf_range(-16.,16.))
			var r=rng.randf_range(.51,4.95)
			t.stamp(p,r,r*.228)
			samples.append(p)
		for x in range(-4,5):
			for z in range(-4,5):
				var point=center+Vector2(x*4.,z*4.)
				for off in [-.00001,0.,.00001]:
					samples.append(point+Vector2(off,-off))
		for i in 1600:
			samples.append(center+Vector2(rng.randf_range(-23.,23.),rng.randf_range(-23.,23.)))
	var table=t._stamp_table()
	var same=true
	var checked=0
	var cost=0
	var compact=0
	var nested=0
	var empty=PackedVector4Array()
	var cache=t._subwork
	t._subwork={}
	var all=PackedFloat32Array()
	for p in samples: all.append(t.height(p))
	t._subwork=cache
	var digest=PackedFloat32Array()
	for p in samples:
		digest.append(t.height(p))
		var cell=t._cell(p)
		var row=texel(table,cell)
		var choices:PackedVector4Array=t._work.get(cell,empty)
		var candidates:PackedVector4Array=choices
		if row.b>0.:
			nested+=1
			var part=(floori(p.x*.25)&7)+((floori(p.y*.25)&7)<<3)
			row=texel(table,int(row.b)+part)
			candidates=t._subwork[cell][part]
		cost+=choices.size()
		compact+=candidates.size()
		same=same and int(row.g-row.r)==candidates.size()
		for j in candidates.size():
			var c=texel(table,int(row.r)+j)
			same=same and Vector4(c.r,c.g,c.b,c.a)==candidates[j]
			checked+=1
	expect(nested>1000 and compact<cost*.45,"dense cells skip distant shapes on both sides of the origin")
	expect(same and checked>3000,"shader table matches "+str(checked)+" entries including 4 m edges and negative coordinates")
	expect(all==digest,"all "+str(all.size())+" heights match unsplit histories exactly")
	t._publish_stamps()
	expect(t._work_map.get_height()==table.get_height() and not t._work_dirty,"updated texture keeps all rows after expansion")

