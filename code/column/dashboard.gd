extends RefCounted
# [FICTIONAL] Seat, dash, vents, visor and handwheel geometry fitted
# against the four authored cab openings, in the game's local coordinates.
const SEATS={
	# hips, upright scale, steering hub, dish angle, rim, grip, travel, dash top
	90:[Vector3(-.522,.948,-0.2300),.922,Vector3(-.522,1.307,-0.6450),-.493,.198,0.285,1.03,Vector2(1.432,-.812)],
	91:[Vector3(-.527,1.173,-0.5360),.955,Vector3(-.527,1.543,-0.9500),-.59,.201,0.31,1.02,Vector2(1.716,-1.192)],
	92:[Vector3(-.557,1.711,-2.3450),.969,Vector3(-.557,2.075,-2.7500),-.658,.224,0.317,.963,Vector2(2.129,-3.039)],
	93:[Vector3(-.685,1.657,-1.6510),.937,Vector3(-.65,1.971,-2.0260),-.785398,.251,0.286,.783,Vector2(1.96,-2.267)]
}
const SOFT=Color(.055,.046,.033,.21)
const WEAVE=Color(.094,.081,.057,.36)
const TRIM=Color(.034,.038,.036,.67)
const DARK=Color(.013,.014,.012,.06)
const RUBBER=Color(.026,.024,.021,.13)
const STEEL=Color(.132,.119,.094,.89)
static var cabins={}
static var wheels={}
static var material:ShaderMaterial
var points=PackedVector3Array()
var axes=PackedVector3Array()
var tint=PackedColorArray()
var order=PackedInt32Array()

static func plan(donor:int,faction:int,slot:int,near_glass,far_glass):
	var v=SEATS[donor]
	return {donor=donor,faction=faction,slot=slot,near_glass=near_glass,far_glass=far_glass,
		hips=v[0],size_m=v[1],hub=v[2],tilt=v[3],radius=v[4],grasp=v[5],travel=v[6],dash=v[7]}

static func cabin(profile):
	if not cabins.has(profile.donor):
		var b=new()
		b._furniture(profile)
		cabins[profile.donor]=b._finish()
	return cabins[profile.donor]

static func rim(profile):
	if not wheels.has(profile.donor):
		var b=new()
		b._wheel(profile.radius,profile.donor==93)
		wheels[profile.donor]=b._finish()
	return wheels[profile.donor]

func _point(p:Vector3,n:Vector3,col:Color):
	points.append(p)
	axes.append(n)
	tint.append(col)

func _face(a:int,b:int,c:int,d:int):
	var side=(points[b]-points[a]).cross(points[c]-points[a])
	if side.dot(axes[a])<.0: order.append_array([a,b,c,a,c,d])
	else: order.append_array([a,d,c,a,c,b])

# Rounded seams are resolved on the geometry at close range. Flat parts
# need only two triangles and the six independent panels share their edge.
func _pad(at:Vector3,dims:Vector3,col:Color,r:float,tilt=.0):
	var rot=Basis(Vector3.RIGHT,tilt)
	var half=dims*.5
	var inner=half-Vector3.ONE*r
	for j in 3:
		for sign_v in [-1.,1.]:
			var a=(j+1)%3
			var b=(j+2)%3
			var start=points.size()
			var nx=[-half[a],-inner[a],inner[a],half[a]]
			var ny=[-half[b],-inner[b],inner[b],half[b]]
			for y in 4:
				for x in 4:
					var p=Vector3.ZERO
					p[j]=half[j]*sign_v
					p[a]=nx[x]
					p[b]=ny[y]
					var q=p.clamp(-inner,inner)
					var n=(p-q).normalized()
					_point(at+rot*(q+n*r),rot*n,col)
			for y in 3:
				for x in 3:
					var v=start+y*4+x
					_face(v,v+1,v+5,v+4)

func _tube(a:Vector3,b:Vector3,r:float,col:Color,sides=8):
	var z=(b-a).normalized()
	var x=z.cross(Vector3.UP if absf(z.y)<.973 else Vector3.RIGHT).normalized()
	var y=z.cross(x)
	var start=points.size()
	for i in sides:
		var angle=i*TAU/sides
		var n=x*cos(angle)+y*sin(angle)
		_point(a+n*r,n,col)
		_point(b+n*r,n,col)
	for i in sides:
		var j=start+2*i
		var k=start+2*((i+1)%sides)
		_face(j,k,k+1,j+1)

func _wheel(r:float,sleeve:bool):
	var thickness=.0198 if sleeve else .0151
	var count=64
	const SIDES=10
	for i in count:
		var angle=TAU*i/count
		var n=Vector3(cos(angle),sin(angle),.0)
		for j in SIDES:
			var theta=TAU*j/SIDES
			var normal=n*cos(theta)+Vector3.BACK*sin(theta)
			_point(n*r+normal*thickness,normal,RUBBER)
		if i%2==0 and i>0:
			var end=angle+.039
			_tube(n*(r-.004)+Vector3.BACK*(thickness-.0003),Vector3(cos(end),sin(end),.0)*(r-.004)+Vector3.BACK*(thickness-.0003),.00091,SOFT,5)
	# Account for the ten extra vertices at alternate stitches.
	var base=0
	for i in count:
		var offset=base+SIDES
		if i>0 and i%2==0: offset+=10
		if i==count-1: offset=0
		for j in SIDES:
			var k=(j+1)%SIDES
			_face(base+j,base+k,offset+k,offset+j)
		base=offset
	if sleeve: return
	for i in [-1,1]:
		_tube(Vector3(.0,.0,-.034),Vector3(r*i*.971,-r*.227,.0),.014,TRIM)
		_tube(Vector3(.0,-.019,-.034),Vector3(r*i*.935,-r*.357,.0),.01,TRIM)
	_tube(Vector3(.0,.0,-.039),Vector3(.0,-r,.0),.018,TRIM)
	_pad(Vector3(.0,.0,-.019),Vector3(.143,.076,.064),TRIM,.022)
	_pad(Vector3(.0,.0,.011),Vector3(.077,.043,.011),RUBBER,.004)

func _chair(root:Vector3):
	var angle=.116
	var mid=root+Vector3(.0,.181,.124)
	_pad(root+Vector3(.0,-.111,-.147),Vector3(.476,.117,.436),SOFT,.051)
	_pad(mid,Vector3(.471,.571,.136),SOFT,.056,angle)
	for j in 6:
		var y=(j-2.5)*.078
		_pad(mid+Vector3(.0,y,-.075+.116*y),Vector3(.341,.073,.05),WEAVE,.021,angle)
	for side in [-1.,1.]:
		var stem=root+Vector3(side*.069,.408,.15)
		_tube(stem,stem+Vector3.UP*.184,.007,STEEL)
		var pace=mid+Vector3(.186*side,.0,-.052)
		_pad(pace,Vector3(.112,.545,.135),SOFT,.044,angle)
		_tube(pace+Vector3(.0,-.205,-.086),pace+Vector3(.0,.208,-.039),.003,WEAVE)
	_pad(root+Vector3(.0,.603,.135),Vector3(.315,.189,.117),SOFT,.043,angle)
	_pad(root+Vector3(.0,.604,.087),Vector3(.283,.157,.063),WEAVE,.028,angle)

# [FICTIONAL] Dashboard dials are decorative. The two main needles track
# animation speed. The smaller gauges drift around a different rest pose.
# This mesh shares the cabin material and never needs its own draw.
func _instrument(center:Vector3,rot:Basis,r:float,hand:int):
	var n=rot.z
	var data=hand/3.
	var a=points.size()
	for t in [Vector2(-1.,-1.),Vector2(1.,-1.),Vector2(1.,1.),Vector2(-1.,1.)]:
		_point(center+(t.x*rot.x+t.y*rot.y)*r,n,Color(t.x*.5+.5,t.y*.5+.5,data,1.))
	_face(a,a+1,a+2,a+3)

func _panel(base:Vector3,steering:Vector3,donor:int):
	var tilt=-.275
	var basis=Basis(Vector3.RIGHT,tilt)
	var edge=minf(base.z+.164,steering.z-.129)
	var front=Vector3(steering.x,base.y-.078,edge)
	# The smallest cab has a shallow dash. Recess the console so the
	# top of the steering rim clears the hood through its full turn.
	if donor!=93:
		_tube(steering,steering-Vector3(.0,.163,.26),.038,TRIM,12)
	_pad(front-basis.z*.066,Vector3(.387,.124,.132),RUBBER,.014,tilt)
	_pad(front+basis.y*.052-basis.z*.031,Vector3(.386,.022,.115),DARK,.009,tilt)
	for j in 4:
		var x=[-.053,.053,-.142,.142][j]
		var r=.049 if j<2 else .031
		_instrument(front+basis.z*.0012+basis.x*x,basis,r,j)
	# Set the switches proud of the lip. The cloth screen above them
	# stays matte even under the passenger-side viewing angle.
	for j in 6:
		var at=base+Vector3.FORWARD*[.061,.0,.0,.047][donor-90]+Vector3((j-2.5)*.036,-.094,.076 if donor<92 else .126)
		_pad(at,Vector3(.03,.033,.026),DARK,.003)
		_pad(at+Vector3(.0,.004,.014),Vector3(.023,.026,.008),TRIM,.002,-.211)
		_pad(at+Vector3(.0,.009,.018),Vector3(.009,.002,.003),WEAVE,.0006)

func _jamb(side:float):
	# Behind the door joint, bridge the two open edges in the carrier.
	_pad(Vector3(side*1.083,1.687,-3.122),Vector3(.081,.89,.069),TRIM,.015)
	_pad(Vector3(side*.539,1.587,-3.101),Vector3(1.093,.653,.063),TRIM,.02)
	_pad(Vector3(side*1.067,1.602,-2.774),Vector3(.061,.676,.759),TRIM,.018)
	_tube(Vector3(side*1.095,2.082,-3.141),Vector3(side*1.031,2.699,-2.969),.031,RUBBER,10)
	_tube(Vector3(side*1.066,2.083,-3.138),Vector3(side*1.011,2.697,-2.969),.017,TRIM,8)

func _furniture(p):
	var base=Vector3(.0,p.dash.x,p.dash.y)
	var board_base=base+Vector3.FORWARD*[.031,.0,.0,.024][p.donor-90]
	var steering:Vector3=p.hub
	var truck=p.donor>=92
	var width=2.016 if truck else 1.891
	var board=[.073,.134,.236,.189][p.donor-90]
	_pad(board_base+Vector3(.0,-.147,.0),Vector3(width,.267,board),TRIM,.032)
	_pad(board_base+Vector3(.0,-.033,.0),Vector3(width,.042,board+.061),RUBBER,.019)
	for side in [-1.,1.]:
		if p.donor!=93:
			var place=p.hips
			place.x=absf(place.x)*side
			_chair(place)
			if p.donor==90 or p.donor==91: _chair(place+Vector3.BACK*.823)
		for j in 12:
			var x=side*(.254+j*.031)
			_pad(board_base+Vector3(x,-.01,.0),Vector3(.019,.008,.089),DARK,.0026)
		var y=base.y+[.409,.432,.61,.592][p.donor-90]
		var z=base.z+[.053,.107,.216,.151][p.donor-90]
		var visor=Vector3(.518*side,y,z)
		_pad(visor,Vector3(.62,.081,.032),SOFT,.013,.467)
		_tube(visor+Vector3(-.174,.054,.0),visor+Vector3(.174,.054,.0),.008,TRIM)
		if p.donor==92: _jamb(side)
	_panel(base,steering,p.donor)
	# Mirror stem and padded back. The front edge is visible from outside.
	var center=base+Vector3(.0,[.363,.355,.574,.472][p.donor-90],[.16,.231,.307,.208][p.donor-90])
	_tube(center,center+Vector3(.0,.094,.037),.009,TRIM)
	_pad(center,Vector3(.238,.064,.035),RUBBER,.013,.096)

func _finish():
	if not material:
		material=ShaderMaterial.new()
		material.shader=preload("res://code/column/cab_trim.gdshader")
		material.set_shader_parameter(&"grain",preload("res://assets/units/column/enamel.png"))
	var mesh=ArrayMesh.new()
	var a=[]
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX]=points
	a[Mesh.ARRAY_NORMAL]=axes
	a[Mesh.ARRAY_COLOR]=tint
	a[Mesh.ARRAY_INDEX]=order
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	mesh.surface_set_material(0,material)
	return mesh
