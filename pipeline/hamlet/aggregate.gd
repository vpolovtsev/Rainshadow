extends SceneTree
# [FICTIONAL] Pack the two CC0 surveys and the chip field. The game assigns
# every vertex a newly computed support height and arrival on each collapse.
const INPUT="res://reference/fracture/"
const OUT="res://assets/structures/"
const SETS=["concrete_debris","rubble"]
const W=2048
const GRID=Vector2i(128,104)
var xyz=PackedVector3Array()
var uv=PackedVector2Array()
var stamp=PackedVector2Array()
var indices=PackedInt32Array()
var rng=RandomNumberGenerator.new()
var spin:Basis
var chip:Vector2
var mark:Vector2

func _map(path:String,kind:String,format:Image.Format):
	var image=Image.load_from_file(INPUT+path+"-"+kind+".jpg")
	assert(image and image.get_size()==Vector2i(W,W))
	image.convert(format)
	return image.get_data()

func _pack(name_key:String,shade:bool):
	var file=FileAccess.open(OUT+name_key+".dds",FileAccess.WRITE)
	file.store_buffer("DDS ".to_ascii_buffer())
	file.store_buffer(PackedInt32Array([
		124,0xA1007,W,W,W*W,0,12,0,0,0,0,0,0,0,0,0,0,0,
		32,4,0x30315844,0,0,0,0,0,0x401008,0,0,0,0,98,3,0,2,0]).to_byte_array())
	assert(file.get_position()==148)
	for source in SETS:
		var rgba:PackedByteArray=_map(source,"Diffuse" if shade else "nor_gl",Image.FORMAT_RGBA8)
		var alpha:PackedByteArray=_map(source,"AO" if shade else "Displacement",Image.FORMAT_L8)
		var rough:PackedByteArray=_map(source,"Rough",Image.FORMAT_L8) if not shade else PackedByteArray()
		for i in W*W:
			rgba[i*4+3]=alpha[i]
			if not shade: rgba[i*4+2]=rough[i]
		var surface=Image.create_from_data(W,W,false,Image.FORMAT_RGBA8,rgba)
		surface.generate_mipmaps()
		if surface.compress(Image.COMPRESS_BPTC)!=OK: return false
		file.store_buffer(surface.get_data())
	file.close()
	var probe=load(OUT+name_key+".dds")
	return probe is Texture2DArray and probe.get_width()==W and probe.get_layers()==SETS.size()

func _vertex(p:Vector2,local:Vector3):
	uv.append(p)
	stamp.append(mark)
	xyz.append(Vector3(p.x*24.-12.,.0,p.y*24.-12.)+local)

func _tiles(step:int):
	var out=PackedInt32Array()
	var stride=GRID.x+1
	for z in range(0,GRID.y,step):
		for x in range(0,GRID.x,step):
			var a=z*stride+x
			var b=a+step
			var c=a+step*stride
			var d=c+step
			if (x/step+z/step)%2: out.append_array(PackedInt32Array([a,b,d,a,d,c]))
			else: out.append_array(PackedInt32Array([a,b,c,c,b,d]))
	return out

func _chunk():
	chip=Vector2(rng.randf_range(.04,.96),rng.randf_range(.04,.96))
	var ticket=rng.randf()
	var brick=ticket<.28
	var board=ticket>.91
	var rebar=ticket>.976
	var amount=.39+.97*rng.randf()
	var size=Vector3(.109,.059,.059) if brick else Vector3(.095,.074,.074)
	if board: size=Vector3(.264,.023,.041)
	if rebar: size=Vector3(.306,.008,.008)
	size*=amount
	spin=Basis(Vector3.UP,TAU*rng.randf())*Basis(Vector3.BACK,rng.randf_range(-.63,.63))
	spin=spin*Basis(Vector3.RIGHT,rng.randf_range(-.76,.49))
	var corners=4 if board or brick else rng.randi_range(4,6)
	mark=Vector2(4. if rebar else (3. if board else (2. if brick else 1.)),rng.randf())
	var index=xyz.size()
	var neck=rng.randf_range(.39,.81) if not board else .97
	var tip=Vector3(rng.randf_range(-.37,.37),.0,rng.randf_range(-.58,.32))
	if board: tip*=.067
	for j in corners:
		var angle=TAU*(j+.5)/corners
		var xz=Vector3(cos(angle),.0,sin(angle))
		if brick or board: xz*=sqrt(2.)
		else: xz*=rng.randf_range(.56,1.4)
		var bevel=Vector3.UP*rng.randf_range(.43,1.18)
		if board: bevel.y=.547+rng.randf()*.19
		_vertex(chip,spin*((xz-Vector3.UP)*size))
		_vertex(chip,spin*((xz*neck+tip+bevel)*size))
		var a=index+j*2
		var b=index+((j+1)%corners)*2
		indices.append_array(PackedInt32Array([a,b,b+1,a,b+1,a+1]))
		if j>0 and j+1<corners:
			indices.append_array(PackedInt32Array([index+1,a+1,b+1,index,b,a]))

func _mesh():
	rng.seed=391170
	for z in GRID.y+1:
		for x in GRID.x+1: _vertex(Vector2(x,z)/Vector2(GRID),Vector3.ZERO)
	indices=_tiles(1)
	var near=_tiles(2)
	var far=_tiles(4)
	var grid=indices.size()
	for j in 1460:
		_chunk()
		if j==484: near.append_array(indices.slice(grid))
	var data=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=xyz
	data[Mesh.ARRAY_TEX_UV]=uv
	data[Mesh.ARRAY_TEX_UV2]=stamp
	data[Mesh.ARRAY_INDEX]=indices
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,[],{.031:near,.101:far})
	mesh.custom_aabb=AABB(Vector3(-17.,-5.,-17.),Vector3(34.,12.,34.))
	print("Aggregate skin / ",xyz.size()," vertices / ",indices.size()/3," faces / ",near.size()/3," / ",far.size()/3)
	return ResourceSaver.save(mesh,OUT+"aggregate.res",ResourceSaver.FLAG_COMPRESS)==OK

func _initialize():
	var ok=_mesh()
	if not "--geometry" in OS.get_cmdline_user_args():
		ok=ok and _pack("aggregate_color",true) and _pack("aggregate_surface",false)
	quit(0 if ok else 1)
