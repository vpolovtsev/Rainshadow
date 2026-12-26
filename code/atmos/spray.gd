extends MultiMeshInstance3D
# [FICTIONAL] Small drops and loose clods thrown off a moving contact.
# Each stamp carries a group of different trajectories, in a fixed ring.
# No individual particle nodes or per-frame CPU integration.
const Surface=preload("res://code/atmos/spray.gdshader")
const LIMIT=192
const COUNT=15
const SEEDS=[Vector3.UP,Vector3.RIGHT,Vector3.FORWARD,Vector3.LEFT,Vector3.BACK,Vector3.DOWN]
const TRI=[0,1,2,0,2,3,0,3,4,0,4,1,5,2,1,5,3,2,5,4,3,5,1,4]
static var template:ArrayMesh
var cursor=0
var expires=0.
var serial=0
var rng=RandomNumberGenerator.new()

static func group():
	if template: return template
	var random=RandomNumberGenerator.new()
	random.seed=814261
	var draw=SurfaceTool.new()
	draw.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in COUNT:
		var seed=Color(random.randf(),random.randf(),random.randf(),random.randf())
		var uv=Vector2(random.randf(),random.randf())
		for point in SEEDS:
			draw.set_color(seed)
			draw.set_uv(uv)
			draw.set_normal(point)
			draw.add_vertex(point)
		for id in TRI: draw.add_index(i*6+id)
	template=draw.commit()
	return template

func _init():
	rng.seed=7718
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	multimesh=MultiMesh.new()
	multimesh.transform_format=MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data=true
	multimesh.mesh=group()
	multimesh.instance_count=LIMIT
	multimesh.visible_instance_count=0
	# One world-space batch. The individual motions leave the unit box.
	multimesh.custom_aabb=AABB(Vector3(-760.,-65.,-760.),Vector3(1520.,210.,1520.))
	var material=ShaderMaterial.new()
	material.shader=Surface
	material_override=material

func retire(now:float):
	if multimesh.visible_instance_count>0 and now>expires:
		cursor=0
		multimesh.visible_instance_count=0

func cast_soil(field,stroke,state:Dictionary,velocity:Vector2,weather:int,now:float):
	var speed=velocity.length()
	if speed<.78: return
	var soil:float=stroke[4]
	var frost=weather==3 or field._region==4
	if not frost and weather!=2 and soil<.2: return
	var kind=3 if frost else ((2 if soil<.43 else 1) if weather==2 else 0)
	var p:Vector2=stroke[1]
	var slot:int=stroke[2]*4
	var step=.35 if kind else .61
	if state.has(slot) and p.distance_squared_to(state[slot])<step*step: return
	state[slot]=p
	var forward=velocity/speed
	var across=Vector2(-forward.y,forward.x)*stroke[2]
	if state.has("side") and across.dot(state.side)*stroke[2]<0.: across=-across
	var power=smoothstep(.67,8.,speed)
	var footprint=p+across*.075
	var grade=field.tread_height(footprint)
	var out=field.tread_height(footprint+(across*.44-forward*.39)*(.35+power))-grade
	var basis=Basis(Vector3(across.x,0.,across.y),Vector3.UP,Vector3(-forward.x,0.,-forward.y))
	var origin=Vector3(footprint.x,grade+.044,footprint.y)
	var size=(.26+.74*power)*(.67+.33*soil)
	var shape=Color(now,size,kind+rng.randf()*.99,clampf(out,-.29,.29))
	_emit(basis,origin,shape,now)

# [FICTIONAL] The thrown fan starts beside the wheel on the water surface.
# The lateral side of the carriage stays the same in reverse.
func cast_wave(point:Vector3,side:Vector3,velocity:Vector2,depth:float,now:float):
	var speed=velocity.length()
	if speed<.4: return
	var back=Vector3(-velocity.x,0.,-velocity.y)/speed
	var across=Vector3(-back.z,0.,back.x)
	if across.dot(side)<0.: across=-across
	var power=(.35+.65*smoothstep(.4,6.,speed))*(.69+.31*smoothstep(.01,.25,depth))
	var origin=point+across*.069+Vector3.UP*.022
	var shape=Color(now,power,2.+rng.randf()*.98,.0)
	_emit(Basis(across,Vector3.UP,back),origin,shape,now)

# [FICTIONAL] A low spray off the verge under a launch. Use the same
# material and small fixed particle pool as the tyres. Suppress loose
# dirt on the hard road and shift the spray to sleet or water when wet.
func backwash(field,tail:Vector3,bearing:Vector3,weather:int,now:float):
	var back=-Vector2(bearing.x,bearing.z).normalized()
	var across=Vector2(-back.y,back.x)
	var frost=weather==3 or field._region==4
	for j in [-1.,1.]:
		var side=across*j
		for i in 4:
			var p=Vector2(tail.x,tail.z)+back*rng.randf_range(2.1,5.1)+side*(.72+i*.73)
			var surface=field.road(p)
			var kind=3 if frost else ((2 if surface>.61 else 1) if weather==2 else 0)
			if surface>.675 and kind==0: continue
			var y=field.height(p)
			var grade=field.height(p+side*1.84+back*1.36)-y
			var shape=Color(now+.037+.021*i,.67+rng.randf()*.32,4.+kind+rng.randf()*.99,clampf(grade,-.49,.49))
			var basis=Basis(Vector3(side.x,.0,side.y),Vector3.UP,Vector3(back.x,.0,back.y))
			_emit(basis,Vector3(p.x,y+.033,p.y),shape,now+.108)

# A short fan around a displayed ground contact. The advancing wave
# supplies the direction. Keep the same draw and material as tread spray.
func shards(field,p:Vector2,dir:Vector2,type:int,start:float,force:float):
	if type==0 and field.soft_ground(p)<.16: return
	var floor_y=field.height(p)
	if type==2: floor_y+=field.rain.depth_at(p)
	var angle=dir.angle()-.71
	var x=Vector3(cos(angle),.0,sin(angle))
	var z=x.cross(Vector3.UP)
	var grade=field.height(p+dir*2.17*force)-floor_y
	var shape=Color(start,force,4.+type+rng.randf()*.98,clampf(grade,-.571,.571))
	_emit(Basis(x,Vector3.UP,z),Vector3(p.x,floor_y+.02,p.y),shape,start)


func _emit(basis:Basis,origin:Vector3,shape:Color,now:float):
	multimesh.set_instance_transform(cursor,Transform3D(basis,origin))
	multimesh.set_instance_custom_data(cursor,shape)
	multimesh.visible_instance_count=mini(LIMIT,maxi(multimesh.visible_instance_count,cursor+1))
	cursor=(cursor+1)%LIMIT
	serial+=1
	expires=maxf(expires,now+.91)

# [FICTIONAL] A few grains or drops from the outer heel. The sign of the
# size distinguishes the short step arc from the original wheel throws.
static func outer_heel(mark) -> Vector2:
	return mark.center+(mark.across*mark.side*.049+mark.along*.069)*mark.scale

static func step_parameters(field,mark,point:Vector2) -> Vector4:
	var pool=field.rain.depth_at(point) if field.rain else .0
	if pool>.014:
		return Vector4(field.height(point)+pool+.017,2.,maxf(mark.load_factor,.8),.0)
	if mark.load_factor<.16: return Vector4.ZERO
	var across=mark.across*mark.side
	var back=mark.along
	var h=field.tread_height(point)
	var height_m=h+.018
	var delta=field.tread_height(point+across*.156+back*.117)-h
	var kind=3 if mark.finish==2. else (1 if mark.finish==1. else 0)
	return Vector4(height_m,kind,mark.load_factor,clampf(delta,-.11,.11))

# [FICTIONAL] A shoulder lands across a patch of soil. Use short
# granular arcs across that patch without stamping a shoe print.
func cast_contact(field,at:Vector2,power:float,radius:float,weather:int,now:float):
	var wet=field.rain.depth_at(at) if field.rain else .0
	var soil=field.soft_ground(at)
	var snow=weather==3 or field._region==4
	if wet<=.014 and soil<.146 and not snow: return
	var kind=2 if wet>.014 else (3 if snow else (1 if weather==2 else 0))
	var amount=clampf(power*(1. if kind in [2,3] else soil),.12,1.)
	var heading=rng.randf_range(.0,TAU)
	var count=1+(2 if radius>.1 else 0)+int(amount>.72)
	for i in count:
		var d=Vector2.from_angle(heading+TAU*i/float(count))
		var p=at+d*radius
		var grade=field.height(p)
		var rim=field.height(p+d*.208)
		var pos=Vector3(p.x,grade+wet+.013,p.y)
		var across=Vector3(d.x,0.,d.y)
		var basis=Basis(across,Vector3.UP,across.cross(Vector3.UP))
		var params=Color(now,-amount,kind+rng.randf()*.98,clampf(rim-grade,-.13,.13))
		_emit(basis,pos,params,now)


func cast_step(field,mark,now:float):
	var point=outer_heel(mark)
	var cue=step_parameters(field,mark,point)
	if cue.z==.0: return
	var across=mark.across*mark.side
	var back=mark.along
	var origin=Vector3(point.x,cue.x,point.y)
	var basis=Basis(Vector3(across.x,0.,across.y),Vector3.UP,Vector3(back.x,0.,back.y))
	var params=Color(now,-cue.z,cue.y+rng.randf()*.98,cue.w)
	_emit(basis,origin,params,now)
