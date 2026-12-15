extends RefCounted
# [FICTIONAL] Thin rigid scales and loose aggregate on a broken road.
# Reuse one closed chipped profile. The retaining edge follows each
# new terrain sample and vanishes when the next cut removes its seat.
const Land=preload("res://code/terrain.gd")
const Surface=preload("res://code/terrain/pavement.gdshader")
static var shared:ArrayMesh
var seal=preload("res://code/terrain/seal.gd").new()
var finish=ShaderMaterial.new()
var rng=RandomNumberGenerator.new()

static func _face(draw,a:Vector3,b:Vector3,c:Vector3,cap:float):
	var n=(c-a).cross(b-a).normalized()
	for v in [a,b,c]:
		draw.set_normal(n)
		draw.set_uv(Vector2(v.x,v.z))
		draw.set_uv2(Vector2(cap,v.y+.5))
		draw.add_vertex(v)

static func mesh() -> ArrayMesh:
	if shared: return shared
	var draw=SurfaceTool.new()
	draw.begin(Mesh.PRIMITIVE_TRIANGLES)
	var outline=[Vector2(-.47,-.23),Vector2(-.38,-.46),Vector2(-.163,-.48),Vector2(-.096,-.42),
		Vector2(-.006,-.474),Vector2(.322,-.389),Vector2(.409,-.176),Vector2(.386,-.134),
		Vector2(.482,-.069),Vector2(.437,.191),Vector2(.471,.247),Vector2(.306,.403),
		Vector2(.021,.467),Vector2(-.049,.393),Vector2(-.29,.447),Vector2(-.44,.267),
		Vector2(-.391,.121),Vector2(-.498,.047)]
	var rim=[]
	for i in outline.size():
		var x=outline[i].x
		var z=outline[i].y
		var chip=sin(float(i)*18.72+.91)*.12
		var skew=.88+.101*sin(i*1.7)
		var u=Vector2(x,z)*skew
		rim.append([Vector3(x*.92,.47+.062*sin(i*1.67),z*.92),
			Vector3(x,.25+chip,z),Vector3(u.x,-.21-.15*sin(i*.73),u.y),
			Vector3(x*.743,-.48+chip,z*.743)])
	for i in rim.size():
		var a=rim[i]
		var b=rim[(i+1)%rim.size()]
		_face(draw,Vector3(0.,.5,.0),a[0],b[0],1.)
		for j in 3:
			_face(draw,a[j],a[j+1],b[j],.32 if j==0 else .0)
			_face(draw,b[j],a[j+1],b[j+1],.26 if j==0 else .0)
		_face(draw,Vector3(0.,-.53,.0),b[3],a[3],.0)
	shared=draw.commit()
	return shared

func bind(field,winter:bool):
	finish.shader=Surface
	finish.set_shader_parameter(&"powder",winter)
	finish.set_shader_parameter(&"deposits",field._surface.get_shader_parameter(&"photos"))
	finish.set_shader_parameter(&"gravel",preload("res://assets/structures/chips/mortar.dds"))
	finish.set_shader_parameter(&"scree",preload("res://assets/structures/chips/grit.dds"))
	finish.set_shader_parameter(&"detail",field._surface.get_shader_parameter(&"detail"))
	finish.set_shader_parameter(&"heights",field._surface.get_shader_parameter(&"spoil_slope"))
	mesh()
	seal.mesh()

static func _seat(field,origin:Vector3,piece):
	var point=piece.at
	var y=field.height(point)
	if y<piece.reference-.158: return null
	var f=piece.axis
	var left=Vector2(f.y,-f.x)
	var length=piece.extent.z
	var width=piece.extent.x
	var fall=Vector2.ZERO
	if length>.132:
		var fore=field.height(point+f*length*.36)
		var rear=field.height(point-f*length*.36)
		var a=field.height(point-left*width*.36)
		var b=field.height(point+left*width*.36)
		fall=Vector2((b-a)/width,(fore-rear)/length).limit_length(.84)
		# Let a low corner bite into the ground instead of balancing
		# horizontally on a steep knob.
		y-=clampf(y-.25*(a+b+fore+rear),.0,piece.extent.y*.26)
	var tip=fall+piece.incline
	var x=Vector3(left.x,tip.x,left.y)*width
	var z=Vector3(f.x,tip.y,f.y)*length
	var up=z.cross(x).normalized()
	var pose=Basis(x,up*piece.extent.y,z)
	return Transform3D(pose,Vector3(point.x,y+piece.rise,point.y)-origin)

func anchor(field,batch,radius:float,born:float,tier:int):
	if tier<1 or radius<.58: return
	seal.anchor(field,batch,radius,born,tier,finish)
	var center=batch.center
	var rolls=clampi(roundi(radius*(14. if tier==1 else 21.)),11,91)
	var phase=Land._variant(Vector4(center.x,center.y,.0,.0))
	var origin=batch.node.position
	var records=[]
	var poses=[]
	rng.seed=hash(center)+12719+roundi(radius*781.)
	for j in rolls:
		var direction=Vector2.from_angle((j+rng.randf_range(-.73,.73))*TAU/rolls)
		var offset=rng.randf_range(.64,1.27)
		var rank=-INF
		for trial in 3:
			var pos=rng.randf_range(.68,1.27)
			var tip=Land._form(direction*pos,phase)
			var score=tip.r+.31*tip.a+.38*rng.randf()
			if score>rank:
				rank=score
				offset=pos
		var place=center+direction*offset*radius
		if field.soft_ground(place)>.23: continue
		var scale=clampf(radius*.55,.45,1.)
		var width=scale*rng.randf_range(.167,.56)
		var broad=rng.randf()>.27
		var count=rng.randi_range(2,4) if tier==1 else rng.randi_range(3,6)
		for k in count:
			var principal=k==0 and broad
			var angle=rng.randf_range(-.92,.92)
			var size=width if principal else scale*(.027+.151*pow(rng.randf(),2.))
			var side=size*rng.randf_range(.43,1.06)
			var depth=clampf(size*rng.randf_range(.192,.443),.016,.118)
			var move=direction.rotated(angle*1.7)*rng.randf_range(.1,.65) if k else Vector2.ZERO
			var sample=place+move
			var tilt=Vector2(rng.randf_range(-.22,.22),rng.randf_range(-.341,.117))
			var piece={at=sample,axis=direction.rotated(angle),incline=tilt,
				extent=Vector3(side,depth,size),reference=field.height(sample),
				rise=depth*rng.randf_range(-.16,.236),active=true}
			var pose=_seat(field,origin,piece)
			if not pose: continue
			records.append(piece)
			poses.append(pose)
	if records.is_empty(): return
	var mm=MultiMesh.new()
	mm.mesh=mesh()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_custom_data=true
	mm.instance_count=records.size()
	for i in poses.size():
		mm.set_instance_transform(i,poses[i])
		mm.set_instance_custom_data(i,Color(born,rng.randf(),rng.randf(),rng.randf()))
	var node=MultiMeshInstance3D.new()
	node.name="SplitPavement"
	node.multimesh=mm
	node.custom_aabb=batch.node.custom_aabb.grow(.7)
	node.visibility_range_end=68.
	node.visibility_range_end_margin=4.
	node.material_override=finish
	batch.node.add_child(node)
	batch.paving={layer=node,spots=records}

static func update(field,batch,p:Vector2,radius:float):
	var patch=batch.paving
	var mm=patch.layer.multimesh
	for i in patch.spots.size():
		var piece=patch.spots[i]
		if not piece.active or piece.at.distance_squared_to(p)>pow(radius*1.54+.3,2.): continue
		var pose=_seat(field,batch.node.position,piece)
		if not pose:
			piece.active=false
			pose=Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*.001),Vector3.DOWN*12.)
		mm.set_instance_transform(i,pose)
