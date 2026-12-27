extends RefCounted
# [FICTIONAL] Disconnected meshes are released in the presentation clock.
# Large pieces keep their navigation rectangle until the simulation removes
# its negative lot ID. Small pieces can fall independently of buildings.
const Book=preload("res://code/book.gd")
const Gardens=preload("res://code/hamlet/gardens.gd")
const KEYS=["greens","bales","silage","rounds","shelter","stops","hopper","skids","canopy","pots","store","reels"]
const CAPTIONS=["Raised bed","Hay bales","Wrapped bales","Saw logs","Wood shelter","Wheel stop","Steel bin",
	"Pallets","Shade frame","Plant pots","Tool shed","Cable reels"]
const SOLID=["bales","silage","rounds","shelter","hopper","skids","store","reels"]
var plots=[]
var clearings:Array[Rect2]=[]
var items=[]
var fixtures={}
var ordinal=0
var skin=ShaderMaterial.new()
var _arrays={}
var _parts={}
var _faces={}

func prepare(frost:bool):
	skin.shader=preload("res://code/hamlet/stock.gdshader")
	skin.set_shader_parameter(&"pigments",preload("res://assets/structures/stone.dds"))
	skin.set_shader_parameter(&"relief",preload("res://assets/structures/relief.dds"))
	skin.set_shader_parameter(&"ageing",preload("res://assets/structures/finishes.dds"))
	skin.set_shader_parameter(&"bark",ImageTexture.create_from_image(preload("res://assets/vegetation/rind.res")))
	skin.set_shader_parameter(&"fibre",preload("res://assets/structures/yard.dds"))
	skin.set_shader_parameter(&"frost",frost)

func layout(street):
	prepare(street._region==4 or Book.weather(street._game.cfg)==3)
	Gardens.new().survey(street,self)

func overlaps(box:Rect2) -> bool:
	for item in items:
		if box.intersects(item.box): return true
	return false

func _seat(item,field):
	var p=item.spot
	var pose=Basis(Vector3.UP,item.yaw)
	var half:Vector2=item.mesh.get_meta("plot")*.442
	var right=Vector2(pose.x.x,pose.x.z)*half.x
	var rear=Vector2(pose.z.x,pose.z.z)*half.y
	var dx=field.height(p+right)-field.height(p-right)
	var dz=field.height(p+rear)-field.height(p-rear)
	var up=Vector3(-dx/(2.*half.x),1.,-dz/(2.*half.y)).normalized()
	var inclination=Quaternion(Vector3.UP,up)
	var limit=.103 if item.key in ["store","shelter","canopy"] else .223
	pose=pose*Basis(Quaternion.IDENTITY.slerp(inclination,minf(1.,limit/maxf(.001,inclination.get_angle()))))
	var high=field.height(p)
	var low=high
	for x in [-1.,1.]:
		for z in [-1.,1.]:
			var corner=pose*Vector3(half.x*x,0.,half.y*z)
			var height=field.height(p+Vector2(corner.x,corner.z))-corner.y
			high=maxf(high,height)
			low=minf(low,height)
	var y=minf(high-.014,low+.074)
	item.node.transform=Transform3D(pose,Vector3(p.x,y,p.y))

func install(parent,key:String,p:Vector2,yaw:float,inside:Rect2=Rect2()):
	var alternate=inside.has_area() and key!="stops" and sin(p.x*24.17+p.y*5.71)<-.091
	var mesh=parent._model("yards/"+key+("_b" if alternate else ""))
	var size=mesh.get_meta(&"plot")
	var ext=(Vector2(cos(yaw),-sin(yaw))*size.x).abs()+(Vector2(sin(yaw),cos(yaw))*size.y).abs()
	var area=Rect2(p-ext*.5,ext)
	if inside.has_area() and (not inside.encloses(area) or overlaps(area.grow(.047))): return null
	var node=MeshInstance3D.new()
	node.set_meta(&"local_street",true)
	node.material_override=skin
	node.mesh=mesh
	node.visibility_range_end=186. if key in ["greens","pots","stops"] else 294.
	node.visibility_range_end_margin=11.
	node.extra_cull_margin=.136
	var tint=.932+.097*sin(p.x*31.7+p.y*1.74)
	node.set_instance_shader_parameter(&"patina",tint)
	var id=parent._sim.ground.register_stock(area,yaw,size,key) if key in SOLID else 0
	var slices=mesh.get_meta("slices")
	var item={key=key,alternate=alternate,node=node,spot=p,yaw=yaw,box=area,mesh=mesh,tint=tint,id=id,
		slices=slices,standing=(1<<slices.size())-1,mark=null}
	# [FICTIONAL] Resident stacks share their loose cuts. A hit can
	# throw every bale in a single draw. Prepare them when installing the
	# first stack of each shape, before any can obstruct the road.
	if id and not _parts.has(mesh):
		for j in slices.size(): _mesh(item,1<<j)
	_seat(item,parent._terrain)
	parent.add_child(node)
	if key!="canopy":
		var shade=parent._contact(node,size)
		shade.size=Vector3(size.x+.341,.763,size.y+.347)
		shade.modulate=Color(1,1,1,.58 if key!="stops" else .384)
		item.mark=shade
	items.append(item)
	ordinal+=1
	item.address=id if id else ordinal
	fixtures[item.address]=item
	if not id:
		item.shape=parent._sim.ground.crossing.add(&"yard",ordinal,p,yaw,size*.5,0,null,key)
	if parent.get("pointer"): parent.pointer.add(parent.pointer.Group.YARD,item,5.13)
	return item

func _mesh(item,mask:int):
	# Use contiguous ranges in the original mesh for both the released
	# groups and their complement. Share single pieces between instances.
	var source:Mesh=item.mesh
	var single=(mask&(mask-1))==0
	if not _arrays.has(source):
		_arrays[source]=source.get_meta(&"yard_data")
		_parts[source]={}
	if single and _parts[source].has(mask): return _parts[source][mask]
	var data=_arrays[source]
	var verts=PackedVector3Array()
	var normals=PackedVector3Array()
	var uv=PackedVector2Array()
	var uv2=PackedVector2Array()
	var colors=PackedColorArray()
	var indices=PackedInt32Array()
	for i in item.slices.size():
		if (mask&(1<<i))==0: continue
		var part=item.slices[i]
		var at=part.vertices
		var end=part.end
		var base=verts.size()
		verts.append_array(data[Mesh.ARRAY_VERTEX].slice(at,end))
		normals.append_array(data[Mesh.ARRAY_NORMAL].slice(at,end))
		uv.append_array(data[Mesh.ARRAY_TEX_UV].slice(at,end))
		uv2.append_array(data[Mesh.ARRAY_TEX_UV2].slice(at,end))
		colors.append_array(data[Mesh.ARRAY_COLOR].slice(at,end))
		var faces:PackedInt32Array=part.local
		if base!=0:
			faces=faces.duplicate()
			for j in faces.size(): faces[j]+=base
		indices.append_array(faces)
	var surface=[]
	surface.resize(Mesh.ARRAY_MAX)
	surface[Mesh.ARRAY_VERTEX]=verts
	surface[Mesh.ARRAY_NORMAL]=normals
	surface[Mesh.ARRAY_INDEX]=indices
	surface[Mesh.ARRAY_TEX_UV]=uv
	surface[Mesh.ARRAY_TEX_UV2]=uv2
	surface[Mesh.ARRAY_COLOR]=colors
	var result=ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,surface)
	result.set_meta(&"street_surface",[verts,indices])
	if item.key=="canopy" and single and mask>=(1<<27): result.set_meta(&"fabric",surface)
	if single: _parts[source][mask]=result
	return result

func _near(item,p:Vector2,r:float) -> int:
	var mask=0
	var closest=INF
	var piece=0
	var local=(p-item.spot).rotated(item.yaw)
	for i in item.slices.size():
		if not (item.standing&(1<<i)): continue
		var box:AABB=item.slices[i].bounds
		var origin=Vector2(box.position.x,box.position.z)
		var limit=Vector2(box.end.x,box.end.z)
		var d=local.distance_to(local.clamp(origin,limit))
		var center=local.distance_to((origin+limit)*.5)
		var weight=d*.66+center*.34
		if weight<closest:
			closest=weight
			piece=i
		if weight<r*.94: mask|=1<<i
	if mask==0 and closest<r+.39: mask=1<<piece
	if mask==0: return 0
	# Stacked courses lose the layer above an unsupported base. For
	# a shelter keep the rear posts and roof beams while there is a foot.
	if item.key in ["silage","bales"]:
		if mask&3: mask|=8
		if mask&6: mask|=16
	if item.key=="rounds" and (mask&3)!=0: mask|=item.standing&~31
	if item.key=="skids":
		var tower=4 if item.alternate else 7
		if mask&1: mask|=7<<tower
		for k in range(1,tower):
			if mask&(1<<k): mask|=((1<<tower)-1)&~((1<<k)-1)
	if item.key=="canopy" and mask&15:
		if (mask&3)==3 or (mask&12)==12: mask=item.standing
		elif (mask&5)==5 or (mask&10)==10: mask|=item.standing&~15
	mask&=item.standing
	# A surface-only cut can strip goods and individual sections. The
	# solid core lasts until a full cut also removes its navigation plot.
	if item.id and mask==item.standing: mask&=~(mask&-mask)
	return mask

func _retire(parent,item):
	items.erase(item)
	fixtures.erase(item.address)
	if item.has("shape"): parent._sim.ground.crossing.retire(item.shape)
	for plot in plots:
		if plot.box.has_point(item.spot): plot.items.erase(item)
	if not is_instance_valid(item.node): return
	var old=item.node.mesh
	if old!=item.mesh: _faces.erase(old)
	if parent.get("pointer"): parent.pointer.remove(item.node)
	item.node.hide()
	item.node.queue_free()
	parent.boundary_changed.emit(old,item.node)
	item.standing=0

func roll(parent,event,quiet:bool)->bool:
	var item=fixtures.get(event.key)
	if not item: return false
	var radius=clampf(1.13+.123*event.speed,1.14,2.61)
	for j in item.slices.size():
		if not (item.standing&(1<<j)): continue
		parent.toppled.scatter(parent,item,_mesh(item,1<<j),j,event.pos,radius,quiet,event)
	_retire(parent,item)
	parent.toppled.start_rolls(parent,event.pos,radius,quiet)
	return item.id!=0

func impact(parent,p:Vector2,r:float,quiet:bool,cuts:Dictionary) -> bool:
	var changed=false
	for i in range(items.size()-1,-1,-1):
		var item=items[i]
		var area:Rect2=item.box
		var dist=p.distance_to(p.clamp(area.position,area.end))
		if dist>r*1.63+.68: continue
		if item.id: changed=true
		var mask=item.standing if cuts.has(item.id) else _near(item,p,r) if dist<=r else 0
		if mask!=0:
			for j in item.slices.size():
				if mask&(1<<j):
					var mesh=_mesh(item,1<<j)
					parent.toppled.scatter(parent,item,mesh,j,p,r,quiet)
			item.standing&=~mask
			if not item.standing:
				_retire(parent,item)
				continue
			var old=item.node.mesh
			if old!=item.mesh: _faces.erase(old)
			item.node.mesh=_mesh(item,item.standing)
			if item.mark: item.mark.modulate.a*=.51
			item.node.set_instance_shader_parameter(&"powder",.19)
			parent.boundary_changed.emit(old,item.node)
		_seat(item,parent._terrain)
		if not mask: parent.boundary_changed.emit(item.node.mesh,item.node)
	parent.toppled.start_rolls(parent,p,r,quiet)
	return changed

func clear_plot(parent,area:Rect2):
	for i in range(items.size()-1,-1,-1):
		var item=items[i]
		if item.box.intersects(area) and not item.id: _retire(parent,item)

func _collision(model:Mesh) -> TriangleMesh:
	# The first Sandbox click can arrive on the same frame as a mesh
	# split. Reuse the CPU copy of the visible triangles in both states.
	if _faces.has(model): return _faces[model]
	var geometry=model.get_meta(&"street_surface",[])
	if geometry.is_empty():
		var source=model.get_meta(&"yard_data")
		geometry=[source[Mesh.ARRAY_VERTEX],source[Mesh.ARRAY_INDEX]]
	var points:PackedVector3Array=geometry[0]
	var indices:PackedInt32Array=geometry[1]
	var surface=PackedVector3Array()
	surface.resize(indices.size())
	for i in indices.size(): surface[i]=points[indices[i]]
	var shape=TriangleMesh.new()
	shape.create_from_faces(surface)
	_faces[model]=shape
	return shape

func pick(out:Dictionary,nearby=null):
	# Keep a clear ray through the frame of a canopy and the space under
	# the cable spool. Torn items use the geometry still on the plot.
	for item in (items if nearby==null else nearby):
		var node=item.node
		var diff=out.eye-node.global_position
		var reach=diff.dot(out.dir)
		if absf(reach)>minf(node.visibility_range_end+9.,sqrt(out.nearest)+5.1): continue
		if (diff-out.dir*reach).length_squared()>26.: continue
		var local=node.global_transform.basis.transposed()
		var origin=local*diff
		var ray=local*out.dir
		if node.mesh.get_aabb().intersects_ray(origin,ray)==null: continue
		var hit:Dictionary=_collision(node.mesh).intersect_segment(origin,origin+ray*sqrt(out.nearest))
		if hit.is_empty(): continue
		out.contact=node.global_transform*hit.position
		out.nearest=out.eye.distance_squared_to(out.contact)
		out.id=0
		out.lot=0
		out.skin=Vector3.INF
		out.pos=Vector2(out.contact.x,out.contact.z).clamp(item.box.position,item.box.end)
