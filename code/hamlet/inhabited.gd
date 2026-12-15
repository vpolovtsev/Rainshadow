extends RefCounted
# [FICTIONAL] Reopen one actual sash on a visible occupied building and
# borrow one member of its section. This is a presentation view, never a
# new unit, contact, approach, cover volume or source of territory.
const Glass=preload("res://code/hamlet/glass.gd")
const Dressing=preload("res://code/hamlet/interior.gdshader")
const Sheet=preload("res://code/hamlet/sheet.gdshader")
const ROOT="res://assets/structures/rooms/room%d.res"
const CHANNEL=1<<18
const NEAR=48.
const FAR=58.
var layouts={}
var templates={}
var glass_material:ShaderMaterial
var stationery:ImageTexture

# [FICTIONAL] Home windows are inset in the first storey. Garages have
# a clerestory over a short mezzanine. Pick one consistent bay on every
# design. Its identity never changes as the camera orbits the subject.
static func survey(key:String,bays):
	var hall=key in ["works","station2","station3"]
	var aim=Vector3(-5.8,3.77,.0) if hall else Vector3(-2.66,1.9,-3.4)
	var best=INF
	var bay
	for b in bays:
		var chosen=b.pose*Vector3(.5,.5,.0)
		if b.pose.basis.z.dot(Vector3.LEFT if hall else Vector3.FORWARD)<.97: continue
		if hall and chosen.y<3.5: continue
		if not hall and (chosen.y>2.38 or chosen.x>-.4): continue
		if chosen.distance_squared_to(aim)<best:
			best=chosen.distance_squared_to(aim)
			bay=b
	if not bay: return {}
	var center=bay.pose*Vector3(.5,.5,.0)
	var base=center
	base.y=2.15 if hall else .29
	var space=Transform3D(Basis(Vector3.UP,PI*.5 if hall else .0),base)
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	var uv=PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN])
	var points=PackedVector3Array()
	var normals=PackedVector3Array()
	for q in uv:
		points.append(space.affine_inverse()*(bay.pose*Vector3(q.x,q.y,.0)))
		normals.append(Vector3.FORWARD)
	arrays[Mesh.ARRAY_VERTEX]=points
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_TEX_UV]=uv
	arrays[Mesh.ARRAY_INDEX]=PackedInt32Array([0,1,2,0,2,3])
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var tag=bay.tag
	return {space=space,face=mesh,tag=Vector4(tag.x,tag.y,tag.z,tag.w),center=center,hall=hall}

func _build(style:int):
	if not templates.has(style):
		var set_mesh=load(ROOT%style)
		var material=ShaderMaterial.new()
		material.shader=Dressing
		if not stationery:
			stationery=ImageTexture.create_from_image(load("res://assets/structures/rooms/stationery.res"))
		material.set_shader_parameter(&"stationery",stationery)
		material.set_shader_parameter(&"pigments",preload("res://assets/structures/stone.dds"))
		material.set_shader_parameter(&"relief",preload("res://assets/structures/relief.dds"))
		material.set_shader_parameter(&"exposure",ImageTexture.create_from_image(set_mesh.get_meta(&"lighting")))
		templates[style]={mesh=set_mesh,material=material}
	if not glass_material:
		glass_material=ShaderMaterial.new()
		glass_material.shader=Sheet
		glass_material.set_shader_parameter(&"fractures",preload("res://assets/structures/fractures.dds"))
		glass_material.set_shader_parameter(&"finishes",preload("res://assets/structures/finishes.dds"))
		glass_material.set_shader_parameter(&"courtyard",preload("res://assets/structures/courtyard.dds"))
	return templates[style]

func open(hamlet,site,member):
	if not is_instance_valid(site) or not site.mesh or not site.is_visible_in_tree() or site.is_queued_for_deletion(): return null
	var key=site.mesh.resource_path.get_file().get_basename()
	hamlet.glazing.prepare()
	if not hamlet.glazing.frames.has(key): return null
	if not layouts.has(key): layouts[key]=survey(key,hamlet.glazing.frames[key])
	var layout=layouts[key]
	if layout.is_empty(): return null
	var address=Glass.address(site.global_position)
	var style=(3 if key=="station3" else 2) if layout.hall else (0 if key.begins_with("station") else address&1)
	var view=View.new()
	view.attach(site,member,layout,_build(style),glass_material,address)
	return view

class View:
	var site
	var member
	var layout
	var furniture:MeshInstance3D
	var sheet:MeshInstance3D
	var lamp:OmniLight3D
	var layers=[]
	var level=.0
	var elapsed=.0
	var previous=Vector2.INF
	var moving=false
	var hall=false
	var bearing:float
	var owner:int
	var closed=false

	func attach(building,actor,bay,kit,film,address):
		site=building
		member=actor
		layout=bay
		hall=bay.hall
		owner=actor.get_instance_id()
		furniture=MeshInstance3D.new()
		furniture.name="OccupiedRoom"
		furniture.mesh=kit.mesh
		furniture.material_override=kit.material
		furniture.transform=bay.space
		site.add_child(furniture)
		sheet=MeshInstance3D.new()
		sheet.name="ClearPane"
		sheet.mesh=bay.face
		sheet.material_override=film
		sheet.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sheet.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		sheet.set_instance_shader_parameter(&"frame_tag",bay.tag)
		sheet.set_instance_shader_parameter(&"building_id",address)
		furniture.add_child(sheet)
		site.set_instance_shader_parameter(&"viewed_frame",int(bay.tag.x))
		site.set_meta(&"sash_owner",owner)
		var tint=Color("d8eaff") if hall else Color("ffca87")
		furniture.set_instance_shader_parameter(&"desk_light",Vector3(tint.r,tint.g,tint.b))
		# Only the borrowed person's clothing and carried props see the
		# fill. The room already contains the lamp's indirect light.
		lamp=OmniLight3D.new()
		lamp.name="DeskLight"
		lamp.light_color=tint
		lamp.omni_range=2.32
		lamp.omni_attenuation=1.11
		lamp.light_cull_mask=CHANNEL
		lamp.light_indirect_energy=0.
		lamp.light_volumetric_fog_energy=0.
		lamp.position=kit.mesh.get_meta(&"lamp")
		furniture.add_child(lamp)
		for mesh in actor.find_children("*","GeometryInstance3D",true,false):
			layers.append([mesh,mesh.layers])
			mesh.layers|=CHANNEL
		level=furniture.global_position.y
		bearing=furniture.global_rotation.y
		member.waiting=true
		member.visible=true

	func close():
		if closed: return
		closed=true
		if is_instance_valid(site) and site.get_meta(&"sash_owner",0)==owner:
			site.set_instance_shader_parameter(&"viewed_frame",0)
			site.remove_meta(&"sash_owner")
		if is_instance_valid(furniture):
			furniture.hide()
			furniture.queue_free()
		for pair in layers:
			if is_instance_valid(pair[0]): pair[0].layers=pair[1]
		if is_instance_valid(member):
			member.hide()
			member.waiting=true

	func height(_point:Vector2): return level

	func _light(hamlet):
		var amount=site.get_instance_shader_parameter(&"distress")
		var row=site.get_instance_shader_parameter(&"window_row")
		if amount==null: amount=.0
		if row!=null and row>=0 and hamlet.windows.image:
			amount=maxf(amount,hamlet.windows.image.get_pixel(int(layout.tag.x)-1,row).r)
		var lighting=Vector2(hamlet._dark,amount)
		if lighting==previous: return
		previous=lighting
		furniture.set_instance_shader_parameter(&"room_time",lighting)
		sheet.set_instance_shader_parameter(&"room_time",lighting)
		lamp.light_energy=(.39+1.35*lighting.x)*(1.-.67*smoothstep(.24,.68,amount))

	# [FICTIONAL] The same walker changes direction with a planted foot,
	# pauses, reads or shifts weight, and crosses back behind the bars.
	func _step(dt:float,t:float,distance:float):
		elapsed+=dt
		var phase=fposmod(elapsed,9.6)
		var a=smoothstep(.29,1.54,phase)
		var b=smoothstep(5.15,6.56,phase)
		var f=a-b
		var x=lerpf(-.411,.296,f)
		var p=furniture.to_global(Vector3(x,.0,.957-.109*f))
		var across=sin(PI*f)
		var facing=-.59 if phase<5.13 else .48
		if phase<1.55: facing=-1.217
		elif phase>=5.13 and phase<6.56: facing=1.74
		var speed=.856*across
		member.advance(Vector2(p.x,p.z),bearing+facing,speed,self,dt,t,distance)
		moving=member.speed>.082

	func pose(hamlet,dt:float,t:float,distance:float):
		if closed: return
		_light(hamlet)
		var count=maxi(1,ceili(dt*30.))
		var step=dt/count
		for i in count: _step(step,t-(count-i-1)*step,distance)
