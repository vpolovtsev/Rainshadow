extends RefCounted
# [FICTIONAL] Curve the base of a post or the two arms of a rail in
# wall.gdshaderinc during a hit. The permanent mesh is also the
# contact surface for the camera, further hits and ray queries.
const V=Mesh.ARRAY_VERTEX
const N=Mesh.ARRAY_NORMAL
const I=Mesh.ARRAY_INDEX
const CHANNELS=[V,N,Mesh.ARRAY_COLOR,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2]

# Split only the long triangles across the transverse tube. Reuse the
# original vertex attributes at both sides of the crease.
static func _cut(a:Array,s:float):
	var v:PackedVector3Array=a[V]
	var out=PackedInt32Array()
	var indices:PackedInt32Array=a[I]
	for i in range(0,indices.size(),3):
		var l=indices[i]
		var m=indices[i+1]
		var r=indices[i+2]
		var left=v[l].x<s
		var mid=v[m].x<s
		var right=v[r].x<s
		if left==mid and mid==right:
			out.append(l)
			out.append(m)
			out.append(r)
			continue
		# Rotate so the lone vertex is first. Both new triangles
		# in the larger half keep the original winding.
		if left==mid:
			var old=r
			r=m
			m=l
			l=old
		elif left==right:
			var old=l
			l=m
			m=r
			r=old
		var u=(s-v[l].x)/(v[m].x-v[l].x)
		var w=(s-v[l].x)/(v[r].x-v[l].x)
		var h=a[V].size()
		for channel in CHANNELS:
			var x=a[channel][l]
			a[channel].append(x.lerp(a[channel][m],u))
			a[channel].append(x.lerp(a[channel][r],w))
		out.append_array(PackedInt32Array([l,h,h+1,h,m,r,h,r,h+1]))
	a[I]=out

static func _bend(a:Array,axis:Vector3,rail:bool,line:float,radians:float):
	var points:PackedVector3Array=a[V].duplicate()
	var normals:PackedVector3Array=a[N].duplicate()
	var joint=Vector3(line,.657,.0)
	var left=Basis(Vector3.BACK,radians)
	var right=Basis(Vector3.BACK,-radians)
	for j in points.size():
		var p=points[j]
		if rail:
			var x=p.x-line
			var side=left if x<.0 else right
			# Draw the centre of the rail out in the direction of
			# travel while its legs pull together and splay.
			var bend=side*(p-joint)+joint
			bend.y+=.319*sin(radians)
			bend.z+=cos(clampf(x*3.93,-PI,PI))*.054*radians
			points[j]=bend
			normals[j]=(side*normals[j]).normalized()
		elif p.y<line:
			# The base arrests while the arm keeps its momentum. Fit
			# the upper part unchanged so the glass seats still agree.
			var theta=-radians*clampf((line-p.y)/.44,.0,1.)
			var turn=Basis(axis,theta)
			var root=Vector3(.0,line,.0)
			points[j]=root+turn*(p-root)
			normals[j]=turn*normals[j]
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[V]=points
	arrays[N]=normals
	return arrays

static func _mesh(a:Array)->ArrayMesh:
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	mesh.set_meta(&"street_surface",[a[V],a[I]])
	return mesh

# [FICTIONAL] Keep one CPU copy per shared source. Pulling vertices
# from a new GPU surface in the middle of a collision stalls the frame.
# Cutting a rail appends vertices, so detach its channels explicitly.
static func source(mesh:Mesh) -> Array:
	if mesh.has_meta(&"bend_source"): return mesh.get_meta(&"bend_source")
	var arrays=mesh.surface_get_arrays(0)
	mesh.set_meta(&"bend_source",arrays)
	return arrays


static func support(mesh:Mesh) -> PackedVector3Array:
	if mesh.has_meta(&"street_surface"): return mesh.get_meta(&"street_surface")[0]
	return source(mesh)[V]


static func _geometry(mesh:Mesh,line:float,rail:bool):
	var data=source(mesh)
	var a=[]
	a.resize(Mesh.ARRAY_MAX)
	for c in CHANNELS: a[c]=data[c].duplicate() if rail else data[c]
	a[I]=data[I]
	if rail: _cut(a,line)
	return a

static func fit(entry,contact):
	var rail=entry.key=="rail"
	if not rail and not (entry.key in ["dual","light","lantern","linecast","bollard","guide","stake"] or entry.key.begins_with("sign")): return
	var impact:Vector2=(contact.pos-entry.spot).rotated(entry.node.rotation.y)
	var line=clampf(impact.x*.72,-.54,.54) if rail else minf(.539,entry.height*.328)
	var radians=clampf(.153+.073*contact.speed,.218,.739)
	if rail: radians*=1.16
	var a=_geometry(entry.node.mesh,line,rail)
	# Avoid creating a skinned pipeline and switching the node's mesh
	# at the instant a lamp is struck. Only a cut rail needs new topology.
	if rail: entry.node.mesh=_mesh(a)
	entry.flex=Vector4(entry.axis.x,entry.axis.z,line,-radians if rail else radians)
	var broken=entry.damage
	if broken: a=_geometry(broken,line,rail)
	var curve=_bend(a,entry.axis,rail,line,radians)
	a[V]=curve[V]
	a[N]=curve[N]
	entry.bent=_mesh(a)
	if broken: entry.damage=entry.bent
	entry.node.extra_cull_margin=1.23
