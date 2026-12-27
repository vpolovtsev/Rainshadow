extends RefCounted
# [FICTIONAL] Game environment and presentation model. Values are artistic approximations.

# A gatherer belongs to one valley and one lifetime of the renderer's BLAS cache.
# Only value types and immutable geometry cross the render-thread boundary.
const Book = preload("res://code/book.gd")
const Passage = preload("res://code/hamlet/passage.gd")
const HARD = 1
const GROUND = 2
const SOFT = 4
const LEAVES = Color(.058,.086,.032)
const STONE = Color(.186, .155, .123)
const CLOTH = Color(.089, .085, .052)
const SOIL = [Color(.091,.101,.047), Color(.066,.074,.036), Color(.131,.122,.085),
	Color(.254,.177,.098), Color(.111,.096,.071)]
const TILE = 16

var additions: Array = []
var instances: Array = []
var retired: Array = []
var _serial = 0
var _keys = {}
var _mobile = {}
var _plans = {}
var _deposits = {}
var _furniture = {}
var _falling = preload("res://code/rays/falling.gd").new()
var _ruins = []
var _partial={}
var _landed=[]
var _levels = {}
var _pressed={}
var _terrain
var _clock = 0.
var _street = []
var _edits = {}
var _fronts = []
var _old_edges=[]
var _study_edges={}
var _ranged = []
var _local_props=[]
var _prop_eye=Vector3.INF
var _street_eye = Vector3.INF
var _bound = false
var _eye: Vector3
var _tread_key = 0
var _body_key = 0
var _joints = PackedInt32Array()
var _shapes: Array[Transform3D] = []
var _grids = {}
var _tiles = {}
var _ground_id=0
var _pending = []
var _anchor = Vector3.INF
var _view = Vector2.INF
var _flat = 0
var _soil: Color

func gather(game, include_ground:bool,trace=null) -> void:
	additions = []
	instances = []
	retired = _old_edges
	_old_edges=[]
	_eye = game.camera.global_position
	_clock = game.hamlet.clock
	_terrain = game.studies.earth.field if game.studies and game.studies.earth_mode else game.terrain
	if not _bound:
		_bind(game.hamlet)
		_soil = Color(.47,.51,.54) if Book.weather(game.sim.cfg) == 3 else SOIL[game.sim.cfg.region]
	if include_ground: _ground(_terrain, game.camera)
	if game.hamlet.outdoors: game.hamlet.outdoors.gather(self,_eye)
	_streets(game.hamlet)
	instances.append_array(_street)
	_frontages()
	_edges(game.hamlet.toppled)
	for item in game.hamlet.furniture.falling.values():
		if _near(item.node): instances.append(_masonry(item.node))
	_preview_edges(game.studies.earth.rows if game.studies and game.studies.earth_mode else null)
	_falling.gather(self,game.hamlet.panels,_clock)
	_falling.settled(self,_landed)
	for heap in _ruins:
		if is_instance_valid(heap) and _near(heap): _deposit(heap)
	# Reuse immutable street records only with identical camera position.
	# Geometry changes invalidate the list even during a held frame.
	if _prop_eye!=_eye:
		_local_props.clear()
		_prop_eye=_eye
		for prop in _ranged:
			if _eye.distance_squared_to(prop.center)<=prop.range2: _local_props.append(prop.draw)
	instances.append_array(_local_props)
	for child in game.port.get_children():
		if child is Node3D and not child is Light3D and _near(child):
			_rigid(child)
	if game.studies: _study(game.studies)
	if trace: trace.split(8)
	var company = game.company
	if not company.is_visible_in_tree(): return
	_cover(company.garrisons)
	for id in company.frames:
		var frame = company.frames[id]
		if not frame.active or not _near(frame.node): continue
		if frame.sample.building:
			_building(frame.node)
		else:
			_actor(frame.node, frame.sample)
	for entry in company.fallen.entries:
		var distance=_eye.distance_squared_to(entry.center())
		if distance<96.*96.: _person(entry.actor,distance)
	for root in company.remains:
		if _near(root): _rigid(root)
	_prime_plates()

func _study(study):
	if study.earth_mode:
		if study.earth.model: _actor(study.earth.model,study.earth.subject)
	elif study.site:
		# [FICTIONAL] The K wall-finish view carries a bare shell. It
		# has no progress, production, interior damage or crew state.
		# Use the same finished courses as an unbroken street facade.
		if study.site.phase==8:
			if study.model.visible: _architecture(instances,study.model,false)
			return
		if study.site.party: _actor(study.site.party,study.site.party_unit)
		if study.site.dressing: _cover(study.site.dressing)
		if study.site.phase==3 and study.site.order<6:
			if study.model.visible: _building(study.model)
			if is_instance_valid(study.site.rubble): _falling.settled(self,[study.site.rubble])
		elif study.site.fallen:
			if study.site.rubble.visible: _deposit(study.site.rubble)
			if study.model.wreck and study.model.wreck.visible: _deposit(study.model.wreck)
		elif study.model.visible: _building(study.model)
	else: _actor(study.model, study.actor)

func _building(site):
	_architecture(instances,site,site.damage>=.65,site.stage,site.activity)
	if is_instance_valid(site.wreck) and not site.wreck.has_meta(&"deposit") and site.wreck.is_visible_in_tree():
		_deposit(site.wreck)
	if site.worksite:
		var job=site.worksite
		if _eye.distance_squared_to(site.global_position) < 96.*96.:
			for part in job.props:
				_install(part,job.previous)
		if job.crew.visible: _actor(job.crew,{kind=0,count=job.crew.members.size()})
		if job.hoist and job.hoist.is_visible_in_tree():
			if _eye.distance_squared_to(job.hoist.global_position)<96.*96.:
				for part in job.hoist.parts: _install(part,job.previous)
			if job.hoist.crew.visible: _actor(job.hoist.crew,{kind=0,count=1})

func _cover(dressing) -> void:
	for room in dressing.signs.values():
		var d = room.center-Vector2(_eye.x,_eye.z)
		if d.length_squared()>135.*135.: continue
		var crew=room.delivery if room.delivery else room.get("returning")
		if crew and crew.is_visible_in_tree():
			var team=crew.crew
			_actor(team,{kind=0,count=team.members.size()})
		if room.has("bank"):
			# [FICTIONAL] Read the same work order and sloped seats as the
			# two instanced draws. No GPU-to-CPU transform readback.
			var rows=room.bank.rows
			for k in rows.size():
				var t=room.stage-float(k)/rows.size()
				if t<=.0: break
				var row=rows[k]
				var sack=room.parts[k%2]
				if not _near(sack): continue
				var pose=row.pose
				pose.origin+=pose.basis.y*((1.-smoothstep(.0,.034,t))*(.13+.0528*row.side))
				instances.append({key=_surface(sack.multimesh.mesh),pose=pose,tint=CLOTH,category=HARD})
			continue
		for piece in room.parts:
			if not _near(piece): continue
			if room.stage>=.811:
				instances.append({key=_surface(piece.mesh),pose=piece.global_transform,tint=CLOTH,category=HARD})
			else: _install(piece,room.stage)

# [FICTIONAL] Rigid pieces in a worksite share the same service interval.
# Keep a single immutable buffer for each interval. The open mesh cloth
# uses raster cutouts and must not cast a solid rectangle of darkness.
class Fitting:
	var start: float
	var stop: float
	var points = PackedVector3Array()
	var indices = PackedInt32Array()
	var key = 0
	var tint: Color

func _timings(mesh: Mesh) -> Array:
	var data = mesh.surface_get_arrays(0)
	var window: PackedVector2Array = data[Mesh.ARRAY_TEX_UV2]
	var layer: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var lookup = PackedInt32Array()
	lookup.resize(points.size())
	var groups = {}
	for i in range(0,indices.size(),3):
		var a=indices[i]
		if layer[a].x>3.5: continue
		var times=window[a]
		var section:Fitting=groups.get(times)
		if not section:
			section=Fitting.new()
			section.start=times.x
			section.stop=times.y
			section.tint=CLOTH if layer[a].x==1. else STONE
			groups[times]=section
		for j in range(i,i+3):
			var v=indices[j]
			if not lookup[v]:
				section.points.append(points[v])
				lookup[v]=section.points.size()
			section.indices.append(lookup[v]-1)
	return groups.values()

func _install(piece: MeshInstance3D, work: float) -> void:
	if not piece.is_visible_in_tree() or piece.is_queued_for_deletion(): return
	var mesh=piece.mesh
	if not _furniture.has(mesh): _furniture[mesh]=_timings(mesh)
	var delivery=piece.get_instance_shader_parameter(&"handoff")
	for section:Fitting in _furniture[mesh]:
		var pose=piece.global_transform
		if section.stop<1.99:
			var age=work-section.start
			var left=section.stop-work
			if age<0. or left<0.: continue
			var drop=.038 if delivery!=null and delivery>=-1. and absf(delivery-section.start)>.0001 else .21
			var lift=drop*pow(1.-smoothstep(0.,.03,age),2.)+.096*(1.-smoothstep(0.,.02,left))
			pose.origin+=pose.basis.y*lift
		if not section.key:
			section.key=_publish(section.points,section.indices)
			section.points=PackedVector3Array()
			section.indices=PackedInt32Array()
		instances.append({key=section.key,pose=pose,tint=section.tint,category=HARD})

func _near(node: Node3D) -> bool:
	return node.is_visible_in_tree() and not node.is_queued_for_deletion() and _eye.distance_squared_to(node.global_position) < 190.*190.

func _publish(vertices: PackedVector3Array, indices: PackedInt32Array, paint=PackedByteArray()) -> int:
	_serial += 1
	additions.append({key=_serial, vertices=vertices, indices=indices, paint=paint})
	return _serial

# [FICTIONAL] Keep authored colours, UVs and material tags in one immutable
# stream per building mesh. Never interpret a welded shadow mesh as a finish.
static func _paint_data(count:int,colors,coords,tags) -> PackedByteArray:
	if not colors or not coords or not tags: return PackedByteArray()
	if colors.size()!=count or coords.size()!=count or tags.size()!=count: return PackedByteArray()
	var payload:PackedByteArray=colors.to_byte_array()
	payload.append_array(coords.to_byte_array())
	payload.append_array(tags.to_byte_array())
	return payload

func _surface(mesh: Mesh, surface: int = 0) -> int:
	if not _keys.has(mesh): _keys[mesh] = {}
	var keys: Dictionary = _keys[mesh]
	if not keys.has(surface):
		# Imported rigid meshes have a position-only stream with welded seams.
		var source = mesh
		if mesh is ArrayMesh and mesh.shadow_mesh and mesh.shadow_mesh.get_surface_count() == mesh.get_surface_count():
			source = mesh.shadow_mesh
		if source.has_meta(&"ray_surfaces"):
			var ready=source.get_meta(&"ray_surfaces")[surface]
			keys[surface]=_publish(ready[0],ready[1])
			return keys[surface]
		# Reuse the exact CPU positions of newly draped paths and blocks.
		# The graphics thread may still be uploading these same triangles.
		if surface==0 and source.has_meta(&"street_surface"):
			var geometry=source.get_meta(&"street_surface")
			keys[surface]=_publish(geometry[0],geometry[1])
			return keys[surface]
		if surface==0 and _deposits.has(source):
			var streams=_deposits[source]
			keys[surface]=_publish(streams[0],streams[1])
			_deposits.erase(source)
			return keys[surface]
		var data=source.get_meta(&"yard_data") if source.has_meta(&"yard_data") else source.surface_get_arrays(surface)
		var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var indices = data[Mesh.ARRAY_INDEX]
		if indices == null or indices.is_empty():
			indices = PackedInt32Array(range(points.size()))
		var paint=PackedByteArray()
		if mesh==source and (mesh.has_meta(&"plot") or mesh.resource_path.begins_with("res://assets/structures/fittings/")):
			paint=_paint_data(points.size(),data[Mesh.ARRAY_COLOR],data[Mesh.ARRAY_TEX_UV],data[Mesh.ARRAY_TEX_UV2])
		keys[surface] = _publish(points, indices, paint)
	return keys[surface]

# Only traverse the opaque presentation roots. The survey glass, effect passes,
# growing forest, contact volumes and shader-generated exposure cards aren't solids.
class Part:
	var node: GeometryInstance3D
	var batch: MultiMesh
	var key: int
	var tint: Color

func _paint(mat: Material) -> Color:
	if mat is BaseMaterial3D:
		var tint = mat.albedo_color.srgb_to_linear()
		tint *= (.245 if mat.albedo_texture else .78) * (1. - .8*mat.metallic)
		tint.a = 1.
		return tint
	if mat is ShaderMaterial:
		match mat.shader.resource_path:
			"res://code/column/finish.gdshader":
				var coat = mat.get_shader_parameter(&"coat")
				if coat is Color and coat.get_luminance() > .01:
					return coat.srgb_to_linear().lerp(Color(.09,.076,.055), .43)
				return Color(.066,.067,.057)
			"res://code/column/scrap.gdshader": return Color(.052,.039,.031)
			"res://code/column/inside.gdshader": return Color(.026,.023,.021)
			"res://code/column/fittings.gdshader": return Color(.072,.061,.054)
			"res://code/column/rolling.gdshader": return Color(.054,.047,.037)
			"res://art/enamel.gdshader":
				var pigment: Color = mat.get_shader_parameter(&"pigment")
				var finish: Vector2 = mat.get_shader_parameter(&"response")
				return pigment.srgb_to_linear()*(.78-.62*finish.y)
	return Color(.125,.135,.137)

func _forget(id: int) -> void:
	_mobile.erase(id)

func _parts(root: Node3D) -> Array:
	var parts = []
	var nodes = root.find_children("*", "GeometryInstance3D", true, false)
	if root is GeometryInstance3D: nodes.append(root)
	for node: GeometryInstance3D in nodes:
		if node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF: continue
		if node.has_meta(&"open_run") or node.has_meta(&"track_contour"): continue
		var batch: MultiMesh
		var mesh: ArrayMesh
		if node is MultiMeshInstance3D and node.multimesh:
			batch = node.multimesh
			mesh = batch.mesh as ArrayMesh
		elif node is MeshInstance3D and node.mesh and not node.skin:
			# [FICTIONAL] Rigid reflections use the original welded silhouette.
			# The fine cosmetic surface has the same material and slot order.
			mesh = node.get_meta(&"rest_mesh",node.mesh) as ArrayMesh
		if not mesh: continue
		for i in mesh.get_surface_count():
			if mesh.surface_get_primitive_type(i) != Mesh.PRIMITIVE_TRIANGLES: continue
			if mesh.surface_get_format(i) & Mesh.ARRAY_FORMAT_BONES: continue
			var mat = node.material_override if batch else (node as MeshInstance3D).get_active_material(i)
			if mat is BaseMaterial3D and mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED: continue
			if mat is ShaderMaterial and mat.shader.resource_path not in ["res://code/column/finish.gdshader",
					"res://code/column/scrap.gdshader", "res://code/column/inside.gdshader",
					"res://code/column/rolling.gdshader", "res://code/column/fittings.gdshader",
					"res://code/drones/shell.gdshader",
					"res://code/flight/enamel.gdshader", "res://art/enamel.gdshader"]: continue
			var part = Part.new()
			part.node = node
			part.batch = batch
			part.key = _surface(mesh, i)
			part.tint = _paint(mat)
			parts.append(part)
	var id = root.get_instance_id()
	_mobile[id] = parts
	if not root.tree_exiting.is_connected(_forget.bind(id)):
		root.tree_exiting.connect(_forget.bind(id), CONNECT_ONE_SHOT)
	return parts

# [FICTIONAL] A chain of tread sections reuses one closed
# box in the query scene. The eight corners have no UV or normal seams.
func _tread_surface():
	if _tread_key: return
	var points=PackedVector3Array()
	for i in 8:
		points.append(Vector3(i&1,(i>>1)&1,(i>>2)&1)-Vector3(.5,.5,.5))
	var indices=PackedInt32Array([
		0,1,2, 2,1,3, 4,6,5, 5,6,7,
		0,2,4, 4,2,6, 1,5,3, 3,5,7,
		0,4,1, 1,4,5, 2,3,6, 6,3,7])
	_tread_key=_publish(points,indices)

func _rigid(root: Node3D) -> void:
	if root.has_meta(&"changed_geometry"):
		root.remove_meta(&"changed_geometry")
		_mobile.erase(root.get_instance_id())
	var parts = _mobile.get(root.get_instance_id())
	if parts == null: parts = _parts(root)
	for part: Part in parts:
		if not part.node.is_visible_in_tree(): continue
		var pose = part.node.global_transform
		var batch = part.batch
		if batch:
			# Rims follow the suspension. Belt links instead live on a GPU-only
			# contour; their instance transforms alone would pile them at the axle.
			var count = batch.visible_instance_count
			if count < 0: count = batch.instance_count
			for i in count:
				instances.append({key=part.key, pose=pose * batch.get_instance_transform(i), tint=part.tint, category=HARD})
		else:
			instances.append({key=part.key, pose=pose, tint=part.tint, category=HARD})

	if root is Ride and root.band and _eye.distance_squared_to(root.global_position)<52.*52.:
		_tread_surface()
		var frame=root.carriage.global_transform
		for link in root.band.chords(root):
			instances.append({key=_tread_key,pose=frame*link,tint=Color(.073,.064,.051),category=HARD})
	if root is Ride and root.broken and root.broken.is_visible_in_tree() and root.broken.ready_pose:
		var chain=root.broken
		if _eye.distance_squared_to(root.global_position)<108.*108.:
			_tread_surface()
			for link in chain.chords():
				instances.append({key=_tread_key,pose=chain.global_transform*link,tint=Color(.064,.051,.039),category=HARD})
	var tread=root.get_node_or_null(^"LooseTreads")
	if not tread or not tread.is_visible_in_tree() or not tread.ready_pose: return
	var distance=_eye.distance_squared_to(root.global_position)
	if distance>108.*108.: return
	_tread_surface()
	var pose=tread.global_transform
	for frame in tread.chords(distance>34.*34.):
		instances.append({key=_tread_key,pose=pose*frame,tint=Color(.029,.024,.021),category=HARD})

# [FICTIONAL] Prime only geometry of nearby, visible vehicle variants.
# A surface can be resident without a transform in the current scene.
# Its first real use keeps the very same key, even during queue drain.
const Ride=preload("res://code/column/ride.gd")
const Metal=preload("res://code/column/metal.gd")
var _plate_requests={}
var _plate_queue=[]
var _plate_first=0

func _request_plates(root):
	if not root is Ride or not root.salvage: return
	if _plate_requests.has(root.salvage) or _eye.distance_squared_to(root.global_position)>74.*74.: return
	_plate_requests[root.salvage]=true
	var pieces=Metal.parts(root.salvage)
	if root.sheet: pieces.append(root.sheet)
	if root.casing: pieces.append(root.casing)
	for part in pieces:
		if not part.has_meta(&"ray_surfaces"): continue
		for i in part.get_surface_count():
			_plate_queue.append([part,i])

func _prime_plates():
	# Leave heavy frames to the normal gather. Build at most three
	# previously unseen surfaces per frame, always with the CPU stream.
	if additions.size()>4 or _plate_queue.is_empty(): return
	var remaining=mini(3,5-additions.size())
	var end=mini(_plate_first+12,_plate_queue.size())
	while remaining>0 and _plate_first<end:
		var packet=_plate_queue[_plate_first]
		_plate_first+=1
		if _keys.has(packet[0]) and _keys[packet[0]].has(packet[1]): continue
		_surface(packet[0],packet[1])
		remaining-=1
	if _plate_first==_plate_queue.size():
		_plate_queue.clear()
		_plate_first=0

func _actor(root, sample) -> void:
	if sample.kind >= 2:
		_request_plates(root)
		_rigid(root)
		return
	var distance = _eye.distance_squared_to(root.global_position)
	if distance > 150.*150.: return
	for i in sample.count: _person(root.members[i],distance)

func _person(actor,distance:float):
	if actor.waiting or not actor.is_visible_in_tree(): return
	if distance < 43.*43. and actor.gear.model:
		var kit=actor.gear.model
		if kit.is_visible_in_tree():
			instances.append({key=_surface(kit.mesh),pose=kit.global_transform,tint=CLOTH,category=HARD})
		for item in actor.gear.accessories:
			if item.is_visible_in_tree():
				instances.append({key=_surface(item.mesh),pose=item.global_transform,tint=CLOTH,category=HARD})
	var rig: Skeleton3D = actor.rig
	if not _body_key: _fit(rig)
	var pose = rig.global_transform
	var count = _joints.size() if distance < 55.*55. else (10 if distance < 102.*102. else 6)
	for j in count:
		var bone = rig.get_bone_global_pose(_joints[j])
		instances.append({key=_body_key, pose=pose * bone * _shapes[j], tint=CLOTH, category=SOFT})

# The catalogue and field share one bind layout. Orient limb ellipsoids along
# the authored joint offsets, then use the live pose (including planted feet).
func _joint(rig: Skeleton3D, joint: StringName, center: Vector3, radius: Vector3, axis = Vector3.UP) -> void:
	_joints.append(rig.find_bone(joint))
	var basis = Basis(Quaternion(Vector3.UP, axis.normalized())).scaled_local(radius)
	_shapes.append(Transform3D(basis, center))

func _limb(rig: Skeleton3D, side: String, start: String, end: String, width: float) -> void:
	var span = rig.get_bone_rest(rig.find_bone(side + end)).origin
	_joint(rig, side + start, span*.5, Vector3(width, span.length()*.5 + width*.48, width), span)

func _fit(rig: Skeleton3D) -> void:
	var sphere = SphereMesh.new()
	sphere.radius = 1.
	sphere.height = 2.
	sphere.radial_segments = 10
	sphere.rings = 5
	_body_key = _surface(sphere)
	_joint(rig, "Chest", Vector3(0,.065,-.024), Vector3(.184,.248,.147))
	_joint(rig, "Head", Vector3(0,.044,-.013), Vector3(.108,.138,.115))
	_joint(rig, "Hips", Vector3(0,.065,-.012), Vector3(.176,.157,.125))
	_joint(rig, "Load", Vector3(0,-.159,.152), Vector3(.17,.203,.104))
	for side in ["L","R"]: _limb(rig, side, "Hip", "Knee", .091)
	for side in ["L","R"]:
		_limb(rig, side, "Knee", "Boot", .073)
		_joint(rig, side+"Boot", Vector3(0,-.026,.003), Vector3(.062,.065,.127))
	for side in ["L","R"]:
		_limb(rig, side, "Arm", "Elbow", .078)
		_limb(rig, side, "Elbow", "Hand", .062)
		_joint(rig, side+"Hand", Vector3(0,-.042,-.034), Vector3(.047,.081,.053))
		_joint(rig, side+"Toe", Vector3(0,-.005,.021), Vector3(.056,.034,.067))

func _invalidate() -> void:
	_street_eye = Vector3.INF

# [FICTIONAL] Broken courses get unique geometry only after the first cut.
# Retire replaced street meshes on the next gather. Shared gates remain.
func _changed_edge(previous:Mesh,node:MeshInstance3D):
	if node: _edited_prop(node)
	if previous.resource_path.is_empty() and _keys.has(previous):
		_old_edges.append_array(_keys[previous].values())
		_keys.erase(previous)

func _edges(falls):
	for entry in falls.pieces:
		# The open fabric grid changes every frame. Only publish its
		# settled triangles to the fixed hardware ray cache.
		if entry.has("awning") and not entry.awning.done: continue
		if _eye.distance_squared_to(entry.node.global_transform*entry.local)<144.*144.:
			instances.append(_masonry(entry.node))

func _preview_edges(plot):
	if not plot and _study_edges.is_empty(): return
	var active={}
	if plot:
		for node in plot.get_children():
			if not node is MeshInstance3D or not node.is_visible_in_tree() or node.is_queued_for_deletion(): continue
			# Stitched strips use world-space vertices and an identity transform.
			var focus=node.global_transform*node.mesh.get_aabb().get_center()
			if _eye.distance_squared_to(focus)>190.*190.: continue
			instances.append(_masonry(node))
			if node.mesh.resource_path.is_empty(): active[node.mesh]=true
	for mesh in _study_edges:
		if not active.has(mesh) and _keys.has(mesh):
			retired.append_array(_keys[mesh].values())
			_keys.erase(mesh)
	_study_edges=active

# [FICTIONAL] Loose stone is gathered separately. A worn path, pole or
# rebuilt hedge changes only one existing placement. A new building or
# other unclassified edit still rebuilds the full neighbourhood.
func _street_child(node:Node):
	if not node is MeshInstance3D or node.has_meta(&"downed_edge") or node.has_meta(&"shader_debris"): return
	if node.has_meta(&"local_street") or node.has_meta(&"street_fitting"):
		_edited_prop(node)
	else: _invalidate()

func _edited_prop(node:MeshInstance3D):
	if node: _edits[node.get_instance_id()]=node
	else: _invalidate()

func _prop(node:MeshInstance3D,bounds:AABB,limit:float):
	var draw=_masonry(node)
	draw.owner_id=node.get_instance_id()
	if limit>0. and limit<186.:
		_ranged.append({center=bounds.get_center(),range2=limit*limit,draw=draw})
	else: _street.append(draw)

func _streets(hamlet):
	if _street_eye.distance_squared_to(_eye)>16.*16.:
		_neighborhood(hamlet)
	elif not _edits.is_empty():
		_prop_eye=Vector3.INF
		_street=_street.filter(func(record): return not _edits.has(record.get("owner_id",0)))
		_ranged=_ranged.filter(func(record): return not _edits.has(record.draw.owner_id))
		for node in _edits.values():
			if not is_instance_valid(node) or not node.is_inside_tree(): continue
			if not node.is_visible_in_tree() or node.is_queued_for_deletion(): continue
			if node.has_meta(&"downed_post") and hamlet.furniture.falling.has(node.get_meta(&"street_fitting")): continue
			var box=node.global_transform*node.mesh.get_aabb()
			if _street_eye.distance_squared_to(_street_eye.clamp(box.position,box.end))<=202.*202.:
				_prop(node,box,node.visibility_range_end)
		_edits.clear()

func _bind(hamlet) -> void:
	_bound = true
	# [FICTIONAL] Sort the breached local shells during field load. The
	# GPU receives a course only once an actual building needs it. Keep
	# just the opaque points and faces of each matching rubble mound.
	for mesh in hamlet.panels.openings.values(): _plans[mesh]={1:_plan(mesh,true,false)}
	for key in hamlet._models:
		if key.begins_with("fittings/"):
			var mesh=hamlet._models[key]
			_plans[mesh]={1:_plan(mesh,true,false)}
	for mesh in hamlet.footing.profiles.values():
		var source=mesh.shadow_mesh if mesh.shadow_mesh else mesh
		var data=source.surface_get_arrays(0)
		_deposits[source]=[data[Mesh.ARRAY_VERTEX],data[Mesh.ARRAY_INDEX]]
	_falling.open()
	hamlet.child_entered_tree.connect(_street_child)
	hamlet.child_exiting_tree.connect(_street_child)
	hamlet.structure_changed.connect(_invalidate)
	hamlet.boundary_changed.connect(_changed_edge)
	hamlet.furniture.changed.connect(_edited_prop)
	for service in hamlet._services.values():
		if not service.span.visibility_changed.is_connected(_invalidate):
			service.span.visibility_changed.connect(_invalidate)

func _neighborhood(hamlet) -> void:
	_edits.clear()
	_street_eye = _eye
	_prop_eye=Vector3.INF
	_street = []
	_fronts = []
	_ranged = []
	_ruins = []
	_landed=[]
	var breached = {}
	for lot in hamlet._lots:
		# Lots may arrive after binding, including on a held frame.
		if not lot.node.child_entered_tree.is_connected(_street_child):
			lot.node.child_entered_tree.connect(_street_child)
			lot.node.child_exiting_tree.connect(_street_child)
		if lot.breached: breached[lot.node] = true
	var works = hamlet._models.get("works")
	for node: MeshInstance3D in hamlet.find_children("*", "MeshInstance3D", true, false):
		if not node.is_visible_in_tree() or node.is_queued_for_deletion() or node.get_parent().is_queued_for_deletion(): continue
		if node.has_meta(&"deposit"):
			_landed.append(node)
			continue
		if node.has_meta("loose_panels") or node.has_meta("collapsing") or node.has_meta("downed_edge") or node.has_meta(&"shader_debris"): continue
		if node.has_meta(&"downed_post") and hamlet.furniture.falling.has(node.get_meta(&"street_fitting")): continue
		# Street and path batches can have off-centre world-space vertices.
		var bounds = node.global_transform * node.mesh.get_aabb()
		var closest = _eye.clamp(bounds.position, bounds.end)
		var limit = node.visibility_range_end
		if _eye.distance_squared_to(closest) > 202.*202.: continue
		# Roof and entrance fittings inherit the parent shell's cut. Never
		# let a removed half continue to shadow the reopened footprint.
		if node.has_meta(&"exterior"):
			var shell=node.get_parent()
			if shell.has_meta(&"collapsing"): continue
			if breached.has(shell): _architecture(_street,node,true)
			else: _street.append(_masonry(node))
		elif node.has_meta("foundation"):
			_ruins.append(node)
		elif breached.has(node):
			_architecture(_street,node,true)
		elif node.mesh==works or node.mesh.has_meta(&"hinge"):
			# The fixed street can remain cached while one entry moves.
			var rest=[]
			if node.mesh==works: _architecture(rest,node,false)
			else: rest.append(_masonry(node))
			_fronts.append({node=node,rest=rest})
		else: _prop(node,bounds,limit)

func _frontages():
	for item in _fronts:
		var node=item.node
		if not is_instance_valid(node) or not node.is_visible_in_tree() or node.is_queued_for_deletion(): continue
		if node.has_meta(&"entry_motions"): _architecture(instances,node,false)
		else: instances.append_array(item.rest)

func _free_press(id:int):
	if _pressed.has(id):
		_old_edges.append(_pressed[id].key)
		_pressed.erase(id)

func _cover_mesh(node:MeshInstance3D)->int:
	var id=node.get_instance_id()
	var cached=_pressed.get(id)
	var sheet=node.get_meta(&"pressed")
	if cached:
		if cached.version==sheet.version: return cached.key
		retired.append(cached.key)
	else:
		node.tree_exiting.connect(_free_press.bind(id),CONNECT_ONE_SHOT)
	var hull=sheet.cover()
	var key=_publish(hull[0],hull[1])
	_pressed[id]={key=key,version=sheet.version}
	return key

func _outdated(id:int):
	_levels.erase(id)

# [FICTIONAL] The visible pile follows relief per fragment. Keep the ray
# mesh on a local best-fit slope without republishing it for every stamp.
func _deposit(node:MeshInstance3D) -> void:
	if node.is_queued_for_deletion() or not node.is_visible_in_tree(): return
	if node.has_meta("parked"):
		# The node follows the four new wheel heights as the shell settles.
		# Narrow the opaque ray proxy to its folded silhouette.
		var shell=node.global_transform
		var dent:Vector4=node.get_meta(&"fold")
		var crush=dent.w*smoothstep(.0,.21,_clock-dent.z)
		if node.has_meta(&"pressed"):
			instances.append({key=_cover_mesh(node),pose=shell,tint=Color(.119,.109,.091),category=HARD})
			return
		shell.basis.y*=1.-.217*crush
		shell.basis.x*=1.-.057*crush
		instances.append({key=_surface(node.mesh),pose=shell,tint=Color(.054,.047,.036),category=HARD})
		return
	var grown=smoothstep(.22,.71,_clock-float(node.get_meta("deposited",-10.)))
	if node.has_meta("buried"):
		grown*=1.-smoothstep(.22,.71,_clock-float(node.get_meta("buried")))
	if grown<.01: return
	var id=node.get_instance_id()
	var level=_levels.get(id)
	var revision=_terrain.earth_revision
	if level==null or level.revision!=revision:
		if level==null: node.tree_exiting.connect(_outdated.bind(id),CONNECT_ONE_SHOT)
		var fit=node.global_transform
		var center=Vector2(fit.origin.x,fit.origin.z)
		var offset=-1.96 if node.get_meta("partial",false) else 0.
		var point=center+Vector2(fit.basis.z.x,fit.basis.z.z)*offset
		var radius=2.61
		var dx=Vector2(fit.basis.x.x,fit.basis.x.z)*radius
		var dz=Vector2(fit.basis.z.x,fit.basis.z.z)*radius*.69
		fit.basis.x.y=(_terrain.height(point+dx)-_terrain.height(point-dx))/(2.*radius)
		fit.basis.z.y=(_terrain.height(point+dz)-_terrain.height(point-dz))/(1.38*radius)
		fit.origin.y=_terrain.height(point)-offset*fit.basis.z.y
		level={revision=revision,pose=fit}
		_levels[id]=level
	var pose:Transform3D=level.pose
	pose.basis.y*=grown
	instances.append({key=_surface(node.mesh),pose=pose,tint=STONE,category=HARD})

func _masonry(node: MeshInstance3D) -> Dictionary:
	# Hedge returns use a thin proxy. Keep sunlight moving through it and
	# preserve hard shadows from actual stone behind the leaf clusters.
	if node.has_meta("shrub"):
		return {key=_surface(node.mesh),pose=node.global_transform,tint=LEAVES,category=SOFT}
	return {key=_surface(node.mesh), pose=node.global_transform, tint=STONE, category=HARD}

# Masonry stores installation and breach flags per polygon, not per node.
# Separate the moving entrances, temporary works and construction courses once;
# completed sites share a single shell regardless of their production cycle.
class Course:
	var colors=PackedColorArray()
	var uv=PackedVector2Array()
	var tags=PackedVector2Array()
	var vertices = PackedVector3Array()
	var indices = PackedInt32Array()
	var stage: float
	var group: int
	var top = 0.
	var key = 0

# [FICTIONAL] Filtering the full multi-storey index in the script loop can
# hold up the first frame of a local edit. Only the animated doors need
# script-side remapping. The portable path below visits the same triangles.
func _plan(mesh: Mesh, broken: bool, building: bool,mask=PackedByteArray(),portable=false) -> Array:
	var data = mesh.surface_get_arrays(0)
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var tags: PackedVector2Array = data[Mesh.ARRAY_TEX_UV2]
	var colors: PackedColorArray = data[Mesh.ARRAY_COLOR]
	var coords:PackedVector2Array=data[Mesh.ARRAY_TEX_UV]
	var lookup = PackedInt32Array()
	lookup.resize(points.size())
	var courses = {}
	# Keep the authored vertex stream for a finished shell. Only remap the
	# much smaller moving or separately installable sets.
	var shell = PackedInt32Array()
	if mask and not building and not portable and not "--script-ground" in OS.get_cmdline_user_args() and ClassDB.class_exists(&"RainshadowSurface"):
		var filter=ClassDB.instantiate(&"RainshadowSurface")
		if filter and filter.has_method(&"panel_faces"):
			var faces:PackedInt32Array=filter.panel_faces(index.to_byte_array(),
				data[Mesh.ARRAY_CUSTOM2].to_byte_array(),tags.to_byte_array(),mask).to_int32_array()
			if faces:
				shell=faces.slice(1,1+faces[0])
				index=faces.slice(1+faces[0])
	for i in range(0, index.size(), 3):
		var a = index[i]
		if mask:
			if not mask[roundi(data[Mesh.ARRAY_CUSTOM2][a])] or roundi(tags[a].y)==26: continue
		elif broken and tags[a].x >= 16.: continue
		var group = roundi(tags[a].y)
		if group == 12 or (group == 7 and not building): continue
		if group == 10: group = 9
		if group != 3 and group != 7 and group != 9: group = 0
		if not building and not group:
			shell.append(a)
			shell.append(index[i+1])
			shell.append(index[i+2])
			continue
		var stage = colors[a].a if building else 0.
		var slot = roundi(stage*255.) * 16 + group
		var course: Course = courses.get(slot)
		if not course:
			course = Course.new()
			course.stage = stage
			course.group = group
			courses[slot] = course
		# The architecture compiler only shares vertices within one face.
		for j in range(i, i+3):
			var v = index[j]
			if not lookup[v]:
				course.vertices.append(points[v])
				course.colors.append(colors[v])
				course.uv.append(coords[v])
				course.tags.append(tags[v])
				lookup[v] = course.vertices.size()
				if group == 3: course.top = maxf(course.top, points[v].y)
			course.indices.append(lookup[v]-1)
	if not shell.is_empty():
		var fixed = Course.new()
		fixed.vertices = points
		fixed.indices = shell
		fixed.uv = coords
		fixed.colors = colors
		fixed.tags = tags
		courses[0] = fixed
	return courses.values()

func _release_courses(id:int):
	if not _partial.has(id): return
	for course in _partial[id].courses:
		if course.key: _old_edges.append(course.key)
	_partial.erase(id)

func _architecture(target: Array, node: MeshInstance3D, broken: bool, stage = 1., activity = -1.) -> void:
	var mesh = node.mesh
	if not _plans.has(mesh): _plans[mesh] = {}
	var plans: Dictionary = _plans[mesh]
	var entry=Passage.open_at(node)
	var state = int(broken) + (2 if stage < 1. else 0)
	var courses:Array
	if node.has_meta(&"held_panels"):
		var id=node.get_instance_id()
		var mask:PackedByteArray=node.get_meta(&"held_panels")
		if not _partial.has(id) or _partial[id].mask!=mask:
			_release_courses(id)
			_partial[id]={mask=mask,courses=_plan(mesh,false,false,mask)}
			var cleanup=_release_courses.bind(id)
			if not node.tree_exiting.is_connected(cleanup):
				node.tree_exiting.connect(cleanup,CONNECT_ONE_SHOT)
		courses=_partial[id].courses
	else:
		if not plans.has(state): plans[state]=_plan(mesh,broken,stage<1.)
		courses=plans[state]
	for course: Course in courses:
		if stage + .002 < course.stage: continue
		if course.group==7 and (stage<.126 or stage>=.947): continue
		if not course.key:
			course.key = _publish(course.vertices,course.indices,
				_paint_data(course.vertices.size(),course.colors,course.uv,course.tags))
			course.colors.clear()
			course.uv.clear()
			course.tags.clear()
			course.vertices = PackedVector3Array()
			course.indices = PackedInt32Array()
		var pose = node.global_transform
		if stage<1. and course.group!=7 and course.stage>.045:
			var t=stage+.002-course.stage
			pose.origin+=pose.basis.y*(.185*(1.-smoothstep(0.,minf(.044,1.002-course.stage),t)))
		if course.group == 3:
			var travel = 3.35 * (.16 + .77*maxf(smoothstep(.18,.98,activity),entry))
			var scale_y = 1. - travel / (course.top - .28)
			pose *= Transform3D(Basis.from_scale(Vector3(1,scale_y,1)), Vector3.UP * course.top * (1.-scale_y))
		elif course.group == 9:
			var hinge: Vector2 = mesh.get_meta("hinge")
			var pivot = Vector3(hinge.x,0,hinge.y)
			var turn = Basis(Vector3.UP, maxf(1.22*smoothstep(.65,.96,activity),1.48*entry))
			pose *= Transform3D(turn, pivot - turn*pivot)
		target.append({key=course.key, pose=pose, tint=STONE, category=HARD})

# The raster patches are flat planes until relief.gdshaderinc runs. Sample the
# same road, yard, elevation and earthwork function as the actor foot contacts.
class Grid:
	var offsets = PackedVector2Array()
	var indices = PackedInt32Array()

class Patch:
	var origin: Vector2
	var cell: int
	var edits: int
	var rank: float
	var steps = 0
	var wanted: int
	var draw: Dictionary
	var points = PackedVector3Array()
	var cursor = 0

func _grid(n: int) -> Grid:
	var grid = Grid.new()
	var size = float(TILE)/n
	for z in n+1:
		for x in n+1: grid.offsets.append(Vector2(x,z)*size)
	for z in n:
		for x in n:
			var a = z*(n+1)+x
			var b = a+n+1
			if n == 32 or (x > 0 and z > 0 and x < n-1 and z < n-1):
				grid.indices.append(a)
				grid.indices.append(a+1)
				grid.indices.append(b)
				grid.indices.append(b)
				grid.indices.append(a+1)
				grid.indices.append(b+1)
				continue
			# All resolutions have the same half-metre edge samples. Fan out
			# the coarse edge cells instead of leaving cracks or vertical skirts.
			var corners = [a,a+1,b+1,b]
			var border = [z==0,x==n-1,z==n-1,x==0]
			var center = grid.offsets.size()
			grid.offsets.append(Vector2(x+.5,z+.5)*size)
			for k in 4:
				var left: int = corners[k]
				var right: int = corners[(k+1)%4]
				var pieces = 32/n if border[k] else 1
				var prev = left
				for j in range(1, pieces+1):
					var next = right
					if j < pieces:
						next = grid.offsets.size()
						grid.offsets.append(grid.offsets[left].lerp(grid.offsets[right], float(j)/pieces))
					grid.indices.append(center)
					grid.indices.append(prev)
					grid.indices.append(next)
					prev = next
	return grid

func _retire(tile: Patch) -> void:
	if not tile.draw.is_empty() and tile.draw.key != _flat: retired.append(tile.draw.key)
	tile.draw = {}

# A bin spans four tiles. Invalidate only the ones a new cut can reach,
# so a flurry of edits doesn't keep rebuilding unaffected ground.
func _edited(tile: Patch, stamps: PackedVector4Array) -> bool:
	var first = tile.edits
	tile.edits = stamps.size()
	for i in range(first, tile.edits):
		var s = stamps[i]
		var p = Vector2(s.x,s.y) - tile.origin
		var d = p.distance_squared_to(p.clampf(0.,TILE))
		if s.z<.0:
			var reach=preload("res://code/terrain/trench.gd").REACH
			if d<=reach*reach: return true
		elif d*s.z*s.z < 1.53*1.53: return true
	return false

func _terrace(tile: Patch, terrain) -> void:
	for yard: Vector4 in terrain._bench[tile.cell]:
		var delta = tile.origin + Vector2(8,8) - Vector2(yard.x,yard.y)
		if (delta.abs() + Vector2(8,8)).length_squared() > yard.w*yard.w: continue
		if not _flat:
			_flat = _publish(PackedVector3Array([Vector3.ZERO, Vector3(TILE,0,0), Vector3(0,0,TILE), Vector3(TILE,0,TILE)]),
				PackedInt32Array([0,1,2,2,1,3]))
		var pose = Transform3D(Basis.IDENTITY, Vector3(tile.origin.x, yard.z, tile.origin.y))
		tile.draw = {key=_flat, pose=pose, tint=_soil, category=GROUND}
		tile.steps = 32
		return

func _schedule(terrain, eye: Vector2, view: Vector2, aim: Vector2) -> void:
	_anchor = _eye
	_view = view
	_pending.clear()
	for id in _tiles.keys():
		var tile: Patch = _tiles[id]
		var mid = tile.origin + Vector2(8,8)
		var range2 = view.distance_squared_to(mid)
		if range2 > 125.*125.:
			_retire(tile)
			_tiles.erase(id)
		elif range2 > 111.*111. and tile.steps == 0 and not tile.draw.is_empty():
			# A retained surface is still queried. Finish its replacement even
			# outside the allocation radius, including after another reschedule.
			tile.wanted = maxi(8,tile.wanted)
			tile.rank = mid.distance_to(aim)+24.
			_pending.append(tile)
	var center = Vector2i((view/TILE).floor())
	for z in range(center.y-7, center.y+8):
		for x in range(center.x-7, center.x+8):
			var id = Vector2i(x,z)
			var origin = Vector2(id) * TILE
			var mid = origin + Vector2(8,8)
			if mid.distance_squared_to(view) > 111.*111.: continue
			var tile: Patch = _tiles.get(id)
			if not tile:
				tile = Patch.new()
				tile.origin = origin
				tile.cell = terrain._cell(mid)
				if not terrain._work.has(tile.cell) or not _edited(tile, terrain._work[tile.cell]):
					_terrace(tile, terrain)
				_tiles[id] = tile
			var distance = Vector3(mid.x,0,mid.y).distance_to(_eye)
			var steps = 32 if distance < 41. else (16 if distance < 94. else 8)
			if tile.steps >= steps: continue
			if tile.wanted != steps:
				tile.wanted = steps
				tile.cursor = 0
			tile.rank = minf(mid.distance_to(aim), eye.distance_to(mid) + 12.) + distance*.18
			_pending.append(tile)
	_pending.sort_custom(func(a,b): return a.rank > b.rank)

func _sample(terrain, deadline: int) -> void:
	while not _pending.is_empty():
		var tile: Patch = _pending.back()
		if not _grids.has(tile.wanted): _grids[tile.wanted] = _grid(tile.wanted)
		var grid: Grid = _grids[tile.wanted]
		if not tile.cursor: tile.points.resize(grid.offsets.size())
		var end = mini(tile.cursor + 48, grid.offsets.size())
		for i in range(tile.cursor, end):
			var p = grid.offsets[i]
			tile.points[i] = Vector3(p.x, terrain.height(tile.origin+p), p.y)
		tile.cursor = end
		if end == grid.offsets.size():
			_retire(tile)
			var key = _publish(tile.points, grid.indices)
			var pose = Transform3D(Basis.IDENTITY, Vector3(tile.origin.x,0,tile.origin.y))
			tile.draw = {key=key, pose=pose, tint=_soil, category=GROUND}
			tile.points = PackedVector3Array()
			tile.steps = tile.wanted
			_pending.pop_back()
		if Time.get_ticks_usec() >= deadline: break

func _ground(terrain, camera) -> void:
	# The F4 catalogue has private cuts. Do not reuse a query surface
	# across two different histories with coincident edit counts.
	if _ground_id!=terrain.get_instance_id():
		for tile in _tiles.values(): _retire(tile)
		_tiles.clear()
		_pending.clear()
		_ground_id=terrain.get_instance_id()
		_anchor=Vector3.INF
		_view=Vector2.INF
	var eye = Vector2(_eye.x,_eye.z)
	var forward: Vector3 = -camera.global_basis.z
	var view = eye + Vector2(forward.x,forward.z)*56.
	var travel = _eye.distance_squared_to(_anchor)
	var changed = false
	# A stamp is appended to *every* intersected 32 m bin, including its
	# distorted rim. Never publish half an old tile with half a new cut.
	if not terrain._work.is_empty():
		for id in _tiles:
			var tile: Patch = _tiles[id]
			if not terrain._work.has(tile.cell): continue
			var edits: int = terrain._work[tile.cell].size()
			if tile.edits == edits or not _edited(tile, terrain._work[tile.cell]): continue
			# Keep the published surface queryable until _sample can swap it
			# for a complete replacement, even across repeated cuts.
			tile.cursor = 0
			tile.steps = 0
			changed = true
	if changed or travel > 64. or view.distance_squared_to(_view) > 64.:
		var aim: Vector3 = camera.optical_axis
		_schedule(terrain, eye, view, Vector2(aim.x,aim.z))
	if not _pending.is_empty():
		_sample(terrain, Time.get_ticks_usec() + (1800 if travel > 64.*64. else 370))
	for id in _tiles:
		var tile: Patch = _tiles[id]
		if not tile.draw.is_empty(): instances.append(tile.draw)
