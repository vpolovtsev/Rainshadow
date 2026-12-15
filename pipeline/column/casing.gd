extends RefCounted
# [FICTIONAL] Retain the original dish, remove the moulded tread and add
# curled remnants. Coordinates here use the smaller resting wheel pose.
const STEPS=88
const BEAD=Color(.121,.086,.045)
const CHAR=Color(.009,.007,.006)
const RAISED=Color(.025,.018,.014)
const STEEL=Color(.145,.13,.106)
var xyz=PackedVector3Array()
var normal=PackedVector3Array()
var pigment=PackedColorArray()
var indices=PackedInt32Array()

func _face(a,b,c,d,color):
	var n=(c-a).cross(b-d).normalized()
	var first=xyz.size()
	xyz.append_array(PackedVector3Array([a,b,c,d]))
	for i in 4:
		normal.append(n)
		pigment.append(color)
	indices.append_array(PackedInt32Array([first,first+1,first+2,first,first+2,first+3]))

func _dish(tyre):
	var input=tyre.surface_get_arrays(0)
	var tri:PackedInt32Array=input[Mesh.ARRAY_INDEX]
	var points:PackedVector3Array=input[Mesh.ARRAY_VERTEX]
	var remap={}
	for k in range(0,tri.size(),3):
		var retain=true
		for j in 3:
			var v=points[tri[k+j]]
			if v.y*v.y+v.z*v.z>.574*.574:
				retain=false
				break
		if not retain: continue
		for j in 3:
			var i=tri[k+j]
			if not remap.has(i):
				remap[i]=xyz.size()
				# Cancel the crushed casing scale on the metal dish.
				xyz.append(points[i]/Vector3(.83,.72,.72))
				normal.append((input[Mesh.ARRAY_NORMAL][i]*Vector3(.83,.72,.72)).normalized())
				pigment.append(input[Mesh.ARRAY_COLOR][i])
			indices.append(remap[i])

func _section(i):
	var phi=TAU*(i%STEPS)/STEPS
	var axis=Vector3(0.,cos(phi),sin(phi))
	var fold=.009*sin(12.*phi)+.007*cos(8.*phi)
	var tear=sin(3.*phi+.71)+.35*cos(8.*phi)+.27*sin(21.*phi)
	var open=smoothstep(-.37,.991,tear)
	var r=.849+fold
	var flap=.169*open*(.814+.186*sin(28.*phi))
	var x=Vector3.RIGHT
	return [axis*.722-x*.476,axis*(r-.063)-x*.521,axis*r-x*.397,
		axis*(r+.003+flap*.49)-x*.318,axis*(r+.011+flap*.66)+x*.267,
		axis*(r-.007)+x*.441,axis*(r-.02+flap)+x*(.444+.079*open),axis*(r-.036)+x*.519,
		axis*.741+x*.519,axis*.718+x*.46]

func build(tyre):
	_dish(tyre)
	var previous=_section(0)
	for i in range(1,STEPS+1):
		var next=_section(i)
		for j in previous.size()-1:
			var tone=CHAR
			if j==1 or j==7: tone=BEAD.lerp(STEEL,.21+.14*cos(i*.49))
			elif j==8: tone=STEEL
			elif j in [2,4] and i%15>12: tone=RAISED
			_face(previous[j],next[j],next[j+1],previous[j+1],tone)
		previous=next
	# Thin broken strands sit along the outer lip where the dark skin ends.
	for s in 3:
		var p=Vector3.ZERO
		for i in STEPS:
			var phi=TAU*i/STEPS
			var axis=Vector3(0.,cos(phi),sin(phi))
			var curl=.032*sin(16.*phi+s*.72)
			var q=axis*(.891+curl+.055*cos(phi*4.+s*1.7))+Vector3.RIGHT*(.493+.022*s+curl)
			if i%20<13 and i>0: _face(p,q,q+Vector3.RIGHT*.013,p+Vector3.RIGHT*.013,BEAD)
			p=q
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=xyz
	arrays[Mesh.ARRAY_NORMAL]=normal
	arrays[Mesh.ARRAY_COLOR]=pigment
	arrays[Mesh.ARRAY_INDEX]=indices
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.set_meta("notice","[FICTIONAL] Collapsed casing")
	return mesh
