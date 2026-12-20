extends SceneTree
# [FICTIONAL] The weather table, the moving fittings, the camera marks
# and the rig parameters must all follow the actual donor cabin.
const Fleet=preload("res://code/column.gd")
const Drive=preload("res://code/column/windscreen.gd")
const Caps=preload("res://code/column/blades.gd")
const Wear=preload("res://code/aftermath.gd")
const Table=preload("res://assets/units/column/rain.res")
var fleet=Fleet.new()
var failures=0
var count=0
var moving=0
var sheets={}
var lenses=0
var fittings=0

func _initialize(): call_deferred("exercise")

func expect(ok,label):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",label)

func _table():
	if Table.get_size()!=Vector2i(2304,1024) or Table.get_format()!=Image.FORMAT_RGBA8: return false
	var data=Table.get_data()
	var double=[0,0,0]
	var wet=[0,0,0]
	for row in 512:
		for x in 2304:
			var sector=x/768
			var pos=(row*2304+x)*4
			var next=pos+512*2304*4
			if data[pos+2]>127:
				if data[pos]>data[pos+1] or row<2 or row>509 or x%768 in [0,767]: return false
				wet[sector]+=1
			if data[next+2]>0:
				if data[next+2]!=255 or data[pos+1]>data[next] or data[next]>data[next+1]: return false
				if not (row>=74 and row<=105 and x%768>=534 and x%768<=612): return false
				double[sector]+=1
	print("Contact texels ",wet,", two contacts ",double)
	return double==[123,138,224] and wet.min()>61000 and wet.max()<88000

func _details(mesh):
	if mesh.get_surface_count()!=1 or mesh.custom_aabb.size.y<.84: return false
	var a=mesh.surface_get_arrays(0)
	var points=a[Mesh.ARRAY_VERTEX]
	var uv=a[Mesh.ARRAY_TEX_UV]
	var normal=a[Mesh.ARRAY_NORMAL]
	var tri=a[Mesh.ARRAY_INDEX]
	var kinds={}
	for v in points.size():
		var kind=roundi(uv[v].y)
		if not kind in [-30,-31,-32] or absf(normal[v].length()-1.)>.001: return false
		if not mesh.custom_aabb.has_point(points[v]): return false
		kinds[kind]=true
	for i in range(0,tri.size(),3):
		var a0=tri[i]
		var b0=tri[i+1]
		var c0=tri[i+2]
		if uv[a0]!=uv[b0] or uv[a0]!=uv[c0]: return false
		var cross=(points[b0]-points[a0]).cross(points[c0]-points[a0])
		if cross.dot(normal[a0])>=-.000000001: return false
	fittings+=tri.size()/3
	return kinds.size()==3 and points.size()>1600

func _light(a,center):
	var p=a[Mesh.ARRAY_VERTEX]
	var uv=a[Mesh.ARRAY_TEX_UV]
	var tri=a[Mesh.ARRAY_INDEX]
	for sign_x in [-1.,1.]:
		var key=center*Vector3(sign_x,1.,1.)
		var gap=10.
		for i in range(0,tri.size(),3):
			if uv[tri[i]].y<1.5: continue
			var v=Geometry3D.segment_intersects_triangle(key+Vector3.FORWARD*.09,key-Vector3.FORWARD*.09,p[tri[i]],p[tri[i+1]],p[tri[i+2]])
			if v!=null: gap=minf(gap,key.distance_to(v))
		if gap>.038: return false
		lenses+=1
	return true

func _inspect(ride,key,donor):
	var glass
	var trim
	var model=ride.body
	for i in model.mesh.get_surface_count():
		var mat=model.get_active_material(i)
		if mat.get_shader_parameter(&"glass"):
			if model.mesh.surface_get_material(i).resource_name=="visionUpper":
				if key not in [130,133] or mat.shader!=Fleet.CabGlass: return false
				continue
			glass=mat
			if not _light(model.mesh.surface_get_arrays(i),ride.front_glass): return false
		if mat.get_shader_parameter(&"trim"): trim=mat
	count+=1
	if not glass or not trim or ride.front_glass!=Drive.CENTERS[donor]: return false
	if donor==90: return not ride.wipers and not glass.get_shader_parameter(&"passes")
	var spec=Drive.SETTINGS[donor]
	for mat in [glass,trim]:
		if mat.get_shader_parameter(&"washer")!=spec[0] or mat.get_shader_parameter(&"linkage")!=spec[1]: return false
	if not Drive.atlas or glass.get_shader_parameter(&"passes")!=Drive.atlas or trim.get_shader_parameter(&"passes"): return false
	var blades=ride.wipers
	if not blades or blades.get_parent()!=model or not blades.visible or blades.material_override!=trim: return false
	if blades.get_instance_shader_parameter(&"patina")!=model.get_instance_shader_parameter(&"patina"): return false
	if not sheets.has(donor):
		sheets[donor]=blades.mesh
		if not _details(blades.mesh): return false
	if sheets[donor]!=blades.mesh or blades.visibility_range_end>35.: return false
	var scar=Wear.new()
	var e={id=key,kind=9,air=false,hp=18,max_hp=100,strikes=3}
	# Keep the geometry fixture synchronous and let the production code
	# initialize the hit records, including their section membership.
	var old_skin=ride.panels.skin
	ride.panels.skin=model.mesh
	scar.apply(ride,e)
	ride.panels.skin=old_skin
	for param in [&"loss",&"strike0",&"strike1",&"strike2"]:
		var value=blades.get_instance_shader_parameter(param)
		if value==null or value!=model.get_instance_shader_parameter(param): return false
	moving+=1
	return true

func exercise():
	expect(_table(),"released intervals in bounds including second touches")
	var fine=true
	for role in [9,13,14,15]:
		for faction in 4:
			var key=role*10+faction
			var donor=Fleet.DONORS[role][faction] if Fleet.DONORS.has(role) else key
			var ride=fleet.spawn({design=role,faction=faction,id=key})
			root.add_child(ride)
			if not _inspect(ride,key,donor):
				print("Bad fittings ",key)
				fine=false
			ride.free()
	expect(fine and count==16 and lenses==32,"%d carriers, %d pane centres on the meshes"%[count,lenses])
	expect(moving==15 and sheets.size()==11,"%d animated pairs, %d shared fittings triangles across eleven cabs"%[moving,fittings])
	print("END failures=",failures)
	quit(1 if failures else 0)
