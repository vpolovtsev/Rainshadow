extends RefCounted
# [FICTIONAL] Interior silhouettes for the open windows on spent vehicle art.
# Build once with breakup.gd. The source shell still contains its intact panes.
const SEAL=Color(.008,.009,.008,.14)
const RAIL=Color(.039,.031,.024,.52)
const SILL=Color(.021,.021,.019,.32)
const GLINT=Color(.112,.148,.139,1.)
const PANEL=Color(.013,.012,.011,.12)
const ASH=Color(.061,.052,.042,.42)
const TRIM=Color(.083,.075,.061,.69)
# Dash top, dash depth, front seat back, optional second row and width.
const SHAPES={90:[1.41,-.794,-.115,.605,.904],91:[1.64,-1.096,-.352,1.078,.956],
	92:[2.114,-2.864,-1.99,0.,.981],93:[1.951,-2.141,-1.389,0.,.974],
	130:[1.938,-.851,-.035,.791,.851],131:[1.456,-.883,-.107,.814,1.037],
	132:[1.656,-.683,.224,1.029,1.022],133:[1.905,-1.674,-.866,.475,.995],
	140:[2.478,-3.562,-2.689,0.,.997],141:[2.199,-5.746,-4.888,0.,1.272],
	142:[2.298,-2.027,-1.303,0.,.938],143:[2.062,-4.598,-3.707,0.,1.139]}
var points=PackedVector3Array()
var normals=PackedVector3Array()
var shades=PackedColorArray()
var indices=PackedInt32Array()
var rng=RandomNumberGenerator.new()
var openings=0
var shards=0
var focus:Vector3

func _quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,col:Color):
	var n=(c-a).cross(b-d)
	if n.length_squared()<1.e-14: return
	n=n.normalized()
	var i=points.size()
	points.append_array(PackedVector3Array([a,b,c,d]))
	for j in 4:
		normals.append(n)
		shades.append(col)
	indices.append_array(PackedInt32Array([i,i+1,i+2,i,i+2,i+3]))

func _block(center:Vector3,size:Vector3,tone:Color,tip=0.):
	var half=size*.5
	var axis=Basis(Vector3.RIGHT,tip)
	var a=axis.x*half.x
	var b=axis.y*half.y
	var c=axis.z*half.z
	for s in [-1.,1.]:
		var p=center+s*a
		_quad(p-b-c,p-b+c,p+b+c,p+b-c,tone)
		p=center+s*b
		_quad(p-a-c,p+a-c,p+a+c,p-a+c,tone)
		p=center+s*c
		_quad(p-a-b,p-a+b,p+a+b,p+a-b,tone)

func _wire(a:Vector3,b:Vector3,r:float,tone:Color):
	var axis=(b-a).normalized()
	var across=axis.cross(Vector3.RIGHT if absf(axis.x)<.9 else Vector3.UP).normalized()
	var v=axis.cross(across)
	var f=across*r
	for j in range(1,6):
		var rad=TAU*float(j)/5.
		var g=(across*cos(rad)+v*sin(rad))*r
		_quad(a+f,b+f,b+g,a+g,tone)
		f=g

func _border(p,q,center,n):
	# Keep a folded return behind the silhouette. The raised chips catch
	# light through the actual aperture instead of painting a flat rectangle.
	var a=p.lerp(center,.036)
	var b=q.lerp(center,.036)
	var segments=maxi(1,ceili(p.distance_to(q)/.093))
	for j in segments:
		var u=float(j)/segments
		var v=float(j+1)/segments
		var left=a.lerp(b,u)
		var right=a.lerp(b,v)
		var first=p.lerp(q,u)
		var last=p.lerp(q,v)
		_quad(first-n*.011,last-n*.011,right-n*.009,left-n*.009,SEAL)
		_quad(left-n*.009,right-n*.009,right+n*.042,left+n*.042,RAIL)
		_quad(left+n*.042,right+n*.042,last+n*.058,first+n*.058,SILL)
	var count=maxi(1,ceili(p.distance_to(q)/.037))
	for i in count:
		if rng.randf()>.61: continue
		var start=a.lerp(b,float(i)/count)
		var end=a.lerp(b,(i+rng.randf_range(.4,1.))/count)
		var len=rng.randf_range(.006,.042)
		if rng.randf()>.91: len*=1.69
		var tip=start.lerp(end,rng.randf())
		tip+=tip.direction_to(center)*len+n*rng.randf_range(-.009,.016)
		var corner=end.lerp(tip,rng.randf_range(.49,.94))+n*.003
		var sheen=GLINT*rng.randf_range(.24,.96)
		sheen.a=1.
		_quad(start,end,corner,tip,sheen)
		shards+=1

func rim(arrays,item):
	var vertices=arrays[Mesh.ARRAY_VERTEX]
	var positions=PackedVector3Array()
	var lookup={}
	var edges={}
	var mid=Vector3.ZERO
	var up=Vector3.ZERO
	for k in range(0,item.faces.size(),3):
		var keys=[]
		for j in 3:
			var ix=item.faces[k+j]
			var v=vertices[ix]
			var cell=Vector3i((v*1000.).round())
			if not lookup.has(cell):
				lookup[cell]=positions.size()
				positions.append(v)
				mid+=v
				up+=arrays[Mesh.ARRAY_NORMAL][ix]
			keys.append(lookup[cell])
		for j in 3:
			var a=keys[j]
			var b=keys[(j+1)%3]
			var edge=Vector2i(mini(a,b),maxi(a,b))
			edges[edge]=edges.get(edge,0)+1
	mid/=positions.size()
	var n=-up.normalized()
	if n.length_squared()<.5: return
	for edge in edges:
		if edges[edge]==1: _border(positions[edge.x],positions[edge.y],mid,n)
	openings+=1

func _chair(at:Vector3):
	# An opened frame, wire springs and a patch or two of remaining fabric.
	var lean=rng.randf_range(.06,.208)
	var frame=Basis(Vector3.RIGHT,lean)
	var foot=at-frame.y*.36
	var head=at+frame.y*rng.randf_range(.169,.262)
	var odds=rng.randf()
	_block(foot+Vector3(.0,-.035,-.16),Vector3(.44,.09,.41),PANEL)
	_block(foot+Vector3(.0,-.231,-.16),Vector3(.294,.4,.216),SILL)
	_block(at-frame.y*.14,Vector3(.418,.42,.067),SILL,lean)
	_wire(head+Vector3(.204,0.,0.),head-Vector3(.204,0.,0.),.015,ASH)
	for s in [-1.,1.]:
		var post=Vector3(.204*s,0.,0.)
		_wire(foot+post,head+post,.016,RAIL)
		_wire(head+post*.65,head+post*.65+frame.y*.129,.008,TRIM)
	for i in range(4):
		var a=at+frame.y*(.062+.037*i)
		var sag=rng.randf_range(-.063,.019)
		_wire(a+Vector3(-.198,0.,0.),a+Vector3(.0,sag,.017),.004,ASH)
		_wire(a+Vector3(.0,sag,.017),a+Vector3(.198,.008,.004),.004,ASH)
	if odds>.41: _block(head+frame.y*.116,Vector3(.304,.116,.075),SILL,lean)

func cabin(donor:int):
	var q=SHAPES[donor]
	var y=q[0]
	var z=q[1]
	var w=q[4]
	focus=Vector3(0.,y+.14,(z+q[2])*.5)
	var end=q[3]+.137 if q[3]>0. else q[2]+.112
	_block(Vector3(0.,y-.825,(z+end)*.5),Vector3(w*2.,.042,end-z+.154),PANEL)
	_block(Vector3(0.,y-.131,z),Vector3(2.*w,.24,.212),PANEL,-.135)
	_block(Vector3(0.,y-.047,z+.071),Vector3(w*1.96,.039,.18),RAIL,-.185)
	for i in 13:
		_block(Vector3((i-6)*w*.144,y-.018,z+.048),Vector3(.104,.024,.015),SEAL)
	for side in [-1.,1.]:
		_chair(Vector3(w*.55*side,y,q[2]))
		if q[3]>0.: _chair(Vector3(w*.55*side,y,q[3]))
		_block(Vector3((w-.005)*side,y-.409,(z+end)*.5),Vector3(.036,.791,end-z),SILL)
	var hub=Vector3(-w*.573,y-.086,z+.209)
	var ring=Basis(Vector3.RIGHT,-.549)
	_wire(hub,hub-Vector3(0.,.081,.24),.036,RAIL)
	var first=ring.x*.176
	for j in range(1,19):
		var a=j*TAU/18.
		var p=(ring.x*cos(a)+ring.y*sin(a))*.176
		_wire(hub+first,hub+p,.011,RAIL)
		if j%6==0: _wire(hub,hub+p,.012,SILL)
		first=p

func shell() -> ArrayMesh:
	var mesh=ArrayMesh.new()
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_COLOR]=shades
	arrays[Mesh.ARRAY_INDEX]=indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.set_meta(&"windows",openings)
	mesh.set_meta(&"shards",shards)
	mesh.set_meta(&"focus",focus)
	return mesh
