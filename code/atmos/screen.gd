extends RefCounted
# [FICTIONAL] The match owns the charges. This projection owns only
# props, motion, light and the visible part of each bank. No GPU readback.
const Flow=preload("res://code/atmos/plume.gd")
const Cloud=preload("res://code/atmos/screen_bank.gdshader")
const Shade=preload("res://code/atmos/screen_shadow.gdshader")
# Art-space sockets on the four posed upper meshes.
const Fittings=preload("res://code/column/vents.gd")
var proxy=BoxMesh.new()
var tin:Mesh
var emitter:Node3D
var clouds:ShaderMaterial
var shadow:ShaderMaterial
var playing={}
var pool=[]
const Trails=preload("res://code/atmos/streamers.gd")
var streamers=Trails.new()
var pack=preload("res://code/atmos/screen_pack.gd").new()
var details=0
var draw_stamp=0


# A single draw for the painted shell, rolled lips, metal collars and cap.
static func _body():
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var coat=Color("464a35").srgb_to_linear()
	var ring=Color("353b35").srgb_to_linear()
	var brass=Color("957344").srgb_to_linear()
	var edge=Color("7a8066").srgb_to_linear()
	var label=Color("c2b392").srgb_to_linear()
	var profile=[[-.087,.0,ring],[-.087,.047,ring],[-.083,.052,edge],[-.078,.052,coat],
		[-.076,.049,coat],[-.033,.049,coat],[-.032,.049,label],[-.024,.049,label],
		[-.023,.049,coat],[.034,.049,coat],[.037,.049,label],[.047,.049,label],
		[.05,.049,coat],[.061,.049,coat],[.062,.052,ring],[.067,.052,edge],
		[.07,.048,ring],[.07,.026,ring],[.074,.022,brass],[.092,.022,brass],
		[.094,.017,ring],[.098,.017,ring],[.098,.0,ring]]
	for j in range(1,profile.size()):
		var row=profile[j]
		var prev=profile[j-1]
		var indices=[[0,0],[1,0],[0,1],[0,1],[1,0],[1,1]]
		if row[1]==.0: indices.resize(3)
		elif prev[1]==.0: indices=indices.slice(3)
		for i in 20:
			for pair in indices:
				var v=row if pair[0] else prev
				var a=TAU*(i+pair[1])/20.
				var radial=Vector3(cos(a),.0,sin(a))
				var normal=(radial*(row[0]-prev[0])+Vector3.UP*(prev[1]-row[1])).normalized()
				st.set_normal(normal)
				st.set_color(v[2])
				st.add_vertex(radial*v[1]+Vector3.UP*v[0])
	var mat=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.metallic=.35
	mat.roughness=.56
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	st.set_material(mat)
	return st.commit()


func bind(parent):
	emitter=parent
	if not Flow.open(): return
	tin=_body()
	streamers.bind(parent)
	clouds=ShaderMaterial.new()
	shadow=ShaderMaterial.new()
	clouds.shader=Cloud
	shadow.shader=Shade
	clouds.render_priority=2
	shadow.render_priority=-3
	for material in [clouds,shadow]: material.set_shader_parameter(&"turbulence",Flow.breeze)
	pool.append(_create())


func _box(material,name_text:String,bounds:AABB):
	var node=MeshInstance3D.new()
	node.name=name_text
	node.mesh=proxy
	node.material_override=material
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	node.custom_aabb=bounds
	node.hide()
	emitter.add_child(node)
	return node


func _create():
	var charge=MeshInstance3D.new()
	charge.name="Canister"
	charge.mesh=tin
	charge.hide()
	charge.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	emitter.add_child(charge)
	var cover=_box(clouds,"SmokeBank",AABB(Vector3(-27.,-12.,-26.),Vector3(57.,43.,53.)))
	var cast=_box(shadow,"SmokeShade",AABB(Vector3(-281.,-24.,-281.),Vector3(562.,55.,562.)))
	return {charge=charge,cloud=cover,cast=cast}


func _obtain(item):
	var prop=pool.pop_back() if not pool.is_empty() else _create()
	prop.from=Vector3.INF
	prop.released=false
	prop.stream=[]
	prop.contact=false
	prop.next=.0
	prop.item=item
	playing[item.key]=prop
	return prop


func _retire(key):
	var prop=playing[key]
	playing.erase(key)
	prop.item=null
	prop.charge.hide()
	prop.cloud.hide()
	prop.cast.hide()
	pool.append(prop)


func clear():
	pack.clear()
	streamers.clear()
	for key in playing.keys(): _retire(key)
	details=0


func _socket(item,roots,terrain):
	var actor=roots.get(item.who)
	if is_instance_valid(actor) and actor.is_visible_in_tree():
		if item.armor and actor.mount:
			var side=item.side if item.side else (1. if item.seed%2==0 else -1.)
			# [FICTIONAL] Sample the actual ring at the end of a cup.
			# The central charge always uses a lane the outer pair skipped.
			var lane=2+int(item.seed%2) if not item.side else (0 if item.side<0. else 5)
			var socket=Fittings.release(actor.mount.design.subject,side,lane)
			return actor.mount.upper.to_global(socket)
		elif not item.armor and actor.tosser and is_instance_valid(actor.tosser):
			var person=actor.tosser
			if person in actor.members and person.is_visible_in_tree():
				var palm=person.rig.get_bone_global_pose(person.bones[11])
				return person.rig.global_transform*(palm*Vector3(.0,-.076,-.016))
		return actor.global_position+Vector3.UP*(1.93 if item.armor else 1.46)
	var p=item.from
	return Vector3(p.x,terrain.height(p)+(1.93 if item.armor else 1.46),p.y)


func _ballistic(prop,roots,weather,audio,terrain,eye:Vector3):
	var item=prop.item
	var node=prop.charge
	var age=item.age
	var pos=item.pos
	var floor_at=terrain.height(pos)
	var end=Vector3(pos.x,floor_at+.058,pos.y)
	var near=eye.distance_squared_to(end)<132.*132.
	var t=age+item.travel
	if item.launch and not prop.released:
		if t<.0 or not prop.from.is_finite(): prop.from=_socket(item,roots,terrain)
		if t>=.0:
			prop.released=true
			if item.armor and t<item.travel and near and weather.quality:
				prop.stream=Trails.sample(prop,end,terrain)
			if item.armor and t<.24:
				audio._impact("projector",39,"smoke_cast",prop.from,23.,-7.72)
				if near and weather.quality:
					var dir=prop.from.direction_to(end)
					weather.billows._cloud(0,prop.from,weather.now,1.091,1.25,.76,dir*1.52+Vector3.UP*.81)
					weather.billows.plumes.back().color=4.42
	if t<.0:
		node.visible=near and item.launch and not item.armor and t>-.256
		if node.visible:
			node.global_position=prop.from
			node.rotation=Vector3(.133,.0,t*2.1)
		return
	if not item.launch and age<.0: return
	if near and weather.quality and prop.stream and t<item.travel+1.62:
		streamers.advance(prop,t)
	node.visible=near
	if age<.0:
		var u=clampf(t/item.travel,.0,1.)
		var now=Trails.point(prop.from,end,u,item.armor)
		now.y=maxf(now.y,terrain.height(Vector2(now.x,now.z))+.073)
		node.global_position=now
		node.rotation=Vector3(t*16.3,item.seed%133+t*5.37,t*3.72)
		return
	if not prop.contact:
		prop.contact=true
		if age<.21 and item.launch:
			if near and weather.quality: weather.soil.touch(pos,item.face,weather.now,item.armor)
			audio._impact("canister",72,"smoke_tumble",end,14.,-6.54)
			if item.slot==0: audio._impact("vent",211,"smoke_fizz",end,18.,-16.9)
	if not near: return
	var recoil=(1.-smoothstep(.0,.49,age))
	var side=Vector3(item.face.y,.0,-item.face.x)
	node.global_position=end+Vector3.UP*absf(sin(age*19.6))*.125*recoil+side*sin(age*11.3)*.104*recoil
	node.rotation=Vector3(.5*PI+.29*recoil,item.seed%18+3.6*recoil,.0)
	weather.motors.valve(prop,weather.now)


func _draw_bank(prop,terrain,eye:Vector3,quality:int):
	prop.coalesced=false
	var item=prop.item
	var age=item.age
	var alpha=item.opacity
	var cloud=prop.cloud
	var shadow_node=prop.cast
	if age<=.0 or alpha<.001:
		cloud.hide()
		shadow_node.hide()
		return
	var p:Vector2=item.center
	var opening=smoothstep(.0,1.94,age)
	var width=item.radius*(.079+opening*.921)
	var lift=item.radius*.17*smoothstep(item.life*.64,item.life,age)
	var center=Vector3(p.x,terrain.height(p)+lift,p.y)
	var raw=eye.distance_to(center)
	var far=raw>maxf(90.,item.radius*17.)
	var detailed=quality>0 and not far and details<10
	if detailed: details+=1
	var samples=9. if not detailed else (49. if quality>1 and raw<54. else 25.)
	var slope=Vector2.ZERO
	# Keep one launch together across the close / distant transition.
	# Test the whole envelope once in screen_pack, not individual jets.
	if not far or (quality>0 and pack.enabled and pack.device and pack.device.ready):
		var x=Vector2(width*.71,.0)
		var y=Vector2(.0,width*.71)
		slope=Vector2(terrain.height(p+x)-terrain.height(p-x),terrain.height(p+y)-terrain.height(p-y))/(width*1.42)
		slope=slope.limit_length(.49)
	var seed=posmod(int(item.seed),12133)/917.
	var bank=Vector4(age,seed,width,alpha)
	var diff=item.pos-p
	var feed=Vector4(diff.x,diff.y,1.-smoothstep(.54,.83,age/item.life),samples)
	var grade=Vector3(slope.x,slope.y,smoothstep(.533,.999,age/item.life))
	if quality>0: pack.collect(prop,center,bank,feed,grade)
	cloud.show()
	shadow_node.visible=detailed
	for node in [cloud,shadow_node]:
		if not node.visible: continue
		node.global_position=center
		node.set_instance_shader_parameter(&"bank",bank)
		node.set_instance_shader_parameter(&"feed",feed)
		node.set_instance_shader_parameter(&"grade",grade)


func draw(weather,roots,audio,eye:Vector3,camera=null):
	var sim=weather.sim
	if not clouds or not sim or not sim.get("smoke"):
		if not playing.is_empty(): clear()
		return
	if sim.smoke.charges.is_empty() and playing.is_empty(): return
	details=0
	pack.begin(weather.quality,Flow.breeze)
	streamers.begin(camera,weather.quality)
	draw_stamp+=1
	for item in sim.smoke.charges:
		if not item.seen: continue
		var prop=playing.get(item.key)
		if prop and not is_same(prop.item,item):
			_retire(item.key)
			prop=null
		if not prop: prop=_obtain(item)
		prop.stamp=draw_stamp
		_ballistic(prop,roots,weather,audio,weather.terrain,eye)
		_draw_bank(prop,weather.terrain,eye,weather.quality)
	for key in playing.keys():
		if playing[key].stamp!=draw_stamp: _retire(key)
	streamers.finish()
	pack.present(self,weather,camera)
