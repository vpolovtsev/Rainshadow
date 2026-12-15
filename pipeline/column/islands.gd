extends RefCounted
# [FICTIONAL] Keep the same welded boundaries for bodywork, glazing and
# loose trim. Interior and exterior meshes can use different UV seams.
static func _top(first:PackedInt32Array,n:int):
	while n!=first[n]:
		first[n]=first[first[n]]
		n=first[n]
	return n

static func groups(arrays:Array):
	# Reconnect split normals and texture seams when the edges match.
	var pts:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var faces:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
	if faces.is_empty(): faces=PackedInt32Array(range(pts.size()))
	var first=PackedInt32Array()
	var shared={}
	for i in pts.size():
		var cell=Vector3i((pts[i]*1000.).round())
		if not shared.has(cell): shared[cell]=i
		first.append(shared[cell])
	for i in range(0,faces.size(),3):
		var r=_top(first,faces[i])
		first[_top(first,faces[i+1])]=r
		first[_top(first,faces[i+2])]=r
	var groups={}
	for i in range(0,faces.size(),3):
		var root=_top(first,faces[i])
		if not groups.has(root):
			groups[root]={box=AABB(pts[root],Vector3.ZERO),faces=[]}
		var group=groups[root]
		for j in 3:
			var v=faces[i+j]
			group.box=group.box.expand(pts[v])
			group.faces.append(v)
	return groups.values()
