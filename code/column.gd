extends RefCounted
# [FICTIONAL] Presentation rig, movement and surface response use game values.

const Traverse=preload("res://code/column/traverse.gd")
const Surface = preload("res://code/terrain/ruts.gd")
const Metal=preload("res://code/column/metal.gd")
const Ride = preload("res://code/column/ride.gd")
const FINISH = preload("res://code/column/finish.gdshader")
const Observer=preload("res://code/column/lookout.gd")
const Cab=preload("res://code/column/driver.gd")
const CabGlass=preload("res://code/column/cab_glass.gdshader")
const ROLLING = preload("res://code/column/rolling.gdshader")
const ENAMEL = preload("res://assets/units/column/enamel.png")
const WORKSHOP = preload("res://assets/units/column/workshop.png")
const STENCILS = preload("res://assets/units/column/stencils.png")
const BLOCKS = preload("res://assets/units/column/blocks.png")
const CANVAS = preload("res://assets/units/column/canvas.png")
const TREELINE = preload("res://assets/units/column/treeline.png")
const DEPOT = preload("res://assets/units/column/depot.png")
const Vents=preload("res://code/column/vents.gd")
const ART = "res://assets/units/column/"

# Paint, interrupted second coat, new paint fraction, pattern coverage, exposure.
const COATS = {
	20: ["9f906f", "7d735b", .29, .39, .97],
	21: ["747a55", "928060", .56, .63, 1.13],
	22: ["7c8065", "4a5145", .83, .74, 1.37],
	23: ["8b7250", "504838", .91, .78, .94],
	30: ["c5ac81", "a68e6d", .91, .22, 1.17],
	31: ["808154", "a89266", .86, .74, 1.48],
	32: ["585f54", "383b32", .82, .53, 1.20],
	33: ["876648", "493d31", .96, .87, 1.03],
	90: ["b59c76", "918063", .26, .12, 1.01],
	91: ["6c7755", "494a38", .55, .67, 1.13],
	92: ["788068", "464c3c", .61, .47, 1.26],
	130: ["b19a79", "8f8364", .106, .135, 1.012],
	131: ["66774a", "8c8962", .0, .0, 1.],
	132: ["636846", "3d4334", .293, .428, 1.067],
	133: ["a69371", "7b7257", .0, .0, 1.],
	140: ["717352", "51553a", .471, .217, 1.231],
	141: ["757b43", "ac946c", .0, .0, 1.],
	142: ["696d4e", "393f34", .461, .58, 1.109],
	143: ["686c4d", "494d37", .0, .0, 1.],
	93: ["a6916e", "6b5e47", .66, .57, 1.05],
}

# Visual bind points, local Z from front to rear; raised wheels are the ends of the loop.
# Half-spacing / width / radius / road contacts / front, rear, height and radius of ends.
const GEAR = {
	20: [1.43,.62,.316, [-2.25,-1.38,-.62,.11,.84,1.57,2.30], [-3.19,3.12,.769,.329]],
	21: [1.48,.62,.363, [-2.14,-1.36,-.55,.31,1.26,2.20], [-2.72,2.78,.743,.26]],
	22: [1.39,.61,.344, [-2.06,-1.24,-.42,.40,1.22,2.05], [-2.81,2.78,.65,.292]],
	23: [1.43,.62,.352, [-2.22,-1.37,-.56,.23,1.09,1.93], [-2.82,2.68,.69,.26]],
	30: [1.42,.56,.313, [-1.96,-1.15,-.34,.47,1.28,2.09], [-2.69,2.98,.679,.282]],
	31: [1.36,.56,.345, [-2.02,-1.17,-.33,.48,1.26,2.04], [-2.67,2.75,.68,.28]],
	32: [1.32,.55,.32, [-2.19,-1.23,-.21,.65,1.38,2.14], [-2.90,2.81,.65,.285]],
	33: [1.38,.54,.378, [-2.097,-1.222,-.352,.516,1.384,2.252], [-2.79,3.04,.648,.268]],
	90: [.92,.333,.496, [-1.82,1.59], []],
	91: [.97,.339,.530, [-2.04,1.498], []],
	92: [1.15,.335,.538, [-2.14,1.17,2.544], []],
	93: [.96,.356,.579, [-1.786,1.733], []],
	130:[1.072,.413,.568, [-1.918,1.985], []],
	131:[.960,.349,.500, [-1.85,1.85], []],
	132:[.937,.407,.568, [-1.752,1.752], []],
	133:[1.062,.383,.574, [-1.93,1.913], []],
	140:[.966,.425,.534, [-2.353,.893,1.975], []],
	141:[1.214,.513,.69, [-3.441,-1.477,2.252,4.207], []],
	142:[1.147,.438,.676, [-2.775,1.248,2.862], []],
	143:[.993,.398,.553, [-2.901,1.903,3.303], []],
}

# [FICTIONAL] Variant codes select the baked fitout. Wheel spacing stays
# tied to the donor vehicle used by pipeline/column/specialists.py.
const DONORS = {15:Vents.DONORS}
var _fleet = {}
var _meshes = {}

func _mesh(key: String) -> Mesh:
	if not _meshes.has(key):
		var scene = load(ART + key + ".glb").instantiate()
		var part = scene if scene is MeshInstance3D else scene.find_children("*", "MeshInstance3D", true, false)[0]
		_meshes[key] = part.mesh
		scene.free()
	return _meshes[key]

func _treat(mesh: Mesh, key: int, donor:int) -> Array:
	var coat = COATS[key]
	var finishes = []
	for i in mesh.get_surface_count():
		var source = mesh.surface_get_material(i) as StandardMaterial3D
		var mat = ShaderMaterial.new()
		mat.shader = CabGlass if source.resource_name=="visionUpper" else FINISH
		mat.set_shader_parameter(&"creases",preload("res://assets/units/column/shaped/creases.dds"))
		mat.set_shader_parameter(&"sediment",Surface.grain())
		if key in Traverse.POINTS and key in preload("res://code/column/sockets.gd").SHAPES:
			var seat=preload("res://code/column/sockets.gd").SHAPES[key][0]
			mat.set_shader_parameter(&"scale_map",preload("res://assets/units/column/tempered.png"))
			mat.set_shader_parameter(&"fixed_seat",Vector2(seat,Traverse.POINTS[key][0]))
		preload("res://code/aftermath.gd").bind_wear(mat)
		mat.set_shader_parameter("grain", ENAMEL)
		if source.albedo_texture:
			mat.set_shader_parameter("base", source.albedo_texture)
		if source.normal_enabled:
			mat.set_shader_parameter("relief", source.normal_texture)
			mat.set_shader_parameter("normal_pass", true)
		if source.roughness_texture:
			mat.set_shader_parameter("rough", source.roughness_texture)
			mat.set_shader_parameter("surface_pass", true)
		var slot=source.resource_name
		if slot in ["paintLower","paintUpper","paintTube","paintJack","paintRod","paintCarrier","paintRest","trimLower"]:
			mat.set_shader_parameter(&"livery",key)
			if key/10==14 and slot=="paintTube": mat.set_shader_parameter(&"apertures",true)
			mat.set_shader_parameter(&"lettering",STENCILS)
			mat.set_shader_parameter(&"grain",WORKSHOP)
			mat.set_shader_parameter(&"coat",Color(coat[0]))
			mat.set_shader_parameter(&"fleck",Color(coat[1]))
			mat.set_shader_parameter(&"sand_wash",key==20)
			if key in [21,31,131,141]: mat.set_shader_parameter(&"base",BLOCKS)
			elif key in [22,33] and slot=="paintLower": mat.set_shader_parameter(&"base",preload("res://assets/units/column/log.png"))
		elif slot.begins_with("paint"):
			if donor==93 and source.resource_name=="paint0": mat.set_shader_parameter("existing_wheel",true)
			mat.set_shader_parameter("coat", Color(coat[0]))
			mat.set_shader_parameter("fleck", Color(coat[1]))
			mat.set_shader_parameter("repaint", coat[2])
			mat.set_shader_parameter("pattern", coat[3])
			mat.set_shader_parameter("gain", coat[4])
			mat.set_shader_parameter("sand_wash", key==20)
		elif slot.begins_with("glazing") or slot=="visionUpper":
			mat.set_shader_parameter("glass", true)
			if slot!="visionUpper": preload("res://code/column/windscreen.gd").fit(mat,donor,true)
			mat.set_shader_parameter("panes",preload("res://assets/structures/fractures.dds"))
			mat.set_shader_parameter("base", TREELINE)
		elif source.resource_name.begins_with("textile"):
			mat.set_shader_parameter("textile", true)
			mat.set_shader_parameter("grain", CANVAS)
		elif source.resource_name.begins_with("trim"):
			mat.set_shader_parameter("trim", true)
			preload("res://code/column/windscreen.gd").fit(mat,donor,false)
			mat.set_shader_parameter("base", DEPOT)
		finishes.append(mat)
	return finishes

# [FICTIONAL] Two material instances per glazing layout. Both use the
# same sheet and wear coordinates through shell changes. The translucent
# one is only selected while a driver occupies the close cab.
func _seating(profile,key:int,donor:int):
	for i in profile.finishes.size():
		var far_glass=profile.finishes[i]
		if not far_glass.get_shader_parameter("glass") or far_glass.shader==CabGlass: continue
		var pane=ShaderMaterial.new()
		pane.shader=CabGlass
		for param in [&"creases",&"sediment",&"wear_fields",&"grain",&"panes",&"base",&"glass",&"washer",&"linkage",&"passes",&"pane_span",&"blade_fit"]:
			var value=far_glass.get_shader_parameter(param)
			if value!=null: pane.set_shader_parameter(param,value)
		return Cab.Trim.plan(donor,key%10,i,pane,far_glass)
	return {}

static var mould:ImageTexture

func _rolling(coat: Array) -> ShaderMaterial:
	var mat = ShaderMaterial.new()
	mat.shader = ROLLING
	if not mould: mould=ImageTexture.create_from_image(preload("res://assets/units/column/salvage/mould.res"))
	mat.set_shader_parameter(&"mould",mould)
	mat.set_shader_parameter(&"sediment",Surface.grain())
	mat.set_shader_parameter("grain", ENAMEL)
	mat.set_shader_parameter("enamel", Color(coat[0]))
	return mat

# [FICTIONAL] Pitch is the appearance of this game's joint spacing.
# Keep the original four reduced shadow surfaces and all imported LODs.
const PITCH={20:.194,21:.216,22:.159,23:.213}
const TRAIN={30:20,31:21,32:22,33:23}
var _running_meshes={}

func _running(key:int):
	if _running_meshes.has(key): return _running_meshes[key]
	var mesh=_mesh("running%d"%key)
	var blocks=[]
	var names=[]
	for i in mesh.get_surface_count():
		names.append(mesh.surface_get_material(i).resource_name)
		blocks.append([i])
	var pieces=Traverse.Design.surfaces(mesh,blocks)
	if mesh.shadow_mesh and mesh.shadow_mesh.get_surface_count()==pieces.size():
		var simple=Traverse.Design.surfaces(mesh.shadow_mesh,blocks)
		for i in pieces.size(): pieces[i].shadow_mesh=simple[i]
	var result={pitch=PITCH[key]}
	for i in pieces.size(): result[names[i]]=pieces[i]
	_running_meshes[key]=result
	return result

func _profile(key: int) -> Dictionary:
	var family = key/10
	var finish_key = 90+key%10 if DONORS.has(family) else key
	var donor = DONORS[family][key%10] if DONORS.has(family) else key
	var spec = GEAR[donor]
	var coat = COATS[finish_key]
	var shell = _mesh("body%d" % key)
	var tracked = not spec[4].is_empty()
	var gear=TRAIN.get(key,key)
	var wheel_key=str(key) if family in [13,14] else ""
	var running=_running(gear) if PITCH.has(gear) else {}
	var profile = {"shell":shell, "finishes":_treat(shell, finish_key, donor), "spec":spec, "tracked":tracked,
		"wheel":running.road if running else _mesh("roller" if tracked else "tyre"+wheel_key), "rim":_rolling(coat)}
	profile.outlet=Vents.new().form(key,Color(coat[0]))
	if key==20: profile.cups=Vents.new().form(key,Color(coat[0]),true)
	profile.lights=preload("res://code/column/lenses.gd").catalogue(key,donor)
	profile.front_glass=preload("res://code/column/windscreen.gd").CENTERS.get(donor,Vector3.ZERO)
	profile.wipers=preload("res://code/column/blades.gd").for_cab(donor)
	if profile.wipers:
		for j in shell.get_surface_count():
			if shell.surface_get_material(j).resource_name.begins_with("trim"):
				profile.springs=profile.finishes[j]
				break
	profile.panels=preload("res://code/column/panels.gd").new(key)
	profile.salvage=Metal.load_part("body%d"%key)
	if tracked or family==13:
		profile.mount=Traverse.layout(key,shell,profile.salvage)
	elif family==14:
		profile.mount=preload("res://code/column/launcher.gd").rig(key,shell,profile.salvage)
	if not tracked:
		profile.seat=_seating(profile,key,donor)
		profile.sheet=Metal.load_part("sheet%d"%donor)
		profile.casing=Metal.load_part("rim"+wheel_key)
		profile.band_mesh=load(Metal.ART+"tread"+wheel_key+".res")
		if family in [13,14]: profile.rim.set_shader_parameter(&"livery",key)
	profile.rim.set_shader_parameter("pneumatic", not tracked)
	if tracked:
		profile.shoe = running.shoe if running else _mesh("shoe")
		profile.belt = _rolling(coat)
		if running:
			profile.ends=[running.idler,running.drive]
			profile.pitch=running.pitch
			profile.rubber_idler=gear==20
			profile.front_drive=key in [30,31,33]
			profile.rim.set_shader_parameter(&"livery",key)
			var patinated=preload("res://assets/units/column/tempered.png")
			profile.rim.set_shader_parameter(&"plate",patinated)
			profile.belt.set_shader_parameter(&"plate",patinated)
			profile.rim.set_shader_parameter(&"grain",WORKSHOP)
			profile.rim.set_shader_parameter(&"mould",STENCILS)
			profile.rim.set_shader_parameter(&"running",[.822,.802,.879,.884][key%10])
			profile.cast=profile.rim.duplicate()
			profile.cast.set_shader_parameter(&"running",1.1)
			profile.belt.set_shader_parameter(&"running",1.2)
			profile.belt.set_shader_parameter(&"grain",WORKSHOP)
		Ride.make_contour(profile)
	profile.contact = Ride.contact_map(profile)
	return profile

# [FICTIONAL] Trigger the loose trim, tyre and plume pipelines once
# under the loading sheet. Never add this body to the simulation.
class LevelFloor:
	func height(_pos:Vector2) -> float: return .0

func prepare_wreck(parent:Node):
	var hidden=spawn({design=9,faction=2,id=0})
	hidden.position.z=-9.
	parent.add_child(hidden)
	hidden.retire()
	hidden.rest_on(LevelFloor.new())
	var volume=preload("res://code/atmos/plume.gd").new()
	volume.bind(hidden)
	var ash=preload("res://code/atmos/ash.gd").new()
	ash.bind(hidden)
	ash.release(preload("res://code/atmos/fire.gd").source(Vector3(0.,1.,0.),.0,24.,true))
	ash.draw(LevelFloor.new(),1.5,Vector3(0.,.0,9.),1)
	volume.paint({point=Vector3(0.,1.,0.),started=.0,span=24.,seed=768,preview=true,blend=.0},
		1.5,Vector3(0.,.0,9.),1,1)
	await RenderingServer.frame_post_draw
	hidden.queue_free()

func spawn(e: Dictionary) -> Node3D:
	var key = e.design * 10 + e.faction
	if not _fleet.has(key):
		_fleet[key] = _profile(key)
	var root = Ride.new()
	root.fit(_fleet[key],e.id)
	return root

func pose(node: Node3D, e: Dictionary, terrain, dt: float, _clock: float, distance: float):
	node.place(e,terrain,dt,distance)
	if node.mount and not node.wrecked:
		var prior=node.mount.released
		node.mount.simulate(dt,e)
		if node.mount.long_gun and node.mount.released!=prior:
			# Feed the suspension once, in its own tilted frame.
			var a=node.mount.yaw
			var lift=node.mount.pitch
			node.rate+=Vector3(.479*cos(a)*cos(lift),-.517*sin(lift),-.383*sin(a))
	if node.wrecked or not node.seat: return
	if node.seat.cab in Observer.SOCKETS:
		if node.lookout and distance>=Observer.LEAVE:
			node.lookout.leave()
			node.lookout=null
		elif not node.lookout and distance<Observer.ENTER:
			node.lookout=Observer.new()
			node.mount.upper.add_child(node.lookout)
			node.lookout.fit(node)
		if node.lookout: node.lookout.advance(node,_clock,distance)
	if distance>=Cab.LEAVE and node.driver:
		node.empty_seat()
	elif distance<Cab.ENTER and not node.driver:
		node.driver=Cab.new()
		node.body.add_child(node.driver)
		node.driver.seat(node,node.seat)
	if node.driver: node.driver.advance(node,_clock)
