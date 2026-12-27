extends RefCounted
# [FICTIONAL] Detached, lit puffs follow the air. An outlet remains
# attached to its sprung hull or injured panel, but a puff never does.
const Film=preload("res://code/atmos/billows.gd")
const Flow=preload("res://code/atmos/plume.gd")
const Project=preload("res://code/atmos/field_view.gd")
const CloudShader=preload("res://code/atmos/exhaust_rolls.gdshader")
const Shade=preload("res://code/atmos/exhaust_cast.gdshader")
const DEEP=[0,22,38]
const CAST=[0,9,16]
const WIND=Vector3(1.,.0,.32)

class Roll extends Film.Cloud:
	var model:Transform3D
	var axis:Basis
	var seed:float
	var throat:float
	var vapor:float
	var fire:float
	var lobe:float
	var data:Color
	var extras:Color
	var weight:float
	var high:float
	var cast:float

var quality=1
var enabled=true
var view=Project.new()
var veil:MultiMesh
var core:MultiMesh
var shadow:MultiMesh
var near=[]
var far_material:ShaderMaterial
var close_material:ShaderMaterial


static func _material(shader,priority:int):
	var material=ShaderMaterial.new()
	material.shader=shader
	material.render_priority=priority
	material.set_shader_parameter(&"turbulence",Flow.breeze)
	return material


static func _batch(parent,material,label:String,cap:int):
	var batch=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.use_colors=true
	batch.use_custom_data=true
	batch.mesh=BoxMesh.new()
	batch.instance_count=cap
	batch.visible_instance_count=0
	batch.custom_aabb=AABB(Vector3(-760.,-65.,-760.),Vector3(1520.,210.,1520.))
	var node=MultiMeshInstance3D.new()
	node.name=label
	node.multimesh=batch
	node.material_override=material
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(node)
	return batch


func bind(parent,cap:int):
	far_material=_material(CloudShader,0)
	close_material=_material(CloudShader,1)
	veil=_batch(parent,far_material,"Cooling exhaust",cap)
	core=_batch(parent,close_material,"Engine rolls",DEEP[-1])
	shadow=_batch(parent,_material(Shade,-2),"Fume shade",CAST[-1])
	level(parent.quality)


func level(tier:int):
	quality=tier
	if far_material:
		far_material.set_shader_parameter(&"samples",6 if tier>1 else 4)
		close_material.set_shader_parameter(&"samples",20 if tier>1 else 13)
	if not tier: clear()


func clear():
	near.clear()
	for layer in [core,veil,shadow]:
		if layer: layer.visible_instance_count=0


# [FICTIONAL] Cooling wash and damaged panels have different rise,
# spread and buoyancy. Condensation builds a little way from a cold lip.
static func place(c:Roll,t:float):
	var u=clampf(t/c.span,.0,1.)
	var push=1.-exp(-t*3.42)
	var hot=c.fire
	var rise=t*(.144+.39*u+hot*(.816+.927*u))
	var gust=1.
	c.released=true
	c.position=c.origin+c.flow*push+WIND*t*(.172+.341*push+.179*hot)+Vector3.UP*rise
	var roll=c.axis.x*sin(c.seed*8.13+t*(2.537+.54*hot))
	c.position+=roll*(.082+.198*hot)*push
	if c.pulse:
		c.position+=c.pulse.offset(c.start+t)
		gust=c.pulse.expansion(c.start+t)
	var expansion=.092+.377*sqrt(u)+.244*u+.065*hot
	var radius=(c.throat*(1.-u)+c.width*expansion)*gust
	var length=radius*(c.shape+.26*(1.-push))+.095
	var wide=radius*c.lobe
	c.size=Vector2(wide,radius)
	c.model=Transform3D(c.axis.scaled_local(Vector3(wide,radius,length)),c.position)
	var build=smoothstep(.0,.048,t)
	var cut=1.-smoothstep(.138+.056*hot,1.,u)
	var white=c.vapor*smoothstep(.022,.241,t)
	var alpha=c.alpha*build*cut*(1.+.319*white)/(gust*gust)
	var pale=lerpf(absf(c.color)-6.,.963,.621*white)
	c.data=Color(c.turn*2.94+t*(1.137+c.seed*.296),u,alpha,pale)
	c.extras=Color(c.seed,hot,white,1.)


static func _rank(a:Roll,b:Roll):
	return a.weight>b.weight if a.weight!=b.weight else a.key<b.key


static func _submit(batch:MultiMesh,i:int,c:Roll,amount:float):
	var data=c.data
	data.b=amount
	batch.set_instance_transform(i,c.model)
	batch.set_instance_custom_data(i,data)
	batch.set_instance_color(i,c.extras)


func project(c:Roll,t:float,ordered):
	place(c,t)
	if c.data.b<.003: return
	var p=view.local(c.position)
	var radius=1.69*maxf(c.model.basis.z.length(),maxf(c.size.x,c.size.y))
	var edge=view.edge(p)
	if p.z>radius or edge< -radius*1.81: return
	c.distance=-p.z
	c.high=.0
	c.cast=.0
	ordered.append(c)
	var d=p.length()
	var amount=c.data.b
	var max_view=(1.21 if quality>1 else .88)*clampf(c.width*19.,17.4,62.)
	if d>max_view*1.18: return
	c.high=1.-smoothstep(max_view*.477,max_view,d)
	c.cast=smoothstep(.055,.331,amount)*(1.-smoothstep(max_view*.607,max_view*1.18,d))
	var margin=smoothstep(-1.81*radius,-.54*radius,edge)
	c.high*=margin
	c.cast*=margin
	c.weight=maxf(c.high,c.cast)*sqrt(amount)*minf(1.,(c.width*9.+2.)/(1.+d))
	if c.weight>.002: near.append(c)
	else: c.high=.0


func draw(ordered):
	near.sort_custom(_rank)
	var n=mini(near.size(),DEEP[quality])
	var m=mini(near.size(),CAST[quality])
	var limit=near[n].weight if n<near.size() else .0
	var shade=near[m].weight if m<near.size() else .0
	var count=0
	for i in near.size():
		var c=near[i]
		c.high=c.high*smoothstep(.0,.071,c.weight-limit) if i<n else .0
		if i>=m: continue
		var weight=c.data.b*c.cast*smoothstep(.0,.063,c.weight-shade)
		if weight<.007: continue
		_submit(shadow,count,c,weight)
		count+=1
	shadow.visible_instance_count=count
	Film.depth_sort(ordered)
	n=0
	m=0
	for c in ordered:
		var close=c.high*c.data.b
		var far=c.data.b-close
		if close>.002:
			_submit(core,n,c,close)
			n+=1
		if far>.002:
			_submit(veil,m,c,far)
			m+=1
	core.visible_instance_count=n
	veil.visible_instance_count=m
