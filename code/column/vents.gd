extends RefCounted
# [FICTIONAL] Registered to the game sculptures in their straight-ahead
# pose. Local +Z points aft. These are illustration coordinates. Refit
# to a replacement shell with the outlets visible in the motor replay.

# Local origin, initial direction, mouth radius, style of fitting.
# The two grilles and a stack already have slats or a bore in the host.
const PORTS={
	20:[[Vector3(-.01,1.186,4.146),Vector3(.0,-.106,1.),.283,"grille"]],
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
	# On the innermost annulus the first triangle can be tiny even
	# though its other half covers most of the exposed center.
	if normal.length_squared()<.000000000001: normal=(d-a).cross(c-a)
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


# A washer recessed behind each chamfered hex. Keep the small glints
# on the exposed rim and leave the bores of the pipes dark.
func _stud(p:Vector3,n:Vector3,r:float):
	_rim(p,n,r,[[.0,1.31,burned],[r*.226,1.31,steel],[r*.318,1.18,edge],
		[r*.318,.77,burned]],12)
	_rim(p,n,r,[[r*.208,.963,steel],[r*.793,.963,steel],[r*.93,.812,edge],
		[r*.93,.004,steel]],6)


func _blade(p:Vector3,width:float,length:float,sign_x:float,coat:Color):
	var turn=Basis(Vector3.BACK,sign_x*-.419)
	var end=Vector3.BACK*sign_x*length
	var x=turn.x*sign_x*.022
	var y=turn.y*width
	var corners=[p-x-y,p+x*.827-y,p+x-y*.443,p+x+y*.44,p+x*.833+y,p-x+y]
	var tints=[burned,coat.lerp(steel,.66),coat,coat.lerp(edge,.48),coat.lerp(paint,.274),burned]
	for i in corners.size():
		var a=corners[i]
		var b=corners[(i+1)%corners.size()]
		_quad(a-end,a+end,b+end,b-end,tints[i])


func _pipe(mouth:Vector3,n:Vector3,r:float,style:String):
	var riser=style=="riser"
	var length=.377 if riser else (.832 if style=="elbow" else .964)
	if riser: n=Vector3.UP
	_rim(mouth,n,r,[[-length,1.,steel],[-.126,1.,steel],[-.119,1.133,burned],
		[-.1,1.133,paint.lerp(steel,.43)],[-.097,1.,steel],[-.032,1.,burned],
		[-.021,1.06,steel],[-.006,1.06,steel],[.0,.97,edge],[.0,.871,burned],
		[-.079,.84,hollow],[-.083,.003,hollow]])
	if riser:
		var joint=mouth-n*.281
		_rim(joint,n,r,[[.0,.979,burned],[.0,1.16,steel],[.037,1.16,paint],
			[.039,1.09,edge],[.039,.958,burned]],16)
		_stud(joint+Vector3(1.114*r,.019,.0),Vector3.RIGHT,.011)
		return
	# Curled clamps and a shield conceal the inboard joint under the cab.
	for distance in [.235,.578]:
		var at=mouth-n*distance
		_rim(at,n,r,[[.0,.96,steel],[.0,1.11,steel],[.037,1.11,edge],[.037,.96,burned]],10)
		var up=(Vector3.UP-n*n.y).normalized()
		var bracket=at+up*(r+.062)
		var cross=up.cross(n)
		var side=signf(mouth.x)
		var face=cross*side if absf(cross.x)>.5 else -cross*signf(n.x)
		_plate(bracket,Vector3(.036,.139,.056),burned,Basis(cross,up,n))
		_stud(bracket+face*.017,face,.009)


func _cowl(p:Vector3,n:Vector3,r:float,key:int):
	var sign_x=signf(n.x)
	var z=(1.62 if key in [21,141] else (2.53 if key in [23,33] else 2.07))*r
	var y=r*.888
	var center=p-Vector3.RIGHT*.064*sign_x
	_plate(center-Vector3.RIGHT*.071*sign_x,Vector3(.236,2.*y+.061,2.*z+.068),paint*.734)
	_plate(p-Vector3.RIGHT*.052*sign_x,Vector3(.103,2.*y,2.*z),hollow)
	for side in [-1.,1.]:
		_plate(center+Vector3.UP*side*(y+.011),Vector3(.207,.021,2.*z+.051),paint)
		_plate(center+Vector3.BACK*side*(z+.011),Vector3(.169,y*2.,.026),paint*.829)
		for end in [-1.,1.]:
			var bolt=center+Vector3(.084*sign_x,(y-.017)*end,(z+.011)*side)
			_stud(bolt,Vector3.RIGHT*sign_x,.009)
	var slats=7 if key in [31,33,141] else (4 if key==21 else 5)
	for i in slats:
		var t=float(i)/(slats-1)
		var line=center+Vector3(.084*sign_x,y*(t-.5)*1.58,.0)
		_blade(line,r*.258/slats,z,sign_x,burned.lerp(paint,.125+.387*t))
	if key in [23,33,141]:
		for j in [-1.,1.]:
			var pylon=center+Vector3(.109*sign_x,.0,j*z*.467)
			_plate(pylon,Vector3(.022,2.*y+.031,.023),paint*.536)
			for h in [-1.,1.]:
				_stud(pylon+Vector3(.01*sign_x,(y-.006)*h,.0),Vector3.RIGHT*sign_x,.007)
	if key in [21,22,32]:
		var rim=center+Vector3(.072*sign_x,y+.015,.0)
		_plate(rim,Vector3(.161,.019,z*2.11),paint,Basis(Vector3.BACK,-sign_x*.177))
		var lip=rim+Vector3(.074*sign_x,-.022,.0)
		_plate(lip,Vector3(.013,.028,z*2.11),paint.lerp(steel,.31),
			Basis(Vector3.BACK,-sign_x*.177))
		_plate(lip-Vector3(.009*sign_x,.014,.0),Vector3(.027,.006,z*2.105),burned)
		for v in [-1.,1.]:
			var bracket=rim+Vector3(.0,-.063,z*.963*v)
			_plate(bracket,Vector3(.128,.033,.023),paint*.62,Basis(Vector3.BACK,sign_x*.556))


static func tube_at(side:float,index:int):
	var plate=Vector3(1.408*side,2.049,-.833)
	var s=index-2.5
	var n=Vector3(side*(.65+.123*s),.686,-.584+.11*s).normalized()
	var q=plate+Vector3(side*(.106-.012*absf(s)),.0,.0917*s)
	return [q,n]


static func release(key:int,side:float,lane:int) -> Vector3:
	if key==20:
		var line=tube_at(side,lane)
		return line[0]+line[1]*.21
	var seat=CUPS[key%10]
	seat.x*=side
	return seat


func _cups():
	for side in [-1.,1.]:
		var plate=Vector3(1.408*side,2.049,-.833)
		_plate(plate,Vector3(.205,.162,.624),paint.lerp(steel,.167))
		_plate(plate+Vector3(.116*side,.0,.0),Vector3(.063,.176,.584),steel)
		for sign_z in [-1.,1.]:
			var nut=plate+Vector3(.146*side,-.046,.267*sign_z)
			_stud(nut,Vector3.RIGHT*side,.014)
		for j in 6:
			var line=tube_at(side,j)
			var q=line[0]
			var n=line[1]
			_rim(q,n,.047,[[.0,1.,steel],[.133,1.,paint],[.133,1.058,edge],[.159,1.058,steel],
				[.159,1.,burned],[.207,1.,paint],[.21,.946,edge],[.21,.847,steel],[.186,.84,burned],
				[.185,.009,hollow]],12)


# One open hole per span. A short bevel catches light at grazing
# angles and the dark return remains open between the slats.
func _punch(p:Vector3,x:Vector3,y:Vector3,r:float,tint:Color):
	var axis=x.cross(y).normalized()
	var depth=axis*.019
	for j in 12:
		var a=Vector2.RIGHT.rotated(TAU*(j+.5)/12.)
		var b=Vector2.RIGHT.rotated(TAU*(j+1.5)/12.)
		var outer_a=p+(x*a.x+y*a.y)/maxf(absf(a.x),absf(a.y))
		var outer_b=p+(x*b.x+y*b.y)/maxf(absf(b.x),absf(b.y))
		var in_a=(x.normalized()*a.x+y.normalized()*a.y)*r
		var in_b=(x.normalized()*b.x+y.normalized()*b.y)*r
		var rim_a=p+in_a*1.18
		var rim_b=p+in_b*1.18
		var low=p+in_a-axis*.0023
		var high=p+in_b-axis*.0023
		_quad(outer_a,rim_a,rim_b,outer_b,tint)
		_quad(rim_a,low,high,rim_b,tint.lerp(edge,.47))
		_quad(low,p+in_a-depth,p+in_b-depth,high,burned)
		_quad(p+in_a-depth,outer_a-depth,outer_b-depth,p+in_b-depth,steel)
		_quad(outer_a,outer_b,outer_b-depth,outer_a-depth,tint*.66)


# [FICTIONAL] The rear lights fit over the donor's solid disks. A
# short hood, bezel and double seal enclose a smaller ribbed lens.
# Only the right-hand fitting has a heavy guard and lower shutter.
func _rear_light(side:float):
	var p=Vector3(1.569*side,1.516,3.834)
	var n=Vector3.BACK
	var enamel=paint.lerp(steel,.213)
	_rim(p,n,.077,[[-.012,.966,burned],[-.002,1.,steel],[.002,.943,burned],
		[.002,.782,burned],[.007,.737,enamel],[.007,.003,enamel]],20)
	var glass=p+Vector3.UP*.019
	var ruby=Color("8c1516").srgb_to_linear()
	_rim(glass,n,.045,[[.005,1.15,enamel],[.011,1.15,enamel],[.014,1.044,paint],[.014,.983,burned],
		[.012,.964,burned],[.015,.931,ruby*.61],[.018,.794,ruby],[.02,.423,ruby*.827],
		[.02,.002,ruby]],22)
	for j in 6:
		var a=TAU*j/6.
		var center=p+Vector3(.056*sin(a),.061*cos(a),.005)
		_rim(center,n,.0055,[[.0,1.38,enamel],[.008,1.21,enamel],[.009,.941,steel],
			[.01,.76,edge],[.01,.008,steel]],7)
	var visor=p+Vector3(.0,-.032,.016)
	_plate(visor,Vector3(.078,.043,.011),enamel)
	_plate(visor+Vector3(.0,.022,.006),Vector3(.087,.006,.026),paint)
	if side<.0:
		_plate(visor+Vector3(.0,-.008,.007),Vector3(.039,.012,.004),steel)
		_plate(visor+Vector3(.0,-.008,.01),Vector3(.031,.007,.003),hollow)
		return
	var cap=visor+Vector3(-.004,.0,.006)
	_rim(cap,n,.019,[[.0,1.,steel],[.005,1.,enamel],[.008,.873,paint],[.008,.006,enamel]],13)
	_plate(cap+Vector3(.016,.0,.006),Vector3(.035,.024,.006),paint)
	_stud(cap+Vector3(.03,.0,.009),n,.004)
	var guard=p+n*.067
	_rim(guard,n,.113,[[-.077,.914,enamel],[-.014,1.,enamel],[-.004,.999,paint],
		[.0,.97,paint],[.0,.842,paint],[-.004,.824,enamel],[-.013,.824,steel],[-.07,.873,enamel]],24)
	_rim(guard,n,.076,[[-.014,1.,enamel],[-.003,1.,paint],[.0,.963,paint],
		[.0,.866,paint],[-.009,.843,enamel],[-.015,1.,steel]],20)
	_plate(guard+Vector3(.0,.0,-.005),Vector3(.196,.011,.011),paint)
	_plate(guard+Vector3(.0,.031,-.005),Vector3(.125,.008,.011),paint)
	_plate(guard+Vector3(.0,-.101,-.005),Vector3(.161,.013,.075),paint)
	for sign_x in [-1.,1.]:
		var hi=Vector3(.026*sign_x,.033,-.005)
		var ear=Vector3(.043*sign_x,-.032,-.005)
		_plate(guard+hi,Vector3(.009,.061,.011),paint)
		_plate(guard+hi*1.973,Vector3(.008,.041,.01),paint,Basis(n,-sign_x*.627))
		_plate(guard+ear,Vector3(.012,.068,.011),paint,Basis(n,-sign_x*.421))
		_plate(guard+Vector3(.038*sign_x,-.081,-.005),Vector3(.017,.037,.01),paint)


func _rear():
	# The donor already has the horizontal rails. Recess the center
	# behind a worn flange and leave light in both cooling bays.
	var center=Vector3(-.01,1.186,4.168)
	var iron=Color("59483c").srgb_to_linear()
	for side in [-1.,1.]:
		_rear_light(side)
		var end=center+Vector3(.411*side,.0,.0)
		var edge_p=center+Vector3(.0,side*.326,.0)
		_plate(end-Vector3.BACK*.062,Vector3(.043,.711,.092),steel)
		_plate(edge_p-Vector3.BACK*.059,Vector3(.819,.043,.086),iron*.56)
		for j in 6:
			_punch(end+Vector3.UP*((j-2.5)*.118),Vector3.RIGHT*.031,Vector3.UP*.059,.0098,iron)
		for j in 8:
			_punch(edge_p+Vector3.RIGHT*((j-3.5)*.095),Vector3.RIGHT*.0475,Vector3.UP*.028,.0098,iron)
		# Hinge knuckles and ears on the cooler doors.
		for y in [-.181,.162]:
			var bolt=center+Vector3(.952*side,y,-.044)
			_plate(bolt,Vector3(.085,.071,.054),paint*.73)
			_stud(bolt+Vector3.BACK*.026,Vector3.BACK,.017)
			_rim(bolt+Vector3(.048*side,.0,-.023),Vector3.UP,.026,
				[[-.055,.01,burned],[-.055,1.,paint],[-.012,1.,paint],[-.012,.89,burned],
				[.012,.89,burned],[.012,1.,steel],[.056,1.,paint],[.056,.01,edge]],9)
		# Paired shackle lugs just under the rear apron.
		var foot=center+Vector3(.772*side,-.431,-.246)
		_plate(foot-Vector3.BACK*.061,Vector3(.113,.127,.353),paint*.811)
		var turn=Basis(Vector3.RIGHT,.493)
		_plate(foot+Vector3(.0,-.073,.069),Vector3(.059,.185,.101),paint*.833,turn)
		var lug=foot+Vector3(.0,-.157,.122)
		_rim(lug,Vector3.RIGHT,.061,[[-.033,.637,burned],[-.033,.866,paint],[-.021,1.,paint],
			[.021,1.,paint],[.033,.866,edge],[.033,.637,paint],[-.033,.637,burned]],14)
	for j in range(-2,3):
		_plate(center+Vector3(.139*j,.0,-.042),Vector3(.011,.593,.029),iron*.572)
	for j in 6:
		var rail=center+Vector3(.0,.107*(j-2.5),-.043)
		_plate(rail,Vector3(.771,.015,.032),iron*.676,Basis(Vector3.RIGHT,-.272))


func form(key:int,color:Color,turret=false) -> Mesh:
	paint=color.srgb_to_linear()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	if turret:
		_cups()
	else:
		for port in for_body(key):
			match port[3]:
				"grille":
					if key==20: _rear()
				"stack": continue
				"hood": _cowl(port[0],port[1],port[2],key)
				_: _pipe(port[0],port[1].normalized(),port[2],port[3])
	if not count: return null
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://code/column/fittings.gdshader")
	mat.set_shader_parameter(&"aft_grille",key==20 and not turret)
	mat.set_shader_parameter(&"sediment",preload("res://code/terrain/ruts.gd").grain())
	mat.set_shader_parameter(&"grain",preload("res://assets/units/column/workshop.png"))
	mat.set_shader_parameter(&"creases",preload("res://assets/units/column/shaped/creases.dds"))
	preload("res://code/aftermath.gd").bind_wear(mat)
	tool.set_material(mat)
	return tool.commit()


static func coat(fitting:MeshInstance3D,source:MeshInstance3D):
	for key in [&"loss",&"cab_axis",&"fire_seed",&"strike0",&"strike1",&"strike2",&"strike3"]:
		var mark=source.get_instance_shader_parameter(key)
		if mark!=null: fitting.set_instance_shader_parameter(key,mark)


static func attach(parent:Node3D,mesh:Mesh,label:String) -> MeshInstance3D:
	var detail=MeshInstance3D.new()
	detail.name=label
	detail.mesh=mesh
	detail.visibility_range_end=91.
	detail.visibility_range_end_margin=7.
	parent.add_child(detail)
	return detail
