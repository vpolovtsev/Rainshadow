extends MeshInstance3D
# [FICTIONAL] Cosmetic lighting on a wheeled cab. No visibility,
# targeting, movement, collision or income rule reads this state.
const Glass=preload("res://code/column/lamps.gdshader")
static var coating:ShaderMaterial
var front:PackedVector3Array
var rear:PackedVector3Array
var style:int
var signals=Vector4.ZERO
var intact=Vector4.ONE
var turn=.0
var stop=.0
var wake=.0
var stopped=false
var speed=.0
var steering=.0
var clock=.0
var retired=false

func fit(plan,number:int):
	if not coating:
		coating=ShaderMaterial.new()
		coating.shader=Glass
		coating.set_shader_parameter(&"tree_line",preload("res://assets/units/column/treeline.png"))
		coating.set_shader_parameter(&"grain",preload("res://assets/units/column/enamel.png"))
		coating.set_shader_parameter(&"cracks",preload("res://assets/structures/fractures.dds"))
		coating.set_shader_parameter(&"creases",preload("res://assets/units/column/shaped/creases.dds"))
		preload("res://code/aftermath.gd").bind_wear(coating)
	name="CabLamps"
	front=plan.front
	rear=plan.rear
	style=plan.style
	mesh=plan.mesh
	material_override=coating
	visibility_range_end=196.
	visibility_range_end_margin=4.
	gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	set_instance_shader_parameter(&"patina",fposmod(number*.61803399,1.0))
	set_instance_shader_parameter(&"signals",signals)
	set_instance_shader_parameter(&"intact",intact)
	extra_cull_margin=.24

# Braking follows a change in speed rather than the pitch of a slope.
# Stop lamps hold briefly at a halt. A short steering twitch cannot
# trigger the repeater and a held turn keeps one continuous flash clock.
func advance(dt:float,longitudinal:float,steer:float,first:bool):
	if retired: return
	var travel=absf(longitudinal)
	if first:
		speed=travel
		stopped=travel<.08
		signals.y=smoothstep(.12,.75,-longitudinal)
		set_instance_shader_parameter(&"signals",signals)
		return
	if dt<=0.: return
	var slowing=(speed-travel)/dt
	var next=signals
	if slowing>.78 and speed>.41: stop=.33
	if travel<=.08 and not stopped and speed>.065: stop=.81
	stopped=travel<=.08
	if travel>speed+.02: stop=minf(stop,.061)
	next.x=move_toward(signals.x,1. if stop>.0 else .0,dt*(15. if stop>.0 else 5.7))
	stop=maxf(.0,stop-dt)
	speed=travel
	next.y=move_toward(signals.y,smoothstep(.12,.75,-longitudinal),dt*9.)
	steering=lerpf(steering,steer,1.-exp(-12.*dt))
	var intent=-signf(steering) if absf(steering)>.112 and travel>.51 else .0
	if intent!=.0:
		if turn!=intent: clock=.0
		turn=intent
		wake=.32
	else: wake=maxf(.0,wake-dt)
	if wake<=.0: turn=.0
	clock=fposmod(clock+dt,.883) if turn!=.0 else .0
	var pulse=smoothstep(.0,.056,clock)*(1.-smoothstep(.361,.454,clock))
	next.z=pulse if turn<.0 else .0
	next.w=pulse if turn>.0 else .0
	if not next.is_equal_approx(signals):
		signals=next
		set_instance_shader_parameter(&"signals",signals)

# Lens damage has four local channels. A crack beside the left front
# socket leaves the light on the other side and the two rear lamps alone.
func wear(shell:MeshInstance3D):
	var original=Vector4.ONE
	var loss:float=shell.get_instance_shader_parameter(&"loss")
	for key in [&"loss",&"fire_seed",&"cab_axis",&"strike0",&"strike1",&"strike2",&"strike3"]:
		var value=shell.get_instance_shader_parameter(key)
		if value==null: continue
		set_instance_shader_parameter(key,value)
		if not key.begins_with("strike") or value.w<=.0: continue
		var center=Vector3(value.x,value.y,value.z)
		for i in 4:
			var point=front[i] if i<2 else rear[i-2]
			var distance=point.distance_to(center)
			original[i]=minf(original[i],smoothstep(.08,.24+.812*value.w,distance))
	intact=original*(1.-smoothstep(.87,.991,loss))
	set_instance_shader_parameter(&"intact",intact)

func retire():
	retired=true
	intact=Vector4.ZERO
	set_instance_shader_parameter(&"intact",intact)
	hide()
