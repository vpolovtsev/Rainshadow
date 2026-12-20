extends SceneTree
# [FICTIONAL] Mesh partitions, deterministic scatter and independent
# resettlement. Use a tilted test plane and a local second cut.
const Factory=preload("res://code/column.gd")
const Damage=preload("res://code/aftermath.gd")
const Rays=preload("res://code/rays/scene.gd")
var failures=0
var slope=Vector2(.122,-.18)
var land=Vector2(-61.27,15.83)
var change=Vector2.ZERO
var cut=false
var touchdowns=[]
var continuous=true
var highest_rise=.0
var peak_bag=.0

func _land(point,slide,radius,soft,offset):
	touchdowns.append([point,slide,radius,soft,offset])
	continuous=continuous and offset>0. and offset<=.0321 and radius>=.15 and radius<=1.13
	continuous=continuous and point.is_finite() and slide.length()<(.40 if soft else .60)

func _motion(cluster):
	for item in cluster.pieces:
		var lift=item.node.position.y-item.start.origin.y
		highest_rise=maxf(highest_rise,lift)
		if item.soft: peak_bag=maxf(peak_bag,lift)
		var phase=clampf((cluster.elapsed-item.delay)/item.flight,.0,1.)
		var key=item.node.get_instance_shader_parameter(&"loose")
		continuous=continuous and key!=null and is_equal_approx(key.w,(3. if item.torn else 1.)+phase)
	for frame in cluster.attached:
		var key=frame.get_instance_shader_parameter(&"loose")
		continuous=continuous and key!=null and key.w<=0. and key.w>=-1.
		if cluster.finished: continuous=continuous and key.w==0.

func height(p:Vector2):
	var h=3.47+(p-land).dot(slope)
	if cut and p.distance_to(change)<2.: h-=.56*(1.-smoothstep(.7,2.,p.distance_to(change)))
	return h

func expect(ok,label):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",label)

func _initialize(): call_deferred("exercise")

func _count(mesh,slots,target:Dictionary,factor:int):
	for i in slots.size():
		var slot=slots[i]
		target[slot]=target.get(slot,0)+mesh.surface_get_array_index_len(i)*factor

func _spawn(fleet,e):
	var unit=fleet.spawn(e)
	root.add_child(unit)
	unit.position=Vector3(land.x,0.,land.y)
	unit.rotation.y=e.yaw
	unit.place(e,self,.01,7.)
	return unit

func _pose(model):
	var result=[]
	for part in model.scatter.pieces: result.append(part.node.global_transform)
	return result

func _skin(unit,source):
	var panel=unit.sheet
	for s in panel.get_surface_count():
		var slot=panel.get_meta(&"slots")[s]
		var raw=source.surface_get_arrays(slot)
		var sheet=panel.surface_get_arrays(s)
		var pts=sheet[Mesh.ARRAY_VERTEX]
		var old=raw[Mesh.ARRAY_VERTEX]
		if pts.size()<old.size(): return false
		for key in [Mesh.ARRAY_TEX_UV,Mesh.ARRAY_COLOR,Mesh.ARRAY_TANGENT,Mesh.ARRAY_NORMAL]:
			if raw[key]==null: continue
			if sheet[key]==null or sheet[key].size()<raw[key].size(): return false
		# Separate imports can reorder vertices. Count the texture-seam
		# multiplicity at each original position and compare the maps.
		var counts={}
		for j in old.size():
			var point=pts[j]
			var uv=sheet[Mesh.ARRAY_TEX_UV][j] if sheet[Mesh.ARRAY_TEX_UV]!=null else Vector2.ZERO
			counts[[point,uv]]=counts.get([point,uv],0)+1
		for j in old.size():
			var uv=raw[Mesh.ARRAY_TEX_UV][j] if raw[Mesh.ARRAY_TEX_UV]!=null else Vector2.ZERO
			var key=[old[j],uv]
			if counts.get(key,0)<=0: return false
			counts[key]-=1
	var material=unit.body.get_node("FoldedPanels")
	for i in panel.get_surface_count():
		if material.get_active_material(i).shader.resource_path!="res://code/column/finish.gdshader": return false
	return true

func _limits(mesh):
	for s in mesh.get_surface_count():
		var shaped=mesh.surface_get_arrays(s)
		var vertices=shaped[Mesh.ARRAY_VERTEX]
		var tri=shaped[Mesh.ARRAY_INDEX]
		for k in range(0,tri.size(),3):
			for j in 3:
				var a=vertices[tri[k+j]]
				var b=vertices[tri[k+(j+1)%3]]
				if a.distance_to(b)>.1351: return false
	return true

# [FICTIONAL] Test the rendered bottom limit with the same road-space
# direction used by the shader, including pitched chassis and wheel spin.
func _casing(unit):
	var mesh=unit.wheels.multimesh.mesh
	if mesh!=unit.casing: return false
	var up=unit.carriage.global_basis.y
	var bounds=mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for hub in unit.hubs:
		var world=unit.carriage.global_transform*unit._hub_transform(hub)
		var along=world.basis.transposed()*up
		var axis=Vector2(along.y,along.z).normalized()
		var lowest=INF
		for v in bounds:
			var drop=-Vector2(v.y,v.z).dot(axis)
			var lifted=maxf(0.,drop-.822)*axis
			var p=world*(v+Vector3(0.,lifted.x,lifted.y))
			lowest=minf(lowest,p.y-height(Vector2(p.x,p.z)))
		if lowest<-.063 or lowest>.025:
			print("Casing contact mismatch ",unit.unit_id," ",lowest)
			return false
	return true

func _prime(unit):
	var scene=Rays.new()
	scene._eye=unit.global_position+Vector3.RIGHT*80.
	scene._request_plates(unit)
	var ok=scene._plate_queue.is_empty()
	scene._eye=unit.global_position
	scene._request_plates(unit)
	var expected=scene._plate_queue.size()
	scene._request_plates(unit)
	ok=ok and expected>4 and expected==scene._plate_queue.size()
	for i in 5: scene.additions.append({})
	scene._prime_plates()
	ok=ok and scene._plate_first==0
	scene.additions.clear()
	var early=scene._plate_queue[2]
	var key=scene._surface(early[0],early[1])
	var built=1
	for i in expected:
		scene.additions.clear()
		scene._prime_plates()
		ok=ok and scene.additions.size()<=3 and scene.instances.is_empty()
		built+=scene.additions.size()
		if scene._plate_queue.is_empty(): break
	scene.additions.clear()
	scene._request_plates(unit)
	ok=ok and scene._plate_queue.is_empty() and built==expected
	ok=ok and scene._surface(early[0],early[1])==key and scene.additions.is_empty()
	expect(ok,"Bounded preparation, early demand and no ghost instances for %d plates"%expected)

func exercise():
	var fleet=Factory.new()
	var damage=Damage.new()
	var view=Rays.new()
	var checked=0
	var fragments=0
	var vertices=0
	var fit=true
	var transferred=true
	var rigid=true
	var airborne=true
	var reset=true
	var reproducible=true
	var settled=true
	var lowest=1.
	var highest=-1.
	var packed=0
	var skins={}
	var contacts=0
	var panels=0
	var glass=0
	var shards=0
	var windows=0
	var folded=0
	var sheets=0
	var broken_kits=0
	var fixed_kits=0
	for series in [2,3,9,13,14,15]:
		for side in 4:
			var id=series*10+side
			var e={id=id,design=series,kind=mini(9,series),faction=side,air=false,hp=20.,max_hp=40.,
				strikes=3,yaw=.77*id,vel=Vector2.ZERO}
			var unit=_spawn(fleet,e)
			var source=unit.body.mesh
			var pack=unit.salvage
			var slots=pack.get_meta(&"stripped")
			expect(unit.scatter==null and slots.size()==(4 if series==13 else 3) and pack.get_meta(&"notice").begins_with("[FICTIONAL]"),"body %d keeps full trim before loss"%id)
			var counts={}
			var original={}
			for slot in slots:
				original[slot]=unit.body.get_active_material(slot)
				counts[slot]=-source.surface_get_array_index_len(slot)
			var apertures=pack.get_meta(&"apertures",{})
			for slot in apertures:
				transferred=transferred and original[slot].get_shader_parameter("glass")
				counts[slot]+=apertures[slot]
			_count(pack,pack.get_meta(&"slots"),counts,1)
			for mesh in pack.get_meta(&"pieces"): _count(mesh,mesh.get_meta(&"slots"),counts,1)
			for n in counts.values(): transferred=transferred and n==0
			var start=unit.carriage.global_transform
			if id==130:
				_prime(unit)
				view._rigid(unit)
				expect(view._mobile.has(unit.get_instance_id()),"live geometry in scene cache")
			damage.wreck(unit,e)
			unit.rest_on(self)
			var cluster=unit.scatter
			if unit.body.has_node("Cabin"):
				if _skin(unit,source): panels+=1
				if not skins.has(unit.sheet): skins[unit.sheet]=_limits(unit.sheet)
				glass+=1
				var interior=unit.body.get_node("Cabin").mesh
				windows+=interior.get_meta("windows")
				shards+=interior.get_meta("shards")
				transferred=transferred and not apertures.is_empty() and series>=9
			var total=cluster.pieces.size()
			fragments+=total
			if series==3:
				if total>=12 and total<=19: checked+=1
			elif series==13:
				var lost=cluster.pieces.filter(func(o): return o.node.mesh.has_meta(&"bracket")).size()
				var held=cluster.retained.size()
				var kits=4 if id==131 else 6
				if total>=6 and total<=10 and lost>=2 and held>0 and lost+held==kits: checked+=1
				broken_kits+=lost
				fixed_kits+=held
			elif total>=6 and total<=10: checked+=1
			for slot in slots:
				transferred=transferred and unit.body.get_active_material(slot).shader.resource_path.ends_with("stripped.gdshader")
			for part in cluster.pieces:
				var mesh=part.node.mesh
				var map=mesh.get_meta(&"slots")
				for j in mesh.get_surface_count():
					transferred=transferred and original[map[j]]==part.node.get_active_material(j)
				transferred=transferred and part.node.global_position.distance_to(start*part.pivot)<.0001
				if part.soft: packed+=1
				if part.torn: sheets+=1
			if id==130:
				view.instances.clear()
				view._rigid(unit)
				var refs=view._mobile[unit.get_instance_id()]
				var live=0
				var folded_panels=0
				var loose=0
				for ref in refs:
					if ref.node.get_parent()==cluster: loose+=1
					if ref.node==unit.body: live+=1
					if ref.node.name=="FoldedPanels": folded_panels+=1
				expect(loose>=total and live==0 and folded_panels==unit.sheet.get_surface_count() and folded_panels==source.get_surface_count()-slots.size()-unit.mount.design.groups[1].size()-unit.mount.design.groups[2].size(),"ray geometry replaces the original shell once")
			var prior=touchdowns.size()
			cluster.landed.connect(_land)
			var release=_pose(unit)
			_motion(cluster)
			unit.fall(.295)
			var moving=_pose(unit)
			for i in total:
				airborne=airborne and moving[i].origin.distance_to(release[i].origin)>.11
				rigid=rigid and absf(moving[i].basis.determinant()-1.)<.0002
			unit.fall(0.)
			rigid=rigid and _pose(unit)==moving
			for i in 44:
				unit.fall(.032)
				_motion(cluster)
			continuous=continuous and touchdowns.size()-prior==total
			for part in cluster.pieces:
				var toe=cluster.home+cluster.right*part.toe.x+cluster.back*part.toe.y
				var found=0
				for j in range(prior,touchdowns.size()):
					if touchdowns[j][0].is_equal_approx(toe): found+=1
				continuous=continuous and found==1
			var end=_pose(unit)
			for part in cluster.pieces:
				if part.node.mesh.has_meta(&"torn") and part.node.basis.determinant()<.8: folded+=1
				var offset=INF
				var pose=part.node.global_transform
				var landed=part.node.mesh
				if part.torn:
					landed=part.node.mesh.get_meta(&"gathered")
					continuous=continuous and part.node.get_meta(&"rest_mesh")==landed
					for i in landed.get_surface_count():
						var data=part.node.mesh.surface_get_arrays(i)
						var end_points=landed.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
						continuous=continuous and data[Mesh.ARRAY_CUSTOM0].to_byte_array().to_vector3_array()==end_points
						continuous=continuous and data[Mesh.ARRAY_INDEX]==landed.surface_get_arrays(i)[Mesh.ARRAY_INDEX]
						for n in data[Mesh.ARRAY_CUSTOM1].to_byte_array().to_vector3_array():
							continuous=continuous and n.is_normalized()
				for i in landed.get_surface_count():
					for v in landed.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
						var p=pose*v
						offset=minf(offset,p.y-height(Vector2(p.x,p.z)))
						vertices+=1
				fit=fit and offset>-.009 and offset<.003
				lowest=minf(lowest,offset)
				highest=maxf(highest,offset)
			unit.rest_on(self)
			unit.fall(15.)
			settled=settled and cluster.finished and end==_pose(unit)
			if not unit.belts and _casing(unit): contacts+=1
			var clone=_spawn(fleet,e)
			damage.wreck(clone,e)
			clone.rest_on(self)
			clone.scatter.landed.connect(_land)
			for j in 59: clone.fall(.005)
			var other=_pose(clone)
			for j in total:
				continuous=continuous and other[j].is_equal_approx(moving[j])
			clone.fall(8.)
			reproducible=reproducible and end==_pose(clone)
			clone.free()
			var first=end[0].origin
			change=Vector2(first.x,first.z)
			cut=true
			unit.rest_on(self)
			var after=_pose(unit)
			reset=reset and after[0].origin.y<first.y-.03
			for i in total:
				var p=Vector2(end[i].origin.x,end[i].origin.z)
				if p.distance_to(change)>4.: reset=reset and end[i]==after[i]
			cut=false
			unit.rest_on(self)
			reset=reset and _pose(unit)==end
			unit.replay(self)
			continuous=continuous and _pose(unit)==release
			for item in cluster.pieces:
				continuous=continuous and not item.node.has_meta(&"rest_mesh")
			unit.fall(10.)
			continuous=continuous and _pose(unit)==end
			unit.free()
	expect(continuous and touchdowns.size()==fragments,"%d synchronized first contacts, no repeat after quiet reveal, pause or later cut"%touchdowns.size())
	print("Peak rise ",highest_rise," soft ",peak_bag)
	expect(highest_rise<1.15 and peak_bag<.7,"low loose trim and packed bundles")
	expect(checked==24 and fragments>170 and packed>48,"%d pieces in %d variants including %d fabric pieces"%[fragments,checked,packed])
	expect(transferred,"all trim faces, poses, materials and removed glass accounted for")
	expect(broken_kits>=8 and fixed_kits>=4 and broken_kits+fixed_kits==22,"%d patrol fittings detached, %d held"%[broken_kits,fixed_kits])
	expect(folded==sheets and sheets>=11,"%d torn sections flatten at rest"%folded)
	expect(panels==16 and skins.size()==12 and not skins.values().has(false),"twelve sheets retain original positions and UVs across %d variants"%panels)
	expect(contacts==16,"all collapsed rims sit on the slope")
	expect(glass==16 and windows>=96 and shards>1400,"%d cabins with %d real apertures and %d edge chips"%[glass,windows,shards])
	expect(rigid and airborne,"outward tumble and no motion while frozen")
	print("Ground separation ",lowest," to ",highest)
	expect(fit,"contacts checked against all %d vertices on tilted ground"%vertices)
	expect(settled and reproducible,"stable final placement across playback rates and quiet reveals")
	expect(reset,"a later change lowers the near pieces and leaves distant ones still")
	expect(view._mobile.is_empty(),"removal retires the ray geometry cache")
	print("END failures=",failures)
	quit(failures)
