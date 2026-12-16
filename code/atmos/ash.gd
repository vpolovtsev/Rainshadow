extends RefCounted
# [FICTIONAL] Folded flakes follow the wind, then lie on the actual slope.
# The CPU surveys a bounded set of destinations once. The vertex stage can
# reconstruct the full journey for a late arrival or a paused camera.
const Fire=preload("res://code/atmos/fire.gd")
const ShaderFilm=preload("res://code/atmos/ash.gdshader")
const LIMIT=8
const FLAKES=184
const REACH=82.
const STAY=89.
static var paper:ArrayMesh
var pool=[]
var cursor=0

static func flake() -> ArrayMesh:
	if paper: return paper
	var draw=SurfaceTool.new()
	draw.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Broken edges around a curled ridge. Separate triangles retain
	# the creases as dark and bright planes when the piece turns over.
	var rim=[Vector3(-.94,.36,-.27),Vector3(-.72,.09,-.45),
			Vector3(-.56,.04,-.265),Vector3(-.21,.08,-.51),
			Vector3(.69,.33,-.43),Vector3(.52,.28,-.25),
			Vector3(1.,.52,-.04),Vector3(.82,.29,.41),
			Vector3(.18,.01,.36),Vector3(-.26,.0,.53),
			Vector3(-.74,.13,.27)]
	var fold=Vector3(-.09,.312,.064)
	for i in rim.size():
		var edge=rim[i]
		var tail=rim[(i+1)%rim.size()]
		var normal=(tail-fold).cross(edge-fold).normalized()
		for pt in [fold,edge,tail]:
			draw.set_normal(normal)
			draw.set_uv(Vector2(pt.x*.5+.5,pt.z+.5))
			draw.add_vertex(pt)
	paper=draw.commit()
	return paper

func bind(parent):
	var material=ShaderMaterial.new()
	material.shader=ShaderFilm
	for i in LIMIT:
		var mm=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_custom_data=true
		mm.mesh=flake()
		mm.instance_count=FLAKES
		mm.visible_instance_count=0
		mm.custom_aabb=AABB(Vector3(-17.,-17.,-17.),Vector3(36.,32.,35.))
		var layer=MultiMeshInstance3D.new()
		layer.name="FoldedAsh%d"%i
		layer.multimesh=mm
		layer.material_override=material
		layer.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		layer.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		layer.hide()
		parent.add_child(layer)
		pool.append({node=layer,mesh=mm,src=null,offsets=PackedVector2Array(),
				span=.0,radii=PackedFloat32Array()})

func _release(batch):
	batch.node.hide()
	batch.mesh.visible_instance_count=0
	batch.offsets.clear()
	batch.radii.clear()
	batch.src=null

func clear():
	for batch in pool: _release(batch)
	cursor=0

func release(s):
	var batch=pool[cursor]
	cursor=(cursor+1)%LIMIT
	_release(batch)
	batch.src=s
	batch.node.position=s.point
	batch.span=s.span if s.preview else maxf(STAY,s.span+8.)

func _land(batch,field,i:int):
	var v=batch.offsets[i]
	var src=batch.src.point
	var q=Vector2(src.x,src.z)+v
	var height=field.height(q)
	var basis=Basis.IDENTITY
	var r=batch.radii[i]
	# The longest curls can bridge the lip of a new cut.
	if r>.017:
		var dx=field.height(q+Vector2(r,0.))-height
		var dz=field.height(q+Vector2(0.,r))-height
		basis=Basis(Quaternion(Vector3.UP,Vector3(-dx,r,-dz).normalized()))
	var dest=Vector3(v.x,height+.005-src.y,v.y)
	batch.mesh.set_instance_transform(i,Transform3D(basis,dest))

func _survey(batch,field,weather:int):
	var rng=RandomNumberGenerator.new()
	var s=batch.src
	rng.seed=s.seed+212645
	var wind=Fire.drift(Fire.phase(s))
	var count=(FLAKES>>1) if weather==2 else FLAKES
	var span=s.span*.52
	for i in count:
		var burst=float(i)/count
		var t=.076+span*burst*burst+rng.randf_range(.0,.19)
		# Thin flecks stay in the air longer and reach the far side
		# of a lane. Some travel together in the same brief gust.
		var size=pow(rng.randf(),3.6)
		var r=.0056+size*.0364
		var flight=rng.randf_range(2.5,6.24)-size*1.13
		var gust=.87+.24*sin(t*3.3)+.18*sin(t*5.26)
		if s.preview:
			flight*=.737
			t*=.87
		var drift=wind*(flight*3.11*gust)
		var side=Vector2.from_angle(rng.randf()*TAU)
		var offset=(drift+side*rng.randf_range(1.4,4.24)).limit_length(15.54)
		batch.offsets.append(offset)
		batch.radii.append(r)
		batch.mesh.set_instance_custom_data(i,Color(t,flight,r,rng.randf()))
		_land(batch,field,i)
	batch.mesh.visible_instance_count=count

func resettle(field,center:Vector2,radius:float):
	var reach=radius*1.54+.065
	for batch in pool:
		if batch.offsets.is_empty(): continue
		var p=batch.src.point
		var local=center-Vector2(p.x,p.z)
		if local.length_squared()>pow(reach+16.,2.): continue
		for i in batch.offsets.size():
			if batch.offsets[i].distance_squared_to(local)<=reach*reach: _land(batch,field,i)

func draw(field,now:float,eye:Vector3,weather:int):
	for batch in pool:
		if batch.src==null: continue
		var s=batch.src
		var age=now-s.started
		if age>=batch.span:
			_release(batch)
			continue
		var d=eye.distance_to(s.point)
		if age<.05 or d>=REACH:
			batch.node.hide()
			continue
		if batch.offsets.is_empty(): _survey(batch,field,weather)
		var fade=(1.-smoothstep(.85,1.,age/batch.span))*(1.-smoothstep(48.,REACH,d))
		batch.node.set_instance_shader_parameter(&"origin_age",Vector4(s.point.x,s.point.y,s.point.z,age))
		batch.node.set_instance_shader_parameter(&"opacity",fade)
		batch.node.show()
