extends SceneTree
# [FICTIONAL] Glazing data for the complete, cut and falling versions of
# each facade. Add pane tags without touching the positions or UV mappings.
const BASE="res://assets/structures/"
const WORK="res://.work/glass41/"
const PARTS=["","open/","loose/"]
const GlassGroups=[1,6,15,16]
const FLAGS=Mesh.ARRAY_CUSTOM_RGBA8_UNORM<<Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT

func _extract(mesh:ArrayMesh):
	var m=mesh.surface_get_arrays(0)
	if not m[Mesh.ARRAY_TEX_UV2] or not m[Mesh.ARRAY_INDEX]: return []
	var indices=m[Mesh.ARRAY_INDEX]
	var list=[]
	for k in range(0,indices.size(),3):
		var id=indices[k]
		var tags=m[Mesh.ARRAY_TEX_UV2][id]
		if roundi(tags.x)%16!=12 or not roundi(tags.y) in GlassGroups: continue
		var tri=[]
		for j in 3:
			var i=indices[k+j]
			var p=m[Mesh.ARRAY_VERTEX][i]
			var n=m[Mesh.ARRAY_NORMAL][i]
			var uv=m[Mesh.ARRAY_TEX_UV][i]
			tri.append([p.x,p.y,p.z,n.x,n.y,n.z,uv.x,uv.y,tags.x,tags.y,i])
		list.append(tri)
	return list

func _survey():
	var inventory={}
	for item in DirAccess.get_files_at(BASE):
		if not item.ends_with(".res"): continue
		var mesh=load(BASE+item)
		if not mesh is ArrayMesh or not mesh.get_surface_count(): continue
		var panes=_extract(mesh)
		if panes.is_empty(): continue
		var key=item.get_basename()
		inventory[key]=[panes]
		for part in PARTS.slice(1):
			inventory[key].append(_extract(load(BASE+part+item)))
		print(key,"  glass triangles ",panes.size()," ",inventory[key][1].size()," ",inventory[key][2].size())
	var file=FileAccess.open(WORK+"survey.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(inventory))
	file.close()
	return inventory.size()>=21


const OUT=WORK+"staged/"

func _array():
	var path=OUT+"fractures.dds"
	var out=FileAccess.open(path,FileAccess.WRITE)
	out.store_buffer("DDS ".to_ascii_buffer())
	out.store_buffer(PackedInt32Array([
		124,0xA1007,512,512,512*512,0,10,0,0,0,0,0,0,0,0,0,0,0,
		32,4,0x30315844,0,0,0,0,0,0x401008,0,0,0,0,98,3,0,16,0]).to_byte_array())
	if out.get_position()!=148: return false
	var delta=0.
	var count=0
	for k in 16:
		var im=Image.load_from_file(WORK+"glass%02d.png"%k)
		if not im or im.get_size()!=Vector2i(512,512): return false
		im.convert(Image.FORMAT_RGBA8)
		im.generate_mipmaps()
		var source=im.get_data()
		if im.compress(Image.COMPRESS_BPTC)!=OK: return false
		out.store_buffer(im.get_data())
		if im.decompress()!=OK: return false
		var check=im.get_data()
		if check.size()!=source.size(): return false
		for j in range(0,512*512*4,4):
			delta+=abs(int(check[j])-int(source[j]))
			count+=1
	out.close()
	var test=load(path)
	print("R mean byte error ",delta/count)
	return test is Texture2DArray and test.get_layers()==16 and test.get_width()==512 and delta/count<3.

func _vec(data):
	return Vector3(data[0],data[1],data[2])

func _copy(key,section,frames,tags):
	var relative=PARTS[section]+key+".res"
	var source:ArrayMesh=load(BASE+relative)
	if source.get_surface_count()!=1: return false
	var arrays=source.surface_get_arrays(0)
	var labels=PackedByteArray()
	labels.resize(arrays[Mesh.ARRAY_VERTEX].size()*4)
	for pair in tags:
		var f=frames[int(pair[1])]
		var offset=int(pair[0])*4
		for i in 4: labels[offset+i]=f.tag[i]
		if section==0: f.stage=arrays[Mesh.ARRAY_COLOR][int(pair[0])].a
	arrays[Mesh.ARRAY_CUSTOM1]=labels
	var mesh=ArrayMesh.new()
	var flags=FLAGS
	if section==2: flags|=Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},flags)
	for tag in source.get_meta_list(): mesh.set_meta(tag,source.get_meta(tag))
	mesh.set_meta(&"glazing","[FICTIONAL] Authored pane layout and surface breakage")
	if ResourceSaver.save(mesh,OUT+relative,ResourceSaver.FLAG_COMPRESS)!=OK: return false
	var saved=load(OUT+relative)
	var rebuilt=saved.surface_get_arrays(0)
	for i in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2,Mesh.ARRAY_CUSTOM0,Mesh.ARRAY_CUSTOM1,Mesh.ARRAY_COLOR,Mesh.ARRAY_INDEX]:
		if arrays[i]!=rebuilt[i]:
			printerr("mismatch ",relative," stream ",i)
			return false
	return true

# [FICTIONAL] Only stationary, upward-facing ledges below 2.55 m. The
# creases in the roof and loose pieces never act as platforms for chips.
# Each 8 cm texel stores the highest support in centimetres above the base.
func _supports(arrays):
	var cover=PackedByteArray()
	cover.resize(256*256)
	var index=arrays[Mesh.ARRAY_INDEX]
	var pos=arrays[Mesh.ARRAY_VERTEX]
	var normal=arrays[Mesh.ARRAY_NORMAL]
	var surface=arrays[Mesh.ARRAY_TEX_UV2]
	for i in range(0,index.size(),3):
		var j=index[i]
		var p=pos[j]
		if normal[j].y<.97 or p.y<.06 or p.y>2.55: continue
		if roundi(surface[j].y) in [3,4,7,9,10,11,12,26]: continue
		var q=pos[index[i+1]]
		var r=pos[index[i+2]]
		if maxf(absf(q.y-p.y),absf(r.y-p.y))>.012: continue
		var a=Vector2(p.x,p.z)*12.5+Vector2(127.5,127.5)
		var b=Vector2(q.x,q.z)*12.5+Vector2(127.5,127.5)
		var c=Vector2(r.x,r.z)*12.5+Vector2(127.5,127.5)
		var area=(b-a).cross(c-a)
		if absf(area)<.42: continue
		var depth=mini(255,ceili((p.y+q.y+r.y)*100./3.))
		var low=Vector2i(a.min(b).min(c).ceil()).max(Vector2i.ZERO)
		var high=Vector2i(a.max(b).max(c).floor()).min(Vector2i(255,255))
		for z in range(low.y,high.y+1):
			for x in range(low.x,high.x+1):
				var point=Vector2(x,z)
				var u=(point-a).cross(c-a)/area
				var v=(b-a).cross(point-a)/area
				if u<-.00001 or v<-.00001 or u+v>1.00001: continue
				var k=x+z*256
				cover[k]=maxi(cover[k],depth)
	var heights={}
	for h in cover:
		if h: heights[h]=true
	var levels=heights.keys()
	levels.sort()
	levels.reverse()
	return {shelf=cover.compress(FileAccess.COMPRESSION_ZSTD),levels=PackedByteArray(levels)}

func _tops(keys):
	var table={}
	for key in keys:
		var pair=[]
		for folder in ["","open/"]:
			var data=load(BASE+folder+key+".res").surface_get_arrays(0)
			pair.append(_supports(data))
		print("Supports ",key," ",pair[0].levels.size()," / ",pair[1].levels.size())
		table[key]=pair
	return table

func _pack():
	for folder in PARTS: DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT+folder))
	if not _array(): return false
	var data=JSON.parse_string(FileAccess.get_file_as_string(WORK+"registration.json"))
	var pieces=JSON.parse_string(FileAccess.get_file_as_string(WORK+"facets.json"))
	if not data or not pieces: return false
	var table={}
	var chips=[]
	for pattern in pieces:
		var tile=[]
		for item in pattern:
			var points=PackedVector2Array()
			for point in item[2]: points.append(Vector2(point[0],point[1]))
			var indices=Geometry2D.triangulate_polygon(points)
			if indices.size()<3: return false
			tile.append({release=item[0]/255.,area=item[1],points=points,indices=indices})
		chips.append(tile)
	for key in data:
		var frames=[]
		for raw in data[key].frames:
			var id=raw[0]
			var planes=PackedVector2Array()
			for xy in raw[5]: planes.append(Vector2(xy[0],xy[1]))
			frames.append({tag=Vector4i(id[0],id[1],id[2],id[3]),stage=1.,kept=planes,
				pose=Transform3D(Basis(_vec(raw[2]),_vec(raw[3]),_vec(raw[4])),_vec(raw[1]))})
		for part in PARTS.size():
			if not _copy(key,part,frames,data[key].tags[part]): return false
		print(key," ",frames.size()," registered")
		table[key]=frames
	var file=FileAccess.open(OUT+"glass.bin",FileAccess.WRITE)
	file.store_var({notice="[FICTIONAL] Window layouts and falling chips",frames=table,facets=chips,tops=_tops(table.keys())})
	file.close()
	return table.size()>=21 and chips.size()==16

func _initialize():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(WORK))
	var good=_pack() if "pack" in OS.get_cmdline_user_args() else _survey()
	if not good: printerr("Could not register glazing")
	quit(0 if good else 1)
