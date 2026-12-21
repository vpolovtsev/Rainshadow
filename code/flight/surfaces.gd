extends RefCounted
# [FICTIONAL] Animate hinged parts on the game aircraft. Nothing in this
# controller moves an entity or contributes to hit power or sensor range.
const DATA=preload("res://assets/units/flight/linkage.tres")
const Fire=preload("res://code/atmos/plume.gd")
const EFFLUX=preload("res://code/flight/efflux.gdshader")
const MIST=preload("res://code/flight/condensation.gdshader")
static var veil:BoxMesh
static var box:BoxMesh
static var ripple:ShaderMaterial
const LAYERS=[&"loss",&"strike0",&"strike1",&"strike2",&"strike3",&"fire_seed"]
var parts:Array[MeshInstance3D]=[]
var joints:PackedVector3Array
var axes:PackedVector3Array
var gains:PackedVector4Array
var angles:PackedFloat32Array
var demand=Vector4.ZERO
var initial=Vector4.ZERO
var streams:Array[MeshInstance3D]=[]
var clock=.0
var power=.0
var glance=.0
var focus=.0
var throttle=-1.
var airbrake=.0
var slipstream=.0
var lift_mist:MeshInstance3D
var separated=false
var course
var observers={}
var housing:MeshInstance3D
var style:int
var engine:Vector4
var radius:float


func fit(air,faction:int):
	style=faction
	engine=DATA.get_meta("engine%d"%style)
	radius=DATA.get_meta("ring%d"%style)
	housing=air.deck
	if not ripple and Fire.open():
		ripple=ShaderMaterial.new()
		ripple.shader=EFFLUX
		ripple.render_priority=-74
		ripple.set_shader_parameter(&"turbulence",Fire.breeze)
		box=BoxMesh.new()
		box.size=Vector3(2.89,2.89,9.25)
		box.material=ripple
		var droplets=ShaderMaterial.new()
		droplets.shader=MIST
		droplets.render_priority=-71
		droplets.set_shader_parameter(&"turbulence",Fire.breeze)
		veil=BoxMesh.new()
		veil.size=Vector3(16.26,3.64,11.)
		veil.material=droplets
	if ripple:
		lift_mist=MeshInstance3D.new()
		lift_mist.mesh=veil
		lift_mist.position=Vector3(.0,.57,2.9)
		lift_mist.visibility_range_end=199.
		lift_mist.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lift_mist.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		lift_mist.hide()
		air.body.add_child(lift_mist)
		for side in ([-1.,1.] if engine.x>.0 else [.0]):
			var volume=MeshInstance3D.new()
			volume.mesh=box
			volume.position=Vector3(side*engine.x,engine.y,engine.w+4.55)
			volume.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			volume.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
			volume.visibility_range_end=244.
			volume.hide()
			air.body.add_child(volume)
			streams.append(volume)
	for key in DATA.get_meta("group%d"%style):
		var v:PackedFloat32Array=DATA.get_meta("p%d%s"%[style,key])
		parts.append(air.body.find_child(key,true,false))
		joints.append(Vector3(v[0],v[1],v[2]))
		axes.append(Vector3(v[3],v[4],v[5]).normalized())
		gains.append(Vector4(v[6],v[7],v[8],v[9]))
		angles.append(.0)
		parts.back().extra_cull_margin=.124
	return self


func move(commands:Vector4,drive:float):
	if separated: return
	demand=commands
	for i in parts.size():
		var angle=gains[i].dot(demand)
		if is_equal_approx(angle,angles[i]): continue
		var b=Basis(axes[i],angle)
		# Keep the original material coordinates at rest. The joint is
		# invariant under this transform even on the canted tailplanes.
		parts[i].transform=Transform3D(b,joints[i]-b*joints[i])
		angles[i]=angle
	if not is_equal_approx(power,drive):
		power=drive
		housing.set_instance_shader_parameter(&"dry_heat",drive)
	for i in streams.size():
		streams[i].visible=power>.104
		streams[i].set_instance_shader_parameter(&"flow_state",Vector4(clock,power,radius,.71*style+.27*i))


func follow(air,velocity:Vector2,dt:float,first:bool,wind:float,eddy:float,humidity:float):
	# Head motion anticipates the turn but does not snap on a new cue.
	focus=glance if first else lerpf(focus,glance,1.-exp(-dt*8.381))
	var speed=velocity.length()
	var behind=air.lag_speed.length()
	air.lag_speed=air.lag_speed.lerp(velocity,1.-exp(-dt*3.4))
	var surge=clampf((speed-behind)*.132,-1.,1.)
	var bank=clampf(air.attitude.z,-1.,1.)
	var pitch=air.attitude.x-.032
	var target=Vector4(
		clampf(.15*bank*bank+pitch*2.48+air.rate.x*1.04+.064*wind,-1.,1.),
		clampf(-air.rate.z*.694-.086*bank+.051*eddy,-1.,1.),
		clampf(.614*air.turn+.369*bank+air.rate.y*2.66,-1.,1.),
		maxf(airbrake,smoothstep(.349,.946,-surge)))
	var thrust=throttle if throttle>=.0 else clampf(.373+speed*.0051+.124*absf(bank)+.288*surge,.214,1.)
	var input=target if first else demand.lerp(target,1.-exp(-dt*10.26))
	var drive=thrust if first else lerpf(power,thrust,1.-exp(-dt*(3.14 if thrust>power else 1.93)))
	move(input,drive)
	air.spool=power
	var load=smoothstep(.798,1.135,absf(air.attitude.z)+.064*absf(input.x))
	var shape=smoothstep(.151,.673,absf(air.turn))*(1.+.28*eddy)
	var mist=load*shape*humidity*smoothstep(11.,23.,speed)
	slipstream=mist if first else lerpf(slipstream,mist,1.-exp(-dt*(7.5 if mist>slipstream else 4.675)))
	if lift_mist:
		lift_mist.visible=slipstream>.031
		if lift_mist.visible:
			lift_mist.set_instance_shader_parameter(&"lift_state",Vector4(clock,slipstream,style,air.rate.y))


func transfer():
	# The section meshes contain the same triangles cut along their tear
	# lines. Leave the old controls in place but never draw a second copy.
	for part in parts: part.hide()
	for volume in streams: volume.hide()
	if lift_mist: lift_mist.hide()
	separated=true


func drift(t:float,remaining:float,start:float):
	if separated: return
	if lift_mist: lift_mist.hide()
	var rest=smoothstep(.0,.427,t)
	var transition=1.-smoothstep(.0,.293,remaining)
	move(initial*(1.-maxf(rest,transition)),start*maxf(0.,1.-t*3.89)*(1.-transition))


func wear():
	if separated: return
	for key in LAYERS:
		var v=housing.get_instance_shader_parameter(key)
		if v!=null:
			for part in parts: part.set_instance_shader_parameter(key,v)
