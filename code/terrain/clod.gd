extends RefCounted
# [FICTIONAL] Closed lump of exposed soil. Each column runs from the
# buried heel, around a split shelf and up across the broken crust.
# One indexed surface supplies all pieces, including the paired root mat.
const FOOTPRINT=[
	Vector2(.49,-.061),Vector2(.41,.24),Vector2(.18,.438),
	Vector2(.055,.359),Vector2(-.16,.528),Vector2(-.391,.371),
	Vector2(-.469,.124),Vector2(-.414,-.029),Vector2(-.548,-.283),
	Vector2(-.147,-.473),Vector2(.103,-.521),Vector2(.347,-.396)
]
const LEDGE=[.72,.96,1.08,1.04,.84,.98,.91,.81,.88,1.09,.91,.73]
const TOP=[.36,.32,.42,.29,.401,.38,.341,.371,.44,.28,.36,.283]
static var shared:ArrayMesh

static func mesh() -> ArrayMesh:
	if shared: return shared
	var ncols=FOOTPRINT.size()
	var verts=PackedVector3Array()
	var triangles=PackedInt32Array()
	for level in 4:
		for i in ncols:
			var arm=FOOTPRINT[i]
			var shear=arm.orthogonal()
			var lip=LEDGE[i]
			var p=Vector2.ZERO
			var height=0.
			match level:
				0:
					p=arm*(.61+.11*sin(i*3.22))+Vector2(.046,.032)
					height=-.463+.092*cos(i*1.72)
				1:
					p=arm*(1.15-lip*.18)-shear*.069
					height=-.142+.102*sin(i*1.6+.5)
				2:
					p=arm*lip+shear*.047
					height=TOP[i]-.204+.086*cos(i*2.49)
				3:
					p=arm*(.61+.22*lip)-Vector2(.032,.011)
					height=TOP[i]
			verts.append(Vector3(p.x,height,p.y))
	verts.append(Vector3(.074,-.58,-.021))
	verts.append(Vector3(-.041,.464,-.072))
	for i in ncols:
		var j=(i+1)%ncols
		triangles.append_array(PackedInt32Array([j,i,4*ncols,3*ncols+i,3*ncols+j,4*ncols+1]))
		for level in 3:
			var a=i+level*ncols
			var b=j+level*ncols
			if (level+i)%2:
				triangles.append_array(PackedInt32Array([a,b,b+ncols,a,b+ncols,a+ncols]))
			else:
				triangles.append_array(PackedInt32Array([a,b,a+ncols,a+ncols,b,b+ncols]))
	# Godot's front face runs clockwise. The shader retains flat edges and
	# uses these area-weighted directions for the material projections.
	var normals=PackedVector3Array()
	normals.resize(verts.size())
	for k in range(0,triangles.size(),3):
		var a=verts[triangles[k]]
		var n=(verts[triangles[k+2]]-a).cross(verts[triangles[k+1]]-a)
		for j in 3: normals[triangles[k+j]]+=n
	var uv=PackedVector2Array()
	for i in verts.size():
		normals[i]=normals[i].normalized()
		uv.append(Vector2(verts[i].x,verts[i].z))
	var data=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=verts
	data[Mesh.ARRAY_NORMAL]=normals
	data[Mesh.ARRAY_TEX_UV]=uv
	data[Mesh.ARRAY_INDEX]=triangles
	shared=ArrayMesh.new()
	shared.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return shared
