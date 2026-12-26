extends RefCounted
# [FICTIONAL] Display effects only. The moving exhaust, pad vapour and
# individual advecting clouds use independent space and lifetimes.
const Plume=preload("res://code/atmos/plume.gd")
const Flame=preload("res://code/port/ascent.gdshader")
const Steam=preload("res://code/port/steam.gdshader")
const JETS=[Vector3(.94,16.65,.31),Vector3(1.03,21.64,-.36),Vector3(.89,25.86,.0)]
var jet:MeshInstance3D
var vapor:MeshInstance3D
var air
var rng=RandomNumberGenerator.new()
var elapsed=.0
var run=-1.
var prior=.0
var next=.0
var salt=Vector3.ZERO
var breeze=Vector3.ZERO
var residual=.0
var serial=0


func _make(parent,shader:Shader,name:String,bounds:AABB):
	var node=MeshInstance3D.new()
	node.mesh=BoxMesh.new()
	node.name=name
	node.visible=false
	node.custom_aabb=bounds
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	var mat=ShaderMaterial.new()
	mat.shader=shader
	mat.render_priority=1 if shader==Flame else 0
	mat.set_shader_parameter(&"turbulence",Plume.breeze)
	node.material_override=mat
	parent.add_child(node)
	return node


func bind(port):
	if not Plume.open(): return
	rng.seed=int(port.sim.cfg.seed)*9147+int(port.sim.cfg.region)*167
	jet=_make(port.flight,Flame,"Ascent",AABB(Vector3(-10.,-51.,-10.),Vector3(20.,53.,20.)))
	vapor=_make(port.pad,Steam,"Deluge",AABB(Vector3(-53.,-23.,-49.),Vector3(106.,74.,98.)))
	_vary(port.pad)


func _vary(pad):
	salt=Vector3(rng.randf(),rng.randf(),rng.randf())*7.
	breeze=pad.global_basis.transposed()*Vector3(.69,.0,.21)*rng.randf_range(.66,1.67)
	vapor.set_instance_shader_parameter(&"drift",breeze)
	vapor.set_instance_shader_parameter(&"vents",Vector4(salt.x,salt.y,salt.z,.0))
	jet.set_instance_shader_parameter(&"drift",salt)


func _emit(p:Vector3,v:Vector3,lifetime:float,width:float,amount:float):
	serial+=1
	if air.quality:
		var cloud=air.billows
		cloud._cloud(serial%2,p,air.now,lifetime,width,amount,v)
		cloud.plumes.back().color=(4.1+rng.randf()*.83)*(-1. if serial%3==0 else 1.)
	else:
		air._puff(air.SMOKE,p,v/lifetime,width*.718,lifetime,amount)


func _chill(pad,dt:float,rate:float):
	if not air or rate<=.0 or air.eye.distance_squared_to(pad.global_position)>304.*304.: return
	next-=dt
	if next>.0: return
	var slot=rng.randi_range(0,JETS.size()-1)
	var p=pad.to_global(JETS[slot]+Vector3(.0,rng.randf_range(-.19,.16),.0))
	var v=pad.global_basis*Vector3(.31,-rng.randf_range(.93,2.14),rng.randf_range(-.374,.516))
	_emit(p,v,rng.randf_range(1.37,2.33),rng.randf_range(1.38,2.21),.42*rate)
	next=rng.randf_range(.084,.253)/rate


func _rise(port,height:float):
	if not air or air.eye.distance_squared_to(port.pad.global_position)>512.*512.: return
	# Emit by height, not by frame count. Fast playback still leaves
	# continuous steam above the pad. The puffs stay in world space.
	var level=maxf(.0,height-8.)
	while prior<minf(level,182.):
		var fraction=prior/182.
		var w=7.73+fraction*13.31
		var jitter=w*.113
		var shift=Vector3(rng.randf_range(-jitter,jitter),prior+.77,rng.randf_range(-jitter,jitter))
		var velocity=Vector3(rng.randf_range(.0,1.96),rng.randf_range(-2.94,-1.162),rng.randf_range(-1.26,1.58))
		_emit(port.pad.global_position+shift,velocity,rng.randf_range(5.811,9.12),w,.775-fraction*.234)
		prior+=w*rng.randf_range(.171,.343)


func update(port,dt:float,state:String,f:float,rise:float):
	if not jet: return .0
	var launch=state=="launch"
	var burn=launch and f>=.093
	var high=air and air.quality>1
	var med=air and air.quality==1
	if dt>.0 and dt<1.:
		elapsed+=dt
		if state=="transit" or state=="blocked" or launch and not burn:
			_chill(port.pad,dt,1. if state!="blocked" else .362)
		elif state=="fabricating": _chill(port.pad,dt,.393)
	if not launch: jet.hide()
	if burn:
		if run<.0:
			_vary(port.pad)
			run=.0
			prior=.0
		run+=dt
		var heat=smoothstep(.093,.166,f)
		var stage=minf(1.,rise/21.34)
		var length=minf(1.51+rise,lerpf(16.,39.,stage))*(.977+.023*sin(elapsed*49.))
		jet.set_instance_shader_parameter(&"cue",Vector4(elapsed,length,40. if high else (28. if med else 16.),heat))
		jet.show()
		if dt>.0: _rise(port,rise)
		residual=heat*(1.-smoothstep(.5,29.37,rise))
	elif run>=.0:
		run+=dt
		residual=.0
		if run>=12. or state in ["idle","fabricating"]:
			run=-1.
			vapor.hide()
	if run>=.0:
		vapor.set_instance_shader_parameter(&"cue",Vector4(run,salt.y,44. if high else (31. if med else 16.),residual))
		vapor.show()
	return residual
