extends RefCounted
# [FICTIONAL] Driveways and garden margins were baked against the initial
# surface. Retessellate only touched ribbons, always from the original
# four corners. This includes subsequent edits to an already open lip.
const CELL=.216
var batches=[]
var changed=0
var edits=0

# Keep the arrays in typed slots while appending. Access through the
# variant array would copy a packed buffer for each added point.
class Patch:
	var points:PackedVector3Array
	var normals:PackedVector3Array
	var uv:PackedVector2Array
	var tags:PackedVector2Array
	var colour:PackedColorArray
	var indices=PackedInt32Array()
	var grid=PackedInt32Array()
	var level=PackedFloat32Array()

	func _init(src:Array):
		points=src[Mesh.ARRAY_VERTEX].duplicate()
		normals=src[Mesh.ARRAY_NORMAL].duplicate()
		uv=src[Mesh.ARRAY_TEX_UV].duplicate()
		tags=src[Mesh.ARRAY_TEX_UV2].duplicate()
		colour=src[Mesh.ARRAY_COLOR].duplicate()

	func mesh() -> ArrayMesh:
		var data=[]
		data.resize(Mesh.ARRAY_MAX)
		data[Mesh.ARRAY_VERTEX]=points
		data[Mesh.ARRAY_NORMAL]=normals
		data[Mesh.ARRAY_TEX_UV]=uv
		data[Mesh.ARRAY_TEX_UV2]=tags
		data[Mesh.ARRAY_COLOR]=colour
		data[Mesh.ARRAY_INDEX]=indices
		var resource=ArrayMesh.new()
		resource.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
		resource.set_meta(&"street_surface",[points,indices])
		return resource

func track(node:MeshInstance3D):
	node.set_meta(&"local_street",true)
	var box=node.mesh.get_aabb()
	batches.append({node=node,bounds=Rect2(Vector2(box.position.x,box.position.z),Vector2(box.size.x,box.size.z)),
		source=[],zones=[],affected={},data=null})
	_index(batches[-1])

func _index(entry):
	var start=entry.node.mesh.surface_get_arrays(0)
	var indices:PackedInt32Array=start[Mesh.ARRAY_INDEX]
	var points:PackedVector3Array=start[Mesh.ARRAY_VERTEX]
	for j in range(0,indices.size(),6):
		var a=points[indices[j]]
		var box=Rect2(Vector2(a.x,a.z),Vector2.ZERO)
		for i in [j+1,j+2,j+5]:
			var p=points[indices[i]]
			box=box.expand(Vector2(p.x,p.z))
		entry.zones.append(box)
	entry.source=start

func _split(src:Array,dst:Patch,k:int) -> Vector2i:
	var corners:PackedInt32Array=src[Mesh.ARRAY_INDEX]
	var points:PackedVector3Array=src[Mesh.ARRAY_VERTEX]
	var sheet:PackedVector2Array=src[Mesh.ARRAY_TEX_UV]
	var a=corners[k]
	var b=corners[k+1]
	var c=corners[k+2]
	var d=corners[k+5]
	var u=ceili(maxf(points[a].distance_to(points[b]),points[d].distance_to(points[c]))/CELL)
	var v=ceili(maxf(points[a].distance_to(points[d]),points[b].distance_to(points[c]))/CELL)
	if u==0 or v==0: return Vector2i.ZERO
	var layer=src[Mesh.ARRAY_TEX_UV2][a]
	var colour=src[Mesh.ARRAY_COLOR][a]
	var first=dst.points.size()
	var rows=(v+1)*(u+1)
	var end=first+rows
	dst.points.resize(end)
	dst.normals.resize(end)
	dst.colour.resize(end)
	dst.uv.resize(end)
	dst.tags.resize(end)
	dst.level.resize(end)
	var offset=dst.grid.size()
	dst.grid.resize(offset+6*u*v)
	for j in range(v+1):
		var t=float(j)/v
		var p=points[a].lerp(points[d],t)
		var q=points[b].lerp(points[c],t)
		var s0=sheet[a].lerp(sheet[d],t)
		var s1=sheet[b].lerp(sheet[c],t)
		for i in range(u+1):
			var idx=first+(u+1)*j+i
			var s=float(i)/u
			var world=p.lerp(q,s)
			dst.points[idx]=world
			dst.level[idx]=world.y
			dst.normals[idx]=Vector3.UP
			dst.colour[idx]=colour
			dst.uv[idx]=s0.lerp(s1,s)
			dst.tags[idx]=layer
			if i and j:
				dst.grid[offset]=idx-u-2
				dst.grid[offset+1]=idx-u-1
				dst.grid[offset+2]=idx
				dst.grid[offset+3]=idx-u-2
				dst.grid[offset+4]=idx
				dst.grid[offset+5]=idx-1
				offset+=6
	return Vector2i(first,end)

func _drape(field,dst:Patch,vertices:Vector2i):
	# Reuse the original grade of every vertex. The top cannot climb
	# after a second cut. Let the shoulder disappear inside the soil.
	for i in range(vertices.x,vertices.y):
		var p=dst.points[i]
		var cut=field.cut_depth(Vector2(p.x,p.z))
		var loss=smoothstep(.005,.088,absf(cut))
		p.y=dst.level[i]+cut-.372*loss
		dst.points[i]=p

func _indices(entry):
	var data:Patch=entry.data
	var index:PackedInt32Array=entry.source[Mesh.ARRAY_INDEX]
	var first=0
	data.indices.clear()
	entry.affected.sort()
	for i in entry.affected:
		var k=i*6
		if k>first:
			data.indices.append_array(index.slice(first,k))
		first=k+6
	if first<index.size(): data.indices.append_array(index.slice(first))
	data.indices.append_array(data.grid)

func impact(village,point:Vector2,radius:float):
	var reach=radius*1.54+.12
	var area=Rect2(point-Vector2.ONE*reach,Vector2.ONE*reach*2.)
	for entry in batches:
		if not entry.bounds.intersects(area): continue
		var dirty=false
		var topology=false
		for i in entry.zones.size():
			var zone:Rect2=entry.zones[i]
			if not zone.intersects(area): continue
			var nearest=point.clamp(zone.position,zone.end)
			if point.distance_squared_to(nearest)>reach*reach: continue
			dirty=true
			if not entry.affected.has(i):
				if not entry.data: entry.data=Patch.new(entry.source)
				edits+=1
				topology=true
				entry.affected[i]=_split(entry.source,entry.data,i*6)
			_drape(village._terrain,entry.data,entry.affected[i])
		if not dirty: continue
		if topology: _indices(entry)
		var old=entry.node.mesh
		entry.node.mesh=entry.data.mesh()
		village.boundary_changed.emit(old,entry.node)
		changed+=1
