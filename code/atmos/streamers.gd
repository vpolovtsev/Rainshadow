extends RefCounted
# [FICTIONAL] Short smoke trails from the tank's projected charges.
# A flight path is sampled once at release. All the little curls use
# their own release point and clock, independent of the drawing rate.
const Flow=preload("res://code/atmos/plume.gd")
const Field=preload("res://code/atmos/field_view.gd")
# At least six whole volleys, including the longest arcs.
const LIMIT=6*3*43
const ShaderVolume=preload("res://code/atmos/streamer.gdshader")
const WIND=Vector3(1.,.0,.32)

var mesh:MultiMesh
var view=Field.new()
var visible=[]
var high=false
var material:ShaderMaterial


static func point(a:Vector3,b:Vector3,u:float,armor:bool) -> Vector3:
	var crest=2.14 if armor else 1.24
	return a.lerp(b,u)+Vector3.UP*(4.*u*(1.-u)*crest)


func bind(parent):
	if not Flow.open(): return
	mesh=MultiMesh.new()
	mesh.transform_format=MultiMesh.TRANSFORM_3D
	mesh.use_custom_data=true
	mesh.mesh=BoxMesh.new()
	mesh.instance_count=LIMIT
	mesh.visible_instance_count=0
	mesh.custom_aabb=AABB(Vector3(-768.,-72.,-768.),Vector3(1536.,228.,1536.))
	material=ShaderMaterial.new()
	material.shader=ShaderVolume
	material.render_priority=3
	material.set_shader_parameter(&"turbulence",Flow.breeze)
	var node=MultiMeshInstance3D.new()
	node.name="Projected smoke"
	node.multimesh=mesh
	node.material_override=material
	node.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)


func clear():
	visible.clear()
	if mesh: mesh.visible_instance_count=0


func begin(camera,quality:int):
	visible.clear()
	if not mesh: return
	if not camera or not quality:
		mesh.visible_instance_count=0
		return
	if high!=(quality>1):
		high=quality>1
		material.set_shader_parameter(&"fine",high)
	view.update(camera)


static func sample(prop,end:Vector3,terrain):
	var item=prop.item
	var line=[]
	if not item.launch or not item.armor or not prop.from.is_finite(): return line
	var rng=RandomNumberGenerator.new()
	rng.seed=int(item.seed)+729173
	var a:Vector3=prop.from
	var n=clampi(ceili(a.distance_to(end)*3.26)+6,19,43)
	var old=a
	for i in n:
		var u=float(i+1)/n
		var p=point(a,end,u,true)
		p.y=maxf(p.y,terrain.height(Vector2(p.x,p.z))+.073)
		var ab=p-old
		var mid=p.lerp(old,.5)
		var speed=ab.length()/(item.travel/n)
		old=p
		if speed<.166: continue
		var facing=ab.normalized()
		var axes=Basis.looking_at(facing,Vector3.UP if absf(facing.y)<.944 else Vector3.RIGHT)
		var age=(u-.5/n)*item.travel
		var shift=axes.x*rng.randf_range(-.447,.447)+axes.y*rng.randf_range(-.273,.476)
		var bank=.5+.5*cos(13.51*u+.327*item.slot)
		var strength=rng.randf_range(.641,1.011)*(.633+.51*bank)
		var life=rng.randf_range(.671,1.109)+bank*.474
		var curl=rng.randf_range(.017,.992)
		var flow=shift+WIND*rng.randf_range(.371,.841)+Vector3.UP*(.471+.371*bank)
		var width=rng.randf_range(.084,.128)*(.826+.51*bank)
		line.append({id=item.key*64+i,from=mid,basis=axes,seed=curl,span=life,delay=age,
			force=strength,width=width,along=ab.length()*.81,flow=flow,dir=facing})
	return line


func advance(prop,t:float):
	for c in prop.stream:
		var age=t-c.delay
		if age<.0: break
		if age>c.span: continue
		var u=age/c.span
		var expansion=sqrt(u)
		var size=c.width*(.536+2.15*expansion+3.61*u)
		var length=.604*size+c.along*(1.+.166*u)
		var loft=age*(.283+.654*u)
		var p=c.from+c.flow*loft+c.dir*.132*(1.-exp(-10.*age))
		var local=view.local(p)
		if local.z>size+length or view.edge(local)<-size-length: continue
		var d=local.length()
		var fade=1.-smoothstep(58.,132.,d)
		var power=fade*c.force*(1.-smoothstep(.13,.996,u))/(1.+1.54*u)
		if power<.015: continue
		var narrow=size*(.833+.259*c.seed)
		var basis=c.basis.scaled_local(Vector3(narrow,size,length))
		var ember=(1.-smoothstep(.0,.084,age))*(1.-smoothstep(.03,.31,t))*.583
		visible.append({id=c.id,depth=-local.z,pose=Transform3D(basis,p),
			data=Color(c.seed,u,power,ember)})


static func _closer(a,b):
	return a.depth<b.depth if a.depth!=b.depth else a.id<b.id


func _budget():
	# A cutoff in the depth-sorted list leaves broken arcs. Keep
	# complete visible paths when a large formation fires together.
	if visible.size()<=LIMIT: return
	var paths={}
	for c in visible:
		var key=c.id/64
		if not paths.has(key): paths[key]={depth=c.depth,id=key,parts=[]}
		paths[key].parts.append(c)
	var order=paths.values()
	order.sort_custom(_closer)
	visible.clear()
	for path in order:
		if visible.size()+path.parts.size()>LIMIT: continue
		visible.append_array(path.parts)


func finish():
	if not mesh: return
	_budget()
	visible.sort_custom(_closer)
	var n=mini(visible.size(),LIMIT)
	for i in n:
		var c=visible[n-i-1]
		mesh.set_instance_transform(i,c.pose)
		mesh.set_instance_custom_data(i,c.data)
	mesh.visible_instance_count=n
