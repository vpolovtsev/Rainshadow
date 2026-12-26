extends SceneTree
# [FICTIONAL] Preserve filtered native mip chains, one BC7 layer per
# physical surface. Split colour from vectors to avoid sRGB conversion
# of the normal map and the two auxiliary channels.
const SRC="res://.work/cover98/plates/"
const OUT="res://assets/field/"
const COUNT=18

func _initialize():
	DirAccess.make_dir_recursive_absolute(OUT)
	_pack_dds("paint",2048,12)
	_pack_dds("detail",1024,11)
	quit()


func _pack_dds(label:String,edge:int,mips:int):
	var path=OUT+label+".dds"
	var out=FileAccess.open(path,FileAccess.WRITE)
	out.store_buffer("DDS ".to_ascii_buffer())
	out.store_buffer(PackedInt32Array([
		124,0xA1007,edge,edge,edge*edge,0,mips,0,0,0,0,0,0,0,0,0,0,0,
		32,4,0x30315844,0,0,0,0,0,0x401008,0,0,0,0,
		98,3,0,COUNT,0]).to_byte_array())
	assert(out.get_position()==148)
	for i in COUNT:
		var data=FileAccess.get_file_as_bytes(SRC+"%s%d.rgba"%[label,i])
		var im=Image.create_from_data(edge,edge,true,Image.FORMAT_RGBA8,data)
		assert(im.get_mipmap_count()==mips-1)
		var result=im.compress(Image.COMPRESS_BPTC)
		assert(result==OK and im.get_format()==Image.FORMAT_BPTC_RGBA)
		out.store_buffer(im.get_data())
		print(label," ",i+1," / ",COUNT)
	out.close()
	var packed=load(path)
	assert(packed is Texture2DArray and packed.get_layers()==COUNT and packed.get_width()==edge)
	print("PASS ",label," BC7 ",packed.get_width(),"x",packed.get_height(),"x",packed.get_layers())
