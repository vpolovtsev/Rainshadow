extends Node3D
# [FICTIONAL] Presentation rig, movement and surface response use game values.

const FOOTPRINT = preload("res://code/column/footprint.gdshader")

# Everything below this root is presentation. Never feed a visual displacement back to movement.
var carriage = Node3D.new()
var body = MeshInstance3D.new()
var outlet:MeshInstance3D
var cups:MeshInstance3D
const Vents=preload("res://code/column/vents.gd")
var mount
var lamps
var seat={}
var driver
var lookout
var wipers:MeshInstance3D
var front_glass:Vector3
var wheels = MultiMeshInstance3D.new()
var terminals=[]
var stations=[]
var belts: MultiMeshInstance3D
var band
var broken
var rack_loss
var contact = MeshInstance3D.new()
var hubs = PackedVector4Array() # x, y, z, radius
var half_width: float
var tyre_width: float
var front_station:float
var back_station:float
var imprint_width:float
var reach: float
var wheelbase: float
var perimeter = 0.0
var axle_center = 0.0
var first = true
var wrecked = false
var tyres:MultiMeshInstance3D
var wheel_loss=.0
var chips=PackedVector4Array()
var last_tyre=-1
var punctures=PackedFloat32Array()
var tears=PackedFloat32Array()
var wounds=PackedFloat32Array()
var softening=false
var salvage:ArrayMesh
var sheet:ArrayMesh
var panels:RefCounted
var casing:ArrayMesh
var band_mesh:ArrayMesh
var unit_id:int
var scatter:Node3D
var separation
var previous = Vector2.ZERO
var heading = 0.0
var velocity = Vector2.ZERO
var primary_z:Vector4
var middle_z:Vector3
var primary_mix:Projection
var middle_mix:Projection
var third_axle=-1
var fourth_axle=-1
var _direct_ground=false
var _ground_provider=0
var _cached_ground=false
# [FICTIONAL] The wheel stops at the same distance even when a sharp
# ridge pushes the entire body higher. Other supports extend to meet it.
const RISE=.415
const DROP=-.438
const BODY_LIFT=.089
# [FICTIONAL] The long run of rollers can bridge an abrupt ridge on
# its middle pair with both ends at full droop. Allow body clearance
# above their supporting plane, keeping individual travel limits fixed.
const BELT_LIFT=.789
var _last_fit=Vector2i(-1,-1)
var _last_range=-1.
var left_ride = Vector4.ZERO
var right_ride = Vector4.ZERO
var left_inset = Vector3.ZERO
var right_inset = Vector3.ZERO
var path = Vector2.ZERO
var steer = 0.0
var sway = Vector3.ZERO
var rate = Vector3.ZERO
var previous_lift = 0.0
var pickup = Vector4.ZERO
var _published = Vector4.ZERO

func _notification(what: int):
	if what == NOTIFICATION_VISIBILITY_CHANGED and not wrecked and not is_visible_in_tree():
		# The next sample is a new baseline, not a single long step. Keep the
		# existing wheel phase but shed steering and spring energy while hidden.
		if mount: mount.clear()
		first = true
		steer = 0.0
		sway = Vector3.ZERO
		rate = Vector3.ZERO
		body.transform = Transform3D.IDENTITY

# Build an arc-length lookup once per livery. External tangents join the circular ends
# to the road contacts. XY in this construction is longitudinal Z and height Y.
static func make_contour(profile):
	var s = profile.spec
	var ends = s[4]
	var ring = [Vector2(s[3][0],s[2]+.063), Vector2(s[3][-1],s[2]+.063),
		Vector2(ends[1],ends[2]), Vector2(ends[0],ends[2])]
	var radii = [s[2]+.019,s[2]+.019,ends[3]+.019,ends[3]+.019]
	var bearing = []
	for i in 4:
		var delta = ring[(i+1)%4] - ring[i]
		bearing.append(delta.angle() - acos((radii[i]-radii[(i+1)%4])/delta.length()))
	var lines = []
	var length = 0.0
	for i in 4:
		var n = Vector2.from_angle(bearing[i])
		var j = (i+1)%4
		var a = ring[i]+n*radii[i]
		var b = ring[j]+n*radii[j]
		var span = a.distance_to(b)
		var angle = fposmod(bearing[j]-bearing[i],TAU)
		lines.append([a,b,span,angle*radii[j]])
		length += span + angle*radii[j]
	var image = Image.create(1024,1,false,Image.FORMAT_RGBAF)
	for k in 1024:
		var u = length*(k+.5)/1024.0
		for i in 4:
			var section = lines[i]
			var center: Vector2
			var tangent: Vector2
			if u <= section[2]:
				center = section[0].lerp(section[1],u/section[2])
				tangent = section[0].direction_to(section[1])
			elif u <= section[2]+section[3]:
				var j = (i+1)%4
				var outward = Vector2.from_angle(bearing[i]+(u-section[2])/radii[j])
				center = ring[j] + outward*radii[j]
				tangent = Vector2(-outward.y,outward.x)
			else:
				u -= section[2]+section[3]
				continue
			image.set_pixel(k,0,Color(center.x,center.y,tangent.x,tangent.y))
			break
	profile.loop_image=image
	profile.perimeter = length
	profile.count = roundi(length/profile.get("pitch",.176))
	var mat = profile.belt
	mat.set_shader_parameter("contour",ImageTexture.create_from_image(image))
	mat.set_shader_parameter("belt",true)
	mat.set_shader_parameter("scale_pad",Vector3(s[1],length/profile.count,maxf(-s[3][0],s[3][-1])))

# [FICTIONAL] Four supports give the coarse reference plane. Store the
# interpolation weights once per profile. At a distance, projecting the
# two residuals onto all seven grades needs no extra terrain queries.
static func _weights(z:float,center:float,length:float) -> Vector4:
	var x=clampf(((z-center)/length+1.)*1.5,0.,3.)
	var i=mini(int(x),2)
	var w=Vector4.ZERO
	w[i]=1.-(x-i)
	w[i+1]=x-i
	return w

# Share one opaque-depth projector per profile. Keep it on the unsprung carriage:
# the body can roll independently, and a parked vehicle needs no updates.
static func contact_map(profile):
	var s = profile.spec
	var front: float = s[3][0]
	var rear: float = s[3][-1]
	var road=not profile.tracked
	var middle: float = s[3][1] if road and s[3].size()>2 else front
	var inner_rear:float = s[3][2] if road and s[3].size()==4 else rear
	var center = 0.0 if profile.tracked else (rear+front)*.5
	var length = maxf(-front,rear) if profile.tracked else (rear-front)*.5
	var extent = Vector3(s[0]+.94,.62,maxf(-front,rear)+1.9)
	var mat = ShaderMaterial.new()
	mat.shader = FOOTPRINT
	mat.render_priority = -1
	mat.set_shader_parameter("extent",extent)
	mat.set_shader_parameter("stance",Vector4(s[0],s[1],front,rear))
	mat.set_shader_parameter("stations",Vector4(center,length,middle,inner_rear))
	mat.set_shader_parameter("tracked",profile.tracked)
	# Reuse every wheel center. Fill any extra stations at the widest
	# unsampled interval so intermediate wheels never sit between probes.
	var z=s[3].duplicate()
	while z.size()<7:
		var best=0
		for i in z.size()-1:
			if z[i+1]-z[i]>z[best+1]-z[best]: best=i
		z.insert(best+1,(z[best]+z[best+1])*.5)
	profile.primary=Vector4(z[0],z[2],z[4],z[6])
	profile.middle=Vector3(z[1],z[3],z[5])
	profile.third=z.find(middle) if middle!=front else -1
	profile.fourth=z.find(inner_rear) if inner_rear!=rear else -1
	var w:Array[Vector4]=[]
	for at in z: w.append(_weights(at,center,length))
	var primary=Projection()
	var inner=Projection()
	for i in 4:
		primary[i]=Vector4(w[0][i],w[2][i],w[4][i],w[6][i])
		inner[i]=Vector4(w[1][i],w[3][i],w[5][i],0.)
	profile.primary_mix=primary
	profile.middle_mix=inner
	for pass_mat in ([mat,profile.belt] if profile.tracked else [mat]):
		pass_mat.set_shader_parameter("primary_z",profile.primary)
		pass_mat.set_shader_parameter("middle_z",profile.middle)
	var box = BoxMesh.new()
	# Only the projection pass expands these corners. A generic material overlay
	# (e.g. the remains tint) must not reveal an opaque box around the vehicle.
	box.size = Vector3.ONE*.01
	box.material = mat
	box.custom_aabb = AABB(-extent,extent*2.)
	return box

func _batch(node, mesh, material, count):
	var mm = MultiMesh.new()
	mm.mesh = mesh
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.instance_count = count
	node.multimesh = mm
	node.material_override = material
	carriage.add_child(node)
	return mm

func wheel_tint(index:int):
	# [FICTIONAL] A replacement ochre drum on the second axle. Share
	# its finish on both sides, including when the rubber drops away.
	if mount and mount.design.subject==141:
		return .247*(index%4)+.041+.117*fposmod(unit_id*.618,1.)
	return fposmod(index*.391+unit_id*.618,1.)

func fit(profile, id: int):
	panels=profile.panels
	salvage=profile.salvage
	sheet=profile.get("sheet")
	casing=profile.get("casing")
	band_mesh=profile.get("band_mesh")
	unit_id=id
	seat=profile.get("seat",{})
	var s = profile.spec
	half_width = s[0]
	front_station=s[3][0]
	back_station=s[3][-1]
	imprint_width=s[1]
	primary_z=profile.primary
	middle_z=profile.middle
	primary_mix=profile.primary_mix
	middle_mix=profile.middle_mix
	third_axle=profile.third
	fourth_axle=profile.fourth
	tyre_width = s[1] * (.78 if profile.tracked else 1.0)
	reach = maxf(-s[3][0],s[3][-1])
	wheelbase = s[3][-1] - s[3][0]
	if not profile.tracked:
		axle_center = (s[3][-1]+s[3][0])*.5
		reach = wheelbase*.5
	front_glass=profile.get("front_glass",Vector3.ZERO)
	body.mesh = profile.shell
	for i in profile.finishes.size():
		body.set_surface_override_material(i,profile.finishes[i])
	if salvage.has_meta(&"interior"):
		body.set_instance_shader_parameter(&"cab_axis",salvage.get_meta(&"interior").get_meta(&"focus"))
	body.set_instance_shader_parameter(&"arches",Vector4(front_station,back_station,half_width,1. if profile.tracked else 0.))
	body.set_instance_shader_parameter("patina",fposmod(id*.61803399,1.0))
	add_child(carriage)
	carriage.add_child(body)
	if profile.get("outlet"): outlet=Vents.attach(body,profile.outlet,"Exhaust")
	if profile.get("mount"):
		mount=(preload("res://code/column/traverse.gd").new() if not profile.mount.hydraulic
			else preload("res://code/column/launcher.gd").new())
		mount.bind(profile.mount,body)
		if profile.get("cups"): cups=Vents.attach(mount.upper,profile.cups,"Smoke launchers")
	for fixture in [outlet,cups]:
		if not fixture: continue
		fixture.set_instance_shader_parameter(&"patina",fposmod(id*.61803399,1.))
		fixture.set_instance_shader_parameter(&"arches",Vector4(front_station,back_station,half_width,1. if profile.tracked else 0.))
	if profile.get("lights"):
		lamps=preload("res://code/column/lamps.gd").new()
		lamps.fit(profile.lights,id)
		body.add_child(lamps)
	if profile.get("wipers"):
		wipers=MeshInstance3D.new()
		wipers.name="WiperFittings"
		wipers.mesh=profile.wipers
		wipers.material_override=profile.springs
		wipers.set_instance_shader_parameter(&"patina",fposmod(id*.61803399,1.0))
		wipers.visibility_range_end=31.
		wipers.visibility_range_end_margin=2.
		wipers.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		body.add_child(wipers)
	contact.mesh = profile.contact
	contact.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	contact.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	contact.visibility_range_end = 164.0
	carriage.add_child(contact)
	for side in [-1,1]:
		for z in s[3]:
			var y = s[2] + .063 if profile.tracked else s[2]*.948
			hubs.append(Vector4(side*half_width,y,z,s[2]))
		if profile.tracked:
			var ends = s[4]
			hubs.append(Vector4(side*half_width,ends[2],ends[0],ends[3]))
			hubs.append(Vector4(side*half_width,ends[2],ends[1],ends[3]))
	if not profile.tracked:
		chips.resize(hubs.size())
		punctures.resize(hubs.size())
		tears.resize(hubs.size())
		wounds.resize(hubs.size())
	# Road wheels, guides and drives share the grade and wheel paths.
	# Each paired end carries its own smaller mesh and shadow LODs.
	var parts=[wheels]
	var shells=[profile.wheel]
	if profile.has("ends"):
		for section in 2:
			var end=MultiMeshInstance3D.new()
			end.name=["Idlers","Drives"][section]
			parts.append(end)
			terminals.append(end)
			shells.append(profile.ends[section])
	var row=hubs.size()/2
	var ids=[[],[],[]]
	for i in hubs.size():
		var kind=maxi(0,i%row-(row-3)) if not terminals.is_empty() else 0
		if kind>0 and profile.front_drive: kind=3-kind
		ids[kind].append(i)
	stations.resize(hubs.size())
	for j in parts.size():
		var casting=j>0 and not (j==1 and profile.rubber_idler)
		var rims=_batch(parts[j],shells[j],profile.cast if casting else profile.rim,ids[j].size())
		for index in ids[j].size():
			var i=ids[j][index]
			stations[i]=[rims,index]
			rims.set_instance_custom_data(index,Color(.0,1. if hubs[i].x>0. else .0,wheel_tint(i)))
	if profile.tracked:
		perimeter = profile.perimeter
		band=preload("res://code/column/band.gd").new()
		band.bind(profile)
		belts = MultiMeshInstance3D.new()
		var count = profile.count
		var paving = _batch(belts,profile.shoe,profile.belt,count*2)
		for i in count*2:
			var offset = -half_width if i<count else half_width
			paving.set_instance_transform(i,Transform3D(Basis.IDENTITY,Vector3(offset,0,0)))
			paving.set_instance_custom_data(i,band.data(i))
		paving.custom_aabb = AABB(Vector3(-2.1,-.44,-4.0),Vector3(4.2,2.2,8.0))
		belts.set_meta(&"track_contour",true)
		belts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# [FICTIONAL] Read the marks after the hull/upper split. A turret
# strike must not stamp a stationary fitting as the gun turns away.
func wear_fittings():
	if outlet: Vents.coat(outlet,mount.parts[0] if mount else body)
	if cups: Vents.coat(cups,mount.upper)


# [FICTIONAL] A separate film on each side of the running gear. Distance,
# not frame count, controls how fast the tread loads and sheds its coating.
# Pauses, visibility changes and long jumps leave the last condition alone.
func gather(strokes:Array,climate:int,region:int):
	if strokes.is_empty() or wrecked: return
	var snow=climate==3 or region==4
	var wet=climate==2 and not snow
	pickup.z=-1. if snow else (1. if wet else 0.)
	pickup.w=1. if region==3 else 0.
	for track in strokes:
		var index=0 if track[2]<0 else 1
		var length=track[0].distance_to(track[1])
		var feed=track[4]
		var target=feed*(.93 if wet else (.78 if snow else (.43 if region==3 else .32)))
		var rate=(.19 if wet else (.125 if snow else .069)) if target>pickup[index] else .037
		pickup[index]=lerpf(pickup[index],target,1.-exp(-length*rate))
	if pickup.distance_squared_to(_published)<.000038: return
	_published=pickup
	body.set_instance_shader_parameter(&"pickup",pickup)
	if mount: mount.pickup(pickup)
	for fixture in [outlet,cups]:
		if fixture: fixture.set_instance_shader_parameter(&"pickup",pickup)
	wheels.set_instance_shader_parameter(&"pickup",pickup)
	for end in terminals: end.set_instance_shader_parameter(&"pickup",pickup)
	if belts: belts.set_instance_shader_parameter(&"pickup",pickup)

# [FICTIONAL] The same compressed shell that carries the glass and paint
# provides the suspension samples. Never leave a raised ground cache
# behind after the last wheel has come down off the street vehicle.
var _beds
func _level(terrain,p:Vector2) -> float:
	var y=terrain.tread_height(p) if _direct_ground else terrain.height(p)
	if not _beds: return y
	var raised=.0
	for sheet in _beds: raised=maxf(raised,sheet.height(p))
	return y+raised

func _sample(terrain, mid: Vector2, back: Vector2, high: bool) -> Vector4:
	var a = _level(terrain,mid-back)
	var b = _level(terrain,mid+back)
	if high:
		return Vector4(a,_level(terrain,mid-back/3.0),_level(terrain,mid+back/3.0),b)
	return Vector4(a,lerpf(a,b,1.0/3.0),lerpf(a,b,2.0/3.0),b)

# [FICTIONAL] Project each hub along its tilted suspension axis. Pitch
# and roll shift a contact sideways on steep lips. Refine only close ones.
func _support(land,frame:Transform3D,x:float,z:float,coarse:float,detail:float) -> float:
	var point=frame*Vector3(x,0.,z)
	var axis=frame.basis.y
	var y=(_level(land,Vector2(point.x,point.z))-point.y)/axis.y
	if absf(y)*(absf(axis.x)+absf(axis.z))>.002:
		# [FICTIONAL] Solve on the tilted spring axis. The first lateral
		# correction is enough on most ground. At an abrupt lip use the
		# changing height residual to bracket the supported pose.
		var last=0.
		var residual=y
		var low=DROP
		var high=RISE+(BELT_LIFT if belts else BODY_LIFT)
		if y>0.: low=0.
		else: high=0.
		y=clampf(y,low,high)
		for step in 5:
			var q=point+axis*y
			var gap=(_level(land,Vector2(q.x,q.z))-q.y)/axis.y
			if absf(gap)<.0004: break
			if gap>0.: low=y
			else: high=y
			if high-low<.0002: break
			var scale=(last-y)/(gap-residual) if absf(gap-residual)>.00005 else 1.
			var next=y+gap*clampf(scale,.32,2.7)
			if step>0 and (next<=low or next>=high): next=(low+high)*.5
			last=y
			residual=gap
			y=clampf(next,low,high)
			if absf(y-last)<.0007 or (step==0 and absf(gap)<.002): break
	return lerpf(coarse,clampf(y,DROP,RISE+(BELT_LIFT if belts else BODY_LIFT)),detail)

func _height_at(z:float,left:bool):
	var rise=left_ride if left else right_ride
	var inset=left_inset if left else right_inset
	var i=0 if z<primary_z.y else (1 if z<primary_z.z else 2)
	var mid=middle_z[i]
	if z<mid: return lerpf(rise[i],inset[i],clampf((z-primary_z[i])/(mid-primary_z[i]),0.,1.))
	return lerpf(inset[i],rise[i+1],clampf((z-mid)/(primary_z[i+1]-mid),0.,1.))

func front_contact(side:int):
	return carriage.global_transform*Vector3(side*half_width,_height_at(front_station,side<0),front_station)

func rear_contact(side:int):
	return carriage.global_transform*Vector3(side*half_width,_height_at(back_station,side<0),back_station)

func _ground(terrain, center: Vector2, right: Vector2, back: Vector2, distance: float):
	var provider=terrain.get_instance_id()
	if _ground_provider!=provider:
		_ground_provider=provider
		_direct_ground=terrain.has_method(&"tread_height")
		_cached_ground=terrain.has_method(&"support_revision")
	var high = distance<118.0 and hubs.size()>4
	center += back*axle_center
	var l = _sample(terrain,center-right*half_width,back*reach,high)
	var r = _sample(terrain,center+right*half_width,back*reach,high)
	var total = (l+r)*.5
	var y = total.dot(Vector4.ONE)*.25
	var dx = (r-l).dot(Vector4.ONE)*.125
	var dz = total.dot(Vector4(-.45,-.15,.15,.45))
	# Build a fresh rigid pose. Reassigning Euler angles after an
	# interpolated bounce would carry the rounded scale into the next cut.
	var grade=Basis.from_euler(Vector3(-atan(dz/reach),0.0,atan(dx/half_width)))
	carriage.transform=Transform3D(grade,Vector3(0.,y-position.y-dz*axle_center/reach,0.))
	var gradient = Vector4(-dz,-dz/3.0,dz/3.0,dz)
	var coarse_l=(l-gradient-Vector4.ONE*(y-dx)).clampf(-.26,.26)
	var coarse_r=(r-gradient-Vector4.ONE*(y+dx)).clampf(-.26,.26)
	left_ride=primary_mix*coarse_l
	right_ride=primary_mix*coarse_r
	var a=middle_mix*coarse_l
	var b=middle_mix*coarse_r
	left_inset=Vector3(a.x,a.y,a.z)
	right_inset=Vector3(b.x,b.y,b.z)
	if distance>=61.: return
	# On a crest or across a deep lip hold the full grade longer. Flat
	# surfaces converge to the four supports sooner, without a hard step.
	var steep=smoothstep(.005,.044,maxf(maxf(dx*dx,dz*dz),maxf(coarse_l.length_squared(),coarse_r.length_squared())))
	var detail=1.-smoothstep(14.+24.*steep,25.+36.*steep,distance)
	if detail<=0.: return
	# Keep the outer contacts of every model. On wheeled vehicles only
	# the close-up shadow needs the heights in the gaps between axles.
	var gap=detail if belts else 1.-smoothstep(12.,21.,distance)
	var frame=transform*carriage.transform
	for j in 4:
		var weight=detail if j==0 or j==3 or j*2==third_axle or j*2==fourth_axle else gap
		if weight<=0.: continue
		var z=primary_z[j]
		left_ride[j]=_support(terrain,frame,-half_width,z,left_ride[j],weight)
		right_ride[j]=_support(terrain,frame,half_width,z,right_ride[j],weight)
	for j in 3:
		var weight=detail if j*2+1==third_axle or j*2+1==fourth_axle else gap
		if weight<=0.: continue
		var z=middle_z[j]
		left_inset[j]=_support(terrain,frame,-half_width,z,left_inset[j],weight)
		right_inset[j]=_support(terrain,frame,half_width,z,right_inset[j],weight)
	_clear_crest()

func _clear_crest():
	var high=maxf(left_ride[left_ride.max_axis_index()],right_ride[right_ride.max_axis_index()])
	high=maxf(high,maxf(left_inset[left_inset.max_axis_index()],right_inset[right_inset.max_axis_index()]))
	if high<=RISE: return
	var lift=minf(high-RISE,BELT_LIFT if belts else BODY_LIFT)
	# Translate along the same axis used by _support before subtracting
	# the extra lift from the suspension. A vertical-only offset shifts
	# every contact sideways on cross slopes.
	carriage.position+=carriage.basis.y*lift
	left_ride=(left_ride-Vector4.ONE*lift).clampf(DROP,RISE)
	right_ride=(right_ride-Vector4.ONE*lift).clampf(DROP,RISE)
	left_inset=(left_inset-Vector3.ONE*lift).clampf(DROP,RISE)
	right_inset=(right_inset-Vector3.ONE*lift).clampf(DROP,RISE)

func _suspend(dt, vel: Vector2, right: Vector2, back: Vector2, turn: float):
	# Driven by acceleration and changes of grade. No idle or rotating wave oscillator.
	var change = (vel-velocity)/dt
	var weight = .0033 if belts else .0063
	var fore = clampf(-change.dot(back)*weight,-.052,.052)
	var lateral = clampf(change.dot(right)*weight,-.061,.061)
	# Measure only the sudden change of road height. Travelling steadily up a slope
	# should not load the springs, and crossing a crest must read the same at any FPS.
	var motion = Vector2(position.x,position.z)-previous
	var normal = carriage.basis.y
	var uphill = -(motion.dot(right)*normal.x+motion.dot(back)*normal.z)/normal.y
	var vertical_speed = (position.y+carriage.position.y-previous_lift-uphill)/dt
	var bounce = clampf(-vertical_speed*(.058 if belts else .113),-.087,.087)
	var target = Vector3(fore,bounce,lateral)
	var omega = 10.5 if belts else 8.3
	var stiffness = omega*omega
	var damping = omega*1.43
	# Backward Euler keeps the spring stable when playing at 4x.
	rate = (rate + (target-sway)*stiffness*dt)/(1.0+damping*dt+stiffness*dt*dt)
	sway += rate*dt
	body.rotation = Vector3(sway.x,0.0,sway.z)
	body.position.y = sway.y
	if not belts:
		var bend = atan2(turn*wheelbase,dt*maxf(1.8,absf(vel.dot(back))))
		steer = lerpf(steer,clampf(bend,-.514,.514),1.0-exp(-12.0*dt))

# [FICTIONAL] A nick stays in the rotating rubber. Deflection grows
# toward the road and the opposite wheels keep their own pressures.
# This state is cosmetic and belongs solely to the presentation rig.
func _sidewall(i:int):
	var left=hubs[i].x<.0
	wheels.multimesh.set_instance_custom_data(i,Color(tears[i],.0 if left else 1.,wheel_tint(i),1.-punctures[i]))
	wheels.multimesh.set_instance_transform(i,_hub_transform(hubs[i]))

# [FICTIONAL] A separate mark on the dish. Store in wheel space, so
# it turns with the rim and survives the switch to the stripped mesh.
func chip_wheel(i:int,p:Vector3,size:float):
	if belts or wrecked or i<0 or i>=chips.size() or not p.is_finite(): return
	chips[i]=Vector4(p.x,p.y,p.z,size)
	# Pneumatic wheels get their grade from the CPU transform. Reuse the
	# two belt-only suspension uniforms for the last pair on an eight-wheeler.
	var slot="chip%d"%i if i<6 else ("left_ride" if i==6 else "right_ride")
	wheels.set_instance_shader_parameter(slot,chips[i])

func scuff_tyre(i:int,phase:float,depth:float):
	if belts or wrecked or i<0 or i>=hubs.size() or depth<=.0: return
	last_tyre=i
	tears[i]=fposmod(phase,1.)
	wounds[i]=minf(1.,wounds[i]+depth)
	punctures[i]=lerpf(punctures[i],wounds[i],.29)
	_sidewall(i)
	softening=true

func _compress(dt:float):
	if not softening or dt<=.0: return
	softening=false
	for i in punctures.size():
		var difference=wounds[i]-punctures[i]
		if difference<=.0: continue
		punctures[i]=wounds[i]-difference*exp(-dt*7.8) if difference>.003 else wounds[i]
		_sidewall(i)
		softening=softening or wounds[i]>punctures[i]

func _hub_transform(hub: Vector4) -> Transform3D:
	var left = hub.x<0
	var offset=_height_at(hub.z,left)
	if belts:
		offset *= 1.0-smoothstep(.42,1.05,hub.y)
	var rotation_angle = (path.x if left else -path.y)/hub.w
	if not belts: rotation_angle+=fposmod(hub.z*3.94+hub.x*1.43+unit_id*.817,TAU)
	var swivel = steer if not belts and hub.z==hubs[0].z else 0.0
	if fourth_axle>=0 and hub.z<=hubs[1].z:
		# [FICTIONAL] The inner front pair traces a smaller steering
		# angle about the same turn centre between the two rear axles.
		var centre=(hubs[2].z+hubs[3].z)*.5
		var turn=tan(steer)
		swivel=atan2(turn*(centre-hub.z),centre-front_station+turn*hub.x)
	var orientation = Basis(Vector3.UP,swivel+(PI if left else 0.0))*Basis(Vector3.RIGHT,rotation_angle)
	var shape = orientation.scaled_local(Vector3(tyre_width,hub.w,hub.w))
	if wrecked and not belts:
		shape=shape.scaled_local(Vector3(.83,.72,.72))
		var t=tyres.drop if tyres else 1.
		offset-=.06*t
		if t<1. and last_tyre>=0: offset-=hub.w*.227*punctures[hubs.find(hub)]*(1.-t)
	elif not belts and last_tyre>=0:
		offset-=hub.w*.227*punctures[hubs.find(hub)]
	return Transform3D(shape,Vector3(hub.x,hub.y+offset,hub.z))

# [FICTIONAL] All old material slots stay live, including stripped slots
# if the loading callback arrives during the final scatter animation.
func fit_skin(mesh:ArrayMesh):
	if (wrecked and sheet) or body.mesh==mesh: return
	var rest=body.mesh
	if _swap_shell(mesh):
		body.set_meta(&"rest_mesh",rest)
		if mount: mount.pressure(mesh)

func _swap_shell(mesh:ArrayMesh) -> bool:
	var source=body.mesh
	if mesh.get_surface_count()!=source.get_surface_count():
		push_error("Mismatched close panels ",mesh.resource_path)
		return false
	var active=[]
	for j in source.get_surface_count(): active.append(body.get_surface_override_material(j))
	body.mesh=mesh
	for j in active.size(): body.set_surface_override_material(j,active[j])
	return true

func empty_seat():
	if driver:
		driver.vacate(self)
		driver=null

# Freeze the same CPU pose used by live vehicles, including steering and
# the ground grade. Do not read transforms back from the renderer.
func retire(prior=null):
	if wrecked: return
	if not belts:
		tyres=preload("res://code/column/tyres.gd").new()
		add_child(tyres)
		tyres.capture(self,body.transform if prior==null else prior)
	wrecked=true
	empty_seat()
	if lookout:
		lookout.leave()
		lookout=null
	if wipers: wipers.hide()
	if lamps: lamps.retire()
	if outlet: outlet.hide()
	if cups: cups.hide()
	# A wheeled shell is about to pass all surfaces to separate parts.
	# Keep only the light original under the stripped slots. Tracked bodies
	# keep their moving sheet because it remains visible after retirement.
	if sheet and body.has_meta(&"rest_mesh"):
		if _swap_shell(body.get_meta(&"rest_mesh")):
			body.remove_meta(&"rest_mesh")
			if mount: mount.release_skin()
	if not belts:
		wheels.multimesh.mesh=casing
		wheels.set_instance_shader_parameter(&"stripped",true)
		for i in hubs.size():
			if punctures[i]>.0:
				wheels.multimesh.set_instance_custom_data(i,Color(.0,1. if hubs[i].x>0. else .0,wheel_tint(i)))
		_rollers()
	scatter=preload("res://code/column/wreckage.gd").new()
	add_child(scatter)
	if mount and belts:
		broken=preload("res://code/column/broken.gd").new()
		scatter.add_child(broken)
		broken.capture(self)
	scatter.open(self,salvage,unit_id,prior)
	if mount and belts:
		separation=preload("res://code/column/separation.gd").new()
		separation.capture(self,mount.design.subject,prior)
	if mount:
		if mount.design.hydraulic:
			rack_loss=preload("res://code/column/rack_loss.gd").new()
		elif mount.patrol:
			rack_loss=preload("res://code/column/roof_loss.gd").new()
		if rack_loss: rack_loss.capture(self)
		mount.clear()
		mount.sync_materials()

func fall(delta:float):
	if scatter and not scatter.finished: scatter.advance(delta)
	if separation and not separation.finished: separation.advance(delta)
	if broken and broken.running: broken.advance(delta)
	if tyres and not tyres.settled: tyres.advance(delta)
	if rack_loss: rack_loss.advance(delta)

func replay(terrain):
	if scatter: scatter.replay(terrain)
	if separation: separation.reset(separation.mode)
	if broken: broken.reset(broken.mode)
	if tyres: tyres.replay()
	if rack_loss: rack_loss.reset()

# [FICTIONAL] A wreck has no moving suspension. Fit its carriage to the
# current wheel contacts without advancing travel or accumulating a lean.
# Crushed tyre height is measured from the same pose as the rendered rim.
func rest_on(terrain):
	if not wrecked: return
	var center=Vector2(position.x,position.z)
	var right=Vector2(cos(rotation.y),-sin(rotation.y))
	position.y=terrain.height(center)
	_ground(terrain,center,right,Vector2(-right.y,right.x),0.)
	var drop=.036
	if not belts:
		var hub=hubs[0]
		drop=maxf(.018,hub.y-.06-hub.w*.72*.822+.022)
	carriage.position.y-=drop
	_apply_grade(contact)
	if belts: _apply_grade(belts)
	_rollers()
	if scatter: scatter.settle(terrain)
	if separation: separation.settle(terrain)
	if broken: broken.settle(terrain)
	if tyres: tyres.settle(terrain)
	if rack_loss:
		rack_loss.up=(basis*tyres.finish.basis*tyres.body_to.basis).transposed()*Vector3.UP

func track_shadows(distance_sq:float):
	# Hold the last choice within the boundary band.
	var casting=belts.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not casting and distance_sq<33.*33.:
		belts.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	elif casting and distance_sq>43.*43.:
		belts.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _apply_grade(node: GeometryInstance3D):
	if band and node==belts: band.sections.clear()
	node.set_instance_shader_parameter("left_ride",left_ride)
	node.set_instance_shader_parameter("right_ride",right_ride)
	node.set_instance_shader_parameter("left_inset",left_inset)
	node.set_instance_shader_parameter("right_inset",right_inset)

func _rollers():
	for i in hubs.size():
		var slot=stations[i]
		slot[0].set_instance_transform(slot[1],_hub_transform(hubs[i]))
	if belts:
		band.phase=(path/perimeter).posmod(1.0)
		belts.set_instance_shader_parameter("scroll",band.phase)
	else:
		wheels.set_instance_shader_parameter("axle_up",basis*carriage.basis.y)

func place(e, terrain, dt: float, distance: float):
	if band: track_shadows(distance*distance)
	if dt<=0.0 and not first:
		return
	if softening: _compress(dt)
	var center = Vector2(position.x,position.z)
	var yaw = rotation.y
	var right = Vector2(cos(yaw),-sin(yaw))
	var back = Vector2(-right.y,right.x)
	var old_l = left_ride
	var old_r = right_ride
	var old_mid_l = left_inset
	var old_mid_r = right_inset
	var old_steer = steer
	# Keep integrating the suspended body even when the underlying grade
	# is unchanged. Wheel contact must refresh for a local mark, new cut,
	# moving pile, change of view detail or return to the field.
	var reuse=false
	var revision=Vector2i(-1,-1)
	var span=clampf(distance,12.,61.) if distance<118. else 118.
	var carrying=_beds!=null
	_beds=e.get("beds")
	if _cached_ground and not carrying and not _beds and center==previous and yaw==heading and terrain.get_instance_id()==_ground_provider:
		revision=terrain.support_revision(center)
		reuse=not first and revision.x>=0 and revision==_last_fit and _last_range==span
	if not reuse: _ground(terrain,center,right,back,distance)
	_last_fit=revision
	_last_range=span
	if not first:
		var turn = angle_difference(heading,yaw)
		var advance = -(center-previous).dot(back.rotated(turn*.5))
		path += Vector2(advance-turn*half_width,advance+turn*half_width)
		_suspend(dt,e.vel,right,back,turn)
	if lamps: lamps.advance(dt,-e.vel.dot(back),steer,first)
	var contour_changed = old_l!=left_ride or old_r!=right_ride or old_mid_l!=left_inset or old_mid_r!=right_inset
	if first or contour_changed:
		_apply_grade(contact)
		if belts:
			_apply_grade(belts)
	if first or center!=previous or yaw!=heading or old_steer!=steer or contour_changed:
		_rollers()
	previous = center
	heading = yaw
	previous_lift = position.y+carriage.position.y
	velocity = e.vel
	first = false
