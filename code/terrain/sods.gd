extends RefCounted
# [FICTIONAL] A small tuft from the torn shoulder of a cut. Grass fans,
# broken straw, dangling roots and short rootlets share their parent
# clod's trajectory, tilt and next landing. No world-space billboards.
static var _mesh:ArrayMesh
var rng=RandomNumberGenerator.new()
var strip=SurfaceTool.new()

static func mesh():
	if not _mesh: _mesh=load("res://code/terrain/sods.gd").new()._build()
	return _mesh

func _stem(a:Vector3,b:Vector3,tip:Vector3,t:float):
	return a.lerp(b,t).lerp(b.lerp(tip,t),t)

func _strip(a:Vector3,b:Vector3,tip:Vector3,span:Vector3,width:float,tag:int):
	# [FICTIONAL] Distribute the bend along each ribbon. Share edge
	# positions and vertex normals so a blade stays soft at an angle.
	var curve=rng.randf_range(-.68,.68)
	var ink=Vector2(float(tag),rng.randf())
	var n=span.cross(tip-a).normalized()
	if n.y<0.: n=-n
	var count=5 if tag==1 else (4 if tag==2 else 3)
	var normal=[]
	var vertices=[]
	var colors=[]
	for k in count+1:
		var t=float(k)/count
		var center=_stem(a,b,tip,t)
		var side=span.rotated(Vector3.UP,t*curve)
		var w=width*(1.-pow(t,1.83 if tag<3 else 1.33))
		var axis=side.cross((b-a).lerp(tip-b,t)).normalized()
		if axis.dot(n)<0.: axis=-axis
		if axis.length_squared()<.75: axis=n
		for j in (1 if k==count else 2):
			var sign_x=-1. if j==0 else 1.
			vertices.append(center+sign_x*w*side)
			colors.append(Vector2(t,float(j) if k<count else .5))
			normal.append((axis+.24*side*sign_x).normalized())
	for k in count:
		var indices=[0,2,1,1,2,3] if k<count-1 else [0,2,1]
		for index in indices:
			var i=2*k+index
			strip.set_uv(colors[i])
			strip.set_uv2(ink)
			strip.set_normal(normal[i])
			strip.add_vertex(vertices[i])

func _crumb(origin:Vector3,angle:float,radius:float):
	# [FICTIONAL] Crumbs cling to the broken stalks. Extend the underside
	# below the narrowest parent so that no faces hang loose in the air.
	var shade=Vector2(4.,rng.randf())
	var ring=[]
	for j in 5:
		var a=angle+TAU*j/5.
		var v=Vector3(cos(a),rng.randf_range(-.37,.32),sin(a))
		ring.append(origin+v*radius*rng.randf_range(.71,1.27))
	var top=origin+Vector3(.17,rng.randf_range(.69,1.46),.11)*radius
	var foot=Vector3(origin.x*.81,.128,origin.z*.81)
	for j in 5:
		var a=ring[j]
		var b=ring[(j+1)%5]
		for tip in [top,foot]:
			var n:Vector3=(a-b).cross(tip-b).normalized()
			if (tip==top)!=(n.y>0.): n=-n
			for vertex in [a,b,tip]:
				strip.set_uv(Vector2(vertex.x,vertex.z))
				strip.set_uv2(shade)
				var smooth_axis:Vector3=(vertex-origin).normalized()
				strip.set_normal((smooth_axis+n*.413).normalized())
				strip.add_vertex(vertex)

func _build() -> ArrayMesh:
	rng.seed=317901
	strip.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 15:
		var phase=TAU*(i*.618034+rng.randf_range(-.038,.038))
		var radial=Vector3(cos(phase),0.,sin(phase))
		var point=radial*rng.randf_range(.085,.336)+Vector3(-.034,rng.randf_range(.146,.243),.0)
		var fall=radial*rng.randf_range(.062,.424)+Vector3(-.108,0.,.0)
		for leaf in rng.randi_range(6,10):
			var reach=rng.randf_range(.362,.843)
			var a=rng.randf()*TAU
			var s=Vector3(cos(a),0.,sin(a))
			var base=point+s*.031
			var bend=fall+s*rng.randf_range(.079,.331)
			var broken=leaf%4==0
			var droop=rng.randf_range(.19,.67) if broken else rng.randf_range(.0,.35)
			var end=base+bend+Vector3.UP*(reach-droop)
			var mid=base+Vector3.UP*(reach+.087)+bend*.137
			_strip(base,mid,end,s.cross(Vector3.UP),rng.randf_range(.006,.014),2 if broken else 1)
	# [FICTIONAL] Small broken stalks cross the crowns and overhang
	# the edge. Anchor them below the dirt and leave uneven tips.
	for i in 48:
		var a=TAU*i*.618034
		var outward=Vector3(cos(a),0.,sin(a))
		var cross_axis=outward.cross(Vector3.UP)
		var base=outward*rng.randf_range(.13,.27)+Vector3.UP*.19
		var fold=base+outward*.152+Vector3.UP*rng.randf_range(.437,.592)
		var end=base+outward*rng.randf_range(.224,.472)+Vector3.UP*rng.randf_range(-.196,.271)
		_strip(base,fold,end+cross_axis*rng.randf_range(-.153,.162),cross_axis,rng.randf_range(.007,.019),2)
	# A thinner, paler root mat exposed on the broken side of the sod.
	for i in 32:
		var a=rng.randf_range(-1.64,1.64) if i%3 else rng.randf()*TAU
		var side=Vector3(cos(a),0.,sin(a))
		var axis=side.cross(Vector3.UP)
		var base=side*.218+Vector3.UP*rng.randf_range(.088,.238)
		var bend=base+side*rng.randf_range(.354,.542)+Vector3.UP*rng.randf_range(.045,.243)
		var tip=bend-side*rng.randf_range(-.03,.143)-Vector3.UP*rng.randf_range(.252,.686)+axis*rng.randf_range(-.146,.113)
		_strip(base,bend,tip,axis,rng.randf_range(.006,.013),3)
		var fork=_stem(base,bend,tip,1./3.)
		var elbow=fork+axis*rng.randf_range(-.154,.154)+side*.079
		_strip(fork,elbow,tip+axis*.107+Vector3.UP*.067,axis,.006,3)
		if i%2==0:
			fork=_stem(base,bend,tip,2./3.)
			_strip(fork,fork+axis*.063,tip-axis*.085+side*.047,axis,.004,3)
	for i in 57:
		var a=TAU*i*.618034
		var d=rng.randf_range(.075,.381)
		var h=.471-.61*d*d+rng.randf_range(-.046,.072)
		var radius=rng.randf_range(.018,.054)
		_crumb(Vector3(d*cos(a),h,d*sin(a)),a,radius)
	strip.index()
	return strip.commit()

static func plant(batch,items,shader,born):
	var hull=batch.node
	var layer=MultiMeshInstance3D.new()
	layer.name="UprootedGrass"
	layer.custom_aabb=hull.custom_aabb
	layer.material_override=shader
	layer.visibility_range_end=34.
	layer.visibility_range_end_margin=2.
	layer.set_instance_shader_parameter(&"soil",true)
	layer.set_instance_shader_parameter(&"turf",true)
	layer.set_instance_shader_parameter(&"born",born)
	var copies=MultiMesh.new()
	copies.mesh=mesh()
	copies.transform_format=MultiMesh.TRANSFORM_3D
	copies.use_colors=true
	copies.use_custom_data=true
	copies.instance_count=items.size()
	layer.multimesh=copies
	var slots={}
	for j in items.size():
		var item=items[j]
		slots[item[0]]=j
		copies.set_instance_transform(j,item[1])
		copies.set_instance_color(j,item[2])
		copies.set_instance_custom_data(j,item[3])
	hull.add_child(layer)
	batch.turf={slots=slots,layer=layer}

static func follow(batch,i,pose,cue=null):
	var item=batch.get("turf")
	if not item or not item.slots.has(i): return
	var slot:int=item.slots[i]
	var copies:MultiMesh=item.layer.multimesh
	copies.set_instance_transform(slot,pose)
	if cue!=null: copies.set_instance_custom_data(slot,cue)
