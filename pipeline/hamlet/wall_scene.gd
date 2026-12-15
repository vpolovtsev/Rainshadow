extends SceneTree
# [FICTIONAL] Export the same wall, window attributes, fitted break and
# per-shard motion data that the player submits in the inspection scene.
const Hamlet=preload("res://code/hamlet.gd")
const WORK="res://.work/walls51/"
var town=Hamlet.new()
var store=town.chips

var haze=preload("res://code/atmos/billows.gd").new()

func fog(time):
	var animation=[]
	for i in 96:
		var frame=[]
		var now=time+i/24.-.79
		for cloud in haze.plumes:
			var t=now-cloud.start
			if t<=0. or t>cloud.span: continue
			haze._place(cloud,t)
			var ink=cloud.packet
			if ink.g<=.003: continue
			frame.append([cloud.position.x,cloud.position.y,cloud.position.z,cloud.size.x,cloud.size.y,ink.r,ink.g,ink.b,ink.a])
		animation.append(frame)
	return animation

func _initialize(): call_deferred("shoot")
func height(_v): return .0

static func included(mesh,key):
	var a=mesh.surface_get_arrays(0)
	var stream=FileAccess.open(WORK+key+".mesh",FileAccess.WRITE)
	stream.store_32(a[Mesh.ARRAY_VERTEX].size())
	stream.store_32(a[Mesh.ARRAY_INDEX].size())
	for id in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2,Mesh.ARRAY_COLOR]:
		stream.store_buffer(a[id].to_byte_array())
	var extra=a[Mesh.ARRAY_CUSTOM0]
	if extra==null: extra=a[Mesh.ARRAY_CUSTOM1]
	if extra is PackedFloat32Array:
		stream.store_buffer(extra.to_byte_array())
	elif extra is PackedByteArray:
		var values=PackedFloat32Array()
		values.resize(extra.size())
		for i in extra.size(): values[i]=extra[i]/255.
		stream.store_buffer(values.to_byte_array())
	stream.store_buffer(a[Mesh.ARRAY_INDEX].to_byte_array())
	stream.close()

static func xyz(v):
	return [v.x,v.y,v.z]

func shoot():
	DirAccess.make_dir_recursive_absolute(WORK)
	root.add_child(town)
	town._material.shader=Hamlet.Masonry
	town.windows.prepare(town._material,1)
	town._terrain=self
	store.prepare(town._material)
	store.released.connect(haze.flake)
	haze.level(2)
	var layer=FileAccess.open(WORK+"dust.raw",FileAccess.WRITE)
	layer.store_buffer(FileAccess.get_file_as_bytes(haze.PATH).decompress(haze.STRIDE*haze.LAYERS,FileAccess.COMPRESSION_DEFLATE))
	layer.close()
	var designs={}
	for art in 15:
		included(store.rims[art],"rim%d"%art)
		included(store.falling[art],"fall%d"%art)
	for key in store.plans:
		var node=town.street_mesh(town._model(key))
		included(node.mesh,key)
		var spot=store.choose(node,0,null,.0,true)
		var poses=[]
		for variant in 3:
			var time=11.*(variant+1)
			haze.clear()
			haze.climate=2 if spot.kind==3 else 0
			store.apply(town,node,spot,0,false,time,false,variant)
			store.update(time)
			var event=store.active[0]
			var tag=store.marks(node)[0]
			var src=store.times
			var times=src.get_region(Rect2i(0,event.row,128,1)).get_data()
			times.append_array(src.get_region(Rect2i(0,store.MAX_ACTIVE+event.row,128,1)).get_data())
			var addr=tag.address
			var uv=event.node.get_instance_shader_parameter(&"face_uv")
			var ink=event.node.get_instance_shader_parameter(&"face_tone")
			poses.append({clouds=fog(time),chart=[uv.x,uv.y,uv.z,uv.w],tone=xyz(ink),art=tag.art,address=[addr.x,addr.y,addr.z,addr.w],times=times.to_float32_array()})
			store.update(time+7.)
			store.clear(node)
		var basis=spot.at.basis
		designs[key]={center=xyz(spot.at.origin),x=xyz(basis.x),y=xyz(basis.y),n=xyz(basis.z),radius=spot.r,kind=spot.kind,side=spot.side,poses=poses}
		print(key," ",spot.kind," ",spot.r," ",spot.at.origin," ",spot.side)
		node.free()
	var stream=FileAccess.open(WORK+"shots.json",FileAccess.WRITE)
	stream.store_string(JSON.stringify(designs,"",true,true))
	stream.close()
	town.free()
	print("PASS 21 facade buffers")
	quit()
