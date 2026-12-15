extends RefCounted
# [FICTIONAL] The loose part of a clod breaks away as grains. One
# short-lived stamp carries the surveyed rest pose and the parent's arc.
# Tickets expire on reuse, including a second cut in the same frame.
const Film=preload("res://code/atmos/sift.gdshader")
const LIMIT=160
const COUNT=19
const TRIANGLES=[0,1,2,0,2,3,0,3,4,0,4,1,5,2,1,5,3,2,5,4,3,5,1,4]
static var template:ArrayMesh
var mesh:MultiMesh
var first=0
var next=0
var expires=0.

static func grains() -> ArrayMesh:
	if template: return template
	var rng=RandomNumberGenerator.new()
	rng.seed=5327461
	var draw=SurfaceTool.new()
	draw.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in COUNT:
		var sample_uv=Vector2((float(k)+rng.randf())/COUNT,rng.randf())
		var spread=Vector2(rng.randf(),rng.randf())
		for v in [Vector3(.23,.71,-.22),Vector3(.71,-.06,.11),Vector3(.06,.16,.92),
				Vector3(-1.,.24,.28),Vector3(-.137,-.14,-.81),Vector3(-.261,-.54,-.168)]:
			draw.set_uv(sample_uv)
			draw.set_uv2(spread)
			draw.set_normal(v.normalized())
			draw.add_vertex(v)
		for index in TRIANGLES: draw.add_index(k*6+index)
	template=draw.commit()
	return template

func bind(parent):
	mesh=MultiMesh.new()
	mesh.transform_format=MultiMesh.TRANSFORM_3D
	mesh.use_colors=true
	mesh.use_custom_data=true
	mesh.mesh=grains()
	mesh.instance_count=LIMIT
	mesh.visible_instance_count=0
	mesh.custom_aabb=AABB(Vector3(-760.,-65.,-760.),Vector3(1520.,210.,1520.))
	var layer=MultiMeshInstance3D.new()
	layer.name="LooseGrit"
	layer.multimesh=mesh
	var material=ShaderMaterial.new()
	material.shader=Film
	layer.material_override=material
	layer.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layer.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(layer)

func clear():
	first=next
	if mesh: mesh.visible_instance_count=0

func retire(now:float):
	if first!=next and now>expires: clear()

# A normalized color carries two seeds, the duration and material class.
# Custom data stays full precision for world-time and the launch offset.
func release(at:Vector3,cue:Color,start:float,phase:float,surface:float) -> int:
	var ticket=next
	var slot=(next-first)%LIMIT
	mesh.set_instance_transform(slot,Transform3D(Basis.IDENTITY,at))
	mesh.set_instance_custom_data(slot,Color(cue.r,cue.g,cue.b,start))
	mesh.set_instance_color(slot,Color(.5*cue.a,phase,.5+.5*surface,fposmod(phase*27.81,.999)))
	if first==next: expires=0.
	expires=maxf(expires,start+cue.a+.34)
	next+=1
	mesh.visible_instance_count=mini(next-first,LIMIT)
	return ticket

func follow(ticket:int,at:Vector3) -> bool:
	if ticket<maxi(first,next-LIMIT) or ticket>=next: return false
	mesh.set_instance_transform((ticket-first)%LIMIT,Transform3D(Basis.IDENTITY,at))
	return true
