extends Node3D
# [FICTIONAL] Procedural world, surface response and animation use authored game values.

const Book = preload("res://code/book.gd")
const Timber = preload("res://code/growth/windfall.gd")
const Stands = preload("res://code/growth/stands.gd")
const Sod = preload("res://code/growth/sod.gd")
const Leaves = preload("res://code/growth/leaves.gdshader")
const Scans=preload("res://code/growth/scans.gd")
const CUT = Color(.48,0.,0.)

var stands = Stands.new()
var timber
var sod = Sod.new()
var sim
var land
var span: int
var mask: Image
var map: ImageTexture
var common = ShaderMaterial.new()
var level = 1
var sites = {}
var last_scan = 0.
var dirty = false

func setup(match_state, terrain, obstacles,field_cover=[]):
	sim = match_state
	land = terrain
	span = ceili(sim.half+112.)*2
	mask = Image.create(span*2,span*2,false,Image.FORMAT_R8)
	mask.fill(Color.WHITE)
	for start in sim.starts:
		_disk(start,45.,CUT)
	for sector in sim.sectors:
		_disk(sector.pos,sector.radius+2.,CUT)
	var pad=sim.sectors[0].pos
	_disk(pad,25.,CUT)
	_disk(sim.orbit.works,16.7,CUT)
	var sections=ceili(pad.distance_to(sim.orbit.works)*.63)
	for i in sections+1:
		_disk(pad.lerp(sim.orbit.works,float(i)/sections),5.2,Color.BLACK)
	# The permanent service court occupies only the right-hand lobe of
	# the starting plot. Keep both walks clear even after demolition.
	for start in sim.starts:
		var forward = -start.normalized()
		var right = Vector2(-forward.y,forward.x)
		_disk(start + right*16.7 + forward*6.6,8.8,Color.BLACK)
		_disk(start + right*17.0 + forward*1.8,8.5,Color.BLACK)
	timber=Timber.new()
	add_child(timber)
	for rect in obstacles:
		_rect(rect.grow(.48))
		timber.obstacles.append(rect)
	# [FICTIONAL] Keep roots and crowns clear. A natural margin still
	# admits grasses, fallen leaves and small shoots through the rails.
	for rect in field_cover:
		var margin=rect.grow(.068)
		mask.fill_rect(Rect2i(_pixel(margin.position),Vector2i((margin.size*2.).ceil())+Vector2i.ONE),Color(.819,0,0))
	for item in sim.ground.field.blocks:
		timber.obstacles.append(item.box)
	_buildings()
	map = ImageTexture.create_from_image(mask)
	dirty = false
	var noise = FastNoiseLite.new()
	noise.seed = int(sim.cfg.seed)^0x7aca
	noise.frequency = .025
	noise.fractal_octaves = 4
	common.shader = Leaves
	common.set_shader_parameter("clearings",map)
	common.set_shader_parameter("field_span",float(span))
	common.set_shader_parameter("cloudlets",ImageTexture.create_from_image(noise.get_seamless_image(320,320)))
	common.set_shader_parameter("snow",.76 if Book.weather(sim.cfg) == 3 else (.3 if sim.cfg.region == 4 else 0.))
	Scans.bind(common,true)
	stands.setup(self,sim,terrain)
	timber.arrange(terrain,self,level)
	sod.setup(self,sim)
	quality(level)

func specimen(key: String) -> Mesh:
	return Scans.mesh(key)

func surface(species: int) -> ShaderMaterial:
	var material = common.duplicate()
	material.set_shader_parameter("species",species)
	land.bind_relief(material)
	return material

func quality(value: int):
	level = value
	if timber: timber.level=value
	stands.quality(value)
	sod.quality(value)

func _pixel(p: Vector2) -> Vector2i:
	return Vector2i((p*2.).floor())+Vector2i(span,span)

func open_ground(p: Vector2, margin: float) -> bool:
	var c = _pixel(p)
	var side = ceili(margin*2.)
	return mask.get_pixelv(c).r > .95 and mask.get_pixel(c.x-side,c.y).r > .95 and mask.get_pixel(c.x+side,c.y).r > .95 and mask.get_pixel(c.x,c.y-side).r > .95 and mask.get_pixel(c.x,c.y+side).r > .95

func _disk(p: Vector2, radius: float, value: Color):
	var c = _pixel(p)
	var r = ceili(radius*2.)
	for y in range(-r,r+1):
		var w = floori(sqrt(r*r-y*y))
		mask.fill_rect(Rect2i(c.x-w,c.y+y,2*w+1,1),value)

func _rect(area: Rect2):
	mask.fill_rect(Rect2i(_pixel(area.position),Vector2i((area.size*2.).ceil())+Vector2i.ONE),Color.BLACK)

func _buildings():
	for id in sim.entities:
		var e = sim.entities[id]
		if not e.building or sites.has(id) or not e.visible: continue
		sites[id] = true
		var dim = Book.BUILDINGS[e.kind].size
		var extent = Vector2(dim.x,0.).rotated(e.yaw).abs()+Vector2(0.,dim.y).rotated(e.yaw).abs()
		var footprint = Rect2(e.pos-.5*extent,extent).grow(.36)
		_rect(footprint)
		stands.cut(footprint.grow(.8))
		timber.clear_plot(footprint.grow(.8))
		timber.obstacles.append(footprint)
		dirty = true

func update_view(camera: Camera3D, _dt: float, clock:float=-1.):
	if sim.time >= last_scan+.23:
		_buildings()
		last_scan = sim.time
	if dirty:
		map.update(mask)
		dirty = false
	var eye = camera.global_position
	stands.update(eye)
	timber.update_at(sim.time if clock<.0 else clock,eye)
	sod.update(eye,land)

func roll(event,clock:float):
	var roots=stands.cut(Rect2(event.origin,Vector2.ZERO).grow(.009),true)
	for actor in roots:
		var piece=timber.plant(actor[0],actor[1],actor[2])
		timber.break_at(piece,event.origin,.81,clock,event.get("quiet",false),event.direction,event.speed)

func impact(p: Vector2, radius: float, clock:float=.0, quiet=false):
	_disk(p,radius,Color.BLACK)
	var pieces=stands.cut(Rect2(p-Vector2.ONE*radius,Vector2.ONE*radius*2.),true)
	timber.accept(pieces,p,radius,clock,quiet)
	dirty=true

# [FICTIONAL] Keep the clearing as narrow as the object, including a
# single line of hedge. A circular pad could remove trees across the road.
func clear_lot(area:Rect2,keep_grass=false):
	if not keep_grass: _rect(area.grow(.32))
	stands.cut(area)
	timber.clear_plot(area)
	dirty=true

func building_pad(p:Vector2,radius:float):
	_disk(p,radius,Color.BLACK)
	var area=Rect2(p-Vector2.ONE*radius,Vector2.ONE*radius*2.)
	stands.cut(area)
	timber.clear_plot(area)
	dirty=true
