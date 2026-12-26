extends RefCounted
# [FICTIONAL] Registered to the game sculptures in their straight-ahead
# pose. Local +Z points aft. These are illustration coordinates. Refit
# to a replacement shell with the outlets visible in the motor replay.

# Local origin, initial direction, mouth radius, style of fitting.
# A grille or stack already modelled into the body needs no second shell.
const PORTS={
	20:[[Vector3(.0,1.152,4.092),Vector3(.0,-.106,1.),.384,"grille"]],
	21:[[Vector3(1.986,1.219,2.578),Vector3(.85,-.074,.531),.103,"hood"],
		[Vector3(-1.986,1.219,2.578),Vector3(-.85,-.074,.531),.103,"hood"]],
	22:[[Vector3(-1.811,1.188,2.271),Vector3(-1.,-.141,.299),.145,"hood"]],
	23:[[Vector3(-2.012,1.231,2.441),Vector3(-1.,-.177,.384),.138,"hood"]],
	30:[[Vector3(1.86,1.438,-1.18),Vector3(1.,.111,.16),.233,"grille"]],
	31:[[Vector3(1.761,1.362,-1.782),Vector3(.83,.151,.47),.121,"hood"]],
	32:[[Vector3(-1.806,1.172,2.113),Vector3(-.94,-.236,.395),.146,"hood"]],
	33:[[Vector3(1.888,1.463,-1.74),Vector3(.876,.123,.28),.153,"hood"]],
	90:[[Vector3(.6,.484,2.462),Vector3(.207,-.149,.993),.051,"tail"]],
	91:[[Vector3(-.625,.526,2.702),Vector3(-.299,-.111,.92),.062,"tail"]],
	92:[[Vector3(1.306,.814,-.756),Vector3(.91,-.212,.474),.074,"elbow"]],
	93:[[Vector3(.657,.588,3.074),Vector3(.169,-.197,.981),.072,"tail"]],
	130:[[Vector3(.62,.781,2.868),Vector3(.124,-.204,.961),.074,"tail"]],
	131:[[Vector3(.56,.565,2.873),Vector3(.227,-.183,.94),.063,"tail"]],
	132:[[Vector3(-.5,.605,2.724),Vector3(-.471,-.227,.883),.069,"tail"]],
	133:[[Vector3(.546,.591,2.996),Vector3(.337,-.219,.925),.078,"tail"]],
	140:[[Vector3(1.094,3.124,-1.857),Vector3(.071,1.,.212),.094,"riser"]],
	141:[[Vector3(1.534,1.973,-2.297),Vector3(.916,.21,.427),.124,"hood"]],
	142:[[Vector3(-1.505,.959,-.814),Vector3(-.962,-.243,.541),.081,"elbow"]],
	143:[[Vector3(-.951,3.117,-1.798),Vector3(.0,.58,.877),.086,"stack"]],
}
const CUPS=[Vector3(1.61,2.222,-.88),Vector3(1.543,2.04,-.36),
	Vector3(1.422,1.798,-.068),Vector3(1.487,2.193,-.099)]
const DONORS=[93,92,92,93]

static func for_body(key:int) -> Array:
	return PORTS.get(DONORS[key%10] if key/10==15 else key,[])


# One surface per mount regardless of the number of rolled rings and
# vanes. Flat plate edges, bevel rims and dark returns read at road level.
var tool=SurfaceTool.new()
var steel=Color("535047").srgb_to_linear()
var burned=Color("292928").srgb_to_linear()
var hollow=Color("0b0d0e").srgb_to_linear()
var edge=Color("898474").srgb_to_linear()
var paint:Color
var count=0


func _quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,tint:Color):
	var normal=(c-a).cross(b-a)
	if normal.length_squared()<.000000000001: return
	tool.set_normal(normal.normalized())
	tool.set_color(tint)
	for v in [a,b,c,a,c,d]: tool.add_vertex(v)
	count+=2


func _plate(p:Vector3,size:Vector3,tint:Color,axes=Basis.IDENTITY):
	var half=axes.scaled_local(.5*size)
	for side in [-1.,1.]:
		for k in 3:
			var a=half[(k+1)%3]*side
			var b=half[(k+2)%3]
			var c=p+half[k]*side
			_quad(c-a-b,c-a+b,c+a+b,c+a-b,tint)


func _rim(p:Vector3,n:Vector3,r:float,path:Array,sides=15):
	var u=n.cross(Vector3.UP if absf(n.y)<.913 else Vector3.RIGHT).normalized()*r
	var v=n.cross(u)
	for j in sides:
		var a=TAU*j/float(sides)
		var b=TAU*(j+1)/float(sides)
		var start=u*cos(a)+v*sin(a)
		var stop=u*cos(b)+v*sin(b)
		for i in range(1,path.size()):
			var low=path[i-1]
			var high=path[i]
			var f=p+n*low[0]
			var t=p+n*high[0]
			_quad(f+start*low[1],t+start*high[1],t+stop*high[1],f+stop*low[1],high[2])


func _pipe(mouth:Vector3,n:Vector3,r:float,style:String):
	var riser=style=="riser"
	var length=.377 if riser else (.832 if style=="elbow" else .964)
	if riser: n=Vector3.UP
	_rim(mouth,n,r,[[-length,1.,steel],[-.126,1.,steel],[-.119,1.133,burned],
		[-.1,1.133,paint.lerp(steel,.43)],[-.097,1.,steel],[-.032,1.,burned],
		[-.021,1.06,steel],[-.006,1.06,steel],[.0,.97,edge],[.0,.871,burned],
		[-.079,.84,hollow],[-.083,.003,hollow]])
	if riser: return
	# Curled clamps and a shield conceal the inboard joint under the cab.
	for distance in [.235,.578]:
		var at=mouth-n*distance
		_rim(at,n,r,[[.0,.96,steel],[.0,1.11,steel],[.037,1.11,edge],[.037,.96,burned]],10)
		_plate(at+Vector3.UP*(r+.076),Vector3(.046,.168,.041),burned)


func _cowl(p:Vector3,n:Vector3,r:float,key:int):
	var sign_x=signf(n.x)
	var z=(1.62 if key in [21,141] else (2.53 if key in [23,33] else 2.07))*r
	var y=r*.888
	var center=p-Vector3.RIGHT*.064*sign_x
	_plate(center-Vector3.RIGHT*.057*sign_x,Vector3(.236,2.*y+.061,2.*z+.068),paint*.734)
	_plate(p-Vector3.RIGHT*.046*sign_x,Vector3(.116,2.*y,2.*z),hollow)
	for side in [-1.,1.]:
		_plate(center+Vector3.UP*side*(y+.011),Vector3(.207,.021,2.*z+.051),paint)
		_plate(center+Vector3.BACK*side*(z+.011),Vector3(.169,y*2.,.026),paint*.829)
		for end in [-1.,1.]:
			var bolt=center+Vector3(.088*sign_x,(y-.017)*end,(z+.011)*side)
			_plate(bolt,Vector3(.008,.019,.019),steel)
	var slats=7 if key in [31,33,141] else (4 if key==21 else 5)
	for i in slats:
		var t=float(i)/(slats-1)
		var line=center+Vector3(.084*sign_x,y*(t-.5)*1.58,.0)
		_plate(line,Vector3(.037,r*.581/slats,z*1.98),burned.lerp(paint,.125+.387*t),
			Basis(Vector3.BACK,sign_x*-.419))
	if key in [23,33,141]:
		for j in [-1.,1.]:
			var pylon=center+Vector3(.109*sign_x,.0,j*z*.467)
			_plate(pylon,Vector3(.022,2.*y+.031,.023),paint*.536)
	if key in [21,22,32]:
		var rim=center+Vector3(.072*sign_x,y+.015,.0)
		_plate(rim,Vector3(.161,.019,z*2.11),paint,Basis(Vector3.BACK,-sign_x*.177))
		for v in [-1.,1.]:
			var bracket=rim+Vector3(.0,-.063,z*.963*v)
			_plate(bracket,Vector3(.128,.033,.023),paint*.62,Basis(Vector3.BACK,sign_x*.556))


func _cups():
	for side in [-1.,1.]:
		var plate=Vector3(1.408*side,2.049,-.833)
		_plate(plate,Vector3(.205,.162,.624),paint.lerp(steel,.167))
		_plate(plate+Vector3(.116*side,.0,.0),Vector3(.063,.176,.584),steel)
		for j in 6:
			var s=j-2.5
			var n=Vector3(side*(.65+.123*s),.686,-.584+.11*s).normalized()
			var q=plate+Vector3(side*(.106-.012*absf(s)),.0,.0917*s)
			_rim(q,n,.047,[[.0,1.,steel],[.133,1.,paint],[.133,1.058,edge],[.159,1.058,steel],
				[.159,1.,burned],[.207,1.,paint],[.21,.946,edge],[.21,.847,steel],[.186,.84,burned],
				[.185,.009,hollow]],12)


func form(key:int,color:Color,turret=false) -> Mesh:
	paint=color.srgb_to_linear()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	if turret:
		_cups()
	else:
		for port in for_body(key):
			match port[3]:
				"grille","stack": continue
				"hood": _cowl(port[0],port[1],port[2],key)
				_: _pipe(port[0],port[1].normalized(),port[2],port[3])
	if not count: return null
	var mat=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.roughness=.671
	mat.metallic=.344
	tool.set_material(mat)
	return tool.commit()


static func attach(parent:Node3D,mesh:Mesh,label:String) -> MeshInstance3D:
	var detail=MeshInstance3D.new()
	detail.name=label
	detail.mesh=mesh
	detail.visibility_range_end=91.
	detail.visibility_range_end_margin=7.
	parent.add_child(detail)
	return detail
