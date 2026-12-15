extends RefCounted
# [FICTIONAL] Local rain retention for visible depressions. The main thread
# samples the same relief as the terrain. The flood pass reads only this copy,
# and never changes ground, movement, cover, visibility or any match value.
const MARGIN=.024
const MIN_DEPTH=.032
const MAX_CELLS=50
var cuts:PackedVector4Array
var rect:Rect2
var pitch:float
var w:int
var h:int
var bed=PackedFloat32Array()
var taken=0
var pools=[]
var labels=PackedInt32Array()
var vertices=PackedVector3Array()
var depths=PackedVector2Array()
var indices=PackedInt32Array()
var _steps:PackedInt32Array

static func area(cut:Vector4) -> Rect2:
	var extent=Vector2.ONE*(1.16*cut.z+.15)
	return Rect2(Vector2(cut.x,cut.y)-extent,extent*2.)

func survey(sources:PackedVector4Array):
	cuts=sources.duplicate()
	rect=area(cuts[0])
	var fine=cuts[0].z
	for cut in cuts:
		rect=rect.merge(area(cut))
		fine=minf(fine,cut.z)
	pitch=maxf(clampf(fine*.092,.086,.31),maxf(rect.size.x,rect.size.y)/MAX_CELLS)
	w=ceili(rect.size.x/pitch)+1
	h=ceili(rect.size.y/pitch)+1
	rect=Rect2(rect.get_center()-Vector2(w-1,h-1)*pitch*.5,Vector2(w-1,h-1)*pitch)
	bed.resize(w*h)
	_steps=PackedInt32Array([-1,1,-w,w,-w-1,-w+1,w-1,w+1])

func point(i:int) -> Vector2:
	return rect.position+Vector2(i%w,i/w)*pitch

func sample(field,count:int) -> bool:
	var last=mini(taken+count,bed.size())
	for i in range(taken,last): bed[i]=field.height(point(i))
	taken=last
	return taken==bed.size()

func _lowest(cut:Vector4) -> int:
	var center=Vector2(cut.x,cut.y)
	var p=(center-rect.position)/pitch
	var radius=maxf(pitch*.76,cut.z*.55)
	var span=radius/pitch
	var seed=-1
	for z in range(maxi(1,ceili(p.y-span)),mini(h-1,floori(p.y+span)+1)):
		for x in range(maxi(1,ceili(p.x-span)),mini(w-1,floori(p.x+span)+1)):
			var index=x+z*w
			if point(index).distance_squared_to(center)>radius*radius: continue
			if seed<0 or bed[index]<bed[seed]: seed=index
	return seed

# A connected patch touching any survey edge has an outlet. Include the
# diagonals so a narrow diagonal cut cannot leave a suspended sheet.
func _flood(seed:int,level:float) -> PackedInt32Array:
	var visited=PackedByteArray()
	visited.resize(bed.size())
	var queue=PackedInt32Array([seed])
	visited[seed]=1
	var cursor=0
	while cursor<queue.size():
		var k=queue[cursor]
		cursor+=1
		if k<w or k>=(h-1)*w or k%w==0 or k%w==w-1: return PackedInt32Array()
		for step in _steps:
			var next=k+step
			if not visited[next] and bed[next]<level:
				visited[next]=1
				queue.append(next)
	return queue

func _level(seed:int,amount:float) -> float:
	# Work down from a limited supply. A gently nicked rim may hold
	# less than that. Leave a small dry margin below the first spill.
	var bottom=bed[seed]
	var a=bottom
	var b=bottom+amount+MARGIN
	if not _flood(seed,b).is_empty(): return b-MARGIN
	for i in 8:
		var mid=(a+b)*.5
		if _flood(seed,mid).is_empty(): b=mid
		else: a=mid
	return a-MARGIN

func solve():
	assert(taken==bed.size())
	pools.clear()
	labels.resize(bed.size())
	labels.fill(-1)
	vertices.clear()
	depths.clear()
	indices.clear()
	var seeds={}
	for cut in cuts:
		var at=_lowest(cut)
		if at<0: continue
		var amount=clampf(cut.w*.344+.019,.056,.37)
		seeds[at]=maxf(seeds.get(at,.0),amount)
	var options=[]
	for seed in seeds:
		var top=_level(seed,seeds[seed])
		if top-bed[seed]>=MIN_DEPTH:
			options.append({head=seed,top=top})
	# If two bowls share a saddle below the higher surface, they join
	# at that surface. Separate pockets retain independent levels.
	options.sort_custom(func(a,b): return a.top>b.top if a.top!=b.top else a.head<b.head)
	for choice in options:
		if labels[choice.head]>=0: continue
		var wet=_flood(choice.head,choice.top)
		if wet.size()<3: continue
		var low=bed[choice.head]
		var bounds=Rect2(point(choice.head),Vector2.ZERO)
		for k in wet:
			low=minf(low,bed[k])
			labels[k]=pools.size()
			bounds=bounds.expand(point(k))
		pools.append({top=choice.top,low=low,head=choice.head,rect=bounds,cells=wet})
		_sheet(wet,choice.top,low)

func _sheet(wet:PackedInt32Array,top:float,low:float):
	# Extend one vertex beyond the contour. Raster depth cuts the last
	# triangles against the actual displaced surface, including clods.
	var seen=PackedByteArray()
	seen.resize(bed.size())
	var remap=PackedInt32Array()
	remap.resize(bed.size())
	remap.fill(-1)
	var corners=PackedInt32Array([0,1,w+1,w])
	for k in wet:
		for corner in corners:
			var start=k-corner
			if seen[start]: continue
			seen[start]=1
			for offset in corners:
				var at=start+offset
				if remap[at]>=0: continue
				remap[at]=vertices.size()
				var q=point(at)-rect.position
				vertices.append(Vector3(q.x,top,q.y))
				depths.append(Vector2(top-bed[at],top-low))
			indices.append(remap[start])
			indices.append(remap[start+1])
			indices.append(remap[start+w+1])
			indices.append(remap[start])
			indices.append(remap[start+w+1])
			indices.append(remap[start+w])

func geometry() -> ArrayMesh:
	var mesh=ArrayMesh.new()
	if not vertices.is_empty():
		var arrays=[]
		arrays.resize(Mesh.ARRAY_MAX)
		var normals=PackedVector3Array()
		normals.resize(vertices.size())
		normals.fill(Vector3.UP)
		arrays[Mesh.ARRAY_VERTEX]=vertices
		arrays[Mesh.ARRAY_NORMAL]=normals
		arrays[Mesh.ARRAY_TEX_UV]=depths
		arrays[Mesh.ARRAY_INDEX]=indices
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh

func height_at(p:Vector2,fraction:float) -> float:
	if not rect.has_point(p) or pools.is_empty(): return -INF
	var grid=Vector2i(((p-rect.position)/pitch).round())
	var index=labels[grid.x+w*grid.y]
	if index<0: return -INF
	var pool=pools[index]
	return lerpf(pool.low,pool.top,fraction)
