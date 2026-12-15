extends RefCounted
# [FICTIONAL] Presentation rig, movement and surface response use game values.

const Flying = preload("res://code/drones/suspension.gd")
const FORMS = [
	[preload("res://assets/units/drones/kite_0.gltf"), preload("res://assets/units/drones/kite_1.gltf"),
	 preload("res://assets/units/drones/kite_2.gltf"), preload("res://assets/units/drones/kite_3.gltf")],
	[preload("res://assets/units/drones/tern_0.gltf"), preload("res://assets/units/drones/tern_1.gltf"),
	 preload("res://assets/units/drones/tern_2.gltf"), preload("res://assets/units/drones/tern_3.gltf")],
	[preload("res://assets/units/drones/swift_0.gltf"), preload("res://assets/units/drones/swift_1.gltf"),
	 preload("res://assets/units/drones/swift_2.gltf"), preload("res://assets/units/drones/swift_3.gltf")]
]

var _shell = ShaderMaterial.new()
var _exposure = PlaneMesh.new()
var _gusts = FastNoiseLite.new()

func _init():
	_shell.shader = preload("res://code/drones/shell.gdshader")
	preload("res://code/aftermath.gd").bind_wear(_shell)
	_shell.set_shader_parameter("finish", preload("res://assets/units/drones/finish.png"))
	_shell.set_shader_parameter("grain", preload("res://assets/units/drones/nap.png"))
	_shell.set_shader_parameter("response", preload("res://assets/units/drones/orm.png"))
	var blur = ShaderMaterial.new()
	blur.shader = preload("res://code/drones/exposure.gdshader")
	_exposure.size = Vector2.ONE
	_exposure.material = blur
	_gusts.seed = 6813
	_gusts.frequency = 1.0
	_gusts.fractal_octaves = 2

func spawn(e: Dictionary) -> Node3D:
	var rig = Flying.new()
	rig.setup(e, FORMS[e.kind - 4][e.faction].instantiate(), _shell, _exposure)
	return rig

func pose(node: Node3D, e: Dictionary, _terrain, dt: float, clock: float, distance: float):
	node.perform(e, dt, clock, distance, _gusts)
