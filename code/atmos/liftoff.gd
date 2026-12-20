extends RefCounted
# [FICTIONAL] Short, independent exposures of the rear flare, rising
# white streak and two clouds. No flight state, queries against units or
# damage. Only the lighting pass uses the local grade and road surface.
const Wash=preload("res://code/atmos/backwash.gdshader")
const Ribbon=preload("res://code/atmos/ribbon.gdshader")
const CAP=4
const SPAN=5.37
const SMOKE=4.92
const TAKEOFF=.119
var jobs=[]
var active=0
var serial=0

func _volume(parent,proxy,mat,label,bounds:AABB):
	var volume=MeshInstance3D.new()
	volume.mesh=proxy
	volume.material_override=mat
	volume.name=label
	volume.visible=false
	volume.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	volume.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	volume.custom_aabb=bounds
	parent.add_child(volume)
	var glow=OmniLight3D.new()
	glow.light_color=Color("ffb359")
	glow.light_volumetric_fog_energy=.074
	glow.light_specular=.81
	glow.omni_range=19.
	glow.omni_attenuation=1.385
	volume.add_child(glow)
	return volume

func bind(parent,proxy,noise):
	var rear=ShaderMaterial.new()
	var line=ShaderMaterial.new()
	rear.shader=Wash
	line.shader=Ribbon
	for mat in [rear,line]:
		mat.set_shader_parameter(&"turbulence",noise)
		mat.render_priority=1
	for i in CAP:
		var wake=_volume(parent,proxy,rear,"LiftWake%d"%i,
			AABB(Vector3(-19.,-5.,-13.),Vector3(38.,29.,40.)))
		var sheet=_volume(parent,proxy,line,"LiftTrail%d"%i,
			AABB(Vector3(-14.,-8.,-58.),Vector3(28.,26.,72.)))
		var lamp=sheet.get_child(0)
		lamp.light_color=Color("ffd789")
		lamp.omni_range=27.
		jobs.append({wake=wake,sheet=sheet,back=wake.get_child(0),lamp=lamp,age=.0,height=.0,steps=26.,take=.0})

func emit(at:Vector3,bearing:Vector3,tail:Vector3,field,region:int,climate:int,detail:bool):
	if active==jobs.size(): return false
	var flat=Vector3(bearing.x,.0,bearing.z)
	if flat.length_squared()<.16: return false
	var item=jobs[active]
	active+=1
	serial+=1
	var aim=Basis.looking_at(bearing,Vector3.UP)
	var axis=Basis.looking_at(flat.normalized(),Vector3.UP)
	var p=Vector2(tail.x,tail.z)
	var ground=field.height(p)
	var right=Vector2(axis.x.x,axis.x.z)*4.
	var rear=Vector2(axis.z.x,axis.z.z)*4.
	var dx=clampf((field.height(p+right)-field.height(p-right))/8.,-.26,.26)
	var dz=clampf((field.height(p+rear)-field.height(p-rear))/8.,-.26,.26)
	var height=clampf(tail.y-ground,.13,5.1)
	var dry=[.63,.427,.41,1.,.61][region]
	dry*=(1.-.78*field.road(p+rear))
	if climate==2: dry*=.21
	var soil=Color(["b4a384","988972","9c9289","d7bd93","b0a597"][region]).srgb_to_linear()
	if climate==3: soil=Color("e2e9f4").srgb_to_linear()
	var wind=Vector3(1.,.0,.32)
	var base=axis.transposed()*wind
	item.age=-1.
	item.height=height
	item.steps=44. if detail else 26.
	item.take=fposmod(serial*.715,7.)
	item.wake.global_transform=Transform3D(axis,Vector3(tail.x,ground,tail.z))
	item.wake.set_instance_shader_parameter(&"grade",Vector4(height,dx,dz,dry))
	item.wake.set_instance_shader_parameter(&"clay",Vector4(soil.r,soil.g,soil.b,bearing.y))
	item.wake.set_instance_shader_parameter(&"drift",base)
	item.sheet.global_transform=Transform3D(aim,at)
	item.sheet.set_instance_shader_parameter(&"drift",aim.transposed()*wind)
	item.sheet.set_instance_shader_parameter(&"sky",aim.transposed()*Vector3.UP)
	item.wake.visible=true
	_show(item,.014)
	return true

func _show(item,t:float):
	var rear=1.-smoothstep(.043,.307,t)
	var s=maxf(.0,t-TAKEOFF)
	var travel=21.*s+65.*s*s
	var fire=smoothstep(.0,.041,s)*(1.-smoothstep(24.,47.,travel))
	item.back.visible=rear>.0001
	if item.back.visible:
		var h=item.height
		item.back.position=Vector3(.0,maxf(.76,h-.61),.82+3.84*(1.-exp(-18.*t)))
		item.back.light_energy=99.*rear*rear
	item.wake.set_instance_shader_parameter(&"cue",Vector4(t,item.take,item.steps,rear))
	item.sheet.visible=s>.0 and t<SMOKE
	if not item.sheet.visible: return
	item.lamp.visible=fire>.0001
	if item.lamp.visible:
		item.lamp.position=Vector3(.0,.0,-travel)
		item.lamp.light_energy=148.*fire
	item.sheet.set_instance_shader_parameter(&"cue",Vector4(s,item.take,item.steps,minf(54.,travel)))

func clear():
	for i in active:
		jobs[i].wake.visible=false
		jobs[i].sheet.visible=false
	active=0

func draw(_now:float,dt:float):
	if dt<=0.: return
	for i in range(active-1,-1,-1):
		var item=jobs[i]
		# The first visible frame always contains the lower flash.
		item.age=minf(dt*.68,.027) if item.age<.0 else item.age+dt
		if item.age>=SPAN:
			item.wake.visible=false
			item.sheet.visible=false
			active-=1
			jobs[i]=jobs[active]
			jobs[active]=item
		else:
			_show(item,item.age)
