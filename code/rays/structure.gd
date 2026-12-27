extends RefCounted
# [FICTIONAL] Game environment and presentation model. Values are artistic approximations.

# Render-thread half of the scene. The very same vertex and index buffers
# supply traversal and the surface normal at the secondary hit.
const INPUT = RenderingDevice.BUFFER_CREATION_DEVICE_ADDRESS_BIT | RenderingDevice.BUFFER_CREATION_ACCELERATION_STRUCTURE_BUILD_INPUT_READ_ONLY_BIT
const STRIDE = 32
# Inline queries have no hit shader. Godot still requires a nonempty range:
# one geometry per BLAS, record offset zero in the low 32 bits.
const INLINE_RANGE = 1 << 32

class Shape:
	var vertices:RID
	var indices:RID
	var blas:RID
	var positions:int
	var triangles:int
	var painted_count=0

	func build(rd:RenderingDevice, mesh:Dictionary):
		var geom = RDAccelerationStructureGeometry.new()
		geom.vertex_count = mesh.vertices.size()
		geom.vertex_stride = 12
		geom.vertex_format = RenderingDevice.DATA_FORMAT_R32G32B32_SFLOAT
		geom.index_count = mesh.indices.size()
		geom.flags = RenderingDevice.ACCELERATION_STRUCTURE_GEOMETRY_OPAQUE_BIT
		var stream=mesh.vertices.to_byte_array()
		if not mesh.paint.is_empty():
			if mesh.paint.size()!=geom.vertex_count*32: return false
			stream.append_array(mesh.paint)
			painted_count=geom.vertex_count
		vertices = rd.vertex_buffer_create(stream.size(),stream,INPUT)
		indices = rd.index_buffer_create(geom.index_count,RenderingDevice.INDEX_BUFFER_FORMAT_UINT32,mesh.indices.to_byte_array(),false,INPUT)
		geom.vertex_buffer = vertices
		geom.index_buffer = indices
		blas = rd.blas_create([geom],RenderingDevice.ACCELERATION_STRUCTURE_PREFER_FAST_TRACE_BIT)
		if not blas.is_valid() or rd.blas_build(blas)!=OK: return false
		positions = rd.buffer_get_device_address(vertices)
		triangles = rd.buffer_get_device_address(indices)
		return true

	func release(rd:RenderingDevice):
		if blas.is_valid(): rd.free_rid(blas)
		if vertices.is_valid(): rd.free_rid(vertices)
		if indices.is_valid(): rd.free_rid(indices)

var shapes = {}
var tlas:RID
var materials:RID
var _capacity = 0
var _instances:Array[RDAccelerationStructureInstance] = []
var _data = PackedByteArray()
var _colors = PackedColorArray()
var _bindings = PackedInt64Array()

func _reserve(rd:RenderingDevice, count:int):
	if count<=_capacity: return
	if tlas.is_valid(): rd.free_rid(tlas)
	if materials.is_valid(): rd.free_rid(materials)
	_capacity = maxi(128,nearest_po2(count))
	tlas = rd.tlas_create(_capacity,RenderingDevice.ACCELERATION_STRUCTURE_PREFER_FAST_BUILD_BIT)
	materials = rd.storage_buffer_create(_capacity*STRIDE)
	_data.resize(_capacity*STRIDE)
	_colors.resize(_capacity)
	_bindings.resize(_capacity)

func update(rd:RenderingDevice, additions:Array, retired:Array, views:Array) -> bool:
	for key in retired:
		shapes[key].release(rd)
		shapes.erase(key)
	for mesh in additions:
		var shape = Shape.new()
		shapes[mesh.key] = shape
		if not shape.build(rd,mesh): return false
	var count = views.size()
	if count==0: return true
	_reserve(rd,count)
	if not tlas.is_valid() or not materials.is_valid(): return false
	var moved = _instances.size()!=count
	var changed = false
	# [FICTIONAL] One key identifies one immutable geometry within this
	# field. Cache the paired geometry and mask on the rendering thread,
	# separately from position and tint, which can change every frame.
	var previous=_instances.size()
	if count<previous: _instances.resize(count)
	for i in range(previous,count):
		var fresh=RDAccelerationStructureInstance.new()
		fresh.id=i
		fresh.hit_sbt_range=INLINE_RANGE
		_instances.append(fresh)
		_bindings[i]=0
	for i in count:
		var item:Dictionary=views[i]
		var key:int=item.key
		var category:int=item.category
		var binding=(key<<8)|category
		var ref=_instances[i]
		if _bindings[i]!=binding:
			var shape:Shape=shapes[key]
			_bindings[i]=binding
			ref.blas=shape.blas
			ref.mask=category
			_data.encode_u64(i*STRIDE,shape.positions)
			_data.encode_u64(i*STRIDE+8,shape.triangles)
			# Negative tags address the painted attributes after positions.
			var tag=-shape.painted_count if shape.painted_count and category==1 else category
			_data.encode_float(i*STRIDE+28,tag)
			changed=true
			moved=true
		var pose:Transform3D=item.pose
		if ref.transform!=pose:
			ref.transform=pose
			moved=true
		var color:Color=item.tint
		if _colors[i]!=color:
			_colors[i]=color
			_data.encode_float(i*STRIDE+16,color.r)
			_data.encode_float(i*STRIDE+20,color.g)
			_data.encode_float(i*STRIDE+24,color.b)
			changed=true
	if changed and rd.buffer_update(materials,0,count*STRIDE,_data)!=OK: return false
	return not moved or rd.tlas_build(tlas,_instances)==OK

func release(rd:RenderingDevice):
	if tlas.is_valid(): rd.free_rid(tlas)
	if materials.is_valid(): rd.free_rid(materials)
	for shape in shapes.values(): shape.release(rd)
