extends RefCounted
# [FICTIONAL] A broken asphalt edge can project over bare fill. The low
# face folds under the top course, which cannot be drawn by a height map.
const Field=preload("res://code/terrain.gd")
static var shared:ArrayMesh
var rng=RandomNumberGenerator.new()

static func _triangle(draw,a:Vector3,b:Vector3,c:Vector3,finish:float,shade:float):
	var n=(c-a).cross(b-a)
	if n.length_squared()<.0000000000001: return
	n=n.normalized()
	for v in [a,b,c]:
		draw.set_uv(Vector2(v.x,v.z))
		draw.set_normal(n)
		draw.set_uv2(Vector2(finish,shade))
		draw.add_vertex(v)

static func _stone(draw,p:Vector3,r:float,dark:float):
	var up=p+Vector3.UP*r*.587
	var low=p-Vector3.UP*r*.63
	var offset=p+Vector3.FORWARD*r*.67
	var left=p+Vector3.LEFT*r
	var right=p+Vector3.RIGHT*r*.814
	var front=p+Vector3.BACK*r
	for side in [[left,offset],[offset,right],[right,front],[front,left]]:
		_triangle(draw,side[0],side[1],up,6.,dark)
		_triangle(draw,side[0],low,side[1],6.,dark*.783)

static func mesh() -> ArrayMesh:
	if shared: return shared
	var draw=SurfaceTool.new()
	draw.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r=RandomNumberGenerator.new()
	r.seed=680179
	var ring=[]
	var steps=[.102,.172,.168,.236,.247,.218,.345,.326,.313,.401,.417,.447,
		.381,.345,.292,.324,.306,.286,.201,.198,.131,.152,.047]
	# Preserve the broad breaks and chip across them at a smaller scale.
	# Keep the side faces in order even when the leading edge doubles back.
	var intervals=(steps.size()-1)*3
	for i in intervals+1:
		var x=float(i)/intervals-.5
		var dx=r.randf_range(-.006,.006)
		var segment=mini(i/3,steps.size()-2)
		var z=lerpf(steps[segment],steps[segment+1],(i-3*segment)/3.)
		if i%3: z+=r.randf_range(-.018,.014)
		# Ends dip into the undisturbed road. A slight roll along the
		# top catches a highlight against the deep vertical snap below.
		var h=.011+.017*sin(4.382*x)+.002*sin(42.31*x)-.114*smoothstep(.278,.5,absf(x))
		var bottom=h-r.randf_range(.066,.103)
		ring.append([
			Vector3(x,-.141,-.211),
			Vector3(x,h*.71-.011,-.038),
			Vector3(x+dx*.21,h+.008,z*.55),
			Vector3(x+dx,h+r.randf_range(-.008,.004),z-.006),
			Vector3(x+dx,h-r.randf_range(.014,.029),z+r.randf_range(.0,.011)),
			Vector3(x+dx*.5,bottom,z-r.randf_range(.0,.027)),
			Vector3(x,bottom-.012,z-.062),
			Vector3(x,bottom-.061,-.119),
			Vector3(x,-.196,-.212)])
	var types=[2.,2.,2.,3.,4.,5.,5.,5.,5.]
	for i in range(1,ring.size()):
		for j in types.size():
			var k=(j+1)%types.size()
			var a=ring[i-1][j]
			var b=ring[i][j]
			var c=ring[i][k]
			var d=ring[i-1][k]
			var shade=.892+.074*r.randf() if j<3 else .72+.265*r.randf()
			_triangle(draw,a,b,c,types[j],shade)
			_triangle(draw,c,d,a,types[j],shade)
		for j in 3:
			var f=r.randf()
			var high=ring[i-1][4].lerp(ring[i][4],f)
			var low=ring[i-1][5].lerp(ring[i][5],f)
			_stone(draw,high.lerp(low,r.randf()),r.randf_range(.003,.012),r.randf_range(.638,1.))
	for end in [0,ring.size()-1]:
		var point=Vector3(ring[end][0].x,-.119,-.039)
		for j in types.size():
			_triangle(draw,point,ring[end][j-1],ring[end][j],4.,.61)
	shared=draw.commit()
	return shared

static func seat(field,origin:Vector3,spot):
	var p=spot.at
	var y=field.height(p)
	var dir=spot.dir
	var side=Vector2(dir.y,-dir.x)
	var reach=dir*spot.reach
	var drop=y-field.height(p+reach*.377)
	if drop<.119 or y<spot.support-.093: return null
	var left=field.height(p-side*spot.span*.331)
	var right=field.height(p+side*spot.span*.331)
	# Keep at least two areas of the old seal supported by the lip.
	if absf(left-right)>.268 or y-(left+right)*.5>.113: return null
	var back=field.height(p-reach*.148)
	if y-back>.108: return null
	var ledge=Vector3(side.x*spot.span,(right-left)/.662,side.y*spot.span)
	var nose=Vector3(reach.x,-minf(drop*.846,.337),reach.y)
	var h=y+.009-clampf(y-(left+right)*.5,.0,.089)
	return Transform3D(Basis(ledge,Vector3.UP*spot.weight,nose),Vector3(p.x,h,p.y)-origin)

func anchor(field,batch,radius:float,born:float,tier:int,material:ShaderMaterial):
	if tier<1 or radius<1.24: return
	var p=batch.center
	var records=[]
	var transforms=[]
	rng.seed=hash(p)+81296+roundi(radius*413.)
	var tag=Field._variant(Vector4(p.x,p.y,.0,.0))
	var choices=clampi(roundi(radius*(6.2 if tier==1 else 8.2)),12,46)
	for j in choices:
		var dir=Vector2.from_angle(TAU*(j+rng.randf_range(-.252,.252))/choices)
		if field.soft_ground(p+dir*radius*.827)>.147: continue
		var best=-INF
		var point=Vector2.INF
		var reach=clampf(rng.randf_range(.82,1.374)*radius*.352,.54,1.425)
		for i in 9:
			var t=.613+.0423*i
			var upper=Field._form(dir*t,tag).r
			var toe=Field._form(dir*(t-.377*reach/radius),tag).r
			var weight=upper-toe+.296*upper
			if weight>best:
				best=weight
				point=p+dir*t*radius
		if best<.11 or field.soft_ground(point)>.185: continue
		var spot={at=point,dir=-dir.rotated(rng.randf_range(-.19,.19)),reach=reach,
			span=rng.randf_range(.53,1.178),support=field.height(point),
			weight=rng.randf_range(.72,1.14),active=true}
		var pose=seat(field,batch.node.position,spot)
		if not pose: continue
		records.append(spot)
		transforms.append(pose)
	if records.is_empty(): return
	var mm=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_custom_data=true
	mm.mesh=mesh()
	mm.instance_count=records.size()
	for i in records.size():
		mm.set_instance_transform(i,transforms[i])
		mm.set_instance_custom_data(i,Color(born,rng.randf(),rng.randf(),rng.randf()))
	var view=MultiMeshInstance3D.new()
	view.name="TornAsphalt"
	view.custom_aabb=batch.node.custom_aabb.grow(.75)
	view.multimesh=mm
	view.material_override=material
	view.visibility_range_end=49.
	view.visibility_range_end_margin=4.
	batch.node.add_child(view)
	batch.seal={layer=view,spots=records}

static func update(field,batch,p:Vector2,radius:float):
	var patch=batch.seal
	var mm=patch.layer.multimesh
	for i in patch.spots.size():
		var spot=patch.spots[i]
		if not spot.active or p.distance_squared_to(spot.at)>pow(radius*1.54+.93,2.): continue
		var transform=seat(field,batch.node.position,spot)
		if not transform:
			spot.active=false
			transform=Transform3D(Basis.IDENTITY,Vector3.DOWN*11.)
		mm.set_instance_transform(i,transform)
