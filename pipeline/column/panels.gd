extends SceneTree
# [FICTIONAL] Bake denser panels for close silhouettes. Leave source GLBs
# and all normal, UV, tint, tangent and material slots in their original order.
const Press=preload("res://pipeline/column/press.gd")
const OUT="res://.work/panels42/shaped/"
const Fleet=preload("res://code/column.gd")
var fleet=Fleet.new()

# The .glb importer packs an index using 16 bits for a short vertex stream.
# The denser stream may need a wider index. Rebuild explicitly and let
# ArrayMesh repack after subdivision.
func _levels(raw:Dictionary,original:PackedInt32Array,mid:PackedInt32Array,added:int) -> Dictionary:
	var lods={}
	var levels=raw.get("lods",[])
	if added>0:
		var step=.0175
		if not levels.is_empty(): step=minf(step,levels[0]*.93)
		if mid.size()>original.size() and mid.size()<original.size()+added:
			lods[minf(.006,step*.48)]=mid
		lods[step]=original
	for j in range(0,levels.size(),2):
		var bytes:PackedByteArray=levels[j+1]
		var ids:PackedInt32Array
		if raw.vertex_count>65536:
			ids=bytes.to_int32_array()
		else:
			ids.resize(bytes.size()/2)
			for k in ids.size(): ids[k]=bytes.decode_u16(2*k)
		lods[levels[j]]=ids
	return lods

# [FICTIONAL] The glazing's plain white colour channel is unused by paint.
# Store the local centre and one small pane ordinal there. Every original
# and inserted vertex of one light receives exactly the same four bytes.
func _panes(stream:Array,span:float) -> int:
	var groups=preload("res://pipeline/column/islands.gd").groups(stream)
	var tags=stream[Mesh.ARRAY_COLOR]
	var count=0
	for group in groups:
		var p:Vector3=group.box.get_center()
		if p.y<1.4: continue
		count+=1
		var tag=Color(p.x*.25+.5,p.y*.25,p.z/span+.5,count/255.)
		assert(tag.r>=0. and tag.r<=1. and tag.g<=1. and tag.b>=0. and tag.b<=1. and count<250)
		for v in group.faces: tags[v]=tag
	stream[Mesh.ARRAY_COLOR]=tags
	return count

func _bake(key:int) -> int:
	var source=fleet._mesh("body%d"%key)
	var raw=source.get("_surfaces")
	var result=ArrayMesh.new()
	var press=Press.new()
	press.mobile=true
	var old=0
	var new=0
	var verts=0
	var levels=0
	var mid=0
	var start=Time.get_ticks_msec()
	for i in source.get_surface_count():
		var mat=source.surface_get_material(i)
		var stream=source.surface_get_arrays(i)
		var packed=press._press(stream)
		if mat.resource_name.begins_with("glazing") or mat.resource_name=="visionUpper":
			var count=_panes(packed,14. if key==141 else 10.)
			assert(count>0)
			result.set_meta("guard_panes" if mat.resource_name=="visionUpper" else "panes",count)
		var a=stream[Mesh.ARRAY_INDEX]
		var b=packed[Mesh.ARRAY_INDEX]
		var lods=_levels(raw[i],a,press.half_density,b.size()-a.size())
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,packed,[],lods)
		result.surface_set_name(i,mat.resource_name)
		mid+=press.half_density.size()
		old+=a.size()
		new+=b.size()
		verts+=packed[Mesh.ARRAY_VERTEX].size()
		levels+=lods.size()
	result.set_meta(&"notice","[FICTIONAL] Cosmetic folds for moving vehicles")
	result.set_meta(&"body",key)
	var name=OUT+"body%d.res"%key
	var err=ResourceSaver.save(result,name,ResourceSaver.FLAG_COMPRESS)
	if err!=OK: return err
	print("Body ",key," ",old/3," > ",mid/3," > ",new/3," faces  ",verts," vertices  ",levels," levels  ",Time.get_ticks_msec()-start," ms  ",FileAccess.get_file_as_bytes(name).size()," bytes")
	return OK

# [FICTIONAL] Linear channels. Height and the two signed derivatives share
# the precise 128/255 neutral value. Each tile owns its entire mip chain.
func _pack() -> bool:
	var path=OUT+"creases.dds"
	var work="res://.work/panels42/"
	var out=FileAccess.open(path,FileAccess.WRITE)
	if out==null: return false
	out.store_buffer("DDS ".to_ascii_buffer())
	out.store_buffer(PackedInt32Array([
		124,0xA1007,512,512,512*512,0,10,0,0,0,0,0,0,0,0,0,0,0,
		32,4,0x30315844,0,0,0,0,0,0,0,0,0,0,98,3,0,16,0]).to_byte_array())
	if out.get_position()!=148: return false
	var delta=Vector4.ZERO
	var maximum=0
	for k in 16:
		var im=Image.load_from_file(work+"fold%02d.png"%k)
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
			for m in 4: delta[m]+=absi(check[j+m]-source[j+m])
			maximum=maxi(maximum,absi(check[j]-source[j]))
		im.clear_mipmaps()
		im.save_png(work+"unfold%02d.png"%k)
	out.close()
	var test=load(path)
	delta/=512.*512.*16.
	print("Mean byte error ",delta," maximum displacement error ",maximum)
	return test is Texture2DArray and test.get_layers()==16 and test.get_width()==512 and delta.x<2. and delta.w<3.

func _initialize():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var selected=OS.get_cmdline_user_args()
	if selected.has("pack"):
		quit(0 if _pack() else 1)
		return
	var total=0
	for group in [2,3,9,13,14,15]:
		for side in 4:
			var key=group*10+side
			if not selected.is_empty() and not selected.has(str(key)): continue
			var err=_bake(key)
			if err!=OK:
				push_error("Cannot save close panels for ",key," error ",err)
				quit(1)
				return
			total+=1
	print("Baked ",total," vehicle bodies")
	quit(0)
