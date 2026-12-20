extends MultiMeshInstance3D
# [FICTIONAL] Wheel damage is visual. Keep the actual tread and its wheel
# phase when the casing lets go. The remaining parts can settle separately
# from the hub, and a later change of grade can lower any one of them.
const Hoop=preload("res://code/column/hoop.gd")
const Ribbon=preload("res://code/column/tread.gd")
const Film=preload("res://code/column/tread.gdshader")
const N=32
const RIDGE=.91
const FINISH=4.2
var unit
var field
var poses:Array[Transform3D]=[]
var release:Array[float]=[]
var ash:Array[float]=[]
var profile:Image
var texture:ImageTexture
var remote:Array[Transform3D]=[]
var close:Array[Transform3D]=[]
var stamp=.0
var settled=false
var drift=.0
var drop=1.
var yaw:Basis
var home:Vector2
var split=-1
var wheel=-1
var hoop
var strip
var axis=PackedVector3Array()
var centerline=PackedVector3Array()
var frame_x=PackedVector3Array()
var frame_y=PackedVector3Array()
var lanes=PackedVector3Array()
var hit_side=1.
var body_from:Transform3D
var body_to:Transform3D
var start:Transform3D
var finish:Transform3D
var ready_pose=false
var variable=0.

func floor_at(p:Vector3) -> float:
	var v=yaw*p
	return field.height(home+Vector2(v.x,v.z))

func normal_at(p:Vector3) -> Vector3:
	var x=Vector3.RIGHT*.081
	var z=Vector3.BACK*.081
	return Vector3(floor_at(p-x)-floor_at(p+x),.162,floor_at(p-z)-floor_at(p+z)).normalized()

func _frame(i:int) -> Transform3D:
	var base=unit.carriage.transform
	base.origin.y+=unit.position.y
	return base*unit._hub_transform(unit.hubs[i])

func capture(ride,prior:Transform3D):
	unit=ride
	name="LooseTreads"
	yaw=unit.basis
	home=Vector2(unit.position.x,unit.position.z)
	body_from=prior
	body_to=ride.body.transform
	start=unit.carriage.transform
	start.origin.y+=unit.position.y
	drift=unit.velocity.dot(Vector2(yaw.z.x,yaw.z.z))
	var size=unit.hubs.size()
	var side=size/2
	var seed_id=unit.unit_id
	# The chosen wheel or a varied outside shoulder in the damage study.
	wheel=unit.last_tyre if unit.last_tyre>=0 else posmod(seed_id*7+3,size)
	hit_side=signf(unit.hubs[wheel].x)
	split=(wheel/side)*side+(wheel+side-1)%side
	variable=sin(2.773*seed_id+wheel*13.217)
	for i in size:
		poses.append(_frame(i))
		var q=sin(float(i)*27.813+seed_id*.78)
		release.append(.072+.048*q)
		ash.append((.731+.259*q) if i!=wheel else .618)
	_lanes()
	for j in N+1:
		var a=TAU*(j%N)/N
		axis.append(Vector3(.0,cos(a),sin(a)))
	var count=(N+1)*size
	centerline.resize(count)
	frame_x.resize(count)
	frame_y.resize(count)
	profile=Image.create(N+1,size*3+1,false,Image.FORMAT_RGBAF)
	for i in size:
		var up=poses[i].basis.orthonormalized().transposed()*start.basis.y
		profile.set_pixel(i,size*3,Color(up.y,up.z,unit.punctures[i],unit.tears[i]))
	texture=ImageTexture.create_from_image(profile)
	var surface=ShaderMaterial.new()
	surface.shader=Film
	surface.set_shader_parameter(&"movement",texture)
	for key in [&"grain",&"sediment",&"mould"]:
		surface.set_shader_parameter(key,unit.wheels.material_override.get_shader_parameter(key))
	var batch=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.use_custom_data=true
	batch.mesh=unit.band_mesh
	batch.instance_count=size
	for i in size:
		batch.set_instance_transform(i,Transform3D.IDENTITY)
		batch.set_instance_custom_data(i,Color(unit.wheel_tint(i),1. if i>=side else .0,0.))
	batch.custom_aabb=AABB(Vector3(-11.,unit.position.y-8.,-14.),Vector3(22.,18.,28.))
	multimesh=batch
	material_override=surface
	visibility_range_end=116.
	visibility_range_end_margin=9.
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	set_instance_shader_parameter(&"pickup",unit.pickup)
	position.y=-unit.position.y

# Leave room for each separate piece of rubber when trim scatters.
# Estimate the two landing areas from the same motion and shoulder.
# The ring carries more of the old travel than the flexible strip.
func _lanes():
	var along=clampf(drift,-8.,5.5)
	var f=maxf(along,.0)
	var b=minf(along,.0)
	var reach=.871+.174*b+.408*f+variable*(.762+.084*f+.044*b)
	var a=poses[wheel].origin
	var c=poses[split].origin
	lanes.append(Vector3(a.x+hit_side*(1.59+.436*variable),a.z+reach,1.31+.048*f))
	lanes.append(Vector3(c.x+hit_side*(1.023+.086*variable),c.z+.02+.129*along,1.69))
	# The free end of the split band can reach further than its middle,
	# especially with large tyres on a short wheelbase. Reserve space
	# for the tip to walk outward as it unwinds on either slope.
	if unit.mount and unit.mount.patrol:
		var size=poses[split].basis.y.length()
		lanes.append(Vector3(c.x+hit_side*1.732,c.z+.683+.132*along,1.086+size*1.36))

func clearance(p:Vector2,radius:float):
	var room=3.
	for zone in lanes:
		room=minf(room,p.distance_to(Vector2(zone.x,zone.y))-zone.z-radius*1.22)
	return room

func _restart():
	hoop=Hoop.new()
	hoop.begin(self,poses[wheel],drift,variable)
	strip=Ribbon.new()
	strip.begin(self,poses[split],drift,variable)
	stamp=0.
	settled=false
	ready_pose=true

func settle(floor_provider):
	field=floor_provider
	position.y=-unit.position.y
	drop=1.
	finish=unit.carriage.transform
	finish.origin.y+=unit.position.y
	if not ready_pose: _restart()
	else:
		hoop.settle()
		strip.settle()
	_pose()

func replay():
	_restart()
	_pose()

func advance(dt:float):
	if not ready_pose or settled or dt<=.0: return
	stamp=minf(FINISH,stamp+dt)
	hoop.advance(stamp)
	strip.advance(stamp)
	settled=hoop.rested and strip.rested and stamp>=2.33
	_pose()

func _seat():
	# Match the lower, graded carriage after the short settling motion.
	drop=smoothstep(.0,.44,stamp)
	if stamp>=.734:
		unit.carriage.transform=finish
		unit.carriage.position.y-=unit.position.y
		unit.body.transform=body_to
		return
	var q=smoothstep(.0,.53,stamp)
	var t=stamp/.734
	var sway=sin(t*TAU)*sin(PI*t)
	var frame=start.interpolate_with(finish,q)
	frame.origin.y-=unit.position.y+.045*smoothstep(.28,.43,stamp)*(1.-smoothstep(.44,.734,stamp))
	frame.basis*=Basis(Vector3.BACK,-hit_side*.046*sway)
	unit.carriage.transform=frame
	var shell=body_from.interpolate_with(body_to,smoothstep(.0,.434,stamp))
	shell.origin.y-=.046*sin(smoothstep(.0,.64,stamp)*PI)
	unit.body.transform=shell

func _write(i:int,j:int,point:Vector3,side:Vector3,rib:Vector3,heat:float,wire:float,floor_level:float):
	var k=i*(N+1)+j
	centerline[k]=point
	frame_x[k]=side
	frame_y[k]=rib
	profile.set_pixel(j,i*3,Color(point.x,point.y,point.z,floor_level))
	profile.set_pixel(j,i*3+1,Color(side.x,side.y,side.z,heat))
	profile.set_pixel(j,i*3+2,Color(rib.x,rib.y,rib.z,wire))

func _rolling(i:int,heat:float):
	var side=hoop.basis.x*unit.tyre_width
	var radius=unit.hubs[i].w
	for j in N+1:
		var rib=hoop.basis*axis[j]*radius
		var p=hoop.centre+rib*RIDGE
		_write(i,j,p,side,rib,heat,0.,floor_at(p)-.085)

func _torn(i:int,heat:float):
	var radius=unit.hubs[i].w
	var wires=smoothstep(.012,.212,stamp)
	var prior=strip.frame_at(0)
	for j in Ribbon.N+1:
		var part=strip.frame_at(j)
		if j>0:
			var joined=prior.interpolate_with(part,.5)
			var q=joined.origin+(part.basis.y+prior.basis.y)*(.0042*radius)
			_write(i,j*2-1,q,joined.basis.x*unit.tyre_width,joined.basis.y*radius,heat,wires,floor_at(q)-.019)
		_write(i,j*2,part.origin,part.basis.x*unit.tyre_width,part.basis.y*radius,heat,wires,floor_at(part.origin)-.019)
		prior=part

func _attached(i:int,heat:float):
	var frame=_frame(i)
	var corner=frame.origin
	var turn=frame.basis.orthonormalized()
	var radius=unit.hubs[i].w
	var crush=smoothstep(release[i],.64+release[i],stamp)
	var wear=unit.punctures[i]
	var full=clampf(crush+.47*wear,.0,1.)
	var band=unit.tyre_width
	var axle=turn.x
	var flap=sin(float(i)*32.412+unit.unit_id*11.7)
	var damage=clampf(.52+.46*flap+wear*.34,.1,1.)
	var wires=smoothstep(.31,1.03,stamp)*smoothstep(.39,.577,damage)
	for j in N+1:
		var u=float(j)/N
		var a=turn*axis[j]
		var t=u*TAU
		var split_edge=(1.-smoothstep(.0,.26,u))*damage*crush
		var wave=sin(3.*t+flap*9.61)+.38*sin(9.*t+flap*6.91)
		var reach=1.-crush*(.098+.139*damage+.076*wave)
		var rib=a*radius*(1.-full*.32)
		var p=corner+a*(radius*RIDGE*reach)
		p+=axle*band*(.26*wave*crush+.89*split_edge)
		p.y-=crush*(.038+.063*damage)+split_edge*.286
		var base=floor_at(p)
		var squash=(1.-smoothstep(.0,.166,p.y-base))*full
		p.y=maxf(p.y,base+maxf(.0,-.067*rib.y))
		p+=axle*(squash*band*.194)
		var side=axle*(band*(1.+squash*.26))
		side.y-=band*(.41*split_edge+.34*squash)
		_write(i,j,p,side,rib,heat,wires,base-.018)

func _pose():
	remote=[]
	close=[]
	_seat()
	unit._rollers()
	# [FICTIONAL] The dish and tread carry the last paint state into
	# the release. Rewinding the clock also rewinds the discolouration.
	unit.wheels.set_instance_shader_parameter(&"burnout",lerpf(unit.wheel_loss,1.,smoothstep(.014,.926,stamp)))
	set_instance_shader_parameter(&"release_weight",1.-smoothstep(.0,.14,stamp))
	for i in poses.size():
		var heat=lerpf(unit.wheel_loss,ash[i],smoothstep(.014,1.32+.413*release[i],stamp))
		if i==wheel: _rolling(i,heat)
		elif i==split: _torn(i,heat)
		else: _attached(i,heat)
	texture.update(profile)

# [FICTIONAL] The ray pass sees short chords around each rim. Preserve
# the hollow opening and the broken ends, and cache the resting frames.
func chords(distant:bool) -> Array[Transform3D]:
	if distant and not remote.is_empty(): return remote
	if not distant and not close.is_empty(): return close
	var stride=4 if distant else 2
	var values:Array[Transform3D]=[]
	for i in poses.size():
		for j in range(0,N,stride):
			var k=i*(N+1)+j
			var b=k+stride
			var p=centerline[k]-.119*frame_y[k]
			var q=centerline[b]-.119*frame_y[b]
			var x=(frame_x[k]+frame_x[b])*.46
			var y=(frame_y[k]+frame_y[b])*.204
			var z=(q-p)*1.074
			if absf(x.dot(y.cross(z)))<.000001: continue
			values.append(Transform3D(Basis(x,y,z),(p+q)*.5))
	if distant: remote=values
	else: close=values
	return values
