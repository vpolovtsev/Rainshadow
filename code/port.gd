extends Node3D
# [FICTIONAL] Game environment and presentation model. Values are artistic approximations.

const Hangar = preload("res://assets/survey/observatory.glb")
const Platform = preload("res://assets/survey/platform.glb")
const Freight = preload("res://assets/survey/freight.glb")
const Wheel = preload("res://assets/survey/freight-wheel.glb")
const Orbiter = preload("res://assets/survey/orbiter.glb")
const Book = preload("res://code/book.gd")
const Enamel = preload("res://art/enamel.gdshader")
const Finish = preload("res://assets/survey/platform_metal_plate_02_rough_1k.png")
var obstacles = []
var terrain
var sim
var truck
var hubs = []
var angle = 0.
var flight
var pad
var direction:Vector2
var fade = 0.
var worklight = OmniLight3D.new()
var emission = OmniLight3D.new()
var loading = OmniLight3D.new()

func _ground(p:Vector2):
	return Vector3(p.x,terrain.height(p),p.y)

# Each wheel shares the source finishes. Keep the imported PBR scans and
# emission intact, and don't edit a cached material when the weather changes.
func _surfaces(raining:bool):
	var finishes = {}
	for part in find_children("*","MeshInstance3D",true,false):
		for i in part.mesh.get_surface_count():
			var mat:StandardMaterial3D = part.mesh.surface_get_material(i)
			if mat.emission_enabled: continue
			if not finishes.has(mat):
				if mat.albedo_texture:
					if not raining: continue
					var wet = mat.duplicate()
					wet.roughness *= .67
					wet.clearcoat_enabled = true
					wet.clearcoat = .39
					wet.clearcoat_roughness = .19
					finishes[mat] = wet
				else:
					var paint = ShaderMaterial.new()
					paint.shader = Enamel
					paint.set_shader_parameter("pigment",mat.albedo_color)
					paint.set_shader_parameter("response",Vector2(mat.roughness,mat.metallic))
					paint.set_shader_parameter("finish",Finish)
					paint.set_shader_parameter("glazing",mat.roughness<.3)
					finishes[mat] = paint
			part.set_surface_override_material(i,finishes[mat])

func setup(game,field):
	sim = game
	terrain = field
	var depot = sim.orbit.works
	var end = sim.sectors[0].pos
	direction = depot.direction_to(end)
	var bearing = atan2(-direction.x,-direction.y)
	var works = Hangar.instantiate()
	add_child(works)
	works.position = _ground(depot)
	works.rotation.y = bearing
	pad = Platform.instantiate()
	add_child(pad)
	pad.position = _ground(end)
	pad.rotation.y = bearing
	truck = Freight.instantiate()
	add_child(truck)
	truck.rotation.y = bearing
	for side in [-1.,1.]:
		for axle in [-2.42,-1.36,1.36,2.42]:
			var hub = Node3D.new()
			truck.add_child(hub)
			hub.position = Vector3(side*1.15,.46,axle)
			var wheel = Wheel.instantiate()
			hub.add_child(wheel)
			if side<0.: wheel.rotation.y = PI
			hubs.append(hub)
	flight = Orbiter.instantiate()
	add_child(flight)
	flight.position = pad.position+Vector3.UP*.59
	_surfaces(Book.weather(game.cfg)==2)
	for p in [depot,end]: obstacles.append(Rect2(p-Vector2(6.2,6.2),Vector2(12.4,12.4)))
	for source in [worklight,emission,loading]:
		add_child(source)
		source.light_color = Color("ffbb77")
		source.omni_range = 8.6
		source.shadow_enabled = false
	worklight.position = _ground(depot+direction*4.) + Vector3.UP*5.
	emission.omni_range = 22.
	loading.position = pad.position+Vector3(2.,8.,-1.)
	update_view(0.)

func update_view(dt):
	var o = sim.orbit
	var state = o.resume if o.phase=="interrupted" else o.phase
	var delivery = state in ["ready","transit","blocked"]
	truck.visible = delivery and (o.team==0 or sim.visible_at(o.pos))
	if truck.visible:
		var start = o.works + direction*7.3
		var end = sim.sectors[0].pos - direction*6.25
		var p = start.lerp(end,o.progress if state!="ready" else 0.)
		var goal = _ground(p)
		var gap = truck.position.distance_to(goal)
		if gap>3.:
			truck.position = goal
		elif gap>.0001:
			var ease = 1.-exp(-21.*dt)
			truck.position = truck.position.lerp(goal,ease)
			angle = fmod(angle - gap*ease/.46,TAU)
			for hub in hubs: hub.rotation.x = angle
		var ahead = terrain.height(p+direction*2.)
		var behind = terrain.height(p-direction*2.)
		truck.rotation.x = atan((ahead-behind)/4.)
	var preparing = state=="fabricating"
	if dt>0.: fade = fmod(fade+dt,TAU)
	worklight.light_energy = 2.2+.67*sin(fade*9.) if preparing else .22
	loading.light_energy = .62 if state!="blocked" else 2.9*smoothstep(.12,.9,sin(fade*4.))
	var airborne = state=="launch"
	flight.visible = state!="active"
	var rise = (245.*o.progress*o.progress) if airborne else 0.
	flight.position.y = pad.position.y+.59+rise
	emission.visible = airborne
	if airborne:
		emission.position = flight.position+Vector3.UP*.6
		emission.light_energy = 12.+3.*sin(fade*41.)
