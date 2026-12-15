extends RefCounted
# [FICTIONAL] A loose rain sheet comes to rest in broad ridges crossed
# by narrower creases. Bake a second position and normal for each source
# vertex. Shared positions at material boundaries use the same mapping.
var short:int
var u:int
var v:int
var phase:float
var turn:Vector2
var reach:float
var weight:float

func _position(p:Vector3) -> Vector3:
	var q=Vector2(p[u],p[v])
	var a=turn.dot(q)
	var b=turn.orthogonal().dot(q)
	var nip=.12*cos(2.72*b+phase)+.11*b
	var r=a+nip
	var seam=7.89*r+.84*sin(2.61*b-1.14*r)
	var hem=5.27*b+.72*sin(3.38*a+phase)
	var roll=.5+.5*cos(seam+phase)
	var pull=.5+.5*sin(hem+phase*.39)
	var curl=.5+.5*cos(17.24*r-3.74*b+phase)
	var edge=.5+.5*cos(2.7*b-2.93*a+phase)
	# Bias one corner towards the middle. Leave uncompressed length
	# near the loose corner and pull successive creases closer together.
	var x=a*(.93-.23*edge)+.079*sin(hem+phase)+.081*sin(4.61*r+phase)
	var y=b*(.87+.16*cos(3.6*a+phase))+.056*cos(4.1*a-2.88*b)+.03*sin(3.62*b)
	var out=Vector3.ZERO
	q=turn*x+turn.orthogonal()*y
	out[u]=q.x
	out[v]=q.y
	var ridge=.136*roll*roll+.084*pull*pull+.054*curl+.055*edge
	out[short]=p[short]*weight+reach*(ridge-.136+.082*sin(4.67*r+phase)*sin(6.2*b))
	return out

func _normal(p:Vector3,axis:Vector3) -> Vector3:
	var a=axis.cross(Vector3.UP if absf(axis.y)<.85 else Vector3.RIGHT).normalized()
	var b=axis.cross(a)
	var dx=_position(p+.002*a)-_position(p-.002*a)
	var dy=_position(p+.002*b)-_position(p-.002*b)
	var normal=dx.cross(dy)
	if normal.length_squared()<1.e-15: return axis
	return normal.normalized()

# [FICTIONAL] Weld positions across the texture seams before counting
# open edges. Two rings of darker cloth soften the perimeter of a tear.
func _edges(part:ArrayMesh):
	var counts={}
	var neighbors={}
	for i in part.get_surface_count():
		var data=part.surface_get_arrays(i)
		var vertices=data[Mesh.ARRAY_VERTEX]
		var index=data[Mesh.ARRAY_INDEX]
		for j in range(0,index.size(),3):
			for k in 3:
				var a=vertices[index[j+k]]
				var b=vertices[index[j+(k+1)%3]]
				if a==b: continue
				if a>b:
					var tmp=b
					b=a
					a=tmp
				var key=[a,b]
				counts[key]=counts.get(key,0)+1
				if not neighbors.has(a): neighbors[a]=[]
				if not neighbors.has(b): neighbors[b]=[]
				neighbors[a].append(b)
				neighbors[b].append(a)
	var seams={}
	for pair in counts:
		if counts[pair]!=1: continue
		for a in pair: seams[a]=1.
	for a in seams.keys():
		for b in neighbors[a]:
			seams[b]=maxf(seams.get(b,.0),.61-.23*smoothstep(.04,.158,a.distance_to(b)))
	return seams

func gather(source:ArrayMesh) -> ArrayMesh:
	var size=source.get_aabb().size
	short=size.min_axis_index()
	u=(short+1)%3
	v=(short+2)%3
	phase=source.get_meta(&"pivot").dot(Vector3(2.417,2.16,4.137))
	turn=Vector2.from_angle(phase)
	reach=clampf(.33*(size[u]+size[v]),.34,1.08)
	weight=clampf(.137/maxf(size[short],.12),.055,.64)
	var seams=_edges(source)
	var cloth=ArrayMesh.new()
	var shell=ArrayMesh.new()
	var flags=(Mesh.ARRAY_CUSTOM_RGB_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGB_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	for i in source.get_surface_count():
		var data=source.surface_get_arrays(i)
		var points=data[Mesh.ARRAY_VERTEX]
		var normals=data[Mesh.ARRAY_NORMAL]
		var after=PackedVector3Array()
		var slope=PackedVector3Array()
		var hem=PackedVector2Array()
		for j in points.size():
			var p=points[j]
			var fray=seams.get(p,.0)
			var twist=.5+.5*sin(p.dot(Vector3(37.49,57.33,47.21))+phase)
			var curl=_position(p)
			if fray==1.:
				curl[u]+=.067*(twist-.47)
				curl[v]+=.047*sin(49.*p[u]+phase)
				curl[short]+=.053*cos(23.*p[v]+2.*twist)
			hem.append(Vector2(fray,twist))
			after.append(curl)
			slope.append(_normal(points[j],normals[j]))
		data[Mesh.ARRAY_TEX_UV2]=hem
		data[Mesh.ARRAY_CUSTOM0]=after.to_byte_array().to_float32_array()
		data[Mesh.ARRAY_CUSTOM1]=slope.to_byte_array().to_float32_array()
		cloth.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,[],{},flags)
		# The ray scene and the ground support use exactly these positions.
		var proxy=[]
		proxy.resize(Mesh.ARRAY_MAX)
		proxy[Mesh.ARRAY_VERTEX]=after
		proxy[Mesh.ARRAY_INDEX]=data[Mesh.ARRAY_INDEX]
		shell.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,proxy)
	for key in [&"pivot",&"slots"]: cloth.set_meta(key,source.get_meta(key))
	cloth.set_meta(&"torn",true)
	cloth.set_meta(&"gathered",shell)
	cloth.set_meta(&"fold_axis",short)
	return cloth
