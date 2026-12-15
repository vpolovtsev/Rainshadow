extends RefCounted
# [FICTIONAL] Short overhanging bits of rooted turf at an eroding edge.
# A single-valued height grid cannot turn back under itself. Fit these
# pieces only where the measured bank leaves enough space beneath them.
const Field=preload("res://code/terrain.gd")
const BankSurface=preload("res://code/terrain/ledge.gdshader")
const N=31
const DEPTH=[.067,.14,.128,.193,.131,.165,.176,.097,.063,.119,.21,.16,.054]
static var shared:ArrayMesh
var draw=SurfaceTool.new()
var rng=RandomNumberGenerator.new()
var finish=ShaderMaterial.new()

# The four edge loops form a folded slab with a dark underside. Normal
# variation is blended with the triangle normal at the close inspection lens.
func _face(face:Array,kind:float,tint:float,center=Vector3.ZERO):
	var normal=(face[2]-face[0]).cross(face[1]-face[0]).normalized()
	if normal.length_squared()<.5: return
	for p in face:
		draw.set_uv(Vector2(p.x,p.z))
		draw.set_uv2(Vector2(kind,tint))
		var soft=normal
		if kind==3.:
			soft=(p-center).normalized()
		else:
			var axis=clampf((p.z-.028)*7.7,.0,.98)
			soft=Vector3(0.,signf(p.y+.047)*(1.19-axis),axis).normalized()
			if normal.dot(soft)<0.: normal=-normal
			soft=(soft+normal*.64).normalized()
		draw.set_normal(soft)
		draw.add_vertex(p)

func _lip():
	var ring=[]
	for i in N:
		var u=float(i)/(N-1)
		var x=u-.5
		var col=u*(DEPTH.size()-1)
		var z=lerpf(DEPTH[floori(col)],DEPTH[ceili(col)],col-floorf(col))+rng.randf_range(-.018,.018)
		var h=.026+.029*sin(u*4.)+rng.randf_range(-.012,.014)
		var foot=.052+.064*rng.randf()
		var end=1.-.84*pow(absf(2.*u-1.),3.4)
		z*=.41+.59*end
		h-=.109*(1.-end)
		ring.append([
			Vector3(x,-.123,-.168),
			Vector3(x,h-.013,z*.19),
			Vector3(x,h+.011,z*.66),
			Vector3(x,h-.012,z),
			Vector3(x,h-foot*.47,z+rng.randf_range(-.029,.009)),
			Vector3(x,h-foot*end,z*.53),
			Vector3(x,-.211,-.046)
		])
	const SIDES=7
	for i in N-1:
		for k in SIDES:
			var a=ring[i][k]
			var b=ring[i+1][k]
			var c=ring[i+1][(k+1)%SIDES]
			var d=ring[i][(k+1)%SIDES]
			var tint=.38+.24*rng.randf()
			_face([a,b,c],0.,tint)
			_face([c,d,a],0.,tint)
	for i in [0,N-1]:
		for j in SIDES:
			_face([ring[i][j],ring[i][(j+1)%SIDES],Vector3(ring[i][j].x,-.046,.011)],0.,.43)
	# Grit and crumbs project from both sides of the fracture.
	for k in 241:
		var i=rng.randi_range(1,N-3)
		var j=rng.randi_range(1,4)
		var t=rng.randf()
		var p=ring[i][j].lerp(ring[i+1][j],t)
		var q=ring[i][j+1].lerp(ring[i+1][j+1],t)
		_pebble(p.lerp(q,rng.randf()),.004+.019*pow(rng.randf(),1.53))
	for k in 39:
		var i=rng.randi_range(1,N-2)
		var base=ring[i][2].lerp(ring[i][1],rng.randf())
		base.x+=rng.randf_range(-.031,.031)
		for j in rng.randi_range(3,7):
			var up=rng.randf_range(.043,.112)
			var drift=Vector3(rng.randf_range(-.157,.157),up,rng.randf_range(-.068,.131))
			var root=base+Vector3.DOWN*.037
			_blade(root,base+Vector3.UP*up,base+drift*.91-Vector3.UP*rng.randf_range(.0,.077),
				rng.randf_range(.0013,.0035),2.,rng.randf())
	for k in 39:
		var i=rng.randi_range(1,N-3)
		var base=ring[i][4].lerp(ring[i+1][4],rng.randf())
		base-=Vector3.BACK*.031
		var pale=rng.randf()
		var w=rng.randf_range(.0008,.0034)
		var bend=base+Vector3(rng.randf_range(-.082,.082),-.01,.056)
		var end=base+Vector3(rng.randf_range(-.174,.174),rng.randf_range(-.212,-.07),rng.randf_range(.021,.095))
		_blade(base,bend,end,w,1.,pale)
		var branch=base.lerp(bend,.5).lerp(bend.lerp(end,.5),.5)
		var side=Vector3(rng.randf_range(-.077,.077),-.061,rng.randf_range(-.013,.031))
		_blade(branch,branch+side*.59,branch+side+Vector3.DOWN*.027,w*.72,1.,pale)

func _pebble(p:Vector3,r:float):
	var loop=[]
	for i in 5:
		var angle=TAU*i/5.
		loop.append(p+Vector3(cos(angle),rng.randf_range(-.41,.35),sin(angle))*r*rng.randf_range(.66,1.25))
	var tint=rng.randf()
	var tip=p+Vector3(-.1,.79,.22)*r
	var base=p+Vector3(.11,-.82,.02)*r
	for i in 5:
		var a=loop[i]
		var b=loop[(i+1)%5]
		_face([a,b,tip],3.,tint,p)
		_face([b,a,base],3.,tint,p)

func _blade(root:Vector3,bend:Vector3,tip:Vector3,w:float,kind:float,tint:float):
	var side=Vector3(rng.randf_range(.51,1.36),.0,rng.randf_range(-.77,.77))
	var fold=rng.randf_range(-.6,.6)
	var line=[]
	for j in 5:
		var t=j*.25
		var p=root.lerp(bend,t).lerp(bend.lerp(tip,t),t)
		var half_span=side.rotated(Vector3.UP,fold*t)*w*(1.-.93*t*t)
		var axis=side.cross((bend-root).lerp(tip-bend,t)).normalized()
		for sign_x in [-1.,1.]:
			line.append([p+half_span*sign_x,axis,Vector2(t,sign_x)])
	for j in 4:
		for index in [0,2,1,1,2,3]:
			var point=line[j*2+index]
			draw.set_normal(point[1])
			draw.set_uv(point[2])
			draw.set_uv2(Vector2(kind,tint))
			draw.add_vertex(point[0])

func mesh():
	if not shared:
		rng.seed=921787
		draw.begin(Mesh.PRIMITIVE_TRIANGLES)
		_lip()
		draw.index()
		shared=draw.commit()
	return shared

func bind(field,winter:bool):
	# Bake the shared geometry at field load, before the first live cut.
	if field._region!=3: mesh()
	finish.shader=BankSurface
	finish.set_shader_parameter("powder",winter)
	finish.set_shader_parameter("heights",field._surface.get_shader_parameter("spoil_slope"))
	finish.set_shader_parameter("deposits",field._surface.get_shader_parameter("photos"))

# A short cross section approximates the sideways rise of the ledge.
# The taper disappears inside the old shoulder. A second cut can take
# out the narrow bridge. Once gone, it does not return on later edits.
static func _seat(field,origin:Vector3,spot):
	var at=spot.at
	var y=field.height(at)
	var forward=spot.front
	var side=Vector2(forward.y,-forward.x)
	var drop=y-field.height(at+forward*spot.depth*.218)
	if drop<.073 or y<spot.initial-.123: return null
	var half=side*spot.width*.361
	var left=field.height(at-half)
	var right=field.height(at+half)
	if y-(left+right)*.5>.124 or absf(right-left)>.267: return null
	var x=Vector3(side.x*spot.width,clampf((right-left)/.722,-.185,.185),side.y*spot.width)
	var z=Vector3(forward.x,-clampf(drop*1.36,.083,.327),forward.y)*spot.depth
	var level=y-.038-clampf(y-(left+right)*.5,.0,.085)
	var frame=Basis(x,Vector3.UP*spot.scale,z)
	return Transform3D(frame,Vector3(at.x,level,at.y)-origin)

func anchor(field,batch,radius:float,when:float,tier:int):
	if tier<1 or radius<1.34 or field._region==3: return
	var geo=mesh()
	var p=batch.center
	var phase=Field._variant(Vector4(p.x,p.y,0.,0.))
	var node=batch.node
	var records=[]
	var poses=[]
	rng.seed=hash(p)+399317+roundi(radius*183.)
	var tries=roundi(clampf(radius*9.2,19.,68.))
	for j in tries:
		var angle=(j+rng.randf_range(-.37,.37))*TAU/tries
		var out=Vector2.from_angle(angle)
		var placement=.0
		var rank=-INF
		# Use the local rise from the same broken displacement texture
		# as the ground. Avoid a fixed circle on every crater.
		for u in 7:
			var r=.762+u*.054
			var tip=Field._form(out*r,phase)
			var inside=Field._form(out*(r-.058),phase)
			var score=tip.r-inside.r+tip.r*.178
			if score>rank:
				placement=r
				rank=score
		if rank<.11: continue
		var at=p+out*placement*radius
		if field.soft_ground(at)<.79: continue
		var spot={at=at,front=-out.rotated(rng.randf_range(-.23,.23)),width=rng.randf_range(.45,.93),
			initial=field.height(at),scale=rng.randf_range(.69,1.3),depth=rng.randf_range(.73,1.33),active=true}
		var frame=_seat(field,node.position,spot)
		if not frame: continue
		records.append(spot)
		poses.append(frame)
	if records.is_empty(): return
	var mm=MultiMesh.new()
	mm.mesh=geo
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_custom_data=true
	mm.instance_count=records.size()
	for i in records.size():
		mm.set_instance_transform(i,poses[i])
		mm.set_instance_custom_data(i,Color(when,rng.randf(),rng.randf(),rng.randf()))
	var mat=MultiMeshInstance3D.new()
	mat.name="TornBank"
	mat.custom_aabb=node.custom_aabb
	mat.multimesh=mm
	mat.material_override=finish
	mat.visibility_range_end=24.
	mat.visibility_range_end_margin=2.
	node.add_child(mat)
	batch.shelves={spots=records,layer=mat}

static func update(field,batch,p:Vector2,radius:float):
	var bank=batch.shelves
	var mm=bank.layer.multimesh
	var cut=pow(1.54*radius+.61,2)
	for i in bank.spots.size():
		var spot=bank.spots[i]
		if not spot.active or p.distance_squared_to(spot.at)>cut: continue
		var frame=_seat(field,batch.node.position,spot)
		if not frame:
			spot.active=false
			# Lower the whole disconnected ledge. Keep the basis invertible.
			frame=Transform3D(Basis.IDENTITY,Vector3(0.,-9.,0.))
		mm.set_instance_transform(i,frame)
