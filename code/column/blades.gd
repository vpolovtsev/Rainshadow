extends RefCounted
# [FICTIONAL] The small parts on the existing windscreen trim only need
# one shared mesh per cabin. The UV tags identify what they follow.
const Drives=preload("res://code/column/windscreen.gd")
const SPINDLE=-30.
const ARM=-31.
const BLADE=-32.
const RUBBER=Color(.012,.013,.012)
const CLIP=Color(.031,.033,.035)
const EDGE=Color(.136,.129,.113)
const STEEL=Color(.287,.27,.226)
const BRONZE=Color(.173,.11,.056)
static var library={}
var points=PackedVector3Array()
var normals=PackedVector3Array()
var tints=PackedColorArray()
var keys=PackedVector2Array()
var indices=PackedInt32Array()
var anchor:Vector4
var joint:Vector4
var sizing=Vector4(.0,1.,.0,.0)
var side:float
var island:float

static func for_cab(donor:int):
	if not Drives.SETTINGS.has(donor): return null
	if not library.has(donor):
		var source=load("res://code/column/blades.gd").new()
		source.sizing=Drives.FIT.get(donor,source.sizing)
		library[donor]=source._build(Drives.SETTINGS[donor])
	return library[donor]

func _at(x:float,y:float,z:float):
	var dy=y*sizing.y
	return Vector3((sizing.x+x*anchor.w)*side,anchor.x+dy,anchor.y+anchor.z*dy+joint.z*x-z)

func _add(p:Vector3,n:Vector3,c:Color):
	points.append(p)
	normals.append(n)
	tints.append(c)
	keys.append(Vector2(.0,island))

func _face(i:int,j:int,k:int):
	# The two halves of a swept pair are mirror images.
	var back=(points[j]-points[i]).cross(points[k]-points[i]).dot(normals[i])>.0
	indices.append(i)
	indices.append(k if back else j)
	indices.append(j if back else k)

func _quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,normal:Vector3,tint:Color):
	var k=points.size()
	for p in [a,b,c,d]: _add(p,normal,tint)
	_face(k,k+1,k+2)
	_face(k,k+2,k+3)

# A pressed channel with a shallow bevel to catch light along the edge.
func _channel(a:Vector3,b:Vector3,axis:Vector3,w:float,h:float,tint:Color):
	var u=(b-a).normalized()
	var v=u.cross(axis).normalized()
	var n=v.cross(u)
	var c=minf(.0021,minf(w,h)*.41)
	var border=[-w*v+(h-c)*n,(-w+c)*v+h*n,(w-c)*v+h*n,w*v+(h-c)*n,
				w*v-(h-c)*n,(w-c)*v-h*n,(-w+c)*v-h*n,-w*v-(h-c)*n]
	for j in border.size():
		var p=border[j]
		var q=border[(j+1)%border.size()]
		var edge=(p-q).cross(u).normalized()
		if edge.dot(p)<.0: edge=-edge
		var bright=tint.lerp(EDGE,.218) if j%2==0 else tint
		_quad(a+p,b+p,b+q,a+q,edge,bright)
		for t in 2:
			var center=b if t==1 else a
			var k=points.size()
			for off in [Vector3.ZERO,p,q]: _add(center+off,u if t==1 else -u,tint)
			_face(k,k+1,k+2)

func _pin(p:Vector3,n:Vector3,r:float,d:float,c:Color,count:int=12):
	var v=n.cross(Vector3.UP if absf(n.y)<.95 else Vector3.RIGHT).normalized()
	var start=points.size()
	var crown=p+n*d
	for i in count:
		var normal=v.rotated(n,TAU*i/count)
		_add(p+normal*r,normal,c)
		_add(crown+normal*r,normal,c)
		_add(crown+normal*r,n,c)
	_add(crown,n,c)
	for i in count:
		var f=start+3*i
		var g=start+3*((i+1)%count)
		_face(f,g,g+1)
		_face(f,g+1,f+1)
		_face(f+2,g+2,start+count*3)

func _half():
	var forward=Vector3(joint.z*side/anchor.w,anchor.z,-1.).normalized()
	var motor=_at(.78,-.018,.055)
	var hinge=_at(.485,.098,.058)
	var lead=_at(.168,.084,.035)
	var end=_at(.865,.113,.035)
	var rail=(end-lead).normalized()
	var tangent=rail.cross(forward).normalized()*side
	var along=(hinge-motor).normalized()
	var edge=along.cross(forward).normalized()
	island=SPINDLE
	_pin(motor-forward*.022,forward,.037,.013,CLIP,18)
	_pin(motor-forward*.013,forward,.031,.021,RUBBER,18)
	island=ARM
	# The raised boot wraps the original light-coloured arm with a
	# deep pocket, an inset and the two stepped faces of a nut.
	_channel(motor-along*.016+forward*.008,motor.lerp(hinge,.298)+forward*.007,forward,.021,.015,CLIP)
	_pin(motor+forward*.013,forward,.019,.012,RUBBER,16)
	_pin(motor+forward*.025,forward,.012,.003,EDGE,16)
	_pin(motor+forward*.028,forward,.009,.005,BRONZE,6)
	_pin(motor+forward*.033,forward,.005,.0014,STEEL,10)
	var lock=motor.lerp(hinge,.231)
	_pin(lock-edge*.023+forward*.01,edge,.009,.047,RUBBER)
	_pin(lock+edge*.024+forward*.01,edge,.0055,.0017,STEEL)
	_channel(motor.lerp(hinge,.264)+forward*.008,hinge+forward*.01,forward,.0121,.008,CLIP)
	_channel(motor.lerp(hinge,.294)+forward*.016,hinge-along*.053+forward*.018,forward,.0041,.0014,RUBBER)
	island=BLADE
	var mid=lead.lerp(end,.455)
	_channel(lead-forward*.013,end-forward*.013,forward,.006,.0092,RUBBER)
	_channel(lead-forward*.025,end-forward*.025,forward,.0027,.0065,RUBBER)
	for s in [-1.,1.]:
		var tip=lead if s<0 else end
		var stem=mid.lerp(tip,.53)+forward*.032
		var start=mid+forward*.032+rail*.02*s
		_channel(start,stem,forward,.006,.0058,CLIP)
		for shift in [-.14,.14]:
			var shoe=mid.lerp(tip,.53+shift)+forward*.008
			_channel(stem,shoe,forward,.0058,.0034,CLIP)
			_channel(shoe-rail*.011,shoe+rail*.011,forward,.0157,.009,CLIP)
			_pin(shoe+forward*.009,forward,.004,.0013,EDGE)
		_channel(tip-rail*.014*s,tip+rail*.004*s,forward,.0149,.0164,RUBBER)
		_pin(stem-tangent*.008,tangent,.006,.016,CLIP)
		_pin(stem+tangent*.008,tangent,.003,.0012,STEEL)
	# The carrier rotates around the other end of the arm. Its centre
	# stays at the same point even when the arm overtakes the blade.
	_channel(hinge-rail*.042,hinge+rail*.047,forward,.015,.014,CLIP)
	_channel(hinge-rail*.029+forward*.016,hinge+rail*.032+forward*.016,forward,.018,.005,RUBBER)
	_pin(hinge+forward*.015,forward,.015,.0092,CLIP,18)
	_pin(hinge+forward*.0242,forward,.0087,.0023,EDGE)
	_pin(hinge+forward*.0265,forward,.0044,.0009,RUBBER,6)

func _build(spec):
	anchor=spec[0]
	joint=spec[1]
	for s in [-1.,1.]:
		side=s
		_half()
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_COLOR]=tints
	arrays[Mesh.ARRAY_TEX_UV]=keys
	arrays[Mesh.ARRAY_INDEX]=indices
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	# Swept bounds include the upper and outer limits of every part.
	var low=anchor.x-(.69 if sizing.y<.0 else .12)
	mesh.custom_aabb=AABB(Vector3(-1.59,low,anchor.y-.285),Vector3(3.18,1.248,.813))
	return mesh
