extends SceneTree
# [FICTIONAL] Check the real skin assets and the lifetime of the shared load.
# Original indices stay valid. UV seams, material slots and visual samples
# must be stable while the model moves between the mesh resolutions.
const Factory=preload("res://code/column.gd")
const Wear=preload("res://code/aftermath.gd")
const Panels=preload("res://code/column/panels.gd")
const Atlas=preload("res://assets/units/column/shaped/creases.dds")
var failures=0
var vertices=0
var triangles=0
var lod_count=0
var held=[]
var fixture=[]
var worst=0.
var window_count=0
var wheeled=0
var guards=0

func expect(ok,label):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",label)

func _initialize(): call_deferred("exercise")

func _sheet(old:Array,new:Array) -> bool:
	var vp=Mesh.ARRAY_VERTEX
	var index=Mesh.ARRAY_INDEX
	var a=old[vp]
	var b=new[vp]
	vertices+=b.size()-a.size()
	if a.size()>b.size() or b.slice(0,a.size())!=a: return false
	for field in [Mesh.ARRAY_TEX_UV,Mesh.ARRAY_COLOR,Mesh.ARRAY_TANGENT,Mesh.ARRAY_NORMAL]:
		if old[field]==null: continue
		if new[field]==null or new[field].size()!=b.size()*(4 if field==Mesh.ARRAY_TANGENT else 1): return false
		if field==Mesh.ARRAY_TEX_UV and new[field].slice(0,a.size())!=old[field]: return false
	var before:PackedInt32Array=old[index]
	var after:PackedInt32Array=new[index]
	triangles+=after.size()/3
	if after.size()%3 or after.size()<before.size(): return false
	var area=0.
	for i in range(0,before.size(),3):
		var x=a[before[i]]
		area+=(a[before[i+1]]-x).cross(a[before[i+2]]-x).length()
	var pressed=0.
	var largest=0.
	for i in range(0,after.size(),3):
		var x=b[after[i]]
		var y=b[after[i+1]]
		var z=b[after[i+2]]
		pressed+=(y-x).cross(z-x).length()
		largest=maxf(largest,maxf(x.distance_squared_to(y),maxf(y.distance_squared_to(z),z.distance_squared_to(x))))
	var error=absf(pressed-area)/maxf(.001,area)
	worst=maxf(worst,error)
	return largest<.491*.491 and error<.00005

func _levels(raw,fine):
	for j in raw.size():
		var a=raw[j].get("lods",[])
		var b=fine[j].get("lods",[])
		if b.size()<a.size(): return false
		var extra=b.size()-a.size()
		var count=fine[j].index_count
		var bytes=4 if fine[j].vertex_count>65536 else 2
		for i in range(0,b.size(),2):
			var total=b[i+1].size()/bytes
			if total<=0 or total%3 or total>count: return false
			if i>0 and b[i]<=b[i-2]: return false
			count=total
			lod_count+=1
			if i<extra: continue
			var size=4 if raw[j].vertex_count>65536 else 2
			if not is_equal_approx(a[i-extra],b[i]) or total!=a[i-extra+1].size()/size: return false
	return true

func _glass(mesh:ArrayMesh,idx:int) -> bool:
	var arrays=mesh.surface_get_arrays(idx)
	var ids=arrays[Mesh.ARRAY_INDEX]
	var shade=arrays[Mesh.ARRAY_COLOR]
	var uv=arrays[Mesh.ARRAY_TEX_UV]
	var nodes={}
	var packed={}
	for n in range(0,ids.size(),3):
		var tag:Color=shade[ids[n]]
		if tag!=shade[ids[n+1]] or tag!=shade[ids[n+2]]: return false
		var id=roundi(tag.a*255.)
		if uv[ids[n]].x<-.5:
			if id!=255: return false
			continue
		if id<1 or id>16: return false
		nodes[id]=tag
		packed[(id*7+29)&15]=true
	var guard_panel=mesh.surface_get_name(idx)=="visionUpper"
	if nodes.size()!=mesh.get_meta(&"guard_panes" if guard_panel else &"panes",0) or nodes.size()!=packed.size(): return false
	window_count+=nodes.size()
	if guard_panel: guards+=nodes.size()
	else: wheeled+=1
	return true

func _lights():
	# Export the real linear fracture layers used by the moving glass study.
	var src=FileAccess.get_file_as_bytes("res://assets/structures/fractures.dds")
	var stride=(src.size()-148)/16
	var file=FileAccess.open("res://.work/cab-lights.rgba",FileAccess.WRITE)
	for k in 16:
		var pos=148+k*stride
		var layer=Image.create_from_data(512,512,true,Image.FORMAT_BPTC_RGBA,src.slice(pos,pos+stride))
		if layer.decompress()!=OK: return false
		layer.clear_mipmaps()
		layer.convert(Image.FORMAT_RGBA8)
		file.store_buffer(layer.get_data())
	file.close()
	return true

func _atlas():
	var ids={}
	var ok=Atlas is Texture2DArray and Atlas.get_width()==512 and Atlas.get_layers()==16
	var out=FileAccess.open("res://.work/creases.rgba",FileAccess.WRITE)
	# The headless renderer cannot read texture layers back from a device.
	# Decode the shipped BC7 payload directly, including the vertex LOD.
	var bytes=FileAccess.get_file_as_bytes("res://assets/units/column/shaped/creases.dds")
	var stride=(bytes.size()-148)/16
	var low=FileAccess.open("res://.work/creases-lod2.rgba",FileAccess.WRITE)
	for k in 16:
		var offset=148+stride*k
		var image=Image.create_from_data(512,512,true,Image.FORMAT_BPTC_RGBA,bytes.slice(offset,offset+stride))
		ok=ok and image.has_mipmaps() and image.get_mipmap_count()==9
		if image.is_compressed() and image.decompress()!=OK: return false
		image.convert(Image.FORMAT_RGBA8)
		var mip=(512*512+256*256)*4
		low.store_buffer(image.get_data().slice(mip,mip+128*128*4))
		image.clear_mipmaps()
		var data=image.get_data()
		ids[hash(data)]=true
		out.store_buffer(data)
		var hi=0
		var lo=255
		for z in range(0,data.size(),4):
			hi=maxi(hi,data[z+3])
			lo=mini(lo,data[z])
		ok=ok and hi>167 and lo<36
		for j in 512:
			for edge in [j,j+511*512,j*512,j*512+511]:
				for c in 3:
					if absi(data[edge*4+c]-128)>1: return false
				if data[edge*4+3]!=0: return false
	out.close()
	low.close()
	return ok and ids.size()==16

func _note(unit,key):
	var entry=[]
	for k in [&"strike0",&"strike1",&"strike2",&"strike3"]:
		var v:Vector4=unit.body.get_instance_shader_parameter(k)
		entry.append([v.x,v.y,v.z,v.w])
	fixture.append({body=key,marks=entry,seed=unit.body.get_instance_shader_parameter(&"fire_seed")})

func exercise():
	expect(_atlas(),"16 unique BC7 tiles, nine mip levels and neutral borders")
	var fleet=Factory.new()
	var damage=Wear.new()
	var retired=[]
	var had_shared=false
	var moved=true
	var mapped=true
	var reserved=true
	var intact=true
	var tagged=Panels.ANCHORS.get_meta("notice","").begins_with("[FICTIONAL]")
	var sites=0
	var slots=true
	var axles=0
	var ended=0
	var synced=0
	for series in [2,3,9,13,14,15]:
		for side in 4:
			var key=series*10+side
			var e={id=700+key,design=series,kind=mini(9,series),faction=side,air=false,hp=55.,max_hp=90.,strikes=4}
			var ride=fleet.spawn(e)
			root.add_child(ride)
			var source=ride.body.mesh
			var materials=[]
			for j in source.get_surface_count():
				var mat=ride.body.get_active_material(j)
				materials.append(mat)
				mapped=mapped and mat.get_shader_parameter("creases")==Atlas
			intact=intact and not ride.panels.skin and not ride.has_meta(&"surface_wear")
			damage.apply(ride,e)
			var state=ride.get_meta(&"surface_wear")
			var before=state.marks.duplicate()
			held.append([ride,source,before,e,materials,key])
			var other=fleet.spawn(e)
			root.add_child(other)
			damage.apply(other,e)
			if key in [22,130]:
				damage.wreck(other,e)
				retired.append(other)
			else: other.free()
			had_shared=had_shared or Panels.pending.has(ride.panels.path) and Panels.pending[ride.panels.path].size()==2
	var deadline=Time.get_ticks_msec()+60000
	while not Panels.pending.is_empty() and Time.get_ticks_msec()<deadline:
		await process_frame
	expect(Panels.pending.is_empty() and had_shared,"shared requests drain while groups disappear")
	expect(intact,"pristine vehicles retain imported meshes")
	for row in held:
		var ride=row[0]
		var source=row[1]
		var mesh=ride.body.mesh
		var e=row[3]
		var key=row[5]
		var ready=mesh!=source and mesh==ride.panels.skin and mesh.get_meta("body",-1)==key
		if not ready:
			expect(false,"vehicle %d did not receive its own panels"%key)
			continue
		tagged=tagged and mesh.get_meta("notice","").begins_with("[FICTIONAL]")
		var shape=mesh.get_surface_count()==source.get_surface_count()
		var lods=_levels(source.get("_surfaces"),mesh.get("_surfaces"))
		for j in mesh.get_surface_count():
			var mat=row[4][j]
			if mat.get_shader_parameter("glass")==true:
				mapped=mapped and mat.get_shader_parameter("panes")==preload("res://assets/structures/fractures.dds")
				if not _glass(mesh,j):
					print("MISMATCH window ",key)
					shape=false
			if not _sheet(source.surface_get_arrays(j),mesh.surface_get_arrays(j)):
				print("MISMATCH ",key," ",j)
				shape=false
			slots=slots and ride.body.get_active_material(j)==row[4][j]
		expect(shape and lods,"body %d original seams, sheet area, rim and imported levels"%key)
		var state=ride.get_meta("surface_wear")
		sites+=ride.panels.sites.size()
		for mark in state.marks:
			if not ride.panels.sites.has(Vector3(mark.x,mark.y,mark.z)): reserved=false
		var start=damage.contact(ride)
		ride.body.position.y+=.19
		moved=moved and is_equal_approx((damage.contact(ride)-start).y,.19)
		e.strikes=6
		damage.apply(ride,e)
		reserved=reserved and state.source==source and state.marks.slice(0,2)==row[2].slice(0,2)
		var control=fleet.spawn(e)
		root.add_child(control)
		damage.apply(control,e)
		reserved=reserved and control.get_meta(&"surface_wear").marks==state.marks and control.body.mesh==mesh
		control.free()
		_note(ride,key)
		damage.wreck(ride,e)
		if ride.sheet:
			var focus=ride.salvage.get_meta(&"interior").get_meta(&"focus")
			var cab=ride.body.get_node("Cabin")
			var folded=ride.body.get_node("FoldedPanels")
			if ride.body.mesh==source and not ride.body.has_meta(&"rest_mesh"): ended+=1
			if [ride.body,cab,folded].all(func(part): return part.get_instance_shader_parameter(&"cab_axis")==focus): axles+=1
			for field in [&"strike0",&"strike1",&"strike2",&"strike3"]:
				var hit=ride.body.get_instance_shader_parameter(field)
				if hit and hit==cab.get_instance_shader_parameter(field) and hit==folded.get_instance_shader_parameter(field): synced+=1
		else:
			if ride.body.mesh==mesh and ride.body.get_meta(&"rest_mesh")==source: ended+=1
		ride.free()
	expect(ended==24,"loaded bodies release all 16 hidden skins and retain eight visible ones")
	expect(axles==16 and synced==64,"all cabs and loose skins share the same frame and four marks")
	var clean=true
	for ride in retired:
		for index in ride.salvage.get_meta(&"stripped"):
			clean=clean and ride.body.get_active_material(index).shader.resource_path.ends_with("/stripped.gdshader")
		if ride.sheet:
			clean=clean and ride.body.get_node("Cabin").material_override.get_shader_parameter("creases")==Atlas
			clean=clean and not ride.body.has_meta(&"rest_mesh")
		else:
			clean=clean and ride.body.mesh==ride.panels.skin
		ride.free()
	expect(wheeled==16 and guards==7 and window_count>71 and _lights(),"%d separate panes on %d bodies, no duplicate tiles or cracked light lenses"%[window_count,wheeled])
	expect(clean,"late arrivals preserve every stripped slot and wheeled cabin")
	expect(slots and tagged and mapped,"immutable slots and shared exterior texture with developer metadata")
	expect(sites>10000,"%d painted surface samples across all body meshes"%sites)
	expect(moved and reserved and fixture.size()==24,"24 controls agree on first, recurring and moving marks")
	FileAccess.open("res://.work/panel-samples.json",FileAccess.WRITE).store_string(JSON.stringify(fixture))
	print(vertices," inserted vertices, ",triangles," near faces, ",lod_count," distance levels, worst relative area error ",worst)
	print("END failures=",failures)
	quit(failures)
