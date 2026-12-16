extends RefCounted
# [FICTIONAL] A game support network derived from the rendering cuts.
# Indices are local to a model and shared by its rigid pieces, snow and
# lighting. The shared copy never contains live damage.
const PATH="res://assets/structures/bonds/"
const STRIDE=16
static var library={}
var count=0
var bonds=0
var key:String
var points=PackedVector3Array()
var half=PackedVector3Array()
var location={}
var properties=PackedFloat32Array()
var links=PackedInt32Array()
var weight=PackedFloat32Array()
var starts=PackedInt32Array()
var rooted=PackedInt32Array()
var mass=PackedFloat32Array()
var initial=PackedFloat32Array()
var order=PackedInt32Array()
var level=PackedInt32Array()
var height=.0
var breadth=.0
var raw:PackedByteArray
var network=PackedByteArray()
var shelves:PackedByteArray
var decks:PackedInt32Array
var ranges:PackedInt32Array
var vertices=PackedVector3Array()
var indices=PackedInt32Array()

static func fetch(model:String):
	if not library.has(model):
		var graph=new()
		graph.read(model)
		library[model]=graph
	return library[model]

func read(model:String):
	key=model
	raw=FileAccess.get_file_as_bytes(PATH+key+".bin")
	assert(raw.slice(0,4).get_string_from_ascii()=="RSB3")
	count=raw.decode_u32(4)
	bonds=raw.decode_u32(8)
	var first=12+count*STRIDE*4
	assert(count>0 and raw.size()==first+bonds*6)
	properties=raw.slice(12,first).to_float32_array()
	points.resize(count)
	half.resize(count)
	mass.resize(count)
	for j in count:
		var i=j*STRIDE
		var p=Vector3(properties[i],properties[i+1],properties[i+2])
		points[j]=p
		half[j]=Vector3(properties[i+4],properties[i+5],properties[i+6])
		location[p]=j
		height=maxf(height,p.y+half[j].y)
		breadth=maxf(breadth,Vector2(p.x,p.z).length())
		if properties[i+15]>.5: rooted.append(j)
		var surface=properties[i+3]
		mass[j]=(.09+pow(surface,.73))*(1.-.66*properties[i+14])
	assert(location.size()==count and not rooted.is_empty())
	# A packed neighbour list keeps propagation linear in the number
	# of joins and visits each end in a stable order.
	starts.resize(count+1)
	for at in range(first,raw.size(),6):
		starts[raw.decode_u16(at)+1]+=1
		starts[raw.decode_u16(at+2)+1]+=1
	for i in count: starts[i+1]+=starts[i]
	links.resize(bonds*2)
	weight.resize(bonds*2)
	var cursor=starts.duplicate()
	for at in range(first,raw.size(),6):
		var a=raw.decode_u16(at)
		var b=raw.decode_u16(at+2)
		var hold=raw.decode_u16(at+4)*.001
		links[cursor[a]]=b
		links[cursor[b]]=a
		var rise=clampf(points[a].y-points[b].y,-1.,1.)
		weight[cursor[a]]=hold*(1.16+rise)
		weight[cursor[b]]=hold*(1.16-rise)
		cursor[a]+=1
		cursor[b]+=1
	if not "--script-ground" in OS.get_cmdline_user_args() and ClassDB.class_exists(&"RainshadowSurface"):
		if ClassDB.class_has_method(&"RainshadowSurface",&"floor_load"):
			network=PackedInt32Array([count,links.size(),rooted.size()]).to_byte_array()
			network.append_array(starts.to_byte_array())
			network.append_array(links.to_byte_array())
			network.append_array(rooted.to_byte_array())
			network.append_array(mass.to_byte_array())
			network.append_array(weight.to_byte_array())
	var rest=PackedFloat32Array()
	rest.resize(count)
	var stable=load_path(rest)
	initial=stable.load
	order=stable.path
	level=stable.depth
	assert(order.size()==count)
	_plates()

func _plates():
	var file=FileAccess.get_file_as_bytes("res://assets/structures/plates/"+key+".bin")
	assert(file.size()>=16 and file.slice(0,4).get_string_from_ascii()=="RSP1" and file.decode_u32(4)==count)
	var bytes=file.decode_u32(8)*4
	var length=bytes+file.decode_u32(12)*4
	assert(length<8388608 and bytes>=4097*4)
	var data=file.slice(16).decompress(length,FileAccess.COMPRESSION_DEFLATE)
	shelves=data.slice(0,bytes)
	decks=shelves.to_int32_array()
	ranges=data.slice(bytes).to_int32_array()
	assert(ranges[count]==ranges.size() and decks[4096]==decks.size())

# The high half records local height in 1/1024 steps. The low half
# is the owner. Test the highest intact level below this moving point.
func seat(p:Vector3,remaining:PackedByteArray,lift=.13) -> int:
	var x=floori(p.x/.375+32.)
	var z=floori(p.z/.375+32.)
	if x<0 or x>=64 or z<0 or z>=64: return -1
	var j=x+z*64
	for at in range(decks[j],decks[j+1]):
		var floor_key=decks[at]
		if (floor_key>>16)>(p.y+lift)*1024.: continue
		if remaining[floor_key&65535]: return floor_key
	return -1

func aim(ray:Vector3,end:Vector3,held:PackedByteArray,visible_mesh=null):
	if vertices.is_empty():
		var mesh=visible_mesh if visible_mesh else load("res://assets/structures/loose/"+key+".res")
		var a=mesh.surface_get_arrays(0)
		vertices=a[Mesh.ARRAY_VERTEX]
		indices=a[Mesh.ARRAY_INDEX]
	var best=ray.distance_squared_to(end)
	var found=null
	var nearby=[]
	for j in count:
		if held and not held[j]: continue
		var h=half[j]+Vector3.ONE*.003
		var clip=AABB(points[j]-h,h*2.).intersects_segment(ray,end)
		if clip!=null: nearby.append(Vector2(ray.distance_squared_to(clip),float(j)))
	nearby.sort()
	for broad in nearby:
		if broad.x>best+.001: break
		var j=int(broad.y)
		for slot in range(ranges[j],ranges[j+1],2):
			for k in range(ranges[slot],ranges[slot+1],3):
				var hit=Geometry3D.segment_intersects_triangle(ray,end,vertices[indices[k]],vertices[indices[k+1]],vertices[indices[k+2]])
				if hit==null: continue
				var sq=ray.distance_squared_to(hit)
				if sq<best:
					best=sq
					found=hit
	return found

func load_path(wear:PackedFloat32Array,portable=false):
	if not portable and not network.is_empty():
		var local=ClassDB.instantiate(&"RainshadowSurface")
		var data:PackedByteArray=local.floor_load(network,wear.to_byte_array())
		if data.size()==count*12+4:
			var n=data.decode_u32(0)
			var first=count*4+4
			return {load=data.slice(4+count*8).to_float32_array(),depth=data.slice(4,first).to_int32_array(),
				path=data.slice(first,first+n*4).to_int32_array()}
	# Find all paths back to the foundation. Distance from the ground
	# gives an acyclic order, including arches and horizontal spans.
	var depth=PackedInt32Array()
	depth.resize(count)
	depth.fill(-1)
	var path=PackedInt32Array()
	path.resize(count)
	var n=0
	for j in rooted:
		if wear[j]>=1.: continue
		depth[j]=0
		path[n]=j
		n+=1
	var ptr=0
	while ptr<n:
		var j=path[ptr]
		ptr+=1
		for k in range(starts[j],starts[j+1]):
			var m=links[k]
			if depth[m]>=0 or wear[m]>=1.: continue
			depth[m]=depth[j]+1
			path[n]=m
			n+=1
	path.resize(n)
	var load_at=mass.duplicate()
	for i in range(n-1,-1,-1):
		var j=path[i]
		var dst=depth[j]-1
		if dst<0: break
		var support=.0
		for k in range(starts[j],starts[j+1]):
			var m=links[k]
			if depth[m]==dst: support+=weight[k]*(1.-.69*wear[m])
		var share=load_at[j]/maxf(.00001,support)
		for k in range(starts[j],starts[j+1]):
			var m=links[k]
			if depth[m]==dst: load_at[m]+=share*weight[k]*(1.-.69*wear[m])
	return {load=load_at,depth=depth,path=path}
