extends SceneTree
# [FICTIONAL] Separate authored luggage, cloth and loose panels at welded seams.
# Keep the expensive painted shell in its original single shared mesh.
const Fleet=preload("res://code/column.gd")
const CACHE="res://.work/break36/"
const OUT="res://assets/units/column/salvage/"
var depot=Fleet.new()
var cloth_only="--cloth-only" in OS.get_cmdline_user_args()

func _initialize():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CACHE))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var chosen=PackedStringArray()
	for arg in OS.get_cmdline_user_args():
		if arg.is_valid_int(): chosen.append(arg)
	if not cloth_only and chosen.is_empty(): _casing()
	var report={}
	for series in [2,3,9,13,14,15]:
		for team in 4:
			var key=series*10+team
			if chosen.is_empty() or chosen.has(str(key)): report[key]=_build(key)
	FileAccess.open(CACHE+"loose.json",FileAccess.WRITE).store_string(JSON.stringify(report))
	quit()

func _casing():
	var casing=preload("res://pipeline/column/casing.gd").new().build(depot._mesh("tyre"))
	var result=ResourceSaver.save(casing,OUT+"rim.res",ResourceSaver.FLAG_COMPRESS)
	assert(result==OK,"Cannot write collapsed casing")

func _islands(arrays:Array):
	return preload("res://pipeline/column/islands.gd").groups(arrays)

# [FICTIONAL] A continuous canvas top would otherwise fall as a single
# rigid tent. Separate panels on existing triangle edges, with a wandering
# tear between them. The long hems use the same breaks as the cloth.
func _panels(item,verts):
	var box:AABB=item.box
	if box.size.length()<2.86 or box.size.z<1.95: return [item]
	var width=2 if box.size.x>1.7 else 1
	var length=clampi(ceili(box.size.z/1.81),2,3)
	var cells={}
	for k in range(0,item.faces.size(),3):
		var a=item.faces[k]
		var b=item.faces[k+1]
		var c=item.faces[k+2]
		var p=(verts[a]+verts[b]+verts[c])/3.
		var x=p.x+.078*sin(7.*p.z+2.8*p.y)+.014*cos(37.*p.z)
		var z=p.z+.055*cos(6.*p.y+4.*p.x)+.021*sin(17.*p.x)
		var col=1 if width>1 and x>box.get_center().x else 0
		var row=clampi(floori((z-box.position.z)/box.size.z*length),0,length-1)
		var key=col+width*row
		if not cells.has(key):
			cells[key]={box=AABB(verts[a],Vector3.ZERO),faces=[],slot=item.slot,torn=true}
		var panel=cells[key]
		panel.box=panel.box.expand(verts[a]).expand(verts[b]).expand(verts[c])
		panel.faces.append_array([a,b,c])
	return cells.values()

# [FICTIONAL] Art-directed ties. A buckle travels with its pack, a rack
# stays in one piece, and a handful of detached sheets changes the outline.
func _group(base):
	return {box=base.box,islands=[base]}

func _attach(groups,item,reach:float) -> bool:
	var winner={}
	var best=reach
	var p=item.box.get_center()
	for group in groups:
		# Never bridge a joint with attachments, even on a very low turret.
		if item.get("chassis",false)!=group.islands[0].get("chassis",false): continue
		var a:AABB=group.box
		var separation=(p-a.get_center()).abs()-a.size*.5
		var d=separation.max(Vector3.ZERO).length()+.08*p.distance_to(a.get_center())
		if d<best and a.merge(item.box).size.length()<maxf(2.85,a.size.length()+.20):
			best=d
			winner=group
	if winner.is_empty(): return false
	winner.box=winner.box.merge(item.box)
	winner.islands.append(item)
	return true

# [FICTIONAL] Break whole welded fittings loose. Keep steps with their
# struts and tread strips, mirror glass with the casing, tools in their
# brackets. All points in trimLower on a patrol belong to one such kit.
func _bracket(key:int,item,kits:Dictionary):
	var p:Vector3=item.box.get_center()
	var k=0
	if key==130: k=2 if p.z>2. else int(p.y>1.376)
	elif key==131: k=int(p.z>.0)
	else: k=2 if p.z>1.8 else int(p.z>.0)
	var index=k*2+int(p.x>.0)
	if kits.has(index):
		var group=kits[index]
		group.box=group.box.merge(item.box)
		group.islands.append(item)
	else:
		kits[index]=_group(item)
		kits[index].bracket=index

func _split(key,cloth:Array,trim:Array):
	var gun=key in [30,31,32,33]
	var soft=[]
	var hard=[]
	var retained=[]
	var extras=[]
	cloth.sort_custom(func(a,b):return a.box.size.length_squared()>b.box.size.length_squared())
	for item in cloth:
		if item.has("torn") and item.faces.size()>=810 and soft.size()<6:
			soft.append(_group(item))
		elif item.faces.size()>=810:
			if not _attach(soft,item,.108):
				if soft.size()<6: soft.append(_group(item))
				else: extras.append(item)
		else: extras.append(item)
	for item in extras:
		if not _attach(soft,item,.18): retained.append(item)
	var rack={}
	var choices=[]
	var kits={}
	extras=[]
	for item in trim:
		var p:Vector3=item.box.get_center()
		var size:Vector3=item.box.size
		if key/10==13 and item.has("chassis"):
			_bracket(key,item,kits)
			continue
		if item.has("socket"):
			retained.append(item)
			continue
		if size.length()<.54 and _attach(soft,item,.092): continue
		if key==90 and p.y>1.966 and absf(p.x)<.935 and p.z>-.61 and p.z<.83:
			if rack.is_empty():
				rack=_group(item)
				hard.append(rack)
			else:
				rack.islands.append(item)
				rack.box=rack.box.merge(item.box)
			continue
		if size.length()>2.52 or p.y<.48:
			retained.append(item)
			continue
		# Broad side panels can release on either side. Smaller stowed
		# boxes and hand rails use their own centres of mass on the gun rigs.
		if size.length()>(.343 if gun else .46):
			# Prefer flat external plates over narrow wire and little fittings.
			var span:float=size[size.max_axis_index()]
			var broad:float=size.x+size.y+size.z-span
			item.weight=(.18+broad)*sqrt(span)*(.81+minf(1.,absf(p.x)*.83))
			if p.y<.86 and absf(p.x)<.91: item.weight*=.02
			choices.append(item)
		else: extras.append(item)
	choices.sort_custom(func(a,b):return a.weight>b.weight)
	var maximum=mini(16,19-soft.size()) if gun else mini(6,10-soft.size())
	for item in choices:
		if _attach(hard,item,.113 if gun else .185): continue
		if hard.size()<maximum: hard.append(_group(item))
		else: extras.append(item)
	for item in extras:
		if not _attach(hard,item,.153): retained.append(item)
	if key/10==13:
		assert(kits.size()==(4 if key==131 else 6))
		for i in kits.size(): hard.append(kits[i])
	return [retained,soft+hard]

# [FICTIONAL] For each possible resting side store a sparse envelope of
# genuine contact vertices. This also handles a U-shaped frame on a slope.
# [FICTIONAL] An angled plate may be thinner than every axis of its
# bounding box. Test the straight edges of all three projected silhouettes
# offline. A rolled lip, handles and bolts are included in every span.
func _bedding(points:PackedVector3Array,thickness:float,original:Vector3):
	var shortest=thickness*.91
	var chosen=original
	for i in 3:
		var u=(i+1)%3
		var v=(i+2)%3
		var face=PackedVector2Array()
		for p in points: face.append(Vector2(p[u],p[v]))
		var hull=Geometry2D.convex_hull(face)
		for j in range(1,hull.size()):
			var edge=hull[j]-hull[j-1]
			if edge.length_squared()<.000625: continue
			var normal=edge.orthogonal().normalized()
			var top=-INF
			var bottom=INF
			for p in hull:
				var level=normal.dot(p)
				top=maxf(top,level)
				bottom=minf(bottom,level)
			if top-bottom>=shortest: continue
			shortest=top-bottom
			chosen=Vector3.ZERO
			chosen[u]=normal.x
			chosen[v]=normal.y
			if chosen[chosen.abs().max_axis_index()]<0.: chosen=-chosen
	return chosen

func _supports(mesh:ArrayMesh,angled:bool):
	var gathered=mesh.has_meta(&"torn")
	var shape:Mesh=mesh.get_meta(&"gathered",mesh)
	var size:Vector3=shape.get_aabb().size
	var axis=mesh.get_meta(&"fold_axis",size.min_axis_index())
	var u=(axis+1)%3
	var v=(axis+2)%3
	var low={}
	var high={}
	var basis=Basis.IDENTITY
	var points=PackedVector3Array()
	for i in shape.get_surface_count(): points.append_array(shape.surface_get_arrays(i)[Mesh.ARRAY_VERTEX])
	if angled and not gathered and size[axis]>.14:
		var normal=_bedding(points,size[axis],basis[axis])
		if not normal.is_equal_approx(basis[axis]):
			mesh.set_meta(&"bedding",normal)
			basis=Basis(Quaternion(basis[axis],normal))
			var inverse=basis.transposed()
			var projected=AABB(inverse*points[0],Vector3.ZERO)
			for p in points: projected=projected.expand(inverse*p)
			size=projected.size
	var step=Vector2(5./maxf(.01,size[u]),5./maxf(.01,size[v]))
	if gathered: step*=2.
	for p in points:
		var cell=Vector2i((Vector2(p.dot(basis[u]),p.dot(basis[v]))*step).floor())
		if not low.has(cell) or low[cell].dot(basis[axis])>p.dot(basis[axis]): low[cell]=p
		if not high.has(cell) or high[cell].dot(basis[axis])<p.dot(basis[axis]): high[cell]=p
	mesh.set_meta(&"below",PackedVector3Array(low.values()))
	mesh.set_meta(&"above",PackedVector3Array(high.values()))
	mesh.set_meta(&"short_axis",axis)

func _mesh(islands,streams,pivot:Vector3):
	var part=ArrayMesh.new()
	var slots=PackedInt32Array()
	for slot in streams:
		var arrays=streams[slot]
		var verts=PackedVector3Array()
		var normals=PackedVector3Array()
		var uvs=PackedVector2Array()
		var colors=PackedColorArray()
		var indices=PackedInt32Array()
		var remap={}
		for item in islands:
			if slot!=item.slot: continue
			for id in item.faces:
				if not remap.has(id):
					remap[id]=verts.size()
					verts.append(arrays[Mesh.ARRAY_VERTEX][id]-pivot)
					normals.append(arrays[Mesh.ARRAY_NORMAL][id])
					if arrays[Mesh.ARRAY_TEX_UV]!=null: uvs.append(arrays[Mesh.ARRAY_TEX_UV][id])
					if arrays[Mesh.ARRAY_COLOR]!=null: colors.append(arrays[Mesh.ARRAY_COLOR][id])
				indices.append(remap[id])
		if verts.is_empty(): continue
		var surface=[]
		surface.resize(Mesh.ARRAY_MAX)
		surface[Mesh.ARRAY_VERTEX]=verts
		surface[Mesh.ARRAY_NORMAL]=normals
		if not uvs.is_empty(): surface[Mesh.ARRAY_TEX_UV]=uvs
		if not colors.is_empty(): surface[Mesh.ARRAY_COLOR]=colors
		surface[Mesh.ARRAY_INDEX]=indices
		part.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,surface)
		slots.append(slot)
	part.set_meta(&"slots",slots)
	part.set_meta(&"pivot",pivot)
	return part

func _build(key:int):
	var mesh=depot._mesh("body%d"%key)
	if not cloth_only and (key in range(90,94) or key in range(130,134) or key in range(140,144)):
		var press=preload("res://pipeline/column/press.gd").new()
		var result=ResourceSaver.save(press.shell(mesh),OUT+"sheet%d.res"%key,ResourceSaver.FLAG_COMPRESS)
		assert(result==OK,"Cannot write subdivided sheets")
	var streams={}
	var cab=preload("res://pipeline/column/interior.gd").new()
	cab.rng.seed=key*19073
	var lenses=[]
	var openings={}
	var trim=[]
	var cloth=[]
	var total=0
	for i in mesh.get_surface_count():
		var label=mesh.surface_get_material(i).resource_name
		if not label.begins_with("trim") and not label.begins_with("textile") and not label.begins_with("glazing"): continue
		var arrays=mesh.surface_get_arrays(i)
		streams[i]=arrays
		var parts=_islands(arrays)
		for item in parts:
			item.slot=i
			if label=="trimLower": item.chassis=true
			# The base pins stay with the patrol windshield even if the
			# two blades and both arms detach alongside the luggage.
			if key/10==13 and label=="trim" and absf(arrays[Mesh.ARRAY_TEX_UV][item.faces[0]].y+30.)<.1:
				item.socket=true
			total+=item.faces.size()
		if label.begins_with("glazing"):
			for item in parts:
				if item.box.get_center().y>1.4:
					cab.rim(arrays,item)
					total-=item.faces.size()
					openings[i]=openings.get(i,0)+item.faces.size()
				else: lenses.append(item)
		elif label.begins_with("textile"):
			for item in parts: cloth.append_array(_panels(item,arrays[Mesh.ARRAY_VERTEX]))
		else: trim.append_array(parts)
	var split=_split(key,cloth,trim)
	split[0].append_array(lenses)
	var frame=_mesh(split[0],streams,Vector3.ZERO)
	if not openings.is_empty():
		var donor=Fleet.DONORS[key/10][key%10] if Fleet.DONORS.has(key/10) else key
		cab.cabin(donor)
		assert(cab.shards>0 and cab.openings>0)
		frame.set_meta(&"interior",cab.shell())
		frame.set_meta(&"apertures",openings)
	var pieces=[]
	var info=[]
	var remain=0
	for item in split[0]: remain+=item.faces.size()
	var check=remain
	var has_cloth=false
	for group in split[1]:
		var part=_mesh(group.islands,streams,group.box.get_center())
		if group.islands[0].has("torn"):
			part=preload("res://pipeline/column/gather.gd").new().gather(part)
			has_cloth=true
		if group.has("bracket"):
			# Original vertex space is needed by the hull crumple shader
			# when the bracket survives on the far side of the impact.
			part.set_meta(&"mounted",_mesh(group.islands,streams,Vector3.ZERO))
			part.set_meta(&"bracket",group.bracket)
		_supports(part,key in [30,31,32,33] or group.has("bracket"))
		pieces.append(part)
		info.append([str(group.box.get_center()),str(group.box.size),group.islands.size()])
		for item in group.islands: check+=item.faces.size()
	assert(check==total and not pieces.is_empty() and frame.get_surface_count()>0,"Lost trim on %d, %d/%d faces, %d loose, %d remain"%[key,check,total,pieces.size(),remain])
	if cloth_only and not has_cloth: return info
	frame.set_meta(&"notice","[FICTIONAL] Cosmetic breakup groups")
	frame.set_meta(&"stripped",PackedInt32Array(streams.keys()))
	frame.set_meta(&"pieces",pieces)
	if key/10==13:
		frame.set_meta(&"roof",preload("res://pipeline/column/clearance.gd").new().measure(mesh,key))
	var result=ResourceSaver.save(frame,OUT+"body%d.res"%key,ResourceSaver.FLAG_COMPRESS)
	if result!=OK:
		push_error("Cannot write body ",key," ",result)
		quit(1)
	print("Body ",key," pieces ",pieces.size()," retained ",remain/3," of ",total/3)
	return info
