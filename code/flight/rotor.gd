extends MeshInstance3D
# [FICTIONAL] Display blades shaped to the game hubs in pipeline/rotary.
# Dimensions are only coordinates on these meshes. No simulation uses them.
const PAINT = preload("res://code/flight/shutter.gdshader")
const SHADOW = preload("res://code/flight/rotor_shadow.gdshader")
const SIZE=[Vector2(7.33,1.409),Vector2(6.58,1.216),Vector2(8.524,1.919),Vector2(7.402,1.498)]
const COUNT=[Vector2i(4,4),Vector2i(5,4),Vector2i(5,3),Vector2i(2,2)]
const RAKE=[.0679,.0,-.06255,.0]
const PHASE=[Vector2(.0,.18),Vector2(.0,.0),Vector2(PI*.2,.704),Vector2(PI*.5,PI*.5)]
const MOUNT=[Vector2(.915,.312),Vector2(.881,.241),Vector2(.77,.367),Vector2(1.058,.282)]
const SPAN=[Vector2(.526,.223),Vector2(.413,.182),Vector2(.578,.281),Vector2(.706,.324)]
const PALETTE=[Color(.064,.064,.057),Color(.045,.052,.054),Color(.096,.099,.086),Color(.039,.041,.041)]
const STATIONS=[.0,.006,.014,.03,.061,.093,.138,.198,.293,.386,.497,.618,.741,.839,.902,.927,.951,.974,.992,.998,1.]
# Smooth upper and lower skins with a round leading edge and a blunt lip.
# Use the same closed section right out to the shaped end cap.
const CURVE=[
	Vector2(-1.,0.),Vector2(-.976,.052),Vector2(-.86,.096),Vector2(-.63,.135),
	Vector2(-.377,.153),Vector2(-.093,.142),Vector2(.253,.103),Vector2(.671,.053),
	Vector2(.981,.019),Vector2(1.,.009),Vector2(1.,-.011),Vector2(.741,-.026),
	Vector2(.217,-.046),Vector2(-.324,-.071),Vector2(-.71,-.069),Vector2(-.943,-.041)]
var shadow:MeshInstance3D
var tip:float
var aft:bool
var side:int
var arc:float
var flex:Vector4
var cut=PackedInt32Array()


func fit(pivot:Node3D,style:int,fin:bool,cache:Dictionary):
	side=style
	aft=fin
	name="TailBlades" if fin else "CrownBlades"
	var index=style*2+int(fin)
	tip=SIZE[style][int(fin)]
	if not cache.has(index):
		var material=ShaderMaterial.new()
		material.shader=PAINT
		preload("res://code/aftermath.gd").bind_wear(material)
		var enamel=PALETTE[style]
		material.set_shader_parameter("enamel",Vector3(enamel.r,enamel.g,enamel.b))
		material.set_shader_parameter("variant",float(style))
		var solid=ShaderMaterial.new()
		solid.shader=SHADOW
		for mat in [material,solid]:
			mat.set_shader_parameter("radius",tip)
			mat.set_shader_parameter("tail",float(aft))
		cache[index]=[_build(style,int(fin),material),solid]
	mesh=cache[index][0]
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	shadow=MeshInstance3D.new()
	shadow.name="BladeShadow"
	shadow.mesh=mesh
	shadow.material_override=cache[index][1]
	shadow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	shadow.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	shadow.visibility_range_end=121.
	add_child(shadow)
	if fin: rotation.z=PI*.5
	pivot.add_child(self)


func sweep(interval:float,drive:float,load_factor:float,wind:Vector2):
	arc=maxf(.0,interval)
	var lift=.0 if aft else smoothstep(.19,.868,drive)
	var active=clampf(load_factor,.0,1.)
	var bend=Vector2.ZERO
	if not aft:
		# Parked weight, unloaded rise, then increasing coning in the lift.
		# Wind deflection is expressed in hub space so a gust stays on one
		# side of the aircraft through a rotation.
		bend.x=lerpf([-.063,-.058,-.084,-.036][side],.003+.054*active,lift)
		bend.y=lerpf(-.009,.035+.082*active,lift)
		wind*=lift*(.008+.014*active)
	else:
		wind=Vector2.ZERO
		bend=Vector2(.0,.062)
	flex=Vector4(bend.x,bend.y,wind.x,wind.y)
	set_instance_shader_parameter(&"flex",flex)
	shadow.set_instance_shader_parameter(&"flex",flex)
	set_instance_shader_parameter(&"exposure",arc)
	# Let the moving penumbra narrow with speed. A hard flashing disc
	# cutting across the cockpit makes the driver's eyes difficult to read.
	shadow.set_instance_shader_parameter(&"breadth",1.-.781*smoothstep(.16,.831,drive))


# [FICTIONAL] Near the ground, a slowing strip bends upward on contact.
# Sample the field under the hub and across a fraction of this actual span.
func support(field):
	var p=global_position
	var at=Vector2(p.x,p.z)
	var height=field.height(at)
	var plane=Vector4.ZERO
	if p.y-height<tip+1.:
		var scale=tip*.527
		var x=Vector2(scale,.0)
		var z=Vector2(.0,scale)
		var n=Vector3(field.height(at-x)-field.height(at+x),2.*scale,field.height(at-z)-field.height(at+z)).normalized()
		var local=n*global_basis
		plane=Vector4(local.x,local.y,local.z,(p.y-height-.041)*n.y)
	set_instance_shader_parameter(&"support_plane",plane)
	shadow.set_instance_shader_parameter(&"support_plane",plane)


func axis_of(blade:int) -> Vector3:
	var theta=_angle(side,int(aft),blade)
	return Vector3(cos(theta),0.,sin(theta))


func reach(blade:int) -> float:
	if cut.is_empty(): return tip
	return lerpf(MOUNT[side][int(aft)],tip,STATIONS[cut[blade]])


func broken(blade:int) -> bool:
	return not cut.is_empty() and cut[blade]<STATIONS.size()-1


func break_tip(index:int,station:int):
	if broken(index): return null
	if cut.is_empty():
		cut.resize(COUNT[side][int(aft)])
		cut.fill(STATIONS.size()-1)
	var metal=mesh.surface_get_material(0)
	var fragment=MeshInstance3D.new()
	fragment.mesh=_build(side,int(aft),metal,index,station)
	fragment.name="DetachedBlade"
	fragment.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	fragment.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	cut[index]=station
	mesh=_build(side,int(aft),metal)
	shadow.mesh=mesh
	return fragment


static func _angle(k:int,f:int,blade:int) -> float:
	if k==0 and f==1: return [.18,1.23,PI+.18,PI+1.23][blade]
	return PHASE[k][f]+float(blade)*TAU/COUNT[k][f]


func _build(k:int,f:int,mat:Material,only=-1,first_station=0):
	var s=SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	s.set_material(mat)
	var count=COUNT[k][f]
	var start=MOUNT[k][f]
	var chord=SPAN[k][f]
	var j=0
	for blade in count:
		if only>=0 and only!=blade: continue
		var theta=_angle(k,f,blade)
		var along=Vector3(cos(theta),0.,sin(theta))
		var across=Vector3(-along.z,0.,along.x)
		var offset=.0
		if f:
			if k==0: offset=-.097 if (blade%2)==0 else .097
			elif k==2: offset=.008
		var first=j
		var end_station=STATIONS.size()-1 if cut.is_empty() or only>=0 else cut[blade]
		for row in range(first_station,end_station+1):
			var u=STATIONS[row]
			var radial=lerpf(start,tip,u)
			var shoe=smoothstep(.012,.091,u)
			var end=smoothstep(.951,1.,u)
			var half=.5*chord*lerpf(.572,1.,shoe)*(1.-.054*u-.131*end)
			var lean=chord*(.056*shoe-.071*u)
			if f:
				lean+=chord*(.086*shoe+.057*end)
			else:
				if k==0: lean+=maxf(.0,u-.908)*2.173
				if k==1: lean+=maxf(.0,u-.933)*1.531
				if k==3: lean+=.157*shoe-.105*u
			var centre=along*radial+across*lean+Vector3.UP*offset
			for c in CURVE.size():
				var p=CURVE[c]
				var q=CURVE[(c+1)%CURVE.size()]-CURVE[c-1]
				var normal=(across*q.x+Vector3.UP*q.y).cross(along).normalized()
				var xyz=centre+half*(across*p.x+Vector3.UP*p.y)
				s.set_uv(Vector2(radial/tip,p.x))
				s.set_uv2(Vector2(theta,half))
				s.set_normal(normal)
				s.add_vertex(xyz)
				if row>first_station:
					var w=CURVE.size()
					var b=j+1 if c<w-1 else j-w+1
					for at in [j-w,j,b-w,b-w,j,b]: s.add_index(at)
				j+=1
		# Both end faces close the silhouette at a low tracking angle.
		var n=CURVE.size()
		for c in range(1,n-1):
			for at in [first,first+c,first+c+1,j-n,j-n+c+1,j-n+c]:
				s.add_index(at)
	var result=s.commit()
	# Include displacement outside the neutral cone and hub rotation.
	var box=tip*1.093
	result.custom_aabb=AABB(Vector3(-box,-.18*box,-box),Vector3(2.*box,.36*box,2.*box))
	return result
