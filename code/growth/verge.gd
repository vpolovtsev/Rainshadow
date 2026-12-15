extends RefCounted
# [FICTIONAL] Close verge botany. These are small, loosely related families
# of stems from the nine roadside studies in reference/understory. Colours
# are linear before the sun, weather and the local soil grade.
const COMMON = 0
const LOCAL = 1
const SLOT = -3.
const MASS = -4.
const TURN = 2.39996323
const UP = Vector3.UP
const POPULATIONS = [
	# Geometry per square metre, extent, crown width and vertical scale.
	[1.48,14.,1.05,1.04], # grass flower sprays above a short verge
	[.81,12.,1.02,.97],   # alternate leaves on a red woody leader
	[1.11,12.,.89,.83],   # low open rosettes and trailing stems
	[.78,18.,1.14,1.02],  # individual dry bunches with a dark heart
	[1.12,15.,1.1,.97],   # copper sedge and old drooping skirts
]
static var library = {}

static func mesh(region:int, kind:int) -> ArrayMesh:
	var id=region*2+kind
	if not library.has(id):
		var plant=load("res://code/growth/verge.gd").new()
		library[id]=plant._make(region,kind)
	return library[id]

var tool=SurfaceTool.new()
var rng=RandomNumberGenerator.new()
var start=Vector3.ZERO
var count=0
var surface=SLOT

func _vertex(at:Vector3,forward:Vector3,shade:Color,growth:float,rib:float=.5):
	# UV is the root of an entire plant. Keep it fixed through the whole
	# branch including the leaves, so a rut will never shear a twig off.
	var n=forward.normalized()
	tool.set_normal(n)
	tool.set_tangent(Plane(Vector3(-n.z,0.,n.x).normalized(),1.))
	shade.a=rib
	tool.set_color(shade)
	tool.set_uv(Vector2(start.x,start.z))
	tool.set_uv2(Vector2(surface,clampf(growth,0.,1.)))
	tool.add_vertex(at)
	count+=1

func _index(first:int,offsets:Array):
	for i in offsets:
		tool.add_index(first+i)

func _axis(phi:float) -> Vector3:
	return Vector3(cos(phi),0.,sin(phi))

func _place(phi:float,radius:float):
	start=_axis(phi)*radius-UP*.010

# The bend follows the path from the heel to an upright middle and a
# weighted tip. The twisted surface loses width towards the outer end.
func _blade(dir:Vector3,high:float,length:float,width:float,drop:float,twist:float,tone:Color,tip:Color):
	var first=count
	for row in 6:
		var h=row*.2
		var up=high*h*(1.74-.74*h)-drop*h*h*h
		var turn=dir.rotated(UP,twist*.31*h)
		var point=start+turn*length*h*h+UP*up
		var facing=dir.rotated(UP,h*twist)
		var normal=facing+UP*(.23+.81*h)
		var shade=tone.lerp(tip,.12+.88*h)
		if row<5:
			var edge=facing.cross(UP)*width*(1.-.7*h*h)
			_vertex(point-edge,normal,shade*.89,h,.0)
			_vertex(point+edge,normal+UP*.16,shade,h,1.)
			if row>0: _index(first+row*2-2,[0,1,2,2,1,3])
		else:
			_vertex(point,normal,shade,h)
			_index(first+8,[0,1,2])

# A small, triangular culm section. Segments share a centre and wind
# weight at the node. The last branch can end in a single vertex.
func _stem(a:Vector3,b:Vector3,w:float,r:float,h0:float,h1:float,tint:Color):
	var first=count
	var axis=(b-a).normalized()
	var across=axis.cross(Vector3(.67,.09,-.44)).normalized()
	for j in 3:
		var side=across.rotated(axis,j*TAU/3.)
		_vertex(a+side*w,side+UP*.27,tint,h0)
		if r>0.: _vertex(b+side*r,side+UP*.32,tint*1.07,h1)
	if r>0.:
		_index(first,[0,1,2,2,1,3,2,3,4,4,3,5,4,5,0,0,5,1])
	else:
		_vertex(b,across+UP*.59,tint*1.24,h1)
		_index(first,[0,1,3,1,2,3,2,0,3])

# Fold a seven-point leaf about a lighter midrib, turn the tip down
# and keep the inner end on the same joint as its supporting stem.
func _leaf(at:Vector3,phi:float,size:float,width:float,rise:float,h:float,tone:Color):
	var forward=_axis(phi)
	var side=forward.cross(UP)
	var first=count
	_vertex(at,forward*.47+UP,tone*.69,h)
	var joint=at+forward*size*.46+UP*(rise*.64+size*.09)
	_vertex(joint-side*width-UP*(width*.22),UP-.63*side,tone*.89,h+.04,0.)
	_vertex(joint,UP+forward*.23,tone*1.19,h+.04)
	_vertex(joint+side*width-UP*(width*.24),UP+.63*side,tone*.93,h+.04,1.)
	var bend=at+forward*size*.78+UP*(rise*.97+size*.052)
	_vertex(bend-side*width*.72,UP+.35*forward-.41*side,tone,h+.08,0.)
	_vertex(bend+side*width*.72,UP+.53*forward+.51*side,tone*.82,h+.08,1.)
	_vertex(at+forward*size+UP*rise,UP+.78*forward,tone*1.08,h+.12)
	_index(first,[0,1,2,0,2,3,1,4,2,2,4,6,2,6,5,2,5,3])

# Narrow groups of thin blades bend with the root ribbon. The atlas
# encodes coverage, reflected light and cross-section slope separately.
# A local array keeps bilinear taps off the edge of the next specimen.
static var masks:Texture2DArray
static func leaves() -> Texture2DArray:
	if masks: return masks
	masks=Texture2DArray.new()
	masks.create_from_images(sheets())
	return masks

static func sheets() -> Array[Image]:
	var tiles:Array[Image]=[]
	var random=RandomNumberGenerator.new()
	random.seed=0x420763
	for k in 8:
		var sheet=Image.create(128,256,false,Image.FORMAT_RGB8)
		sheet.fill(Color(.0,.47,.5))
		for i in 18:
			var foot=random.randf_range(.182,.818)
			var run=random.randf_range(-.20,.20)
			var lean=random.randf_range(-.089,.089)
			var height=random.randf_range(.39,.984)
			if i==7: height=.989
			var light=random.randf_range(.247,.636)
			var breadth=random.randf_range(1.29,3.26)
			var curl=random.randf_range(-.33,.43)
			var cross=random.randf_range(-.219,.259)
			for y in ceili(height*255.):
				var q=float(y)/(height*255.)
				var middle=(foot+run*q*q+lean*sin(PI*q))*128.
				var r=breadth*(1.-.86*q*q)
				var sun=cross+q*curl
				for x in range(maxi(0,floori(middle-r)),mini(128,ceili(middle+r)+1)):
					var f=(x-middle)/r
					var alpha=clampf(.5+r-absf(x-middle),.0,1.)
					if alpha<=.0: continue
					var shade=light+.096*sun+f*.069+.073*(1.-smoothstep(.04,.34,absf(f)))
					var side=clampf(.5+.32*f+.35*sun,.02,.98)
					var old=sheet.get_pixel(x,y)
					var value=old.lerp(Color(1.,shade,side),alpha)
					sheet.set_pixel(x,y,value)
		sheet.generate_mipmaps()
		tiles.append(sheet)
	return tiles

func _spray(dir:Vector3,high:float,length:float,width:float,twist:float,tone:Color,tip:Color):
	var first=count
	surface=MASS
	for station in 4:
		var h=station/3.
		var point=start+UP*high*h*(1.+.43*(1.-h))+dir*length*h*h
		var lean=dir.rotated(UP,twist*h)
		var edge=lean.cross(UP)*width*(1.+h*.17)
		var tint=tone.lerp(tip,.2+.8*h)
		_vertex(point-edge,lean+UP*(.46+.73*h),tint,h,.0)
		_vertex(point+edge,lean+UP*(.58+.73*h),tint,h,1.)
	_index(first,[0,1,2,2,1,3,2,3,4,4,3,5,4,5,6,6,5,7])
	surface=SLOT

# Dense ribbons bridge from the full scans to the horizon strips.
# Offset the feet rather than planting a fan at one common pivot.
func _sward(region:int):
	const LOW = [Color(.039,.057,.012),Color(.033,.058,.011),Color(.05,.071,.016),Color(.089,.054,.022),Color(.074,.041,.011)]
	const TOP = [Color(.155,.174,.047),Color(.081,.147,.032),Color(.146,.169,.041),Color(.329,.239,.122),Color(.279,.151,.037)]
	for i in 26:
		_place(i*TURN,.328*sqrt((i+rng.randf())/26.))
		var dir=(_axis(rng.randf()*TAU)+1.43*start.slide(UP)).normalized()
		var length=rng.randf_range(.032,.164)
		var rise=rng.randf_range(.127,.243)*[.94,.87,.74,.68,.78][region]
		var width=rng.randf_range(.041,.068)
		var straw=TOP[region]*rng.randf_range(.63,1.2)
		if i%5==1: straw=straw.lerp(Color(.227,.16,.062),.61)
		_spray(dir,rise,length,width,rng.randf_range(-.86,.86),LOW[region],straw)

func _meadow():
	for i in 3:
		_place(i*TURN+.05,.062+float(i)*.057)
		var axis=_axis(i*TURN+rng.randf_range(-.37,.37))
		var height=rng.randf_range(.268,.46)
		var lean=rng.randf_range(.036,.129)
		var stalk=Color(.115,.14,.028).lerp(Color(.253,.192,.064),rng.randf())
		var knuckle=start+UP*(height*.63)+axis*(lean*.32)
		var stem=knuckle+UP*(height*.37)+axis*(lean*.79)
		_stem(start,knuckle,.0029,.0018,.0,.49,stalk*.75)
		_stem(knuckle,stem,.0018,.0011,.49,.73,stalk)
		_leaf(knuckle,i*TURN-.8,.094,.0056,.027,.49,stalk*.87)
		for k in 5:
			var a=axis.rotated(UP,k*TURN)
			var length=rng.randf_range(.043,.076)*(1.-k*.093)
			var joint=stem+UP*k*.019+axis*k*.009
			var ear=joint+UP*rng.randf_range(.03,.063)+a*length*.66
			var base=.73+.041*k
			var gold=Color(.426,.311,.139).lerp(Color(.652,.561,.333),rng.randf())
			_stem(joint,ear,.0014,.0008,base,base+.05,stalk)
			_stem(ear,ear+UP*.032+a*.016,.0038,.0,base+.05,base+.09,gold)
			if k<4:
				_stem(joint,joint+UP*.019+axis*.009,.0012,.0012,base,base+.041,stalk)
		for j in 4:
			_blade(axis.rotated(UP,j*TURN),.19,.114,.0044,.048,rng.randf()-.5,stalk*.36,stalk)

func _runner(ground:bool):
	var angle=rng.randf()*TAU
	var point=start
	var twig=Color(.067,.029,.009) if not ground else Color(.127,.099,.03)
	var side=_axis(angle)
	for node in 6:
		var axis=side.rotated(UP,rng.randf_range(-.47,.48))
		var lift=([.044,.017,.006,-.003,.021,.024] if ground else [.043,.037,.052,.041,.033,.022])[node]
		var d=(.038 if ground else .017)*rng.randf_range(.7,1.27)
		var joint=point+UP*lift+axis*d
		var h=node*.143
		_stem(point,joint,.0033-node*.00038,.00292-node*.00038,h,h+.143,twig)
		var phi=angle+node*TURN
		var tone=Color(.046,.109,.021).lerp(Color(.135,.177,.029),rng.randf())
		if node%2==1: tone=tone.lerp(Color(.112,.069,.014),.26)
		var length=rng.randf_range(.029,.067)
		if node==5: length*=.74
		_leaf(joint,phi,length,length*(.145 if ground else .34),rng.randf_range(-.005,.026),h+.143,tone)
		if not ground and node%2==1:
			var fork=joint+UP*.033+_axis(phi-2.77)*.029
			_stem(joint,fork,.0015,.00083,h+.143,h+.19,twig)
			_leaf(fork,phi-2.77,length*.78,length*.253,.017,h+.19,tone*1.18)
		point=joint

func _woodland():
	for j in 3:
		_place(j*TURN,.023+j*.078)
		_runner(false)
		for i in 5:
			var axis=_axis(i*TURN+j*1.15)
			_blade(axis,.056,.096,.007,.019,.52,Color(.024,.035,.006),Color(.097,.139,.021))

func _paving():
	for j in 2:
		_place(j*TURN,j*.123)
		_runner(true)
		for i in 11:
			var phi=i*TURN+.478*j
			var size=rng.randf_range(.073,.167)
			var tip=Color(.049,.087,.015).lerp(Color(.139,.173,.039),rng.randf())
			_leaf(start+UP*.013,phi,size,.016,rng.randf_range(.039,.093),.26,tip)
			_blade(_axis(phi+.22),size*.89,.128,.006,.034,.46,Color(.043,.061,.009),tip)

# A thin stalk passes through pairs of overlapping husks. Each husk
# flares near its crown and ends in a curved point above the stalk.
func _ear(at:Vector3,axis:Vector3,normal:Vector3,h:float,tint:Color,husk:int):
	var side=axis.cross(normal).normalized()
	var scale=axis.length()*.48
	var first=count
	var mid=at+axis*.19+normal*scale*.17
	var edge=side*scale*.116
	var plane=normal*.73+UP*.39
	_vertex(at,plane,tint*.64,h)
	_vertex(mid-edge,plane-side*.47,tint*.83,h+.015,.0)
	_vertex(mid+edge,plane+side*.47,tint*.94,h+.015,1.)
	_vertex(mid+normal*.0021+axis*.064,plane,tint*1.09,h+.021)
	var tip=at+axis*(.45+.09*sin(float(husk)))+normal*scale*.21
	_vertex(tip,plane,tint*.92,h+.038)
	_index(first,[0,1,3,0,3,2,1,4,3,2,3,4])

func _earhead(at:Vector3,span:Vector3,base:float,tint:Color):
	var end=at+span
	_stem(at,end+span*.27,.00135,.00034,base,1.,tint*.59)
	for k in 5:
		var lean=_axis((k+2)*TURN)
		var f=float(k)*.164
		_ear(at+span*f,span,lean,base+(1.-base)*f,tint*(.78+.22*f),k)

func _clump(sedge:bool):
	var low=Color(.097,.035,.011) if sedge else Color(.151,.098,.045)
	var light=Color(.448,.217,.059) if sedge else Color(.412,.293,.128)
	var size=.112 if sedge else .068
	var stems=57 if sedge else 62
	for j in stems:
		var radial=sqrt(float(j)/stems)
		var phi=j*TURN
		_place(phi,size*radial)
		var dir=_axis(phi+rng.randf_range(-.75,.75))
		var height=(.41 if sedge else .37)*rng.randf_range(.76,1.25)*(1.-radial*.59)
		var run=(.036+.217*radial)*rng.randf_range(.76,1.22)
		var wilt=smoothstep(.36,.97,radial)*rng.randf_range(.36,1.15)
		var straw=light*rng.randf_range(.58,1.35)
		if sedge and j%4==0:
			straw=straw.lerp(Color(.121,.156,.028),.73)
		if radial>.62: straw=straw.lerp(Color(.144,.082,.033),.49)
		_blade(dir,height,run,rng.randf_range(.00134,.00389),wilt*height,rng.randf_range(-1.,1.),low,straw)
		if j%11==2:
			var tip=start+dir*run+UP*(height+.104)
			_stem(start,tip,.0023,.0014,.0,.82,straw*.81)
			var ripe=Color(.169,.06,.014) if sedge else Color(.353,.246,.123)
			_earhead(tip,UP*.047+dir*.017,.82,ripe)

	# A dark centre disappears under the older, bent outer leaves. This
	# crop of dead blades keeps the crown legible at several distances.
	for k in 19:
		var phi=k*TURN+.087
		var outward=sqrt(float(k+1)/19.)
		_place(phi,size*outward*.74)
		var rise=rng.randf_range(.18,.312)*(1.-.57*outward)
		var spread=(.059+.135*outward)*rng.randf_range(.68,1.26)
		var top=light.lerp(Color(.271,.202,.107),.61*outward)
		_spray(_axis(phi),rise,spread,.052,rng.randf_range(-.79,.79),low*.91,top)

func _make(region:int,kind:int) -> ArrayMesh:
	rng.seed=0x197eb1+region*307+kind
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	if kind==COMMON:
		_sward(region)
	else:
		match region:
			0: _meadow()
			1: _woodland()
			2: _paving()
			3: _clump(false)
			4: _clump(true)
	return tool.commit()
