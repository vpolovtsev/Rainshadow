extends Node3D
# [FICTIONAL] Procedural world, surface response and animation use authored game values.

const Book = preload("res://code/book.gd")
const Streets = preload("res://code/hamlet/streets.gd")
const Furniture=preload("res://code/hamlet/furniture.gd")
const Masonry = preload("res://code/hamlet/masonry.gdshader")
const Pieces = preload("res://code/hamlet/pieces.gd")
const Border=preload("res://code/hamlet/border.gd")
const Trench=preload("res://code/terrain/trench.gd")
const Ground=preload("res://code/sim/ground.gd")
signal structure_changed
signal boundary_changed(previous:Mesh,node:MeshInstance3D)
const DATA = "res://assets/structures/"
const SkyClock=preload("res://code/sky_clock.gd")
const COLORS = [Color("537490"), Color("a1392a"), Color("a0947a"), Color("447361")]

class Facility extends MeshInstance3D:
	var processed=0
	var stage = 1.0
	var damage = 0.0
	var activity = -1.0
	var wreck: MeshInstance3D
	var contact: Decal
	var lit = false
	var porch: Vector3
	var worksite: Node3D
	var preview=false
	var cut_grade=.0
	var cut_basis=Basis.IDENTITY

var facades={}
var site_piles={}
var obstacles: Array[Rect2] = []
var outdoors
var _lots: Array = []
var entrances={}
var borders = []
var _wall_by_strip={}
var pointer
var toppled=preload("res://code/hamlet/topple.gd").new()
var coping=preload("res://code/hamlet/coping.gd").new()
var falling = []
var panels=Pieces.new()
var winter=preload("res://code/hamlet/winter.gd").new()
var glazing=preload("res://code/hamlet/glass.gd").new()
var chips=preload("res://code/hamlet/wall_losses.gd").new()
var windows=preload("res://code/hamlet/window_marks.gd").new()
var footing=preload("res://code/hamlet/rubble.gd").new()
var parking=preload("res://code/hamlet/parking.gd").new()
var clock = 0.
var rubble = []
var _material = ShaderMaterial.new()
var _models = {}
var _terrain
var _sim
var yards=preload("res://code/hamlet/yards.gd").new()
var furniture=Furniture.new()
var aprons=preload("res://code/hamlet/aprons.gd").new()
var kerb=preload("res://code/terrain/kerb.gd").new()
var _lamps = PackedVector3Array()
var _lights: Array[OmniLight3D] = []
var _last_sun = -INF
var _last_eye = Vector3.INF
var _dark = 0.0
var _excavated = {}
var _services = {}
var _porches = {}
var _footprint: ImageTexture

func setup(sim, terrain):
	_sim = sim
	if sim.get("sandbox"): pointer=preload("res://code/hamlet/pointer.gd").new()
	glazing.prepare()
	var snow=Book.weather(sim.cfg)==3 or sim.cfg.region==4
	footing.setup(terrain,snow)
	parking.setup(sim,terrain)
	_terrain = terrain
	_material.shader = Masonry
	_material.set_shader_parameter("fractures",preload("res://assets/structures/fractures.dds"))
	_material.set_shader_parameter("pigments", preload("res://assets/structures/stone.dds"))
	_material.set_shader_parameter("district_id",sim.cfg.region)
	_material.set_shader_parameter("district_faces",preload("res://assets/structures/district.dds"))
	_material.set_shader_parameter("district_detail",preload("res://assets/structures/district_detail.dds"))
	_material.set_shader_parameter("relief", preload("res://assets/structures/relief.dds"))
	_material.set_shader_parameter("courtyard", preload("res://assets/structures/courtyard.dds"))
	_material.set_shader_parameter("finishes", preload("res://assets/structures/finishes.dds"))
	_material.set_shader_parameter("exposure_maps", preload("res://assets/structures/exposure.dds"))
	_material.set_shader_parameter("frost",snow)
	# Load once per local model during setup. Avoid reading any geometry on impact.
	for key in Streets.COLLECTIONS[sim.cfg.region]:
		panels.prime(key)
		footing.prime(key)
	for i in 6:
		panels.prime("station%d"%i)
		footing.prime("station%d"%i)
	panels.material.set_shader_parameter("district_id",sim.cfg.region)
	winter.bind(panels,terrain,Book.weather(sim.cfg),sim.cfg.region)
	Streets.new().layout(self, sim, terrain)
	if sim.cfg.region==2: kerb.setup(self)
	windows.prepare(_material,_lots.size())
	chips.prepare(_material)
	# Flush pavers stay after demolition. Service drops belong only to the
	# initial pair, never to a new facility built elsewhere on the field.
	for home in sim.starts:
		var forward = -home.normalized()
		var right = Vector2(-forward.y, forward.x)
		var quarters = home + right*18.0 + forward*4.0
		var yaw = atan2(-forward.x,-forward.y)
		var grade = terrain.height(home)
		var walk = furnish("court", home, yaw, grade)
		walk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var service = {hq=home, barracks=quarters, span=furnish("supply", home, yaw, grade, 348.0)}
		service.span.visible = false
		service.present = {}
		_services[home] = service
		_services[quarters] = service
	for i in 6:
		var light = OmniLight3D.new()
		light.light_color = Color("ffd6a4")
		light.omni_range = 12.0
		light.omni_attenuation = 1.42
		light.visible = false
		add_child(light)
		_lights.append(light)

func _model(key: String) -> ArrayMesh:
	if not _models.has(key):
		var root=DATA+"roadside/" if key in Furniture.MODELS else DATA
		_models[key] = load(root + key + ".res")
	return _models[key]

func plot(key: String) -> Vector2:
	return _model(key).get_meta("plot")

func street_mesh(mesh: Mesh,loose=false,finish:Material=null) -> MeshInstance3D:
	var obj = MeshInstance3D.new()
	if loose: obj.set_meta(&"downed_edge",true)
	obj.material_override = finish if finish else _material
	obj.mesh = mesh
	add_child(obj)
	return obj

func furnish(key: String, p: Vector2, yaw: float, height: float, fade: float = 0.0) -> MeshInstance3D:
	var obj = street_mesh(_model(key))
	obj.position = Vector3(p.x, height, p.y)
	obj.rotation.y = yaw
	if fade > 0.0:
		obj.visibility_range_end = fade
		obj.visibility_range_end_margin = 12.0
	if key == "picket":
		var axis = Vector2(cos(yaw),-sin(yaw))*obj.mesh.get_aabb().size.x*.5
		# Preserve the actual walk between the two leaves on a narrow cut.
		if not obj.mesh.has_meta("walk_half"):
			var gap=INF
			for v in obj.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				gap=minf(gap,absf(v.x))
			obj.mesh.set_meta("walk_half",gap)
		border(obj,p-axis,p+axis,false,2,obj.mesh.get_meta("walk_half"))
	if key in Furniture.MODELS or key in Furniture.SIGNS:
		furniture.install(self,key,obj)
	return obj

func _contact(parent: Node3D, size: Vector2) -> Decal:
	# A ground-facing, irregular penumbra, shared by all building plots.
	# No terrain or navigation writes. Only the surviving half casts it.
	if not _footprint:
		var shade = Image.create(96,96,false,Image.FORMAT_RGBA8)
		for y in 96:
			for x in 96:
				var across = minf(x,95-x)
				var along = minf(y,95-y)
				var rim = minf(across,along)
				var wear = .89+.068*sin(x*.61+y*.713)+.042*sin(x*2.37-y*1.93)
				var spread = 7.3+.83*sin(x*.22+y*.17)+.47*sin(x*.419-y*.37)
				var penumbra = smoothstep(.0,spread,rim)*smoothstep(.0,8.,maxf(across,along))
				shade.set_pixel(x,y,Color(.063,.051,.035,.74*wear*penumbra))
		shade.generate_mipmaps()
		_footprint = ImageTexture.create_from_image(shade)
	var mark = Decal.new()
	mark.texture_albedo = _footprint
	mark.normal_fade = .67
	mark.size = Vector3(size.x+2.07,1.51,size.y+1.947)
	mark.position.y = -.218
	mark.distance_fade_enabled = true
	mark.distance_fade_begin = 132.
	mark.distance_fade_length = 56.
	parent.add_child(mark)
	return mark

func _shorten(mark: Decal, depth: float, split: bool):
	mark.size.z = (depth*.5 if split else depth)+1.947
	mark.position.z = depth*.25 if split else 0.

# [FICTIONAL] Region-dependent skyline pieces share the underlying wall
# shader and its local Z=0 cut. No extra nodes are created at impact.
const FITTINGS = {
	"chapel":.91,"stone":.29,"byre":.56,
	"pine":.87,"birch":.69,"timber":.91,
	"estate":.57,"flats":.72,"adobe":.8,"sand":.84,
	"tin":.94,"lodge":.86
}
func _fit_exterior(obj:MeshInstance3D):
	var key=obj.mesh.resource_path.get_file().get_basename()
	if not FITTINGS.has(key): return
	var pt=obj.position
	var choice=posmod(roundi(pt.x*26.743+pt.z*61.8)+int(_sim.cfg.seed),2039)
	if float(choice)/2039.>FITTINGS[key]: return
	var model="fittings/"+key+str(choice%2)
	var wing=MeshInstance3D.new()
	wing.name="Exterior"
	wing.set_meta(&"exterior",true)
	wing.mesh=_model(model)
	wing.material_override=_material
	wing.visibility_range_end=283.
	wing.visibility_range_end_margin=20.
	wing.extra_cull_margin=1.25
	wing.set_instance_shader_parameter("patina",.84+.22*float(choice%37)/36.)
	var center=wing.mesh.get_aabb().get_center()
	wing.set_instance_shader_parameter("joint",Vector4(center.x,center.y,center.z,1.))
	obj.add_child(wing)

func register_lot(obj: MeshInstance3D, rect: Rect2, face: Vector2, car: bool):
	# Indices stay paired through breach, obstruction removal and remeshing.
	var contact: Decal
	if car:
		parking.station(obj,_sim,_terrain)
		contact=_contact(obj,obj.mesh.get_meta("plot"))
		var dimensions:Vector2=obj.mesh.get_meta("plot")
		contact.size=Vector3(dimensions.x+.63,1.32,dimensions.y+.41)
		contact.position.y=-.128
	else:
		_fit_exterior(obj)
		winter.place(obj,obj.mesh.resource_path.get_file().get_basename())
		var size = obj.mesh.get_meta("plot")
		contact = _contact(obj,size)
		_porches[obj] = obj.transform * Vector3(.79,2.22,-size.y*.5-1.03)
	var room = 0 if car else _sim.quarters.register_room(rect,obj.rotation.y,0,-1,obj.mesh.get_meta("plot"),clampf(obj.mesh.get_aabb().end.y*.85,2.,16.),-1,obj.mesh.resource_path.get_file()=="works.res")
	if room:
		entrances[room]=obj
		if obj.mesh.has_meta(&"hinge"): obj.set_instance_shader_parameter(&"hinge",obj.mesh.get_meta(&"hinge"))
	var key = _sim.ground.register_plot(rect,face,obj.mesh.get_meta("plot"),room,car,
		obj.mesh.resource_path.get_file().get_basename(),obj.position.y,obj.rotation.y)
	_lots.append({node=obj, key=key, car=car, breached=false, contact=contact,room=room,area=rect})
	if pointer: pointer.add(pointer.Group.HOUSE,_lots.back())
	obstacles.append(rect)

func border(obj,a,b,stone,bays=1,opening=0.):
	obj.set_meta(&"local_street",true)
	var strip=_sim.ground.register_border(a,b,stone,bays,opening)
	var wall={node=obj,source=obj.mesh,strip=strip,seen=strip.spans.duplicate()}
	borders.append(wall)
	_wall_by_strip[strip.serial]=wall
	if pointer: pointer.add(pointer.Group.WALL,wall)
	coping.place(obj,wall,wall.seen,_material.get_shader_parameter(&"frost")==true)

func _break_border(wall,p,radius,quiet,contact=null):
	var strip=wall.strip
	var split=PackedInt32Array()
	if contact:
		if not wall.seen[contact.index]: return false
		split.append(contact.index)
		wall.seen[contact.index]=0
	else:
		if p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p,strip.a,strip.b))>radius*radius:
			return false
		split=Ground.break_spans(strip,wall.seen,p,radius)
	if split.is_empty(): return false
	var node=wall.node
	var old=node.mesh
	var mask=PackedByteArray()
	mask.resize(wall.seen.size())
	var middle=Vector2.ZERO
	var sources=PackedVector3Array()
	for bay in split:
		mask[bay]=1
		for fragment in Border.release(wall,bay,mask):
			var fallen=toppled.drop(self,fragment,node,strip,bay,p,quiet,contact)
			coping.place(fallen,wall,mask,_material.get_shader_parameter(&"frost")==true,fragment.trim)
			var start=toppled.pieces.back().center
			sources.append(start)
			middle+=Vector2(start.x,start.z)
		mask[bay]=0
	var dist=clampf(strip.pitch*split.size()*.64,.78,2.6)
	rubble.append({p=middle/sources.size(),radius=dist,stone=strip.protection<.8,
		family="timber" if strip.opening>0. else ("stone" if strip.protection<.8 else "leaves"),sources=sources})
	var gone=not wall.seen.has(1)
	if gone:
		node.hide()
		node.queue_free()
	else:
		node.mesh=Border.new().build(wall,wall.seen)
		coping.place(node,wall,wall.seen,_material.get_shader_parameter(&"frost")==true)
	boundary_changed.emit(old,node)
	return gone

# [FICTIONAL] The low contact shadow follows solid courses, including a
# partial corner. Fade the shadow through nearby cells to soften the rim.
func _trace(mark,cut,span):
	if not mark: return
	if cut.whole:
		mark.visible=false
		return
	var density=Image.create(36,36,false,Image.FORMAT_RGBA8)
	for z in 36:
		for x in 36:
			var i=clampi(floori((x-1)/3.76),0,8)
			var j=clampi(floori((z-1)/3.76),0,8)
			var r=minf(minf(x,35-x),minf(z,35-z))
			var ink=smoothstep(.0,3.6,r)*(.18+.59*float(cut.floor_grid[i+j*9]))
			density.set_pixel(x,z,Color(.064,.049,.035,ink))
	density.generate_mipmaps()
	mark.texture_albedo=ImageTexture.create_from_image(density)
	mark.size=Vector3(span.x+2.07,1.51,span.y+1.947)

func _fracture(node,record,quiet,completion=1.,opening=-1.,burn=.72,coat=null):
	var pile=panels.scatter(self,node,record,clock,footing,quiet,completion,opening,burn,coat)
	if record.whole:
		# Moving panels belong to the pile, so an earlier release continues
		# even after the last standing fragment has gone.
		node.set_meta(&"collapsing",true)
		node.visible=false
		if quiet: node.queue_free()
		else: falling.append({node=node,until=clock+Pieces.Solver.COLUMNS*.02})
	else:
		node.set_meta(&"last_rupture",clock if not quiet else -10.)
		panels.standing(node,record,_material)
		winter.pin(node,record)
		node.set_instance_shader_parameter(&"distress",burn)
		if not facades.has(node):
			facades[node]=true
			node.tree_exiting.connect(_retire_front.bind(node),CONNECT_ONE_SHOT)
	structure_changed.emit()
	return pile

func _retire_front(node):
	facades.erase(node)

func _fall(node, whole:bool, quiet:bool, breached=false, completion=1., opening=-1., burn=.62, coat=null):
	var exterior=node.get_node_or_null("Exterior")
	if exterior:
		exterior.set_instance_shader_parameter("fall_time",-10. if quiet else clock)
		if whole: exterior.set_instance_shader_parameter("demolish",true)
		else: exterior.set_instance_shader_parameter("distress",.91)
	if quiet:
		if not whole: winter.open_front(node)
		if whole: node.queue_free()
		return
	var part=Pieces.FRONT if not whole else (Pieces.BACK if breached else Pieces.ALL)
	var detached=panels.release(node,clock,part,completion,opening,burn,coat)
	# A detached face moves in the secondary mesh. Keep the original delay
	# on short walls and roadside props that have no separate panel asset.
	node.set_instance_shader_parameter("fall_time",-10. if detached else clock)
	node.set_instance_shader_parameter("demolish",whole)
	if whole: node.set_meta("collapsing",true)
	if whole: falling.append({node=node,until=clock+(Pieces.LIFETIME+.02 if detached else 1.58)})

# Show only edits released to this observer. Rules, cover and paths already
# changed in the same tick as the impact, even for a distant unobserved lot.
# [FICTIONAL] Release only the shapes in the sweep. A nearby panel,
# shop window, vehicle or pole does not inherit an artificial blast.
func roll(event)->bool:
	var quiet=event.get("quiet",false)
	match event.kind:
		&"car":
			var changed=false
			if not parking.rolled.has(event.key):
				var cuts={}
				cuts[event.key]={center=event.origin,gone=true,sheet=event.sheet}
				changed=impact(event.pos,.0,quiet,cuts)
			parking.press(self,event.key,event.sheet,clock,quiet)
			return changed
		&"bay":
			var wall=_wall_by_strip.get(event.key)
			if wall and _break_border(wall,event.pos,.0,quiet,event):
				_wall_by_strip.erase(event.key)
				if pointer: pointer.remove(wall.node)
				borders.erase(wall)
		&"post": furniture.impact(self,event.pos,.0,quiet,event)
		&"stock",&"yard": return yards.roll(self,event,quiet)
	return false

func impact(p: Vector2, radius: float, quiet:bool, cuts:Dictionary) -> bool:
	var changed=false
	if radius>.0:
		aprons.impact(self,p,radius)
		kerb.impact(p,radius,-1. if quiet else clock)
		furniture.impact(self,p,radius,quiet)
		toppled.resettle(_terrain,p,radius)
		changed=yards.impact(self,p,radius,quiet,cuts)
		parking.settle(p,radius,clock,quiet)
		if not borders.is_empty():
			# Keep reverse creation order for falling parts and sound cues.
			var nearby=_sim.ground.borders_in(p,radius).keys()
			nearby.sort()
			for i in range(nearby.size()-1,-1,-1):
				var wall=_wall_by_strip.get(nearby[i])
				if wall and _break_border(wall,p,radius,quiet):
					_wall_by_strip.erase(nearby[i])
					if pointer: pointer.remove(wall.node)
					borders.erase(wall)
		windows.nearby(self,p,radius,quiet,cuts)
	if cuts.is_empty(): return changed
	for i in range(_lots.size()-1, -1, -1):
		var lot = _lots[i]
		if not cuts.has(lot.key): continue
		changed = true
		var cut = cuts[lot.key]
		var house = lot.node
		entrances.erase(lot.room)
		if _porches.erase(house):
			_last_eye = Vector3.INF
		var size: Vector2 = house.mesh.get_meta("plot")
		var where=cut.center if lot.car or cut.gone else p
		var reach=size.length()*.34 if lot.car or cut.gone else minf(radius,size.length()*.29)
		if radius>.0: rubble.append({p=where,radius=reach,stone=not lot.car,car=lot.car})
		if pointer and (lot.car or cut.gone): pointer.remove(house)
		if lot.car:
			var wreck=parking.crush(self,house,p,radius,clock,quiet or cut.has("sheet"))
			if cut.has("sheet"):
				parking.adopt(lot.key,wreck)
			elif not quiet:
				glazing.break_vehicle(self,house,_terrain,clock,wreck.get_meta(&"fold"))
			if lot.contact: lot.contact.reparent(wreck,false)
			footing.pending.append(wreck)
			house.queue_free()
			_lots.remove_at(i)
			obstacles.remove_at(i)
			continue
		var release=cut.fracture
		var last=lot.get("weathering",.0)
		var now=1. if cut.gone else clampf(.21+.79*(1.-release.weight),.28,.89)
		if not quiet:
			glazing.burst(self,house,_terrain,clock,last,now,1.,lot.get("panes",PackedByteArray()))
		chips.clear(house)
		_trace(lot.contact,release,size)
		_fracture(house,release,quiet,1.,-1.,now)
		lot.cleared=cut.gone
		if cut.gone:
			_lots.remove_at(i)
			obstacles.remove_at(i)
		else:
			lot.breached=true
			lot.weathering=now
			lot.held=release.remaining
			lot.blocks=release.blocks
			obstacles[i]=cut.box
			lot.standing=cut.box
			# Keep elevated overhangs in the broad picker.
	return changed

func spawn(e,preview=false) -> Node3D:
	var node = Facility.new()
	node.preview=preview
	if not preview:
		if outdoors: outdoors.clear_plot(e)
		yards.clear_plot(self,Ground.footprint(e.kind,e.pos,e.yaw).grow(.35))
		furniture.clear_plot(self,Ground.footprint(e.kind,e.pos,e.yaw).grow(.35))
		footing.clear_plot(e.pos,Book.BUILDINGS[e.kind].size,e.yaw)
		toppled.clear_plot(e.pos,Book.BUILDINGS[e.kind].size,e.yaw)
		if _terrain and _terrain.has_method(&"prepare_plot"):
			_terrain.prepare_plot(e.pos,Book.BUILDINGS[e.kind].size,e.yaw)
	node.mesh = _model("station%d" % e.kind)
	node.material_override = _material
	var size = Book.BUILDINGS[e.kind].size
	var ratio = size / node.mesh.get_meta("plot")
	node.scale = Vector3(ratio.x, 1.0, ratio.y)
	node.set_instance_shader_parameter("cloth", COLORS[e.faction])
	if e.kind <= 4:
		node.contact = _contact(node,size)
		var at = e.pos+Vector2(.0,-size.y*.5-.343).rotated(-e.yaw)
		node.porch = Vector3(at.x,_terrain.height(e.pos)+[2.09,2.05,3.4,4.31,2.17][e.kind],at.y)
		if not preview:
			node.tree_entered.connect(_fixtures.bind(node,e.id,e.pos,false))
			node.visibility_changed.connect(_fixtures.bind(node,e.id,e.pos,false))
			node.tree_exiting.connect(_fixtures.bind(node,e.id,e.pos,true))
	if e.kind in [0,1]:
		node.set_instance_shader_parameter("hinge", node.mesh.get_meta("hinge"))
	if not preview and e.kind==5:
		node.cut_grade=_bank(e.pos)
		node.cut_basis=_bed(e.pos,e.yaw,node.scale)
	winter.place(node,"station%d"%e.kind)
	pose(node, e, 0.0)
	return node

# The pole span and pooled warm lights belong to the world, not the
# facility's subtree. Follow visibility through study mode and eliminations.
func _fixtures(node:Facility, id:int, p:Vector2, leaving:bool):
	var shown = not leaving and node.is_visible_in_tree() and not node.is_queued_for_deletion()
	if shown and node.lit:
		_porches[id] = node.porch
	else:
		_porches.erase(id)
	_last_eye = Vector3.INF
	var service = _services.get(p)
	if service:
		if shown: service.present[p] = true
		else: service.present.erase(p)
		service.span.visible = service.present.size()==2

# [FICTIONAL] Fit the timbers to the original grade. Rebuilding above a
# crater or revisiting a trench should not sink it by a second depth.
func _bank(p:Vector2) -> float:
	return _terrain.height(p)-_terrain.cut_depth(p)


func _bed(center:Vector2,yaw:float,ratio:Vector3):
	var basis=Basis(Vector3.UP,yaw).scaled_local(ratio)
	var right=Vector2.from_angle(-yaw)*3.24
	var rear=Vector2(.0,1.59).rotated(-yaw)
	basis.x.y=(_bank(center+right)-_bank(center-right))/6.48*ratio.x
	basis.z.y=(_bank(center+rear)-_bank(center-rear))/3.18*ratio.z
	return basis


func _excavate(e):
	var before:int=_excavated.get(e.id,0)
	var stage=floori(clampf(e.progress*1.87+.074,.0,1.)*Trench.STAGES)
	if stage<=before: return
	if before==0:
		var axis=Vector2.from_angle(-e.yaw)
		for j in range(-4,5): kerb.impact(e.pos+axis*j,1.47,-1.)
		aprons.impact(self,e.pos,4.78)
	_terrain.dig(e.pos,e.yaw,float(stage-before)/Trench.STAGES)
	_excavated[e.id]=stage


func pose(node, e, _dt: float):
	if e.kind==5 and not node.preview and e.progress!=node.stage: _excavate(e)
	if e.progress != node.stage:
		node.stage = e.progress
		winter.stage(node,node.stage)
		node.set_instance_shader_parameter("built", node.stage)
	var active = -1.0 if e.queue.is_empty() else e.produced
	if active != node.activity:
		node.activity = active
		node.set_instance_shader_parameter("loadout", active)
	var damage = 0.0 if e.progress < 1.0 else clampf(1.0 - e.hp/e.max_hp, 0.0, 1.0)
	if node.contact and not node.preview:
		var lit = node.stage >= .92 and damage < .65
		if lit != node.lit:
			node.lit = lit
			_fixtures(node,e.id,e.pos,false)
	if damage != node.damage:
		var crossing=node.damage<.65 and damage>=.65
		if e.kind<4 and _dt>0. and damage>node.damage and (node.preview or _sim.time>0.):
			var parent=node.get_parent() if node.preview else self
			glazing.burst(parent,node,_terrain,clock+_dt,node.damage,damage,node.stage)
		if e.has("fractures") and not node.preview:
			chips.clear(node)
			while node.processed<e.fractures.size():
				var result=e.fractures[node.processed]
				if result.whole: break
				var old=not result.visible or _sim.tick-result.tick>2
				_trace(node.contact,result,Book.BUILDINGS[e.kind].size)
				node.wreck=_fracture(node,result,old,e.progress,active,damage,COLORS[e.faction])
				node.processed+=1
				site_piles[e.id]={pile=node.wreck,processed=node.processed}
			node.damage=damage
			node.set_instance_shader_parameter(&"distress",damage)
			return
		if e.kind<4 and (node.damage>=.65)!=(damage>=.65):
			var key="station%d"%e.kind
			if crossing:
				panels.prime(key)
				node.mesh=panels.openings[key]
			else:
				node.mesh=_model(key)
				winter.repair(node)
		if e.kind<4 and node.is_inside_tree():
			var quiet=_dt<=.0 or (not node.preview and (not _sim or _sim.time<=.0))
			chips.facility(self,node,damage,node.damage,quiet,clock+_dt)
		node.damage = damage
		node.set_instance_shader_parameter("distress", damage)
		if e.kind < 4 and (damage >= .65) != (node.contact.position.z > 0.):
			_shorten(node.contact,Book.BUILDINGS[e.kind].size.y,damage >= .65)
		if crossing and e.kind<4:
			var moving=node.preview or (_sim.time>0. and _dt>0.)
			var start=clock if moving else -10.
			if not node.wreck:
				node.wreck=footing.place(node,Book.BUILDINGS[e.kind].size,true,"station%d"%e.kind,start,node.preview)
			else:
				footing.release(node.wreck,start)
				footing.retire(node.wreck,1.e7)
			if not moving: winter.open_front(node)
			if moving and not node.preview: _fall(node,false,false,false,e.progress,active,damage,COLORS[e.faction])
		if node.wreck:
			node.wreck.visible = damage >= .65

func _lost_site(e,original):
	var visible_now=original and original.visible
	var shell=street_mesh(_model("station%d"%e.kind))
	var previous=0
	var production=-1.
	var soot=.0
	if visible_now:
		shell.transform=original.global_transform
		shell.set_meta(&"entry_snapshot",Pieces.Passage.open_at(original))
		if is_instance_valid(original.wreck): shell.set_meta(&"pieces_pile",original.wreck)
		var cap=original.get_node_or_null("SnowCap")
		if cap: cap.reparent(shell,false)
		previous=original.processed
		production=original.activity
		soot=original.damage
	elif original:
		shell.transform=original.global_transform
		previous=original.processed
		if is_instance_valid(original.wreck): shell.set_meta(&"pieces_pile",original.wreck)
	else:
		shell.position=Vector3(e.pos.x,_terrain.height(e.pos),e.pos.y)
		shell.rotation.y=e.yaw
		if e.kind==5:
			shell.basis=_bed(e.pos,e.yaw,shell.scale)
			shell.position.y=_bank(e.pos)
		# A previously seen loss can be hidden again before the last cut.
		# Find the deposit left under it, without re-releasing old pieces.
		var prior=site_piles.get(e.id)
		if prior and is_instance_valid(prior.pile):
			previous=prior.processed
			shell.set_meta(&"pieces_pile",prior.pile)
	site_piles.erase(e.id)
	if visible_now and e.kind<4: glazing.burst(self,shell,_terrain,clock,soot,1.,e.stage)
	for j in range(previous,e.fractures.size()):
		var cut=e.fractures[j]
		_fracture(shell,cut,not visible_now or not cut.visible,e.stage,production,1.,COLORS[e.faction])

func ruin(e, original=null):
	if e.has("fractures"):
		_lost_site(e,original)
	elif original and original.visible and e.kind<=5:
		var shell = street_mesh(original.mesh)
		shell.transform = original.global_transform
		shell.set_meta(&"entry_snapshot",Pieces.Passage.open_at(original))
		shell.set_instance_shader_parameter("distress",original.damage)
		shell.set_instance_shader_parameter("built",original.stage)
		var cap=original.get_node_or_null("SnowCap")
		if cap: cap.reparent(shell,false)
		var breached=original.wreck!=null and original.wreck.visible
		if breached:
			# Carry the first pile into the transition until the settled heap replaces it.
			original.wreck.reparent(shell,true)
			footing.retire(original.wreck,clock)
		if e.kind<4:
			glazing.burst(self,shell,_terrain,clock,original.damage,1.,original.stage)
		_fall(shell,true,false,breached,original.stage,original.activity,1.,COLORS[e.faction])
	if _porches.erase(e.id):
		_last_eye = Vector3.INF
	if e.kind <= 1 and _services.has(e.pos):
		var service = _services[e.pos]
		service.span.queue_free()
		_services.erase(service.hq)
		_services.erase(service.barracks)
	if e.has("fractures"): return
	var debris=footing.place(self,Book.BUILDINGS[e.kind].size,false,"station%d"%e.kind,
		clock if original and original.visible and e.kind<=5 else -10.)
	debris.rotation.y = e.yaw
	debris.position = Vector3(e.pos.x, _terrain.height(e.pos), e.pos.y)

func update_view(camera, _dt: float,vehicles=null):
	panels.update(clock)
	glazing.update(clock)
	chips.update(clock)
	windows.publish()
	kerb.update(clock)
	furniture.update(clock)
	toppled.update(clock,_sim,vehicles)
	footing.update(clock)
	parking.update(clock,_dark)
	for i in range(falling.size()-1,-1,-1):
		if clock>=falling[i].until:
			falling[i].node.queue_free()
			falling.remove_at(i)
	var eye = camera.global_position
	if absf(_sim.time-_last_sun) >= .24:
		_last_sun = _sim.time
		var hour = SkyClock.hour(_sim.cfg,_sim.time)
		_dark = 1.0-smoothstep(-.12,.11,sin((hour-6.37)*TAU/24.0))
		_material.set_shader_parameter("dusk", _dark)
		for node in facades: node.material_override.set_shader_parameter(&"dusk",_dark)
		if chips.exposed: chips.exposed.set_shader_parameter("dusk",_dark)
		for light in _lights:
			light.light_energy = _dark*4.1
			if _dark <= 0.0:
				light.visible = false
	if _dark <= 0.0:
		_last_eye = Vector3.INF
		return
	if eye.distance_squared_to(_last_eye) < 36.0:
		return
	_last_eye = eye
	# Pool actual warm pools of light in the inspection view, not hundreds of
	# point lights for tiny, emissive bulbs at tactical viewing distances.
	var near: Array[Vector3] = []
	for pos in _lamps:
		if eye.distance_squared_to(pos) < 10000.0:
			near.append(pos)
	for key in _porches:
		var pos: Vector3 = _porches[key]
		if eye.distance_squared_to(pos) < 10000.0:
			near.append(pos)
	near.sort_custom(func(a,b): return eye.distance_squared_to(a) < eye.distance_squared_to(b))
	for i in _lights.size():
		_lights[i].visible = i < near.size()
		if i < near.size():
			_lights[i].position = near[i]
