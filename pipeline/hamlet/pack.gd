extends SceneTree
# [FICTIONAL] Procedural world, surface response and animation use authored game values.
# Private staging project: --script pack.gd -- plates courtyard meshes finishes parked
# after plates.py, architecture.py and finishes.py. Publish assets/structures only.
const OUT = "res://assets/structures/"

func _init():
	var args = OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(OUT)
	if "trench" in args:
		var count=_pack_mesh("station5.meshdata","res://.work/revetments/objects/")
		print("Field trench ",count," triangles")
		quit(0 if count>0 else 1)
		return
	if "regions" in args:
		for atlas in ["district","district_detail"]:
			_pack_dds(atlas,7,1024,"res://.work/regional/")
	if "plates" in args:
		for atlas in ["stone", "relief"]:
			_pack_dds(atlas)
	if "courtyard" in args:
		_pack_dds("courtyard", 4)
	if "finishes" in args:
		_pack_dds("finishes", 7)
		_pack_dds("exposure", 21, 512)
	if "entrances" in args:
		var folder="res://.work/entrances/objects/"
		var total=0
		for file in DirAccess.get_files_at(folder):
			if file.ends_with(".meshdata") and not file.get_basename() in ["court","supply","works"]:
				if _pack_mesh(file,folder)<=0:
					quit(1)
					return
				total+=1
		print("Packed ",total," hinged house fronts")
		if total!=18:
			quit(1)
			return
	if "yards" in args:
		_pack_dds("yard",6,1024,"res://.work/yards/")
		var folder="res://.work/yards/objects/"
		DirAccess.make_dir_recursive_absolute(OUT+"yards/")
		var count=0
		var faces=0
		for file in DirAccess.get_files_at(folder):
			if not file.ends_with(".meshdata"): continue
			var n=_pack_mesh(file,folder,"yards/")
			if n<=0:
				quit(1)
				return
			count+=1
			faces+=n
		print("Packed ",count," backyard meshes / ",faces," triangles")
		if count!=23:
			quit(1)
			return
	for group in ["fittings","roadside"]:
		if not group in args: continue
		var folder="res://.work/"+("road67" if group=="roadside" else "fittings")+"/objects/"
		DirAccess.make_dir_recursive_absolute(OUT+group+"/")
		var count=0
		for file in DirAccess.get_files_at(folder):
			if file.ends_with(".meshdata"):
				if _pack_mesh(file,folder,group+"/")<=0:
					quit(1)
					return
				count+=1
		if count!=(14 if group=="roadside" else 24):
			quit(1)
			return
		print("Packed ",count," ",group," meshes")
	if "parked" in args or "pressure" in args:
		if "pressure" in args: DirAccess.make_dir_recursive_absolute(OUT+"folded/")
		for key in ["saloon","wagon","van"]:
			if not _pack_parked(key,"pressure" in args):
				push_error("Could not bake street model "+key)
				quit(1)
				return
	if "meshes" in args:
		var total = 0
		var tris = 0
		for file in DirAccess.get_files_at("res://objects"):
			if file.ends_with(".meshdata") and not file.get_basename() in ["saloon","wagon","van"]:
				tris += _pack_mesh(file)
				total += 1
		print("Saved %d unique meshes / %d triangles" % [total, tris])
	quit()

func _courtyard(i: int) -> Image:
	# Keep a whole angular field for room rays, not a flat crop facing the camera.
	# Outside reflections use only tree canopy and sky, above cars and pedestrians.
	var file = ["small_empty_house", "machine_shop_01", "urban_street_01", "urban_street_01"][i]
	var path = ProjectSettings.globalize_path("res://../../Hamlet/raw/%s.jpg" % file)
	var im = Image.load_from_file(path)
	if i >= 2:
		var scale = float(im.get_width())/1500.
		var crop = Rect2(120, 126, 347, 225) if i == 2 else Rect2(224, 139, 161, 122)
		im = im.get_region(Rect2i(crop.position*scale, crop.size*scale))
	im.resize(1024,1024,Image.INTERPOLATE_LANCZOS)
	return im

func _pack_dds(name: String, count: int = 16, size: int = 1024, dir: String = "res://plates/"):
	# Native DX10 texture arrays avoid atlas bleed in distant, anisotropic mips.
	var path = OUT + name + ".dds"
	var out = FileAccess.open(path, FileAccess.WRITE)
	out.store_buffer("DDS ".to_ascii_buffer())
	out.store_buffer(PackedInt32Array([
		124, 0xA1007, size, size, size*size, 0, 11 if size==1024 else 10, 0,0,0,0,0,0,0,0,0,0,0,
		32, 4, 0x30315844, 0,0,0,0,0, 0x401008, 0,0,0,0,
		98, 3, 0, count, 0]).to_byte_array())
	assert(out.get_position() == 148)
	for i in count:
		var im = _courtyard(i) if name == "courtyard" else Image.load_from_file(dir+"%s%d.png" % [name, i])
		assert(im.get_width()==size and im.get_height()==size)
		im.convert(Image.FORMAT_RGBA8)
		im.generate_mipmaps()
		var error = im.compress(Image.COMPRESS_BPTC)
		assert(error == OK and im.get_format() == Image.FORMAT_BPTC_RGBA)
		out.store_buffer(im.get_data())
	out.close()
	var texture = load(path)
	assert(texture is Texture2DArray and texture.get_layers() == count and texture.get_width() == size)
	print(path, " : ", texture.get_layers(), " layers, BC7 mips")

func _read_surface(input:FileAccess) -> Array:
	var nv = input.get_32()
	var ni = input.get_32()
	var data = []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = input.get_buffer(nv * 12).to_vector3_array()
	data[Mesh.ARRAY_NORMAL] = input.get_buffer(nv * 12).to_vector3_array()
	data[Mesh.ARRAY_TEX_UV] = input.get_buffer(nv * 8).to_vector2_array()
	data[Mesh.ARRAY_TEX_UV2] = input.get_buffer(nv * 8).to_vector2_array()
	data[Mesh.ARRAY_COLOR] = input.get_buffer(nv * 16).to_color_array()
	data[Mesh.ARRAY_INDEX] = input.get_buffer(ni * 4).to_int32_array()
	return data

# [FICTIONAL] A local chart for each curved pane. Average opposite edges
# for flying chips. The intact glass keeps its full curvature in the mesh.
func _pane_frames(data:Array):
	var tags=data[Mesh.ARRAY_TEX_UV2]
	var uv=data[Mesh.ARRAY_TEX_UV]
	var points=data[Mesh.ARRAY_VERTEX]
	var normals=data[Mesh.ARRAY_NORMAL]
	var panes={}
	for i in points.size():
		var id=tags[i].x
		if not panes.has(id):
			panes[id]={center=Vector3.ZERO,n=Vector3.ZERO,p=[],count=0}
			panes[id].p.resize(4)
		var patch=panes[id]
		patch.center+=points[i]
		patch.n+=normals[i]
		patch.count+=1
		if uv[i].x in [0.,1.] and uv[i].y in [0.,1.]:
			patch.p[int(uv[i].x+uv[i].y*2.)]=points[i]
	var frames=[]
	for id in panes:
		var patch=panes[id]
		assert(null not in patch.p)
		var x=(patch.p[1]+patch.p[3]-patch.p[0]-patch.p[2])*.5
		var y=(patch.p[2]+patch.p[3]-patch.p[0]-patch.p[1])*.5
		var origin=patch.center/patch.count-.5*(x+y)
		var pose=Transform3D(Basis(x,y,patch.n.normalized()),origin)
		assert(absf(pose.basis.determinant())>.01)
		frames.append({tag=id,pose=pose})
	return frames

func _pack_parked(key:String,pressure=false) -> bool:
	var folder="pressure" if pressure else "objects"
	var input=FileAccess.open("res://.work/kerb/"+folder+"/"+key+".coach",FileAccess.READ)
	if not input: return false
	var span=Vector2(input.get_float(),input.get_float())
	var source=ImporterMesh.new()
	var panes=[]
	for layer in ["Body","Glass"]:
		var data=_read_surface(input)
		if data[Mesh.ARRAY_INDEX].is_empty(): return false
		if layer=="Glass": panes=_pane_frames(data)
		source.add_surface(Mesh.PRIMITIVE_TRIANGLES,data,[],{},null,layer)
	if input.get_position()!=input.get_length(): return false
	source.generate_lods(36.,0.,[])
	var n=source.get_surface_lod_count(0)
	var mesh=source.get_mesh()
	if n==0 or not mesh or mesh.get_surface_count()!=2: return false
	var sizes=[]
	for i in n:
		sizes.append(source.get_surface_lod_indices(0,i).size()/3)
	mesh.set_meta("plot",span)
	mesh.set_meta("bodywork",true)
	mesh.set_meta(&"car_panes",panes)
	mesh.set_meta("levels",sizes)
	print(key," opaque ",mesh.surface_get_array_index_len(0)/3," LODs ",sizes," glass ",mesh.surface_get_array_index_len(1)/3)
	return ResourceSaver.save(mesh,OUT+("folded/" if pressure else "")+key+".res",ResourceSaver.FLAG_COMPRESS)==OK

func _pack_mesh(file: String,folder="res://objects/",subdir="") -> int:
	var input = FileAccess.open(folder + file, FileAccess.READ)
	var data=_read_surface(input)
	var ni=data[Mesh.ARRAY_INDEX].size()
	var mesh = ArrayMesh.new()
	var plot = Vector2(input.get_float(), input.get_float())
	if plot.x > 0:
		mesh.set_meta("plot", plot)
	var hinge = Vector2(input.get_float(), input.get_float())
	if folder not in ["res://objects/","res://.work/revetments/objects/"] and subdir.is_empty():
		if hinge==Vector2.ZERO: return -1
		var previous=load(OUT+file.get_basename()+".res")
		if previous.get_meta(&"plot")!=plot or previous.surface_get_array_index_len(0)!=ni: return -1
	if hinge != Vector2.ZERO:
		mesh.set_meta("hinge", hinge)
	if subdir=="yards/":
		# [FICTIONAL] Store contiguous polygon ranges so a newly released
		# piece needs no full-mesh scan on the frame it is first seen.
		var slices=[]
		var color=data[Mesh.ARRAY_COLOR]
		var points=data[Mesh.ARRAY_VERTEX]
		var corners=data[Mesh.ARRAY_INDEX]
		var v=0
		var t=0
		while v<points.size():
			var start=v
			var first=t
			var piece=roundi(color[v].a*255.)
			var box=AABB(points[v],Vector3.ZERO)
			while v<points.size() and roundi(color[v].a*255.)==piece:
				box=box.expand(points[v])
				v+=1
			while t<corners.size() and corners[t]<v:
				assert(corners[t]>=start)
				t+=1
			assert(t>first and t%3==0 and piece==slices.size())
			var local=corners.slice(first,t)
			for j in local.size(): local[j]-=start
			slices.append({vertices=start,end=v,indices=first,last=t,bounds=box,local=local})
		mesh.set_meta("slices",slices)
		# [FICTIONAL] The same packed source feeds the first ray build,
		# impact split and moving cloth without a GPU readback.
		mesh.set_meta(&"yard_data",data)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	var error = ResourceSaver.save(mesh, OUT + subdir + file.get_basename() + ".res", ResourceSaver.FLAG_COMPRESS)
	assert(error == OK)
	return ni / 3
