extends RefCounted
# [FICTIONAL] Section profiles, scored iron and fracture outlines for a
# city street. Make each master once. Shared by all local instanced draws.
enum Kind {CURB, INLET, COVER, END, PAVING, NOTCH, FLAG, CORNER, TILE}
const CONCRETE=0.
const CAST=1.
const LIP=2.
const CAVITY=3.
const SPLIT=4.
const SLAB=5.
const TAR=6.
const VOID=7.
static var stock={}
var _draw=SurfaceTool.new()

static func shape(which:int) -> ArrayMesh:
	if not stock.has(which):
		var factory=load("res://code/terrain/foundry.gd").new()
		stock[which]=factory.form(which)
	return stock[which]

func form(which:int) -> ArrayMesh:
	_draw.begin(Mesh.PRIMITIVE_TRIANGLES)
	match which:
		Kind.CURB: _coping()
		Kind.INLET: _grate()
		Kind.COVER: _access()
		Kind.END,Kind.NOTCH,Kind.CORNER: _piece(.248,.18,(which-Kind.END)/2)
		Kind.PAVING,Kind.FLAG,Kind.TILE: _piece(.943,.091,(which-Kind.PAVING)/2)
	_draw.index()
	return _draw.commit()

func _face(vertices:Array,finish:float,shade:float=1.):
	var normal=(vertices[2]-vertices[0]).cross(vertices[1]-vertices[0]).normalized()
	for i in range(2,vertices.size()):
		for j in [0,i-1,i]:
			var p:Vector3=vertices[j]
			_draw.set_normal(normal)
			_draw.set_uv(Vector2(p.x+.31*p.y,p.z+.816*p.y))
			_draw.set_uv2(Vector2(finish,shade))
			_draw.add_vertex(p)

func _wall(a:Array,b:Array,finish:float,shade:float=1.):
	for i in a.size():
		_face([a[i-1],b[i-1],b[i],a[i]],finish,shade)

func _coping():
	# Length along X, positive Z up onto the sidewalk. A rolled traffic
	# face, narrow top bevel and eased transverse ends catch the sun.
	var last=[]
	for x in [-.5,-.487,.487,.5]:
		var k=.006 if absf(x)>.49 else .0
		var ring=[
			Vector3(x,-.199,-.132+k),Vector3(x,-.052,-.132+k),
			Vector3(x,-.017-k,-.122+k),Vector3(x,-.002-k,-.103+k),
			Vector3(x,-k,.136-k),Vector3(x,-.013-k,.147-k),
			Vector3(x,-.199,.142-k)]
		if last.is_empty(): _face(ring,CONCRETE,.712)
		else:
			for i in range(1,ring.size()):
				_face([last[i-1],ring[i-1],ring[i],last[i]],CONCRETE,.672 if i==1 else 1.)
		last=ring
	last.reverse()
	_face(last,CONCRETE,.726)

func _tear(a,b,under_a,under_b,seed:int):
	# The paired pieces share the large zigzag. The coarse aggregate
	# left in the break creates a finer second contour through its depth.
	var rng=RandomNumberGenerator.new()
	rng.seed=seed
	var length=a.distance_to(b)
	var n=clampi(ceili(length/.039),2,16)
	var prev=[]
	for i in n+1:
		var f=float(i)/n
		var start=a.lerp(b,f)
		var end=under_a.lerp(under_b,f)
		var mid=start.lerp(end,.5 if i==0 or i==n else rng.randf_range(.29,.693))
		if i>0 and i<n:
			var t=(b-a).normalized()
			mid+=Vector3(-t.z,.0,t.x)*rng.randf_range(-.023,.01)
		var section=[start,mid,end]
		if i:
			for j in 2:
				var shade=rng.randf_range(.71,.994)-.097*j
				_face([prev[j],prev[j+1],section[j]],SPLIT,shade)
				_face([prev[j+1],section[j+1],section[j]],SPLIT,shade)
		prev=section

func _piece(width:float,depth:float,variant:int):
	# Tangent across the middle of a shared break. The cut follows an
	# irregular half-profile then its point reflection so that both
	# pieces can come from one reversible casting.
	var tint=SLAB if width>.5 else CONCRETE
	var top=[]
	var bevel=[]
	var low=[]
	var pts=[
		[Vector2(.47,-.5),Vector2(.601,-.331),Vector2(.369,-.25),Vector2(.502,-.188),Vector2(.423,-.047)],
		[Vector2(.156,-.5),Vector2(.393,-.388),Vector2(.352,-.34),Vector2(.551,-.196),Vector2(.467,-.124)],
		[Vector2(.728,-.5),Vector2(.638,-.383),Vector2(.521,-.362),Vector2(.598,-.256),Vector2(.513,-.217),Vector2(.381,-.085)]][variant]
	var loop=[Vector2(-.499,-.466),Vector2(-.432,-.5)]
	loop.append_array(pts)
	loop.append(Vector2(.5,.0))
	for i in range(pts.size()-1,-1,-1):
		loop.append(Vector2(1.-pts[i].x,-pts[i].y))
	loop.append_array([Vector2(-.41,.5),Vector2(-.48,.45),Vector2(-.498,.366),Vector2(-.488,.168),Vector2(-.499,.11)])
	var mid=Vector3(-.074,-.0004,.0)
	for i in loop.size():
		var p=loop[i]
		var k=variant*1.18+i
		var dx=.021*sin(k*12.78)
		top.append(Vector3(p.x*.973,-.003+.002*cos(k*3.18),width*p.y*.981))
		bevel.append(Vector3(p.x,-.012+dx*.18,width*p.y))
		low.append(Vector3(p.x+dx,-depth*(.96+.08*cos(k*1.51)),width*(p.y-dx*.278)))
	for j in loop.size():
		var cut=j>=3 and j<loop.size()-5
		_face([mid,top[j-1],top[j]],tint)
		_face([top[j-1],bevel[j-1],bevel[j],top[j]],SPLIT if cut else tint,.84)
		if cut: _tear(bevel[j-1],bevel[j],low[j-1],low[j],j*823+variant*539)
		else: _face([bevel[j-1],low[j-1],low[j],bevel[j]],tint,.67)
		_face([mid-Vector3.UP*depth,low[j],low[j-1]],SPLIT,.46)

func _rect(x:float,z:float,y:float,width:float,depth:float,turn:float=.0) -> Array:
	var edges=[]
	for d in [Vector2(-1.,-1.),Vector2(1.,-1.),Vector2(1.,1.),Vector2(-1.,1.)]:
		var p=(d*Vector2(width,depth)*.5).rotated(turn)
		edges.append(Vector3(x+p.x,y,z+p.y))
	return edges

func _strip(x:float,z:float,width:float,depth:float,y:float,r:float=.003):
	var rim=_rect(x,z,y-r,width,depth)
	var top=_rect(x,z,y,width-2.*r,depth-2.*r)
	_face(top,CAST)
	_wall(top,rim,LIP)
	_wall(rim,_rect(x,z,-.021,width,depth),CAST,.619)

func _grate():
	# Recess under the slotted casting, side webs and two locking lugs.
	_face(_rect(.0,.0,.008,.64,.394),VOID)
	_wall(_rect(.0,.0,.013,.67,.439),_rect(.0,.0,-.024,.754,.502),TAR)
	for sign in [-1.,1.]:
		_strip(.0,sign*.201,.67,.032,.021)
		_strip(sign*.319,.0,.032,.374,.021)
		_strip(sign*.27,.0,.036,.374,.018)
		_strip(.0,sign*.124,.521,.024,.018)
	_strip(.0,.0,.528,.04,.021)
	for i in range(-4,5):
		_strip(i*.054,.0,.019,.371,.018,.0021)
	for s in [-1.,1.]:
		_strip(.288*s,.0,.044,.067,.023)
		_face(_circle(.288*s,.0,.025,.012,6),CAVITY)

func _circle(x:float,z:float,y:float,r:float,n:int) -> Array:
	var edges=[]
	for i in n:
		var t=TAU*i/n
		edges.append(Vector3(x+r*cos(t),y,z+r*sin(t)))
	return edges

func _flange(outer:float,inner:float,y:float):
	var a=_circle(.0,.0,y,outer,40)
	var b=_circle(.0,.0,y,inner,40)
	_wall(a,_circle(.0,.0,-.031,outer,40),CAST,.513)
	_wall(_circle(.0,.0,y-.002,inner,40),b,LIP)
	for i in 40:
		_face([a[i-1],a[i],b[i],b[i-1]],CAST)

func _access():
	# A band of dark mastic around the metal disappears with the road
	# surface. The lid, locking slots and raised ribs stay with the iron.
	var lip=_circle(.0,.0,.014,.386,40)
	var tape=[]
	var outer=[]
	for i in 40:
		var v=lip[i]
		var normal=Vector2(v.x,v.z).normalized()
		var r=.412+.004*sin(i*3.012)+.006*sin(i*.732)
		tape.append(Vector3(normal.x*r,.0115+.0009*cos(i*1.31),normal.y*r))
		r+=.048+.022*cos(i*8.91)
		outer.append(Vector3(normal.x*r,-.012,normal.y*r))
	_wall(lip,tape,TAR,.63)
	_wall(tape,outer,TAR)
	_face(_circle(.0,.0,.009,.385,40),CAVITY)
	_flange(.386,.361,.019)
	_flange(.35,.313,.018)
	_face(_circle(.0,.0,.013,.315,40),CAST,.749)
	for i in range(-5,6):
		for j in range(-5,6):
			var p=Vector2(i,j).rotated(PI*.25)*.055
			if p.length()>.278 or (absf(p.x)<.071 and absf(p.y)<.088): continue
			var a=_rect(p.x,p.y,.012,.045,.045,PI*.25)
			var b=_rect(p.x,p.y,.019,.036,.036,PI*.25)
			_face(b,CAST)
			_wall(b,a,LIP,.817)
	_flange(.075,.063,.02)
	for i in 8:
		var a=TAU*(i+.5)/8.
		var x=.332*cos(a)
		var z=.332*sin(a)
		_face(_circle(x,z,.0189,.015,10),CAVITY)
		var rim=_circle(x,z,.022,.011,6)
		var cap=_circle(x,z,.024,.0086,6)
		_wall(rim,_circle(x,z,.018,.011,6),CAST)
		_wall(cap,rim,LIP)
		_face(cap,CAST)
		_face(_rect(x,z,.0243,.011,.002,a+.21),CAVITY)
	for sign in [-1.,1.]:
		_face(_circle(.328*sign,.0,.019,.011,8),CAVITY)
		_face(_rect(.0,.031*sign,.016,.051,.022),CAVITY)
