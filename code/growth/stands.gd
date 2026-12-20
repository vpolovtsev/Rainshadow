extends RefCounted
# [FICTIONAL] Procedural world, surface response and animation use authored game values.

# Coarse batches survive the full-map view. Only the few batches near the lens
# split their buffers to expose full, individual branch and leaf geometry.
const KINDS = ["hedge", "fir", "spruce", "lime", "stone", "alder", "oak"]
const BLOCK = 64.
const DETAIL = [.64,1.,1.32]
const PAD = BLOCK * .715
const HEDGE = 0
const FIR = 1
const SPRUCE = 2
const LIME = 3
const STONE = 4
const ALDER = 5
const OAK = 6
# Height and crown radius of each scanned plant, before instance scaling.
const HEIGHTS = [1.41,8.74,7.68,5.01,.63,4.53,3.39]
const RADII = [.59,2.61,2.16,2.47,.52,1.79,2.08]
const Humus = preload("res://code/growth/humus.gdshader")

class Batch:
	var kind: int
	var center: Vector3
	var poses: Array[Transform3D] = []
	var shades = PackedColorArray()
	var contacts = PackedInt32Array()
	var feet = PackedInt32Array()
	var outer: MultiMeshInstance3D
	var inner: MultiMeshInstance3D
	var tier = -1

	func layer(surface, mesh, count):
		var node = MultiMeshInstance3D.new()
		var mm = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = mesh
		mm.instance_count = count
		node.multimesh = mm
		node.material_override = surface
		node.extra_cull_margin = 1.15
		return node

	func fill(split: float, eye: Vector3):
		var far_count = 0
		var near_count = 0
		for i in poses.size():
			var transform = poses[i]
			if split > 0. and eye.distance_squared_to(transform.origin) < split * split:
				inner.multimesh.set_instance_transform(near_count,transform)
				inner.multimesh.set_instance_custom_data(near_count,shades[i])
				near_count += 1
			else:
				outer.multimesh.set_instance_transform(far_count,transform)
				outer.multimesh.set_instance_custom_data(far_count,shades[i])
				far_count += 1
		outer.multimesh.visible_instance_count = far_count
		outer.visible = far_count > 0
		if inner:
			inner.multimesh.visible_instance_count = near_count
			inner.visible = near_count > 0

	func refresh(host, eye: Vector3, level: int):
		var distance = maxf(0.,center.distance_to(eye)-PAD)
		var scale = DETAIL[level]
		var full = (10. if kind == HEDGE else (19. if kind == STONE else 21.))*scale
		var medium = (72. if kind == HEDGE else (0. if kind == STONE else 173.))*scale
		var next = 2
		if distance < full:
			next = 0
		elif distance < medium:
			next = 1
		if next == tier and next != 0: return
		var asset = host.models[kind]
		if next == 0 and not inner:
			inner = layer(host.surfaces[kind],asset[0],poses.size())
			host.root.add_child(inner)
		if tier != next:
			outer.multimesh.mesh = asset[1 if next < 2 else 2]
			outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if next != 2 or (kind != STONE and kind != HEDGE) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			tier = next
		fill(full if next == 0 else 0.,eye)

var root
var land
var crossing
var region: int
var limit: float
var blocks = {}
var revision=0
var models = []
var surfaces = []
var grove = FastNoiseLite.new()
var edge = FastNoiseLite.new()
var rng = RandomNumberGenerator.new()
var last_eye = Vector3.INF
var level = 1
var shade = MultiMesh.new()
var shelter: Image

func setup(controller, sim, terrain):
	root = controller
	land = terrain
	if sim.get("ground"): crossing=sim.ground.crossing
	region = sim.cfg.region
	limit = sim.half + 78.
	rng.seed = int(sim.cfg.seed) ^ 0x64d576
	grove.seed = rng.randi()
	grove.frequency = .014
	grove.fractal_octaves = 3
	edge.seed = rng.randi()
	edge.frequency = .063
	edge.fractal_octaves = 2
	shelter = Image.create(root.span,root.span,false,Image.FORMAT_R8)
	for i in KINDS.size():
		var key = KINDS[i]
		var proxy = root.specimen(key + "_far")
		models.append([root.specimen(key), proxy if i == STONE else root.specimen(key + "_wood"), proxy])
		surfaces.append(root.surface(8+i))
	_woodlots()
	_banks(sim)
	if region == 0:
		_headlands(sim)
	_coppice()
	_contacts()
	# Two stages of area averaging turn individual crown footprints into
	# soft, permanent understory niches. Newly opened gaps retain their ferns.
	shelter.shrink_x2()
	shelter.shrink_x2()
	root.common.set_shader_parameter("shelter",ImageTexture.create_from_image(shelter))
	shelter = null
	for batch in blocks.values():
		batch.outer = batch.layer(surfaces[batch.kind],models[batch.kind][2],batch.poses.size())
		batch.center.y = batch.poses[0].origin.y
		root.add_child(batch.outer)

func _plant(kind: int, p: Vector2, height: float, spread: float, yaw: float, competition: float = 0.):
	var margin = .55 if kind == HEDGE or kind == STONE else 2.45
	if not root.open_ground(p, margin): return
	var road_edge = land.verge(p)
	if road_edge < margin + .8: return
	if kind != STONE:
		var radius = RADII[kind]*spread
		if radius > margin and not root.open_ground(p,radius):
			height *= .84
			spread *= .69
		spread = minf(spread, (road_edge+.23)/RADII[kind])
	if region == 0 and land.tillage(p) > .46: return
	var key = Vector3i(floori(p.x/BLOCK),kind,floori(p.y/BLOCK))
	var batch: Batch = blocks.get(key)
	if batch == null:
		batch = Batch.new()
		batch.kind = kind
		batch.center = Vector3((key.x+.5)*BLOCK,0.,(key.z+.5)*BLOCK)
		blocks[key] = batch
	var foot = .12 if kind == STONE else .072
	var position = Vector3(p.x,land.height(p)-height*foot,p.y)
	var tilt = rng.randf_range(-.23,.23) if kind == STONE else rng.randf_range(-.065,.065)
	var basis = Basis(Vector3.UP,yaw) * Basis(Vector3.FORWARD,tilt)
	basis = basis.scaled_local(Vector3(spread,height,spread*rng.randf_range(.84,1.14)))
	batch.poses.append(Transform3D(basis,position))
	# [FICTIONAL] Only the root occupies the lane. A canopy can hang
	# over passing traffic without breaking the whole tree.
	if crossing and absf(p.x)<root.sim.half+4. and absf(p.y)<root.sim.half+4.:
		var foot_size=[.332,.118,.126,.224,.33,.109,.216][kind]*spread
		batch.feet.append(crossing.add(&"plant",0,p,yaw,Vector2.ONE*foot_size,kind))
	else:
		batch.feet.append(0)
	var stand_tone = grove.get_noise_2dv(p+Vector2(-21.,132.))
	var leaf = clampf(.48 + stand_tone*.94 + rng.randf_range(-.19,.19),0.,1.)
	batch.shades.append(Color(leaf,rng.randf(),rng.randf(),competition))
	if kind != HEDGE and kind != STONE:
		var c = Vector2i(p.round()) + Vector2i.ONE*(root.span >> 1)
		var r = maxi(1,roundi(RADII[kind]*spread))
		var inset = floori(.32*r)
		shelter.fill_rect(Rect2i(c-Vector2i(r-inset,r),Vector2i(2*(r-inset),2*r)),Color.WHITE)
		if inset > 0:
			shelter.fill_rect(Rect2i(c-Vector2i(r,r-inset),Vector2i(2*r,2*(r-inset))),Color.WHITE)

func _tree(p: Vector2, growth: float):
	# Species mix changes by whole stands. Seedlings occupy their sheltered
	# fringe, around a taller central cohort with interlocking crowns.
	var aspect = grove.get_noise_2dv(p*.56+Vector2(34.,-73.))
	var evergreen = [.14,.71,.07,0.,1.][region]
	if region < 3: evergreen = clampf(evergreen + .86*aspect,.015,.98)
	var competition = smoothstep(.67,1.32,growth)
	var kind = LIME
	if rng.randf() < evergreen:
		kind = FIR if rng.randf() < .49 + .96*aspect else SPRUCE
	elif rng.randf() < [.37,.39,.55,.14,0.][region]:
		kind = ALDER
	elif rng.randf() < [.52,.38,.67,.8,0.][region]:
		kind = OAK
	var stature = [9.1,13.7,8.4,4.25,7.85][region]*growth*rng.randf_range(.75,1.31)
	var spread = rng.randf_range(.86,1.21)
	if kind == OAK: stature *= .81
	if kind == ALDER: spread *= 1.1
	if kind == FIR or kind == SPRUCE:
		stature *= 1.16
		spread *= lerpf(1.14,.79,competition) if region == 1 else 1.09
	else:
		spread *= lerpf(1.23,.97,competition)
	# Short regeneration and occasional veterans occupy separate patches.
	var cohort = edge.get_noise_2dv(p+Vector2(17.,43.))
	if cohort > .23:
		stature *= rng.randf_range(.39,.73)
		spread *= 1.12
		competition *= .41
	elif cohort < -.26:
		stature *= 1.14
		competition = maxf(competition,.78)
	var height = stature/HEIGHTS[kind]
	_plant(kind,p,height,height*spread,rng.randf()*TAU,competition)

func _woodlots():
	var pitch = [7.1,5.8,8.4,11.3,8.4][region]
	var width = ceili(limit*2./pitch)
	var threshold = [.17,-.054,.235,.5,.25][region]
	for z in width:
		for x in width:
			var p = Vector2(x+rng.randf(),z+rng.randf())*pitch - Vector2.ONE*limit
			var woods = grove.get_noise_2dv(p)
			var fringe = edge.get_noise_2dv(p)
			var belt = grove.get_noise_2dv(p*Vector2(.37,.65)+Vector2(-87.,19.))
			var stand = woods + fringe*.29 + belt*.41
			# Sheltered fingers of woodland and connected strips of exposure,
			# rather than the same round thickets on every map.
			if region == 1:
				stand += .48*grove.get_noise_2dv(Vector2(.37*p.x-.22*p.y,1.33*p.y+.64*p.x))
			elif region >= 3:
				stand += .25*edge.get_noise_2dv(Vector2(.35*p.x,p.y*.11))
			var vigor = .74 + .58*smoothstep(-.15,.48,stand)
			if stand > threshold and rng.randf() < .91:
				_tree(p,vigor)
			elif absf(stand-threshold) < .135 and rng.randf() < .32:
				for f in rng.randi_range(1,4):
					var size = rng.randf_range(.44,1.11)
					_plant(HEDGE,p+Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(.23,2.4),size,size*1.44,rng.randf()*TAU)
			if fringe < -.32 and rng.randf() < [.31,.26,.18,.83,.75][region]:
				var weight = rng.randf_range(.56,1.54)
				for k in rng.randi_range(2,5):
					var a = rng.randf()*TAU
					var scale = weight / (1.+k*.76)
					_plant(STONE,p+Vector2.from_angle(a)*k*.68,scale,scale*rng.randf_range(.86,1.4),a)

func _bank(a: Vector2, b: Vector2, width: float, side: float):
	var along = a.direction_to(b)
	var right = Vector2(-along.y,along.x)*side
	var p = a + right * width
	var stride = .84 if region < 3 else 1.37
	var steps = floori(a.distance_to(b)/stride)
	for j in steps:
		var loc = p+along*(j*stride+rng.randf_range(-.31,.31))
		var runs = grove.get_noise_2dv(loc * 1.66 + right * 19.)
		if runs < [-.14,-.15,.12,.19,.1][region]: continue
		loc += right*(edge.get_noise_2dv(loc)*2.4 + rng.randf_range(-.83,.83))
		if rng.randf() < [.1,.145,.14,.016,.078][region]:
			_tree(loc+right*2.4,rng.randf_range(.64,1.13))
		if rng.randf() < [.74,.64,.49,.24,.34][region]:
			var size = rng.randf_range(.44,.93) + maxf(0.,runs)*.63
			_plant(HEDGE,loc,size,size*rng.randf_range(1.56,2.4),rng.randf()*TAU)

func _banks(sim):
	for side in [-1.,1.]:
		for axis in [Vector2.RIGHT,Vector2.DOWN]:
			_bank(-axis*limit,axis*limit,9.3,side)
		for lane in land.lanes:
			for k in range(1,lane.size()):
				_bank(lane[k-1],lane[k],8.1,side)
		for start in sim.starts:
			if minf(absf(start.x),absf(start.y)) > 11.:
				_bank(start+start.normalized()*48.,Vector2.ZERO,9.1,side)

# A strip of tangled hawthorn with uneven flanks, occasional gaps and standards.
func _hedge(p: Vector2, along: Vector2, vigor: float):
	var crosswise = Vector2(-along.y,along.x)
	for j in range(-3,4):
		var at = p + along*(j*.86+rng.randf_range(-.25,.25)) + crosswise*rng.randf_range(-.58,.58)
		var height = vigor*rng.randf_range(.49,1.28)
		_plant(HEDGE,at,height,height*rng.randf_range(1.57,2.34),rng.randf()*TAU)
	if rng.randf() < .38:
		_tree(p + crosswise*rng.randf_range(-2.2,2.2),rng.randf_range(.54,1.12))

func _headlands(sim):
	# Find transitions from plough to pasture; trace the unworked side of each
	# seam. A second, broader field selects sustained runs and gaps for access.
	var stride = 6.
	var count = ceili(2.*limit/stride)
	var row = PackedFloat32Array()
	row.resize(count)
	for z in count:
		var left = 0.
		for x in count:
			var p = Vector2(x,z)*stride - Vector2.ONE*limit
			var crop = land.tillage(p)
			var across = x > 0 and (crop > .5) != (left > .5)
			var down = z > 0 and (crop > .5) != (row[x] > .5)
			row[x] = crop
			left = crop
			if not (across or down): continue
			var run = grove.get_noise_2dv(p*.76 + Vector2(73.,-51.))
			if run < .098: continue
			p -= (Vector2.RIGHT if across else Vector2.DOWN)*stride*.5
			var normal = Vector2(land.tillage(p+Vector2(4,0))-land.tillage(p-Vector2(4,0)),
				land.tillage(p+Vector2(0,4))-land.tillage(p-Vector2(0,4))).normalized()
			if normal == Vector2.ZERO: continue
			_hedge(p-normal*1.7,normal.orthogonal(),.74+run*.73)
	# The service yards have long-established shelterbelts around their backs.
	# Leave a break across each gate and leave the whole front of the yard open.
	for yard in sim.starts:
		var out = yard.normalized()
		var lateral = out.orthogonal()
		var depth = rng.randf_range(54.,65.)
		for side in [-1.,1.]:
			var gate = rng.randi_range(4,8)
			for j in range(1,13):
				if j == gate: continue
				var p = yard + out*depth + lateral*(side*6.*j)
				p += out*edge.get_noise_2dv(p*.42)*7.6
				_hedge(p,lateral,1.1+edge.get_noise_2dv(p)*.53)
				if j < 9 and j != 3:
					var q = yard + out*(depth-j*6.) + lateral*side*(58.+j*.74)
					_hedge(q,out,.91+edge.get_noise_2dv(q)*.37)

func _coppice():
	# Cluster low woody growth on the more sheltered side of each stand. A
	# contiguous fringe reads at inspection distance and from an oblique survey.
	for batch in blocks.values():
		if batch.kind == HEDGE or batch.kind == STONE: continue
		for pose in batch.poses:
			var p = Vector2(pose.origin.x,pose.origin.z)
			var aspect = edge.get_noise_2dv(p*.65)
			if aspect < [-.31,.05,.16,-.04,.1][region]: continue
			var along = Vector2.from_angle(aspect*5.+rng.randf_range(-.8,.8))
			var center = p + along*rng.randf_range(.86,3.15)
			var vigor = rng.randf_range(.47,1.05)
			var stems = rng.randi_range(3,6) if region == 0 else rng.randi_range(1,4)
			for i in stems:
				var at = center+Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(.26,2.45)
				var height = vigor*rng.randf_range(.42,1.23)
				_plant(HEDGE,at,height,height*rng.randf_range(1.72,2.81),rng.randf()*TAU)

func _contacts():
	# One instanced pass remains visible beyond the directional shadow cascades.
	# Keep a reverse index so cutting a tree removes the same ground impression.
	var count = 0
	for key in blocks:
		count += blocks[key].poses.size()
	var patch = PlaneMesh.new()
	patch.subdivide_width = 2
	patch.subdivide_depth = 2
	var mat = ShaderMaterial.new()
	mat.shader = Humus
	mat.set_shader_parameter("cloudlets",root.common.get_shader_parameter("cloudlets"))
	land.bind_relief(mat)
	patch.material = mat
	shade.transform_format = MultiMesh.TRANSFORM_3D
	shade.use_custom_data = true
	shade.mesh = patch
	shade.instance_count = count
	var index = 0
	for key in blocks:
		var batch: Batch = blocks[key]
		var radii = RADII[batch.kind] * (2. if batch.kind == STONE or batch.kind == HEDGE else 1.58)
		for i in batch.poses.size():
			var pose = batch.poses[i]
			var shape = pose.basis.get_scale()
			var foot = Basis.from_scale(Vector3(shape.x*radii,1.,shape.z*radii))
			var tint = batch.shades[i]
			var strength = .53 if batch.kind == HEDGE else .89
			batch.contacts.append(index)
			shade.set_instance_transform(index,Transform3D(foot,pose.origin))
			shade.set_instance_custom_data(index,Color(tint.r*TAU,tint.g,0.,strength))
			index += 1
	var node = MultiMeshInstance3D.new()
	node.multimesh = shade
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin = 2.
	root.add_child(node)

func quality(value: int):
	level = value
	last_eye = Vector3.INF
	for batch in blocks.values():
		batch.tier = -1
		if batch.kind == HEDGE or batch.kind == STONE:
			var radius = 462. if batch.kind == HEDGE else 159.
			batch.outer.visibility_range_end = radius * [.74,1.,1.42][value] + PAD
			batch.outer.visibility_range_end_margin = 8.

func update(eye: Vector3):
	if eye.distance_squared_to(last_eye) < 6.25: return
	last_eye = eye
	for key in blocks:
		var batch: Batch = blocks[key]
		batch.refresh(self,eye,level)

func cut(area: Rect2, circular=false) -> Array:
	# [FICTIONAL] Buildings remove an entire rectangle. Surface impacts
	# retain the individual scans, limited to the actual round opening.
	var lost=[]
	var center=area.get_center()
	var radius2=.25*area.size.x*area.size.x
	var from = Vector2i((area.position/BLOCK).floor())
	var to = Vector2i((area.end/BLOCK).floor())
	for x in range(from.x,to.x+1):
		for z in range(from.y,to.y+1):
			for kind in KINDS.size():
				var batch: Batch = blocks.get(Vector3i(x,kind,z))
				if not batch: continue
				for i in range(batch.poses.size()-1,-1,-1):
					var origin = batch.poses[i].origin
					var root_point=Vector2(origin.x,origin.z)
					var inside=center.distance_squared_to(root_point)<=radius2 if circular else area.has_point(root_point)
					if inside:
						if circular: lost.append([kind,batch.poses[i],batch.shades[i]])
						shade.set_instance_custom_data(batch.contacts[i],Color.TRANSPARENT)
						if i<batch.feet.size():
							if crossing: crossing.retire(batch.feet[i])
							batch.feet.remove_at(i)
						batch.contacts.remove_at(i)
						batch.poses.remove_at(i)
						revision+=1
						batch.shades.remove_at(i)
						batch.tier = -1
				if batch.tier < 0 and batch.outer:
					batch.refresh(self,last_eye,level)
	return lost
