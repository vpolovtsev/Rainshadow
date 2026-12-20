extends RefCounted
# [FICTIONAL] Seat, dash, vents, visor and handwheel geometry fitted
# against the authored cab openings, in the game's local coordinates.
const SEATS={
	# hips, upright scale, steering hub, dish angle, rim, grip, travel, dash top
	90:[Vector3(-.522,.948,-0.2300),.922,Vector3(-.522,1.307,-0.6450),-.493,.198,0.285,1.03,Vector2(1.432,-.812)],
	91:[Vector3(-.527,1.173,-0.5360),.955,Vector3(-.527,1.543,-0.9500),-.59,.201,0.31,1.02,Vector2(1.716,-1.192)],
	92:[Vector3(-.557,1.711,-2.3450),.969,Vector3(-.557,2.075,-2.7500),-.658,.224,0.317,.963,Vector2(2.129,-3.039)],
	93:[Vector3(-.685,1.657,-1.6510),.937,Vector3(-.65,1.971,-2.0260),-.785398,.251,0.286,.783,Vector2(1.96,-2.267)]
}
# New road cabs use the hand spacing on steering column 92 with separate
# seat mounts, independent interior meshes and distinct windshield heights.
const DRIVING={
	130:[Vector3(-.491,1.435,-.269),Vector2(1.909,-.993),2.359],
	131:[Vector3(-.54,.896,-.312),Vector2(1.335,-1.049),1.834],
	132:[Vector3(-.588,1.127,-.14),Vector2(1.541,-.879),2.137],
	133:[Vector3(-.573,1.413,-1.078),Vector2(1.847,-1.816),2.383],
	140:[Vector3(-.508,1.983,-3.006),Vector2(2.478,-3.688),2.914],
	141:[Vector3(-.657,1.946,-5.204),Vector2(2.199,-5.902),3.118],
	142:[Vector3(-.566,1.858,-1.291),Vector2(2.298,-2.104),2.839],
	143:[Vector3(-.583,1.797,-4.011),Vector2(2.062,-4.676),3.005],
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
	var id=donor
	if DRIVING.has(id): donor=92
	var v=SEATS[donor].duplicate()
	if DRIVING.has(id):
		var fit=DRIVING[id]
		v[2]+=fit[0]-v[0]
		v[0]=fit[0]
		v[7]=fit[1]
	return {donor=donor,cab=id,faction=faction,slot=slot,near_glass=near_glass,far_glass=far_glass,
		hips=v[0],size_m=v[1],hub=v[2],tilt=v[3],radius=v[4],grasp=v[5],travel=v[6],dash=v[7]}

static func cabin(profile):
	if not cabins.has(profile.cab):
		var b=new()
		b._furniture(profile)
		cabins[profile.cab]=b._finish()
	return cabins[profile.cab]

static func rim(profile):
	if not wheels.has(profile.cab):
		var b=new()
		b._wheel(profile.radius,profile.cab)
		wheels[profile.cab]=b._finish()
	return wheels[profile.cab]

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

# [FICTIONAL] Shape the rim under the existing grip anchors, including
# a raised metal badge on the long two-spoke handwheel. All dimensions
# belong to these game cabs and their retargeted driver loop.
func _boss(at:Vector3,axis:Basis,r:float,length:float,col:Color,count:int=16):
	_tube(at-axis.z*length,at,r,col,count)
	var first=points.size()
	_point(at,axis.z,col)
	for j in count:
		var t=TAU*j/count
		_point(at+(axis.x*cos(t)+axis.y*sin(t))*r,axis.z,col)
	for j in count:
		order.append_array([first,first+1+(j+1)%count,first+1+j])

func _spokes(cab:int,r:float):
	var base=Vector3(.0,.0,-.029)
	var steel=Color(.289,.298,.283,.931)
	if cab==143 or cab==133:
		_pad(base,Vector3(.163,.091,.053),TRIM,.025)
		for i in [-1.,1.]:
			for j in [-1.,.0,1.]:
				var p=Vector3(i*.063,j*.019,-.023)
				_tube(p,Vector3(i*r*.991,j*.011-.017,.0),.012,TRIM)
		_boss(Vector3.BACK*.006,Basis.IDENTITY,.043,.014,RUBBER,32)
		_boss(Vector3.BACK*.009,Basis.IDENTITY,.028,.004,steel,32)
		_boss(Vector3.BACK*.01,Basis.IDENTITY,.025,.002,DARK,32)
		for j in 3:
			var t=TAU*j/3.
			_tube(Vector3.BACK*.011,Vector3(sin(t)*.026,cos(t)*.026,.011),.0027,steel)
	elif cab==142 or cab==132:
		for j in 4:
			var t=(j+.5)*TAU/4.
			_tube(base,Vector3(cos(t)*r,sin(t)*r,.0),.0086,DARK)
		_boss(Vector3.BACK*.002,Basis.IDENTITY,.051,.051,DARK,24)
		_boss(Vector3.BACK*.006,Basis.IDENTITY,.038,.005,STEEL,24)
		_boss(Vector3.BACK*.012,Basis.IDENTITY,.035,.007,RUBBER,24)
	elif cab==141 or cab==131:
		_pad(base,Vector3(.154,.125,.081),RUBBER,.029)
		for i in [-1.,1.]:
			_tube(base,Vector3(i*r*.983,.035,.0),.023,TRIM)
			_tube(base,Vector3(i*r*.884,-r*.46,.0),.014,TRIM)
		_pad(Vector3(.0,.0,.013),Vector3(.082,.049,.012),TRIM,.005)
		_pad(Vector3(.0,.0,.019),Vector3(.04,.009,.003),steel,.001)
	else:
		for j in 3:
			var t=TAU*(j+.5)/3.
			for offset in [-.074,.074]:
				_tube(base,Vector3(sin(t+offset)*r,cos(t+offset)*r,.0),.013,TRIM)
		_boss(Vector3.BACK*.004,Basis.IDENTITY,.061,.056,RUBBER,24)
		_boss(Vector3.BACK*.009,Basis.IDENTITY,.051,.006,TRIM,24)

func _wheel(r:float,cab:int):
	var sleeve=cab==93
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
	if DRIVING.has(cab):
		_spokes(cab,r)
		return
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
	_point(center,n,Color(.5,.5,data,1.))
	for j in 32:
		var t=Vector2.from_angle(TAU*j/32.)
		_point(center+(t.x*rot.x+t.y*rot.y)*r,n,Color(t.x*.5+.5,t.y*.5+.5,data,1.))
		order.append_array([a,a+1+(j+1)%32,a+1+j])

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

# [FICTIONAL] Each brow must clear the highest part of the rotating
# wheel. The stamped steel in the older cab remains behind the cluster.
func _cluster(p):
	var cab=p.cab
	var row=cab%10
	var tilt=[-.216,-.182,-.127,-.279][row]
	var basis=Basis(Vector3.RIGHT,tilt)
	var center=p.hub+Vector3(.0,[.063,.073,.055,.077][row],[-.207,-.218,-.204,-.223][row])
	var width=[.502,.611,.437,.578][row]
	var height=[.215,.221,.169,.241][row]
	var cap=[TRIM,DARK,Color(.08,.093,.061,.581),RUBBER][row]
	var depth=[.133,.143,.109,.166][row]
	var bottom=Vector3(.0,p.dash.x-.089,p.dash.y+.069)
	# Recess the pedestal into the board. Stopping it below the dials
	# keeps the bottom of the glass clear even on the low cabs.
	var rise=maxf(.042,center.y-height*.29-bottom.y)
	bottom.x=center.x
	bottom.z=center.z-.065
	_pad(bottom+Vector3.UP*(rise*.5),Vector3(width-.056,rise,.113),cap,.016)
	_pad(center-basis.z*depth*.5,Vector3(width,height,depth),cap,.019,tilt)
	_pad(center,Vector3(width-.033,height-.031,.012),DARK,.004,tilt)
	_pad(center+basis.y*(height*.5-.007)-basis.z*.026,Vector3(width,.023,.122),TRIM,.009,tilt)
	var gauge=[
		[[-.075,.007,.065,0],[.075,.007,.065,1],[-.176,.014,.033,2],[.176,.014,.033,3]],
		[[-.086,.006,.061,0],[.086,.006,.061,1],[-.198,.01,.039,2],[.198,.01,.039,3]],
		[[.0,.0,.06,0],[-.085,.005,.028,2],[-.149,.005,.028,1],[.085,.005,.028,3],[.149,.005,.028,2]],
		[[-.132,.0,.069,0],[.0,.014,.051,2],[.132,.0,.069,1]]
	][row]
	for dial in gauge:
		var at=center+basis*Vector3(dial[0],dial[1],.017)
		_boss(at-basis.z*.0007,basis,dial[2]*1.014,.012,STEEL if row==2 else TRIM,24)
		if cab/10==13:
			_boss(at-basis.z*.008,basis,dial[2]*1.076,.008,RUBBER,28)
			_boss(at-basis.z*.002,basis,dial[2]*1.034,.005,Color(.239,.212,.178,.914),32)
		_instrument(at,basis,dial[2],dial[3])
	# Control stalk with a short offset and a shallow rubber end.
	var stem=p.hub+Vector3(.0,-.053,-.096)
	_tube(p.hub,stem,.031,RUBBER,14)
	_tube(stem,bottom,.035,TRIM,14)
	_tube(stem,stem+Vector3(.204,.033,.006),.006,DARK)
	_tube(stem+Vector3(.176,.028,.006),stem+Vector3(.223,.036,.006),.016,RUBBER,12)
	# The two forward cabs use long strips. Smaller individual telltales
	# stay below the dials on the other vehicles.
	var n=[7,14,6,16][row]
	var y=[-.074,.078,-.048,.087][row]
	for j in n:
		var x=(j-(n-1)*.5)*[.028,.031,.039,.028][row]
		var a=center+basis*Vector3(x,y,.009)
		var col=[Color(.069,.138,.062,.856),Color(.212,.041,.011,.817),
			Color(.413,.211,.041,.842),Color(.099,.124,.153,.838)][posmod(3*j+j/4+row,4)]
		_pad(a,Vector3(.023,.013,.007),col,.002,tilt)
		_pad(a+basis.z*.004,Vector3(.008,.002,.001),STEEL,.00045,tilt)
	var metal=Color(.209,.217,.208,.871)
	if row==2:
		for i in 4:
			var a=center+basis*Vector3((i-1.5)*.061,-.095,-.021)
			_boss(a,basis,.015,.033,metal)
			_boss(a+basis.z*.019,basis,.011,.019,RUBBER)
	else:
		for i in [-1.,1.]:
			for j in (3 if row==3 else 2):
				var a=center+basis*Vector3(i*(width*.5-.042),.049-j*.048,.014)
				_pad(a,Vector3(.032,.039,.019),TRIM,.007,tilt)
				var color=Color(.47,.017,.003,.58) if i==1. and j==0 else RUBBER
				_pad(a+basis.z*.011,Vector3(.023,.03,.009),color,.003,tilt-.23)
				_pad(a+basis.z*.017,Vector3(.008,.003,.001),metal,.00046,tilt)
		var vent=Vector3(p.hub.x+width*.5+.135,p.dash.x-.08,p.dash.y+.13)
		_pad(vent,Vector3(.253,.142,.068),TRIM,.027)
		_pad(vent+Vector3.BACK*.034,Vector3(.211,.114,.015),DARK,.007)
		for j in 6:
			_pad(vent+Vector3(.033,(j-2.5)*.016,.042),Vector3(.122,.007,.021),RUBBER,.002,-.27)
		for j in 2:
			var x=-.052-j*.029
			_pad(vent+Vector3(x,.0,.043),Vector3(.015,.103,.009),TRIM,.003)
			_pad(vent+Vector3(x,.03-.043*j,.051),Vector3(.023,.014,.018),STEEL,.003)

func _jamb(side:float):
	# Behind the door joint, bridge the two open edges in the carrier.
	_pad(Vector3(side*1.083,1.687,-3.122),Vector3(.081,.89,.069),TRIM,.015)
	_pad(Vector3(side*.539,1.587,-3.101),Vector3(1.093,.653,.063),TRIM,.02)
	_pad(Vector3(side*1.067,1.602,-2.774),Vector3(.061,.676,.759),TRIM,.018)
	_tube(Vector3(side*1.095,2.082,-3.141),Vector3(side*1.031,2.699,-2.969),.031,RUBBER,10)
	_tube(Vector3(side*1.066,2.083,-3.138),Vector3(side*1.011,2.697,-2.969),.017,TRIM,8)

# [FICTIONAL] Front door upholstery stays below each distinct glass
# reveal. A separate interior face keeps the exterior door decal and
# paint on the outside. The hardware shares the existing cabin draw.
func _lining(p,side:float):
	var trim=[
		[.865,1.916,-.671,.872,Color(.157,.137,.086,.53)],
		[1.008,1.389,-.946,1.029,Color(.056,.068,.052,.52)],
		[1.013,1.553,-.849,.925,Color(.104,.121,.096,.57)],
		[.958,1.953,-1.572,1.356,Color(.149,.117,.074,.61)]
	][p.faction]
	var length:float=trim[3]
	var shade:Color=trim[4]
	var upper=Vector3(side*trim[0],trim[1],trim[2]+length*.5)
	var axis=Basis(Vector3.UP,-PI*.5*side)
	var n=axis.z
	var edge=Vector3.BACK
	var top=Vector3.UP
	_pad(upper-top*.343,Vector3(.057,.687,length),shade,.014)
	_pad(upper+n*.017-top*.018,Vector3(.061,.047,length-.013),RUBBER,.009)
	_pad(upper+n*.029-top*.343,Vector3(.043,.583,length-.093),TRIM,.019)
	var patch=upper+n*.049-top*.378
	_pad(patch,Vector3(.017,.278,length-.177),WEAVE,.008)
	for i in 6:
		var strip=patch+edge*((i-2.5)*(length-.216)/6.)
		_pad(strip,Vector3(.021,.202,(length-.233)/6.),WEAVE,.01)
	# Recessed lock and scuffed pull. Each bolt has an inset centre.
	var metal=Color(.212,.216,.177,.88)
	var lock_at=upper-top*.115+edge*.115+n*.053
	_pad(lock_at,Vector3(.025,.106,.168),RUBBER,.012)
	_pad(lock_at+n*.014,Vector3(.016,.071,.135),DARK,.007)
	_tube(lock_at+n*.037-edge*.034,lock_at+n*.039+edge*.035,.012,metal,9)
	for s in [-1.,1.]:
		_boss(lock_at+n*.041+edge*.041*s,axis,.016,.027,TRIM,12)
		for y in [.089,.367,.606]:
			var at=upper+edge*s*(length*.5-.085)-top*y+n*.056
			_boss(at,axis,.012,.012,metal,8)
			_boss(at+n*.0012,axis,.005,.002,DARK,6)
	var brace=upper+n*.065-top*.269
	_pad(brace,Vector3(.063,.046,.456),TRIM,.013)
	_pad(brace+top*.018,Vector3(.066,.026,.452),SOFT,.009)
	var handle=upper+n*.064+edge*.182-top*.173
	_tube(handle-edge*.122,handle+edge*.122,.018,shade,12)
	for s in [-1.,1.]:
		var tip=handle+edge*s*.122
		_tube(tip-n*.032,tip,.021,shade,8)
		_boss(tip+n*.014,axis,.015,.025,STEEL,10)

func _furniture(p):
	var base=Vector3(.0,p.dash.x,p.dash.y)
	var board_base=base+Vector3.FORWARD*[.031,.0,.0,.024][p.donor-90]
	var steering:Vector3=p.hub
	var truck=p.donor>=92
	var width=2.616 if p.cab==141 else (2.016 if truck else 1.891)
	var board=.076 if p.cab==140 else [.073,.134,.236,.189][p.donor-90]
	var patrol=p.cab/10==13
	if patrol:
		width=[1.65,1.963,1.947,1.828][p.faction]
		board=.116
	_pad(board_base+Vector3(.0,-.147,.0),Vector3(width,.267,board),TRIM,.032)
	_pad(board_base+Vector3(.0,-.033,.0),Vector3(width,.042,board+.061),RUBBER,.019)
	for side in [-1.,1.]:
		if p.donor!=93:
			var place=p.hips
			place.x=absf(place.x)*side
			_chair(place)
			if p.donor==90 or p.donor==91: _chair(place+Vector3.BACK*.823)
			if patrol:
				_lining(p,side)
				_chair(place+Vector3.BACK*[.919,.983,1.011,1.362][p.faction])
				if p.cab==133: _chair(place+Vector3.BACK*2.509)
		for j in 12:
			var x=side*(.254+j*.031)
			_pad(board_base+Vector3(x,-.01,.0),Vector3(.019,.008,.089),DARK,.0026)
		var y=base.y+[.409,.432,.61,.592][p.donor-90]
		var z=base.z+[.053,.107,.216,.151][p.donor-90]
		if DRIVING.has(p.cab):
			y=DRIVING[p.cab][2]
			z=base.z+([.428,.231,.168,.381][p.faction] if patrol else .182)
		var visor=Vector3(.518*side,y,z)
		_pad(visor,Vector3(.62,.081,.032),SOFT,.013,.467)
		_tube(visor+Vector3(-.174,.054,.0),visor+Vector3(.174,.054,.0),.008,TRIM)
		if p.cab==92: _jamb(side)
	if DRIVING.has(p.cab): _cluster(p)
	else: _panel(base,steering,p.donor)
	# Mirror stem and padded back. The front edge is visible from outside.
	var center=base+Vector3(.0,[.363,.355,.574,.472][p.donor-90],[.16,.231,.307,.208][p.donor-90])
	if DRIVING.has(p.cab): center.y=DRIVING[p.cab][2]-.041
	_tube(center,center+Vector3(.0,.094,.037),.009,TRIM)
	_pad(center,Vector3(.238,.064,.035),RUBBER,.013,.096)

func _finish():
	if not material:
		material=ShaderMaterial.new()
		material.shader=preload("res://code/column/cab_trim.gdshader")
		material.set_shader_parameter(&"dials",preload("res://assets/units/column/dials.png"))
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
