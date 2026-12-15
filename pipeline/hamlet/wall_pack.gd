extends SceneTree
# [FICTIONAL] Store the hand-authored wall skins and breaking faces.
const WORK="res://.work/walls51/"
const OUT="res://assets/structures/chips/"
const CUSTOM=Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
const NORMAL=[Vector3.FORWARD,Vector3.RIGHT,Vector3.BACK,Vector3.LEFT]
const BASE=[0,1,4,3,6]
var cuts=0
var pivots=[]

func _mesh(key:String):
	var f=FileAccess.open(WORK+key+".bin",FileAccess.READ)
	var n=f.get_32()
	var count=f.get_32()
	var custom=f.get_32()
	var a=[]
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX]=f.get_buffer(n*12).to_vector3_array()
	a[Mesh.ARRAY_NORMAL]=f.get_buffer(n*12).to_vector3_array()
	a[Mesh.ARRAY_TEX_UV]=f.get_buffer(n*8).to_vector2_array()
	a[Mesh.ARRAY_TEX_UV2]=f.get_buffer(n*8).to_vector2_array()
	a[Mesh.ARRAY_COLOR]=f.get_buffer(n*16).to_color_array()
	if custom:
		var data=f.get_buffer(n*16).to_float32_array()
		a[Mesh.ARRAY_CUSTOM0]=data
		var centres=PackedVector4Array()
		for i in range(0,data.size(),4):
			var index=floori(data[i+3])
			if index<centres.size(): continue
			if index!=centres.size(): return false
			centres.append(Vector4(data[i],data[i+1],data[i+2],data[i+3]-index))
		if centres.size()>128 or centres.is_empty(): return false
		pivots.append(centres)
	a[Mesh.ARRAY_INDEX]=f.get_buffer(count*4).to_int32_array()
	if f.get_position()!=f.get_length(): return false
	var m=ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,[],{},CUSTOM if custom else 0)
	if m.get_surface_count()!=1: return false
	if ResourceSaver.save(m,OUT+key+".res",ResourceSaver.FLAG_COMPRESS)!=OK: return false
	print("Stored ",key,"  ",n," vertices ",count/3," faces")
	return true

func _scan(name:String):
	var f=FileAccess.open(OUT+name+".dds",FileAccess.WRITE)
	f.store_buffer("DDS ".to_ascii_buffer())
	f.store_buffer(PackedInt32Array([
		124,0xA1007,1024,1024,1024*1024,0,11,0,0,0,0,0,0,0,0,0,0,0,
		32,4,0x30315844,0,0,0,0,0,0x401008,0,0,0,0,98,3,0,5,0]).to_byte_array())
	if f.get_position()!=148: return false
	for i in 5:
		var im=Image.create_from_data(1024,1024,false,Image.FORMAT_RGBA8,FileAccess.get_file_as_bytes(WORK+name+str(i)+".rgba"))
		if not im: return false
		im.generate_mipmaps()
		if im.compress(Image.COMPRESS_BPTC)!=OK: return false
		f.store_buffer(im.get_data())
	f.close()
	var probe=load(OUT+name+".dds")
	return probe is Texture2DArray and probe.get_layers()==5

func _spots():
	var docs=JSON.parse_string(FileAccess.get_file_as_string(WORK+"sockets.json"))
	var plans={}
	for name in docs:
		plans[name]=[]
		for p in docs[name]:
			var pos=Vector3(p[0],p[1],p[2])
			var n=NORMAL[int(p[4])]
			var kind=BASE.find(int(p[5]))
			if kind<0 or p[3]>.85 or p[3]<.187: return false
			var at=Transform3D(Basis(Vector3.UP.cross(n),Vector3.UP,n).scaled_local(Vector3.ONE*p[3]),pos)
			var layout=Vector4(p[6],p[7],p[8]*p[3],p[9]*p[3])
			var tint=Vector3(p[10]*p[10],p[11]*p[11],p[12]*p[12])
			plans[name].append({uv=layout,tint=tint,at=at,side=int(p[4]),kind=kind,r=float(p[3]),back=pos.z>.0})
			cuts+=1
	var f=FileAccess.open(OUT+"spots.bin",FileAccess.WRITE)
	f.store_var(plans)
	f.close()
	print("Mounted ",cuts," cuts in ",plans.size()," walls")
	return cuts>400 and plans.size()==21

func _initialize():
	DirAccess.make_dir_recursive_absolute(OUT)
	var ok=_spots()
	if not "mesh" in OS.get_cmdline_user_args():
		ok=ok and _scan("mortar") and _scan("grit")
	var atlas=FileAccess.get_file_as_bytes(WORK+"cuts.bin")
	if atlas.size()!=1280*1280*4: ok=false
	var dest=FileAccess.open(OUT+"cuts.bin",FileAccess.WRITE)
	dest.store_buffer(atlas)
	dest.close()
	for stem in ["rim","fall"]:
		for j in 15: ok=ok and _mesh(stem+"%02d"%j)
	var shapes=FileAccess.open(OUT+"pivots.bin",FileAccess.WRITE)
	shapes.store_var(pivots)
	shapes.close()
	print("PASS chips" if ok else "FAIL wall data")
	quit(0 if ok else 1)
