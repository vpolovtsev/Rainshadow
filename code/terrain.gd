extends Node3D
# [FICTIONAL] Procedural world, surface response and animation use authored game values.

const Book = preload("res://code/book.gd")
const Ground = preload("res://code/sim/ground.gd")
const Rain=preload("res://code/terrain/rain.gd")
const Ruts=preload("res://code/terrain/ruts.gd")
const Surface = preload("res://code/terrain/surface.gdshader")
const Trench=preload("res://code/terrain/trench.gd")
const Shingle = preload("res://code/terrain/shingle.gd")
const DATA = "res://assets/terrain/"
const EXTENT = 1024
const CELLS = 4096 # 64 x 64 32m bins. Addressing shared with relief.gdshaderinc.
const SPLIT_AFTER = 12
const LAYERS = 21
const RESOLUTION = 64
const SPOIL_EDGE=512
const MIN_TILE=[16.,4.,2.]
# [FICTIONAL] Only the last split is conditional on an excavation.
# Match the near band in soil.gdshaderinc. The three metre margin covers
# the largest allowed two metre move before the next quadtree rebuild.
const BANK_DENSITY=.755
const GRADE = [0.76, 1.25, 0.46, 1.10, 0.93]
const DENSITY = [176.0, 235.0, 310.0]

# Open centrelines in XZ, for frontage, sign and path placement.
var lanes: Array[PackedVector2Array] = []
var earth_revision := 0
var _yards = PackedVector4Array()
var _region: int
var _grade: float
var _origin: Vector2
var _surface: ShaderMaterial
var ruts
var rain
signal grade_changed(bounds:Rect2)
signal contact_erased(at:Vector2,radius:float,span:Vector2,yaw:float)
var _stones: MultiMeshInstance3D
var _contour: Image
var _parcels: Image
var _network: ImageTexture
var _roads_cpu = PackedByteArray()
var _contacts
var city
var _elevation: ImageTexture
var _cover: ImageTexture
var _work_map: ImageTexture
var _spoil: Image
var _mounds: ImageTexture
static var _forms: Image
static var _profiles: ImageTexture
var _paving: Array[PackedVector4Array] = []
var _gravel: Array[PackedVector4Array] = []
var _bench: Array[PackedVector4Array] = []
var _work = {}
var _subwork = {}
var _work_dirty = false
var _preview_host:WeakRef
var _preview_cells:Dictionary={}
var _patch: PlaneMesh
var _pool: Array[MeshInstance3D] = []
var _active = 0
var _quality = 1
var _reflections=true
var _last = Vector3.INF
var _density = DENSITY[1]


func setup(sim) -> void:
	_region = sim.cfg.region
	_grade = GRADE[_region]
	var rng = RandomNumberGenerator.new()
	rng.seed = int(sim.cfg.seed) * 47 + 7591
	_origin = Vector2(rng.randi_range(0, 2047), rng.randi_range(0, 2047))
	_contour = _map("contours.bin", Image.FORMAT_RH)
	_parcels = _map("parcels.bin", Image.FORMAT_RGBA8)
	_elevation = ImageTexture.create_from_image(_contour)
	_cover = ImageTexture.create_from_image(_parcels)
	_layout(sim)
	_index_network(sim.ground.spokes,sim.ground.roads.course)
	_work_map = ImageTexture.create_from_image(_table(Image.FORMAT_RGBAF, CELLS + 256))
	_spoil = Image.create_from_data(SPOIL_EDGE,SPOIL_EDGE,false,Image.FORMAT_RG8,FileAccess.get_file_as_bytes(DATA+"spoil.bin"))
	_mounds = ImageTexture.create_from_image(_spoil)
	_prepare_forms()
	_prepare_contacts()
	_surface = ShaderMaterial.new()
	_surface.shader = Surface
	bind_relief(_surface)
	ruts=Ruts.new()
	ruts.bind(_surface)
	_surface.set_shader_parameter("rut_grain",Ruts.grain())
	var loam = Image.create_from_data(2048,2048,false,Image.FORMAT_RGBA8,FileAccess.get_file_as_bytes(DATA+"loam.bin"))
	loam.generate_mipmaps()
	_surface.set_shader_parameter("spoil_slope",ImageTexture.create_from_image(loam))
	var survey = _map("survey.bin", Image.FORMAT_RGBA8)
	survey.generate_mipmaps()
	_surface.set_shader_parameter("survey", ImageTexture.create_from_image(survey))
	var erosion = Image.create_from_data(2048, 2048, true, Image.FORMAT_BPTC_RGBA,
		FileAccess.get_file_as_bytes(DATA + "weathering.bin"))
	_surface.set_shader_parameter("weathering", ImageTexture.create_from_image(erosion))
	if Book.weather(sim.cfg)==2: collect_rain()
	_surface.set_shader_parameter("winter", Book.weather(sim.cfg) == 3)
	_surface.set_shader_parameter("freight_yard",sim.orbit.works)
	_scans()
	_patch = PlaneMesh.new()
	_patch.size = Vector2.ONE
	_patch.subdivide_width = RESOLUTION - 1
	_patch.subdivide_depth = RESOLUTION - 1
	_patch.material = _surface
	_stones = Shingle.new()
	add_child(_stones)
	_stones.setup(self, _surface.get_shader_parameter("photos"), rng,sim.orbit.works)
	quality(_quality)
	_place_patches(Vector3(0, 350, 0))


# [FICTIONAL] A catalogue study uses private height history and immutable
# assets from deployment. Publish through the existing texture so stones,
# vegetation and the ground all read the same temporary surface. The owner
# republishes its untouched history when leaving the study.
func study_from(source):
	_quality=source._quality
	_reflections=source._reflections
	_region=source._region
	_grade=source._grade
	_origin=source._origin
	_contour=source._contour
	_parcels=source._parcels
	city=source.city
	_roads_cpu=source._roads_cpu
	_bench=source._bench
	_paving=source._paving
	_gravel=source._gravel
	_spoil=source._spoil
	_surface=source._surface
	_work_map=source._work_map
	_preview_host=weakref(source)
	_work=source._work.duplicate(true)
	_subwork=source._subwork.duplicate(true)
	_prepare_forms()
	_prepare_contacts()
	if source.rain: collect_rain()

func collect_rain():
	if rain: return
	rain=Rain.new()
	add_child(rain)
	rain.setup(self,_reflections)


func surround(sim, growth) -> void:
	# The floor keeps its leaf mould after a tree falls, just like the ferns.
	_surface.set_shader_parameter("shelter", growth.common.get_shader_parameter("shelter"))
	_surface.set_shader_parameter("cloudlets", growth.common.get_shader_parameter("cloudlets"))
	_surface.set_shader_parameter("clearings", growth.map)
	_surface.set_shader_parameter("field_span", float(growth.span))
	var highlands = preload("res://code/terrain/hinterland.gd").new()
	add_child(highlands)
	highlands.setup(sim, self, growth, _surface)


func _map(file: String, format: int) -> Image:
	return Image.create_from_data(2048, 2048, false, format, FileAccess.get_file_as_bytes(DATA + file))


func _scans() -> void:
	# Interleaved sRGB+AO and linear XZ-normal+roughness+relief arrays, each
	# including the entire prefiltered mip chain. No runtime image processing.
	var f = FileAccess.open(DATA + "surfaces.bin", FileAccess.READ)
	var layer_size = int(f.get_length() / (LAYERS * 2))
	var colors: Array[Image] = []
	var details: Array[Image] = []
	for i in LAYERS:
		colors.append(Image.create_from_data(1024, 1024, true, Image.FORMAT_BPTC_RGBA, f.get_buffer(layer_size)))
		details.append(Image.create_from_data(1024, 1024, true, Image.FORMAT_BPTC_RGBA, f.get_buffer(layer_size)))
	var photos = Texture2DArray.new()
	var detail = Texture2DArray.new()
	photos.create_from_images(colors)
	detail.create_from_images(details)
	_surface.set_shader_parameter("photos", photos)
	_surface.set_shader_parameter("detail", detail)


func _layout(sim) -> void:
	_yards.append(Vector4(0, 0, _base(Vector2.ZERO), 30.0))
	# Flatten the remote loading bay with the same CPU, native and
	# shader bench data used under the platform.
	var works=sim.orbit.works
	_yards.append(Vector4(works.x,works.y,_base(works),14.9))
	for yard: Vector4 in sim.ground.yards:
		yard.z = _base(Vector2(yard.x,yard.y))
		_yards.append(yard)
	lanes=sim.ground.roads.lanes


func _table(format: int, entries: int) -> Image:
	return Image.create_empty(256, (entries + 255) >> 8, false, format)


func _cell(p: Vector2) -> int:
	return clampi(floori(p.x / 32.0) + 32, 0, 63) + (clampi(floori(p.y / 32.0) + 32, 0, 63) << 6)


func _bin(segment: Vector4, buckets: Array[PackedVector4Array], radius: float, point: bool = false) -> void:
	var a = Vector2(segment.x, segment.y)
	var b = a if point else Vector2(segment.z, segment.w)
	var lower = _cell(a.min(b) - Vector2.ONE * radius)
	var upper = _cell(a.max(b) + Vector2.ONE * radius)
	for z in range(lower >> 6, (upper >> 6) + 1):
		for x in range(lower & 63, (upper & 63) + 1):
			var center = Vector2(x * 32 - 1008, z * 32 - 1008)
			if a != b and center.distance_to(Geometry2D.get_closest_point_to_segment(center, a, b)) > radius + 22.63:
				continue
			buckets[x + z * 64].append(segment)


func _index_network(spokes: PackedVector4Array, course:Dictionary) -> void:
	_paving.resize(CELLS)
	_gravel.resize(CELLS)
	_bench.resize(CELLS)
	for line in spokes:
		_bin(line, _paving, 20.0)
	for lane in lanes:
		for i in range(1, lane.size()):
			var a = lane[i - 1]
			var b = lane[i]
			_bin(Vector4(a.x, a.y, b.x, b.y), _gravel, 19.0)
	for yard in _yards:
		_bin(yard, _bench, yard.w + 32.0, true)
	var entries = CELLS
	if _region==2:
		city=preload("res://code/terrain/city_plan.gd").new()
		city.prepare(spokes,lanes)
		entries+=city.CELLS
	for i in CELLS:
		entries += 2*_paving[i].size() + _gravel[i].size() + _bench[i].size()
	var data = _table(Image.FORMAT_RGBAF, entries)
	var offset = CELLS
	if city:
		city.write(data,offset)
		offset+=city.CELLS
	for i in CELLS:
		var b = offset + 2*_paving[i].size()
		var c = b + _gravel[i].size()
		var d = c + _bench[i].size()
		if d == offset:
			continue
		data.set_pixel(i & 255, i >> 8, Color(offset, b, c, d))
		for line:Vector4 in _paving[i]:
			var mark=course[line]
			data.set_pixel(offset & 255,offset >> 8,Color(line.x,line.y,line.z,line.w))
			offset+=1
			data.set_pixel(offset & 255,offset >> 8,Color(mark.x,mark.y,0.,0.))
			offset+=1
		for lines in [_gravel[i], _bench[i]]:
			for line: Vector4 in lines:
				data.set_pixel(offset & 255, offset >> 8, Color(line.x, line.y, line.z, line.w))
				offset += 1
	_roads_cpu=data.get_data()
	_network = ImageTexture.create_from_image(data)


# [FICTIONAL] Optional CPU mirror of the same four map buffers. A
# catalogue view needs its own cut list, even when its textures are shared.
# The script path remains executable for comparisons and portable builds.
func _prepare_contacts():
	_contacts=null
	if _roads_cpu.is_empty() or "--script-ground" in OS.get_cmdline_user_args(): return
	if not ClassDB.class_exists(&"RainshadowSurface"): return
	var local=ClassDB.instantiate(&"RainshadowSurface")
	if not local or not local.prepare(_origin,_region,_grade,_roads_cpu,
			_contour.get_data(),_forms.get_data(),_spoil.get_data()): return
	for cell in _work:
		for change in _work[cell]:
			if not local.append_cut(cell,change): return
	_contacts=local

# [FICTIONAL] The chart shows the original survey. Exclude edits and
# runtime contacts even when the same parcel is visible in the 3D world.
func bind_chart(material:ShaderMaterial):
	material.set_shader_parameter("rs_network",_network)
	material.set_shader_parameter("rs_elevation",_elevation)
	material.set_shader_parameter("rs_cover",_cover)
	material.set_shader_parameter("rs_origin",_origin)
	material.set_shader_parameter("rs_grade",_grade)
	material.set_shader_parameter("rs_region",_region)
	material.set_shader_parameter("survey",_surface.get_shader_parameter("survey"))
	# Original canopy print. This texture is immutable even after tree cuts.
	material.set_shader_parameter("groves",_surface.get_shader_parameter("shelter"))
	material.set_shader_parameter("canopy_width",_surface.get_shader_parameter("field_span"))


func bind_relief(material: ShaderMaterial) -> void:
	material.set_shader_parameter("rs_network", _network)
	material.set_shader_parameter("rs_earthworks", _work_map)
	material.set_shader_parameter("rs_mounds",_mounds)
	material.set_shader_parameter("rs_forms",_profiles)
	material.set_shader_parameter("rs_elevation", _elevation)
	material.set_shader_parameter("rs_cover", _cover)
	material.set_shader_parameter("rs_origin", _origin)
	material.set_shader_parameter("rs_grade", _grade)
	material.set_shader_parameter("rs_region", _region)


func _base(p: Vector2) -> float:
	var at = p + _origin
	var x = floori(at.x)
	var z = floori(at.y)
	var u = at.x - x
	var v = at.y - z
	var x0 = x & 2047
	var z0 = z & 2047
	var x1 = (x + 1) & 2047
	var z1 = (z + 1) & 2047
	var north = lerpf(_contour.get_pixel(x0, z0).r, _contour.get_pixel(x1, z0).r, u)
	var south = lerpf(_contour.get_pixel(x0, z1).r, _contour.get_pixel(x1, z1).r, u)
	return lerpf(north, south, v) * _grade


func tillage(p: Vector2) -> float:
	if _region != 0:
		return 0.0
	var at = p + _origin
	return _parcels.get_pixel(roundi(at.x) & 2047, roundi(at.y) & 2047).g


# Signed metres from the edge of either road, saturated at the outer verge.
func verge(p: Vector2) -> float:
	return _contacts.verge(p) if _contacts else _verge_script(p)

func _verge_script(p:Vector2) -> float:
	var slot = _cell(p)
	var paved = Ground.paved_distance(p,_paving[slot],_bench[slot])
	var nearest = minf(16.,paved-3.5)
	for line in _gravel[slot]:
		var q = Geometry2D.get_closest_point_to_segment(p, Vector2(line.x, line.y), Vector2(line.z, line.w))
		nearest = minf(nearest, p.distance_to(q) - 2.7)
	return nearest


func road(p: Vector2) -> float:
	return 1.0 - smoothstep(0.0, 0.6, verge(p))


# [FICTIONAL] Scaled, remixed landform relief. Keep the same pixel centers
# and discrete rotations in relief.gdshaderinc. One shared atlas per process.
static func _prepare_forms():
	if _forms: return
	_forms=Image.create_from_data(1024,1024,false,Image.FORMAT_RGBAH,FileAccess.get_file_as_bytes(DATA+"forms.bin"))
	_profiles=ImageTexture.create_from_image(_forms)

static func _variant(change:Vector4) -> int:
	var x=floori(change.x*8.)
	var z=floori(change.y*8.)
	return ((x*73) ^ (z*137) ^ ((x+z*13)>>3) ^ (x>>6)) & 127

static func _form(delta:Vector2, tag:int) -> Color:
	if tag&64: delta=Vector2(delta.y,delta.x)
	if tag&16: delta.x=-delta.x
	if tag&32: delta.y=-delta.y
	var u=(tag&3)*256+127.5+delta.x*80.
	var v=((tag>>2)&3)*256+127.5+delta.y*80.
	var x=floori(u)
	var y=floori(v)
	var a=_forms.get_pixel(x,y).lerp(_forms.get_pixel(x+1,y),u-x)
	var b=_forms.get_pixel(x,y+1).lerp(_forms.get_pixel(x+1,y+1),u-x)
	return a.lerp(b,v-y)

func _clods(p:Vector2) -> float:
	# Mirror the hardware's bilinear, repeating height lookup at pixel centres.
	var address = p*(SPOIL_EDGE/8.)-Vector2(.5,.5)
	var mask=SPOIL_EDGE-1
	var x = floori(address.x)
	var y = floori(address.y)
	var a = _spoil.get_pixel(x&mask,y&mask).r
	var b = _spoil.get_pixel((x+1)&mask,y&mask).r
	var c = _spoil.get_pixel(x&mask,(y+1)&mask).r
	var d = _spoil.get_pixel((x+1)&mask,(y+1)&mask).r
	return lerpf(lerpf(a,b,address.x-x),lerpf(c,d,address.x-x),address.y-y)-.5

func height(p: Vector2) -> float:
	return _contacts.height(p) if _contacts else _height_script(p)

func _height_script(p:Vector2) -> float:
	var cell = _cell(p)
	var yard_edge = 32.0
	var bench = 0.0
	for yard in _bench[cell]:
		var distance = p.distance_to(Vector2(yard.x, yard.y)) - yard.w
		if distance < yard_edge:
			yard_edge = distance
			bench = yard.z
	var y = bench
	if yard_edge > 0.0:
		var edge = _verge_script(p)
		var ground = _base(p)
		if edge < 8.3:
			ground += 0.11 * (1.0 - smoothstep(-3.4, 0.85, edge))
			if _region == 2:
				if edge>.05 and edge<2.42:
					var dip=city.ramp(p) if city else .0
					ground += (.115-.103*dip) * smoothstep(0.05, 0.37, edge) * (1.0 - smoothstep(1.85, 2.42, edge))
			else:
				ground -= 0.36 * (1.0 - smoothstep(0.0, 1.75, absf(edge - 2.4)))
			ground += 0.115 * (1.0 - smoothstep(0.0, 2.7, absf(edge - 5.6)))
		y = lerpf(bench, ground, smoothstep(0.0, 30.0, yard_edge))
	return y+_depth_script(p,cell) if _work.has(cell) else y

# Return signed displacement alone for objects that inherit the old grade.
func cut_depth(p:Vector2,cell:int=-1) -> float:
	return _contacts.cut_depth(p) if _contacts and cell<0 else _depth_script(p,cell)

func _depth_script(p:Vector2,cell:int=-1) -> float:
	if cell<0: cell=_cell(p)
	var excavation = 0.
	var channel=.0
	var rough = 0.
	if _work.has(cell):
		var changes:PackedVector4Array
		if _subwork.has(cell):
			var slot=(floori(p.x*.25)&7)+((floori(p.y*.25)&7)<<3)
			changes=_subwork[cell][slot]
		else:
			changes=_work[cell]
		for change: Vector4 in changes:
			if change.z<.0:
				var bank=Trench.profile(Trench.offset(change,p))
				channel+=bank.x*change.w
				rough=maxf(rough,bank.y*minf(1.,change.w*Trench.STAGES))
				continue
			var delta = (p - Vector2(change.x, change.y)) * change.z
			if delta.length_squared() > 2.34: continue
			var profile=_form(delta,_variant(change))
			rough=maxf(rough,profile.b*smoothstep(0.,.32,change.w))
			excavation+=profile.r*change.w
	# Restoring a position over an earlier cut cannot deepen it forever.
	excavation+=clampf(channel,-Trench.DEPTH,.337)
	if rough > 0.: excavation += rough*.163*_clods(p)
	# Repeated impacts break down the lip without digging an infinite shaft.
	return clampf(excavation,-1.85,.58)


# [FICTIONAL] Shallow pressure affects feet and running gear only. Keep
# the structural elevation and the long-range field grid independent.
func soft_ground(p:Vector2) -> float:
	var cell=_cell(p)
	var road_edge=Ground.paved_distance(p,_paving[cell],_bench[cell])-3.5
	var soft=smoothstep(.015,.69,road_edge)
	if soft>.001:
		for line in _gravel[cell]:
			var q=Geometry2D.get_closest_point_to_segment(p,Vector2(line.x,line.y),Vector2(line.z,line.w))
			soft=minf(soft,.26+.74*smoothstep(2.51,3.,p.distance_to(q)))
	return soft

func prepare_plot(p:Vector2,span:Vector2,yaw:float):
	if rain: rain.clear_plot(p,span,yaw)
	if ruts: ruts.clear_plot(p,span,yaw)
	contact_erased.emit(p,0.,span,yaw)

func _exit_tree():
	if ruts: ruts.clear()

func support_revision(p:Vector2) -> Vector2i:
	return Vector2i(earth_revision,ruts.surface_version(p) if ruts else 0)

func tread_height(p:Vector2) -> float:
	var y=height(p)
	if ruts and not ruts.pages.is_empty():
		y+=ruts.offset(p)
	return y

func stamp(p: Vector2, radius: float, depth: float) -> void:
	if radius <= 0. or depth <= 0.: return
	_prepare_forms()
	earth_revision += 1
	if rain: rain.stamp(p,radius,depth)
	if ruts: ruts.erase(p,radius*1.16)
	contact_erased.emit(p,radius*1.16,Vector2.ZERO,0.)
	var change = Vector4(p.x, p.y, 1.0 / radius, depth)
	# The last nonzero texel ends before 1.53 radii, including its filter.
	var reach = Vector2.ONE * radius * 1.53
	_add_change(p,reach,change)


# [FICTIONAL] Each construction advance adds a fraction of a continuous
# channel. Keep earth after the defences collapse. There is no dependency
# on the lifetime of the building node or on which camera created it.
func dig(p:Vector2,yaw:float,share:float):
	if share<=.0 or not p.is_finite() or not is_finite(yaw): return
	earth_revision+=1
	prepare_plot(p,Vector2(10.42,4.41),yaw)
	_add_change(p,Vector2.ONE*Trench.REACH,Trench.record(p,yaw,minf(1.,share)))


func _add_change(p:Vector2,reach:Vector2,change:Vector4):
	if _quality>0 and _last.is_finite() and Vector2(_last.x,_last.z).distance_squared_to(p)<pow(reach.x+18.,2):
		_last=Vector3.INF
	var low = _cell(p - reach)
	var high = _cell(p + reach)
	for z in range(low >> 6, (high >> 6) + 1):
		for x in range(low & 63, (high & 63) + 1):
			var cell = x + (z << 6)
			if not _work.has(cell):
				_work[cell] = PackedVector4Array()
			_work[cell].append(change)
			_index_change(cell,change)
			if _contacts and not _contacts.append_cut(cell,change): _contacts=null
	_work_dirty = true
	grade_changed.emit(Rect2(p-reach,reach*2.))


# [FICTIONAL] Only crowded 32 m cells need a second level. Keep the
# parent history for ray-tile invalidation. Child runs preserve stamp order.
func _index_change(cell:int,change:Vector4) -> void:
	var first=_work[cell].size()==SPLIT_AFTER
	if first:
		var bins:Array[PackedVector4Array]=[]
		bins.resize(64)
		_subwork[cell]=bins
	elif not _subwork.has(cell):
		return
	var buckets:Array[PackedVector4Array]=_subwork[cell]
	var origin=Vector2(((cell&63)-32)*32.,((cell>>6)-32)*32.)
	if first:
		for old:Vector4 in _work[cell]: _put_change(buckets,origin,old)
	else:
		_put_change(buckets,origin,change)


func _put_change(bins:Array[PackedVector4Array],origin:Vector2,change:Vector4) -> void:
	var local=Vector2(change.x,change.y)-origin
	var reach=Trench.REACH if change.z<.0 else 1.53/change.z
	var low=Vector2i(((local-Vector2.ONE*reach)*.25).floor()).clampi(0,7)
	var high=Vector2i(((local+Vector2.ONE*reach)*.25).floor()).clampi(0,7)
	for z in range(low.y,high.y+1):
		for x in range(low.x,high.x+1):
			var q=local-Vector2(x*4.,z*4.)
			if q.distance_squared_to(q.clampf(0.,4.))<=reach*reach:
				bins[x+(z<<3)].append(change)


func _stamp_table() -> Image:
	# .xy holds a range of records. A positive .z redirects a dense
	# cell to the corresponding block of 8 x 8 child ranges.
	var data=PackedVector4Array()
	data.resize(CELLS)
	for key in _work:
		var head=data.size()
		if _subwork.has(key):
			var bins:Array[PackedVector4Array]=_subwork[key]
			data[key]=Vector4(0.,0.,head,0.)
			data.resize(head+64)
			for i in 64:
				if bins[i].is_empty(): continue
				var offset=data.size()
				data[head+i]=Vector4(offset,offset+bins[i].size(),0.,0.)
				data.append_array(bins[i])
		else:
			var items:PackedVector4Array=_work[key]
			data[key]=Vector4(head,head+items.size(),0.,0.)
			data.append_array(items)
	var rows=(data.size()+255)>>8
	data.resize(rows*256)
	return Image.create_from_data(256,rows,false,Image.FORMAT_RGBAF,data.to_byte_array())


func _publish_stamps() -> void:
	# One publication per rendered frame. Materials keep the same texture.
	var data=_stamp_table()
	if _work_map.get_height() == data.get_height():
		_work_map.update(data)
	else:
		_work_map.set_image(data)
	_work_dirty = false
	# The F4 preview publishes through the deployment texture. Its actual
	# quadtree belongs to the host and must refine the same temporary cuts.
	if _preview_host:
		var host=_preview_host.get_ref()
		if host:
			host._preview_cells={grid=_work,bins=_subwork}
			host._last=Vector3.INF
	elif not _preview_cells.is_empty():
		_preview_cells={}
		_last=Vector3.INF


func quality(level: int,reflections=true) -> void:
	_quality = level
	_reflections=reflections
	_density = DENSITY[level]
	if rain: rain.quality(level,reflections)
	_last = Vector3.INF
	if _surface:
		_surface.set_shader_parameter("quality", level)
		_surface.set_shader_parameter("density", _density)
		_stones.quality(level)


func update_view(camera: Camera3D, dt: float) -> void:
	if _work_dirty:
		_publish_stamps()
	var eye = camera.global_position
	if rain: rain.advance(eye,dt)
	if eye.distance_squared_to(_last) > 4.0:
		_place_patches(eye)
	_surface.set_shader_parameter("observer", eye)
	_stones.update_view(eye)


func _place_patches(eye: Vector3) -> void:
	_last = eye
	var used = _active
	_active = 0
	_tile(0.0, 0.0, EXTENT * 2.0)
	for i in range(_active, used):
		_pool[i].visible = false


# [FICTIONAL] Terminal quads cover either 4 or 2 metres. They lie wholly
# inside a 32 m work cell and a single 4 m child. Test the same footprint
# as rs_damage, keeping both sides when a cut touches a tile boundary.
func _bank_tile(x:float,z:float,half_size:float) -> bool:
	var cell=_cell(Vector2(x,z))
	var grid=_work if _preview_cells.is_empty() else _preview_cells.grid
	if not grid.has(cell): return false
	var bins=_subwork if _preview_cells.is_empty() else _preview_cells.bins
	var run:PackedVector4Array
	if bins.has(cell): run=bins[cell][(floori(x*.25)&7)+((floori(z*.25)&7)<<3)]
	else: run=grid[cell]
	for stamp_data:Vector4 in run:
		var dx=maxf(0.,absf(stamp_data.x-x)-half_size)
		var dz=maxf(0.,absf(stamp_data.y-z)-half_size)
		if stamp_data.z<.0:
			if dx*dx+dz*dz<=Trench.REACH*Trench.REACH: return true
		elif (dx*dx+dz*dz)*stamp_data.z*stamp_data.z<=2.341: return true
	return false

func _tile(x: float, z: float, size: float) -> void:
	var half_size = size * 0.5
	var dx = maxf(0.0, absf(_last.x - x) - half_size)
	var dz = maxf(0.0, absf(_last.z - z) - half_size)
	var dy = maxf(0.0, absf(_last.y) - 16.0)
	# Screen-local subdivision. The matching shader collapses new odd
	# vertices onto the parent lattice before the tile is retired.
	var spacing = half_size / RESOLUTION
	var smallest:float=MIN_TILE[_quality]
	var cut=size==smallest and _quality>0
	var boost = BANK_DENSITY if cut else (1.43 if spacing < .25 else 1.)
	if cut: dy=maxf(0.,absf(_last.y)-8.)
	var finer_radius = spacing * _density * boost + 3.
	var near_enough=dx*dx+dz*dz+dy*dy<finer_radius*finer_radius
	if near_enough and (size>smallest or (cut and _bank_tile(x,z,half_size))):
		var quarter = half_size * 0.5
		_tile(x - quarter, z - quarter, half_size)
		_tile(x + quarter, z - quarter, half_size)
		_tile(x - quarter, z + quarter, half_size)
		_tile(x + quarter, z + quarter, half_size)
		return
	if _active == _pool.size():
		var patch = MeshInstance3D.new()
		patch.mesh = _patch
		patch.custom_aabb = AABB(Vector3(-0.5, -20.0, -0.5), Vector3(1, 40, 1))
		add_child(patch)
		_pool.append(patch)
	var node = _pool[_active]
	node.transform = Transform3D(Basis.from_scale(Vector3(size, 1, size)), Vector3(x, 0, z))
	node.visible = true
	_active += 1
