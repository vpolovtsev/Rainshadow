extends RefCounted
# [FICTIONAL] Offline, conforming subdivision for the mobile skins and wrecks.
# Use the same spatial edge criterion on both sides of a material seam.
# Original positions and numbering form an untouched prefix for the old LODs.
const LIMIT=.135
const SQUARED=LIMIT*LIMIT
var points:PackedVector3Array
var normals:PackedVector3Array
var colors:PackedColorArray
var uvs:PackedVector2Array
var tangents:PackedFloat32Array
var triangles:PackedInt32Array
var split={}
var mobile=false
var close_pass=false
var half_density:PackedInt32Array

func _unit(v:Vector3,original:Vector3) -> Vector3:
	return v.normalized() if v.length_squared()>1.e-7 else original

func _half(a:int,b:int) -> int:
	var edge=Vector2i(mini(a,b),maxi(a,b))
	if split.has(edge): return split[edge]
	var i=points.size()
	split[edge]=i
	points.append((points[a]+points[b])*.5)
	var n=_unit(normals[a]+normals[b],normals[a])
	normals.append(n)
	if not colors.is_empty(): colors.append(colors[a].lerp(colors[b],.5))
	if not uvs.is_empty(): uvs.append((uvs[a]+uvs[b])*.5)
	if not tangents.is_empty():
		var t=Vector3(tangents[a*4],tangents[a*4+1],tangents[a*4+2])
		var h=Vector3(tangents[b*4],tangents[b*4+1],tangents[b*4+2])+t
		h=_unit(h-n*h.dot(n),t)
		tangents.append(h.x)
		tangents.append(h.y)
		tangents.append(h.z)
		tangents.append(tangents[a*4+3])
	return i

# [FICTIONAL] Concentrate triangles where the cosmetic panels flex. Only
# the end points enter this test. A split at a seam must also occur on its
# neighbour, even when its UVs or tangent frame are different.
func _edge(a:Vector3,b:Vector3) -> float:
	var d=a.distance_squared_to(b)
	if not mobile: return d if d>SQUARED else 0.
	var desired=.094 if close_pass else .186
	if d<=desired*desired: return 0.
	if d>.49*.49: return d
	var c=(a+b)*.5
	var side=maxf(0.,.74-absf(c.x))
	var tall=maxf(0.,absf(c.y-1.55)-.84)
	var away=maxf(0.,absf(c.z)-2.65)
	var limit=minf(.49,desired+maxf(maxf(side,tall),away)*.92)
	return d if d>limit*limit else 0.

func _triangle(a:int,b:int,c:int):
	var ab=_edge(points[a],points[b])
	var bc=_edge(points[b],points[c])
	var ca=_edge(points[c],points[a])
	if maxf(ab,maxf(bc,ca))==0.:
		triangles.append(a)
		triangles.append(b)
		triangles.append(c)
		return
	if ab>=bc and ab>=ca:
		var m=_half(a,b)
		_triangle(a,m,c)
		_triangle(m,b,c)
	elif bc>=ca:
		var m=_half(b,c)
		_triangle(b,m,a)
		_triangle(m,c,a)
	else:
		var m=_half(c,a)
		_triangle(c,m,b)
		_triangle(m,a,b)

func _press(input):
	points=input[Mesh.ARRAY_VERTEX]
	normals=input[Mesh.ARRAY_NORMAL]
	colors=input[Mesh.ARRAY_COLOR] if input[Mesh.ARRAY_COLOR]!=null else PackedColorArray()
	uvs=input[Mesh.ARRAY_TEX_UV] if input[Mesh.ARRAY_TEX_UV]!=null else PackedVector2Array()
	tangents=input[Mesh.ARRAY_TANGENT] if input[Mesh.ARRAY_TANGENT]!=null else PackedFloat32Array()
	triangles=PackedInt32Array()
	split.clear()
	var old=input[Mesh.ARRAY_INDEX]
	close_pass=false
	for k in range(0,old.size(),3): _triangle(old[k],old[k+1],old[k+2])
	if mobile:
		half_density=triangles
		triangles=PackedInt32Array()
		close_pass=true
		for k in range(0,half_density.size(),3):
			_triangle(half_density[k],half_density[k+1],half_density[k+2])
	var output=[]
	output.resize(Mesh.ARRAY_MAX)
	output[Mesh.ARRAY_VERTEX]=points
	output[Mesh.ARRAY_NORMAL]=normals
	if not colors.is_empty(): output[Mesh.ARRAY_COLOR]=colors
	if not uvs.is_empty(): output[Mesh.ARRAY_TEX_UV]=uvs
	if not tangents.is_empty(): output[Mesh.ARRAY_TANGENT]=tangents
	output[Mesh.ARRAY_INDEX]=triangles
	return output

func shell(source):
	var mesh=ArrayMesh.new()
	var slots=PackedInt32Array()
	for i in source.get_surface_count():
		var material=source.surface_get_material(i)
		if not material.resource_name.begins_with("paint"): continue
		# Moving assemblies retain their own pose and surface bindings.
		if preload("res://code/column/traverse.gd").Design.section(material.resource_name)!=0: continue
		var original=source.surface_get_arrays(i)
		var sheet=_press(original)
		var lods={}
		# The old indices address the untouched prefix of the new stream.
		# At long range avoid paying to draw sub-pixel wrinkles.
		if triangles.size()>original[Mesh.ARRAY_INDEX].size()*1.3:
			lods[.057]=original[Mesh.ARRAY_INDEX]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,sheet,[],lods)
		slots.append(i)
	mesh.set_meta(&"slots",slots)
	mesh.set_meta(&"notice","[FICTIONAL] Subdivided exterior sheets for wrecks")
	return mesh
