extends Node3D
# [FICTIONAL] Audio and visual effects use authored game timing and response curves.

const Book = preload("res://code/book.gd")
const Mixer = preload("res://code/atmos/mixer.gd")
const Weather = preload("res://code/atmos/weather.gd")
var entities_by_id: Dictionary = {}
var sim
var terrain
var mix
var effects
var chips = preload("res://code/atmos/fragments.gd").new()
var options = {quality=1, volume=1., bank=0}

func setup(game, field):
	sim = game
	terrain = field
	var climate = Book.weather(sim.cfg)
	add_child(chips)
	chips.setup(terrain)
	mix = Mixer.new()
	add_child(mix)
	mix.setup(game, field, climate)
	effects = Weather.new()
	add_child(effects)
	effects.chips=chips
	effects.setup(game, field, climate)
	settings(options)

func settings(gfx: Dictionary):
	options = gfx
	if mix:
		mix.settings(gfx)
		effects.level(gfx.quality)

# The model studies have one independent moving subject. Retarget the
# existing sound and weather emitters together; never carry marks back to play.
func present(state, roots):
	entities_by_id = roots
	mix.sim = state
	mix.stop_glass()
	effects.sim = state
	effects.previous.clear()
	effects.billows.clear()
	effects.squalls.clear()
	for light in effects.glows: light.node.queue_free()
	effects.glows.clear()
	if terrain.ruts: terrain.ruts.clear()
	effects.press.clear()
	effects.next_sort = 0.
	for source in [effects.particles,effects.trails,effects.prints,effects.scars,effects.ejecta]:
		source.retire(INF)

# [FICTIONAL] A shorter, private version of the wreck column for the viewer.
func wreck_preview(model,moving:bool):
	effects.particles.retire(INF)
	effects.billows.clear()
	if moving:
		var at=preload("res://code/aftermath.gd").contact(model)
		effects.billows.ignition(at,effects.now,5.2,true)

func update_view(camera: Camera3D, dt: float):
	mix.pause_world(dt <= 0.)
	effects.update(camera, dt, entities_by_id, mix)
	if dt > 0.:
		mix.update_air(camera.global_position, dt)
		mix.update_motors(camera.global_position, dt, entities_by_id)

func cue(event: Dictionary):
	var entity = sim.entities.get(event.get("id", 0))
	var p = Vector3.ZERO
	# The match emits observed local incidents plus command-wide notices.
	# A click, sector report or queue acknowledgement never places a world cue
	# at the destination of a command in unexplored territory.
	if event.type in ["hit", "blast", "breach", "spawn", "build", "finish", "launch"]:
		var point = event.pos
		p = Vector3(point.x, terrain.height(point), point.y)
		if entity != null and entity.air and entities_by_id.has(entity.id):
			p = entities_by_id[entity.id].global_position
		p = event.get("contact",p)
		if event.type in ["hit", "blast", "breach", "launch"]: effects.disturb(event, p)
	mix.event(event, p, entity)
