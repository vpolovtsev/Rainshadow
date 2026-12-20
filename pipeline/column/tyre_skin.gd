extends SceneTree
# [FICTIONAL] Split the existing wheel at its moulded bead. Leave the rim
# on the axle. Give the band a lining and a seam across the blocks, with
# loose cords along both edges. Use the original paint, lugs and normals.
const ROOT="res://assets/units/column/"
var xyz=PackedVector3Array()
var normal=PackedVector3Array()
var colors=PackedColorArray()
var curve=PackedVector2Array()
var indices=PackedInt32Array()
var remap={}

func _ring(mesh:Mesh):
	var data=mesh.surface_get_arrays(0)
	var points:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
	var ns:PackedVector3Array=data[Mesh.ARRAY_NORMAL]
	var paint:PackedColorArray=data[Mesh.ARRAY_COLOR]
	var tri:PackedInt32Array=data[Mesh.ARRAY_INDEX]
	var angle=PackedFloat32Array()
	var edge=PackedByteArray()
	for v in points:
		var phi=atan2(v.z,v.y)/TAU
		# Keep a short ragged cut on the exposed face. The raised tread
		# blocks can cross the slit. Carry each triangle on its own end.
		angle.append(fposmod(phi,1.))
		edge.append(int(v.y*v.y+v.z*v.z>.574*.574))
	for i in range(0,tri.size(),3):
		var a=tri[i]
		var b=tri[i+1]
		var c=tri[i+2]
		if not (edge[a] or edge[b] or edge[c]): continue
		var middle=points[a]+points[b]+points[c]
		var end=middle.z<0.
		for v in [a,b,c]:
			var u=angle[v]
			if end and u<.25: u+=1.
			elif not end and u>.75: u-=1.
			var k=3*v+int(floor(u))
			if not remap.has(k):
				remap[k]=xyz.size()
				xyz.append(points[v])
				normal.append(ns[v])
				colors.append(paint[v])
				curve.append(Vector2(u,.0))
			indices.append(remap[k])

func _face(a:Vector3,b:Vector3,c:Vector3,d:Vector3,u:float,v:float,tone:Color,signal_id:float):
	var start=xyz.size()
	var n=(b-d).cross(c-a).normalized()
	if not n.is_normalized(): return
	xyz.append_array(PackedVector3Array([a,b,c,d]))
	for j in 4:
		colors.append(tone)
		normal.append(n)
		curve.append(Vector2(u if j in [0,3] else v,signal_id))
	indices.append_array(PackedInt32Array([start,start+2,start+1,start,start+3,start+2]))

func _lining():
	# Proper inner shoulders and a dark, hollow section. These surfaces
	# come into view as each strip separates and rolls off the wheel.
	var last=[]
	for i in 65:
		var u=float(i)/64.
		var side=Vector3.RIGHT
		var n=Vector3(.0,cos(u*TAU),sin(u*TAU))
		var shape=[n*.554-side*.462,n*.576-side*.386,n*.819-side*.344,n*.854-side*.273,
			n*.854+side*.273,n*.819+side*.344,n*.576+side*.38,n*.56+side*.448]
		if i:
			for j in 7:
				var shade=Color(.026,.022,.019)*(.72+.15*sin(i*.23+j*3.12))
				_face(last[j],shape[j],shape[j+1],last[j+1],u-1./64.,u,shade,.17)
		last=shape

func _ends():
	# A cut wall between the sidewall, crown and hollow lining.
	# Both ends use the original section and can curl independently.
	var shape=[Vector2(-.435,.556),Vector2(-.492,.675),Vector2(-.505,.77),
		Vector2(-.482,.857),Vector2(-.425,.918),Vector2(-.334,.934),Vector2(-.156,.942),
		Vector2(.164,.944),Vector2(.329,.936),Vector2(.429,.91),Vector2(.467,.867),
		Vector2(.491,.814),Vector2(.504,.757),Vector2(.505,.701),Vector2(.483,.614),Vector2(.466,.562)]
	var base=[Vector2(-.462,.554),Vector2(-.37,.675),Vector2(-.352,.77),
		Vector2(-.344,.819),Vector2(-.306,.838),Vector2(-.273,.854),Vector2(-.162,.854),
		Vector2(.163,.854),Vector2(.273,.854),Vector2(.315,.832),Vector2(.344,.819),
		Vector2(.345,.813),Vector2(.353,.758),Vector2(.362,.701),Vector2(.375,.615),Vector2(.448,.56)]
	for u in [0.,1.]:
		var left=Vector3.ZERO
		var right=Vector3.ZERO
		var lower=Vector3.ZERO
		for j in shape.size():
			var a=Vector3(shape[j].x,shape[j].y,.0)
			var c=Vector3(base[j].x,base[j].y,.0)
			var b=a.lerp(c,.334+.12*sin(j*7.11))
			b.z=(.037+.032*cos(j*3.7+u))*(2.*u-1.)
			if j:
				_face(left,a,b,right,u,u,Color(.036,.028,.019),.41)
				_face(right,b,c,lower,u,u,Color(.015,.014,.013),.41)
			left=a
			right=b
			lower=c

func _cords():
	var rng=RandomNumberGenerator.new()
	rng.seed=498735
	for end in [0.,1.]:
		var sign_u=1.-2.*end
		for cord in 37:
			var x=rng.randf_range(-.394,.394)
			var r=.91+.024*cos(float(cord)*3.366)
			var a=Vector3(x,r,sign_u*.085)
			var span=rng.randf_range(.086,.377)
			var bend=rng.randf_range(-.159,.193)
			var flare=rng.randf_range(-.18,.16)
			var bright=rng.randf_range(.45,1.47)
			var wire=cord>8
			var width=.0033 if wire else .026
			var paint=Color(.248,.147,.087)*bright if wire else Color(.025,.021,.019)
			var axis=Vector3.RIGHT*width
			for j in range(1,9):
				var f=float(j)/8.
				var b=Vector3(x+flare*f*f,r+bend*f*f+.007*sin(f*9.+cord),sign_u*(.085-f*span))
				var next=Vector3(cos(f*3.4),sin(f*3.4),.0)*width
				_face(a-axis,b-next,b+next,a+axis,end,end,paint,1. if wire else .65)
				a=b
				axis=next

func _relief() -> bool:
	var bytes=FileAccess.get_file_as_bytes("res://.work/wheels74/mould.rgba")
	if bytes.size()!=4096*512*4: return false
	var map=Image.create_from_data(4096,512,false,Image.FORMAT_RGBA8,bytes)
	if map.generate_mipmaps()!=OK or map.compress(Image.COMPRESS_BPTC)!=OK: return false
	return ResourceSaver.save(map,"res://assets/units/column/salvage/mould.res")==OK

func _init():
	var keys=OS.get_cmdline_user_args()
	if keys.is_empty():
		if not _relief():
			push_error("Run pipeline/column/mould.py before packing tyres")
			quit(1)
			return
		keys.append("")
	for key in keys:
		if key not in ["","130","131","132","133","140","141","142","143"] or not _form(key):
			push_error("Cannot pack wheel group ",key)
			quit(1)
			return
	quit()

func _form(key:String) -> bool:
	xyz.clear()
	normal.clear()
	colors.clear()
	curve.clear()
	indices.clear()
	remap.clear()
	var scene=load(ROOT+"tyre"+key+".glb").instantiate()
	var part=scene if scene is MeshInstance3D else scene.find_children("*","MeshInstance3D",true,false)[0]
	var base=part.mesh
	scene.free()
	var rim=preload("res://pipeline/column/casing.gd").new().build(base)
	if ResourceSaver.save(rim,ROOT+"salvage/rim"+key+".res",ResourceSaver.FLAG_COMPRESS)!=OK:
		return false
	_ring(base)
	var outer=indices.size()
	_lining()
	_ends()
	_cords()
	var data=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=xyz
	data[Mesh.ARRAY_NORMAL]=normal
	data[Mesh.ARRAY_COLOR]=colors
	data[Mesh.ARRAY_TEX_UV]=curve
	data[Mesh.ARRAY_INDEX]=indices
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	mesh.set_meta(&"notice","[FICTIONAL] Flexible tyre with one opening")
	mesh.set_meta(&"outer",outer)
	mesh.set_meta(&"tyre_data",[base.get_faces()])
	var error=ResourceSaver.save(mesh,ROOT+"salvage/tread"+key+".res",ResourceSaver.FLAG_COMPRESS)
	print("Tyre ",key," outer ",outer/3,", complete strip ",indices.size()/3,", vertices ",xyz.size(),", status ",error)
	return error==OK
