extends RefCounted
# [FICTIONAL] Loose surface snow separates from the moving roof. It
# shares the presentation clock, without physics nodes or gameplay state.
const Glaze=preload("res://code/atmos/drift.gdshader")
const LIMIT=8
const CAP=144
const HOLD=92.
const DROP=13.1
const REACH=94.

class Clod:
	var start:float
	var from:Vector3
	var velocity:Vector3
	var tone:Color
	var contact:Vector3
	var resting:Vector3
	var span:float
	var hop:float
	var pivot:Quaternion
	var spin:Vector3
	var angular:float
	var tilt:Quaternion
	var yaw:float
	var size:Vector3

class Bank:
	var node:MultiMeshInstance3D
	var mesh:MultiMesh
	var pieces:Array[Clod]=[]
	var clock=-INF
	var first=INF
	var end=-INF
	var survey=false
	var refit=-INF
	var origin:Vector3

var support
var preview
var pool:Array[Bank]=[]
var cursor=0
var rng=RandomNumberGenerator.new()
static var shell:ArrayMesh

# Uneven rounded crown with a narrower bottom and a torn rim. Share
# the rings so that each smooth face shades through the old radial seams.
static func shape() -> ArrayMesh:
	if shell: return shell
	var draw=SurfaceTool.new()
	draw.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides=22
	var rings=[Vector2(.36,-.511),Vector2(.8,-.375),Vector2(.967,-.209),
			Vector2(1.,.064),Vector2(.918,.316),Vector2(.651,.481),Vector2(.293,.541)]
	var vertices=PackedVector3Array([Vector3(-.083,-.562,.064)])
	var indices=PackedInt32Array()
	for row in rings.size():
		var ring=rings[row]
		for i in sides:
			var angle=TAU*i/sides+.048*sin(row*.86)+.057*sin(i*2.286)
			var notch=1.+.124*sin(3.*angle+.37*row)+.048*cos(6.*angle)+.041*sin(9.*angle-.61*row)
			var x=ring.x*notch*cos(angle)
			var z=ring.x*notch*sin(angle)
			var y=ring.y*(1.+.113*sin(5.*angle)*ring.x)+.083*sin(6.*angle+.49*row)*ring.x
			vertices.append(Vector3(x+.148*y,y+.058*x,z-.082*y))
	# Clockwise in Godot. The upper ring winds from +X towards +Z.
	var top=vertices.size()
	vertices.append(Vector3(.051,.578,.01))
	for i in sides:
		var a=1+i
		var b=1+(i+1)%sides
		indices.append_array(PackedInt32Array([0,b,a]))
		for j in rings.size()-1:
			indices.append_array(PackedInt32Array([a+sides,a,b+sides,b+sides,a,b]))
			a+=sides
			b+=sides
		indices.append_array(PackedInt32Array([top,a,b]))
	for v in vertices:
		draw.set_uv(Vector2(v.x+.36*v.y,v.z-.26*v.y))
		draw.add_vertex(v)
	for index in indices: draw.add_index(index)
	draw.generate_normals()
	shell=draw.commit()
	return shell

func bind(parent,surface,coat:ShaderMaterial):
	# An ordinary summer field has no pool or extra material.
	if not coat: return
	support=surface
	var skin=ShaderMaterial.new()
	skin.shader=Glaze
	for uniform_name in [&"photos",&"detail"]:
		var texture=coat.get_shader_parameter(uniform_name)
		if texture: skin.set_shader_parameter(uniform_name,texture)
	for i in LIMIT:
		var b=Bank.new()
		b.mesh=MultiMesh.new()
		b.mesh.transform_format=MultiMesh.TRANSFORM_3D
		b.mesh.use_custom_data=true
		b.mesh.mesh=shape()
		b.mesh.instance_count=CAP
		b.mesh.visible_instance_count=0
		b.mesh.custom_aabb=AABB(Vector3(-36.,-12.,-36.),Vector3(72.,56.,72.))
		b.node=MultiMeshInstance3D.new()
		b.node.name="LooseSnow%d"%i
		b.node.multimesh=b.mesh
		b.node.material_override=skin
		b.node.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		b.node.hide()
		parent.add_child(b.node)
		pool.append(b)

func _reset(b:Bank):
	b.pieces.clear()
	b.mesh.visible_instance_count=0
	b.node.hide()
	b.first=INF
	b.end=-INF
	b.clock=-INF
	b.survey=false
	b.refit=-INF

func clear():
	preview=null
	for b in pool: _reset(b)
	cursor=0

func begin(pose:Transform3D,start:float,ticket:int) -> Bank:
	if pool.is_empty(): return null
	var b=pool[cursor]
	cursor=(cursor+1)%LIMIT
	_reset(b)
	b.first=start
	b.origin=pose.origin
	b.node.global_position=pose.origin
	b.survey=true
	rng.seed=438731+ticket+roundi(pose.origin.x*13.64+pose.origin.z*3.917)
	return b

static func _pose(pose:Transform3D,site,film:Image,row:int,frame:int) -> Transform3D:
	var turn=film.get_pixel(frame,row*2)
	var q=Quaternion(turn.r,turn.g,turn.b,turn.a).normalized()
	var offset=film.get_pixel(frame,row*2+1)
	var at=site[1]+q*(site[0]-site[1])+Vector3(offset.r,offset.g,offset.b)
	return pose*Transform3D(Basis(q),at)

# Follow the sampled edge for an instant. Separate groups of larger
# plates and fine grains keep some of its velocity as they slide clear.
func shed(b:Bank,pose:Transform3D,site,film:Image,row:int,key:int,packed:float,budget:int):
	if not b: return
	key=clampi(key,1,film.get_width()-2)
	var sample=_pose(pose,site,film,row,key)
	var velocity=(_pose(pose,site,film,row,key+1).origin-_pose(pose,site,film,row,key-1).origin)*25.
	var side=Vector3(site[0].x*.63,0.,site[0].z)
	if side.length_squared()<.01: side=Vector3.FORWARD
	side=(pose.basis*side).normalized()
	var emit=mini(CAP-b.pieces.size(),roundi(budget*clampf(packed*1.2,.42,1.)))
	for i in emit:
		if i>0 and i%4==0:
			key=mini(film.get_width()-2,key+1)
			sample=_pose(pose,site,film,row,key)
			velocity=(_pose(pose,site,film,row,key+1).origin-_pose(pose,site,film,row,key-1).origin)*25.
		var chunk=Clod.new()
		var heavy=i%5==0
		var scale=rng.randf_range(.083,.216) if heavy else rng.randf_range(.014,.065)
		scale*=lerpf(.698,1.,packed)
		var scatter=rng.randf_range(-1.09,1.09)
		var speed=rng.randf_range(.785,2.57) if heavy else rng.randf_range(1.71,4.27)
		var gust=side.rotated(Vector3.UP,scatter)*speed+Vector3(.33,.0,.114)
		var slide=velocity.limit_length(8.)*rng.randf_range(.37,.76)+gust
		slide.y=clampf(slide.y+rng.randf_range(-.83,1.52),-6.1,2.4)
		var offset=Vector3(rng.randf_range(-.593,.593),-.24*scale,rng.randf_range(-.431,.431))
		chunk.start=b.first+key*.02
		chunk.from=sample*offset
		chunk.pivot=sample.basis.orthonormalized().get_rotation_quaternion()
		chunk.spin=(slide.cross(Vector3.UP)+Vector3(.24,rng.randf_range(-1.6,1.6),-.27)).normalized()
		chunk.angular=rng.randf_range(2.,8.1) if heavy else rng.randf_range(6.,18.36)
		chunk.yaw=rng.randf()*TAU
		chunk.size=Vector3(scale,minf(.221,scale*rng.randf_range(.37,.954)),scale*rng.randf_range(.77,1.179))
		# A pending heap is registered by the end of this frame.
		# Save the departing velocity until it can be sampled.
		chunk.velocity=slide
		chunk.tone=Color(rng.randf(),rng.randf(),rng.randf(),packed)
		b.pieces.append(chunk)

static func _span(drop:float,vy:float) -> float:
	return maxf(.043,(vy+sqrt(vy*vy+2.*DROP*maxf(.0,drop)))/DROP)

func _fit(chip:Clod,when:float):
	var floor_field=preview if preview else support
	var at=Vector2(chip.resting.x,chip.resting.z)
	var bed=floor_field.height_at(at,when)
	var reach=clampf(chip.size.x*.85,.079,.29)
	var dx=floor_field.height_at(at+Vector2(reach,.0),when)-bed
	var dz=floor_field.height_at(at+Vector2(.0,reach),when)-bed
	var up=Vector3(-dx,maxf(reach,.69*Vector2(dx,dz).length()),-dz).normalized()
	chip.tilt=Quaternion(Vector3.UP,up)*Quaternion(Vector3.UP,chip.yaw)
	chip.resting.y=bed+chip.size.y*.29

func _survey(b:Bank):
	var floor_field=preview if preview else support
	b.survey=false
	b.pieces.sort_custom(func(a,z): return a.start<z.start)
	var i=0
	for chip in b.pieces:
		b.mesh.set_instance_custom_data(i,chip.tone)
		i+=1
		var drift=Vector3(chip.velocity.x,0.,chip.velocity.z)*.855
		var h=chip.from.y-b.origin.y
		var t=_span(h,chip.velocity.y)
		# Sample the rising rubble at the estimated contact time. A
		# horizontal correction keeps the last point on the sampled bed.
		var site=chip.from+drift*t
		for step in 2:
			var y=floor_field.height_at(Vector2(site.x,site.z),chip.start+t)+chip.size.y*.347
			site.y=y
			t=_span(chip.from.y-y,chip.velocity.y)
			if step==0: site=chip.from+drift*t
		chip.contact=site
		chip.span=t
		chip.hop=clampf((DROP*t-chip.velocity.y)*(.008+.012*chip.tone.g),.067,.264)
		chip.resting=site+drift*(chip.hop*.54)
		_fit(chip,chip.start+chip.span+chip.hop)
		b.end=maxf(b.end,chip.start+chip.span+chip.hop)

# [FICTIONAL] Repose a late edit against the changed cut. A new pile may
# still be pending. Delay the fit until the field has published its grade.
func resettle(p:Vector2,radius:float,clock:float):
	for b in pool:
		if b.pieces.is_empty() or b.survey: continue
		if p.distance_squared_to(Vector2(b.origin.x,b.origin.z))>pow(33.+radius*1.54,2.): continue
		b.refit=maxf(b.refit,clock+.75)
		b.clock=-INF

func _refresh(b:Bank,now:float):
	var final=now>=b.refit
	for chip in b.pieces:
		if chip.start+chip.span+chip.hop>now and not final: continue
		_fit(chip,maxf(now,chip.start+chip.span+chip.hop))
	if final: b.refit=-INF

static func pose(chip:Clod,now:float,origin:Vector3) -> Transform3D:
	var age=now-chip.start
	var q=chip.tilt
	var p=chip.resting
	if age<chip.span+chip.hop:
		var t=clampf(age/chip.span,.0,1.)
		var u=clampf((age-chip.span)/chip.hop,.0,1.)
		if age<chip.span:
			p=chip.from.lerp(chip.contact,t*(1.136-.136*t))
			p.y+=.5*DROP*chip.span*chip.span*t*(1.-t)
		else:
			p=chip.contact.lerp(chip.resting,u*(2.-u))
			p.y+=.5*DROP*chip.hop*chip.hop*u*(1.-u)
		var turn=Quaternion(chip.spin,minf(age,chip.span)*chip.angular)*chip.pivot
		q=turn.slerp(q,smoothstep(.96,1.91,t+u))
	return Transform3D(Basis(q).scaled_local(chip.size),p-origin)

func draw(now:float,eye:Vector3):
	for b in pool:
		if b.first==INF: continue
		if now>=b.first+HOLD:
			_reset(b)
			continue
		if b.pieces.is_empty() or eye.distance_squared_to(b.origin)>REACH*REACH or now<b.first:
			b.node.hide()
			continue
		if b.survey: _survey(b)
		var dirty=b.refit>0.
		if dirty and now!=b.clock: _refresh(b,now)
		if now!=b.clock and (b.clock<b.end or now<b.end or dirty):
			var count=0
			for chip in b.pieces:
				if now<chip.start: break
				b.mesh.set_instance_transform(count,pose(chip,now,b.origin))
				count+=1
			if count!=b.mesh.visible_instance_count: b.mesh.visible_instance_count=count
		b.clock=now
		var fade=(1.-smoothstep(.859,1.,(now-b.first)/HOLD))*(1.-smoothstep(61.,REACH,eye.distance_to(b.origin)))
		b.node.set_instance_shader_parameter(&"opacity",fade)
		b.node.visible=b.mesh.visible_instance_count>0
