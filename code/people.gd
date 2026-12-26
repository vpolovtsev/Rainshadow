extends RefCounted
# [FICTIONAL] Presentation rig, movement and surface response use game values.

const Weave=preload("res://code/people/weave.gd")
const Walker = preload("res://code/people/walker.gd")
const DIRECTORY = "res://assets/units/people/"
const FIVE = [Vector2(.01,-.94), Vector2(-1.11,-.52), Vector2(1.16,.05), Vector2(-.81,.71), Vector2(.39,1.06)]
# [FICTIONAL] Ease out of a loose two-row muster over the first few steps.
const MUSTER = [Vector2(.35,.03), Vector2(-.17,-.13), Vector2(.21,-.13), Vector2(-.32,-.13), Vector2(-.21,.02)]
const THREE = [Vector2(.0,-.7), Vector2(-.89,.39), Vector2(.85,.56)]

# [FICTIONAL] Four rows of five. Use linear eye colors here so studio
# lighting and the field use the same pigmentation beneath the cornea.
const IRIS=[
	Vector3(.163,.216,.232), Vector3(.153,.079,.038), Vector3(.196,.120,.062), Vector3(.132,.085,.059),
	Vector3(.176,.220,.168), Vector3(.142,.097,.064), Vector3(.140,.206,.212), Vector3(.113,.046,.023),
	Vector3(.092,.041,.024), Vector3(.159,.079,.036), Vector3(.081,.044,.026), Vector3(.116,.158,.135),
	Vector3(.219,.169,.084), Vector3(.104,.059,.037), Vector3(.105,.048,.029), Vector3(.143,.186,.192),
	Vector3(.125,.049,.029), Vector3(.158,.078,.036), Vector3(.205,.254,.237), Vector3(.119,.063,.029)
]

static func identity(unit_id:int,member:int):
	return posmod(unit_id*7+member*4,IRIS.size())

class Section extends Node3D:
	var alignment: float
	var muster=Vector2.INF
	var members: Array = []
	var featured=-1
	var crossing
	var tosser
	var observation=preload("res://code/people/observation.gd").new()
	func isolate(index:int):
		featured=index
		for i in members.size(): members[i].visible=index<0 or index==i

	func _notification(what: int):
		if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
			observation.clear()
			crossing=null
			# A hidden section may reappear in an entirely different street.
			for actor in members:
				actor.waiting = true
				actor.clear_startle()
				if actor.posture: actor.posture.reset(actor)

var sources = {}
var builders = {}
var fabrics = {}

func cloth(faction: int, shade: int) -> ShaderMaterial:
	var index = faction*IRIS.size() + shade
	if not fabrics.has(index):
		var m = ShaderMaterial.new()
		m.shader = preload("res://code/people/cloth.gdshader")
		m.set_shader_parameter("gloves",Weave.pattern("gloves"))
		m.set_shader_parameter("twill",Weave.pattern("twill"))
		m.set_shader_parameter("canvas",Weave.pattern("canvas"))
		m.set_shader_parameter("tissue_field",Weave.pattern("tissue"))
		# Adjacent members step by four portraits. Cycle through tapers
		# within that row too, so one group can show all four cuts.
		m.set_shader_parameter("taper",float((shade+floori(shade*.25))%4))
		m.set_shader_parameter("hairline",Weave.linear_field(DIRECTORY+"nape.bin",2048,3584,Image.FORMAT_R8))
		m.set_shader_parameter("irides",Weave.linear_field(DIRECTORY+"irides.bin",1920,2304,Image.FORMAT_RG8))
		m.set_shader_parameter("follicles",Weave.linear_field(DIRECTORY+"follicles.bin",4480,3072,Image.FORMAT_R8))
		m.set_shader_parameter("print_map", load(DIRECTORY+"cloth_%d.png" % faction))
		m.set_shader_parameter("fibres", preload("res://assets/units/people/fibre.png"))
		m.set_shader_parameter("finish", preload("res://assets/units/people/finish.png"))
		m.set_shader_parameter("dye", [Color(.97,.965,.95),Color(.86,.88,.87),Color(1.,.98,.93),Color(.96,.91,.88),Color(.89,.91,.87)][shade%5])
		m.set_shader_parameter("portraits", preload("res://assets/units/people/portraits.png"))
		m.set_shader_parameter("skin_map", preload("res://assets/units/people/skin.png"))
		m.set_shader_parameter("iris_dye", IRIS[shade])
		m.set_shader_parameter("portrait", float(shade))
		fabrics[index] = m
	return fabrics[index]

func spawn(e: Dictionary,wanted=null) -> Node3D:
	var workwear=preload("res://code/people/load.gd").workwear(e.design)
	var actors=builders if workwear else sources
	if not actors.has(e.faction):
		var cut="builder_%d.glb" if workwear else "crew_%d.glb"
		actors[e.faction]=load(DIRECTORY + cut % e.faction)
	var group = Section.new()
	group.alignment = e.yaw
	var rng = RandomNumberGenerator.new()
	rng.seed = e.id * 491 + e.faction*773 + e.kind*367
	var heavy = e.kind == 1
	var slots = THREE if e.spec.count==3 else FIVE
	for i in e.spec.count:
		if wanted and i>wanted[-1]: break
		var actor = Walker.new()
		var shift = Vector2(rng.randf_range(-.104,.104),rng.randf_range(-.126,.126))
		var size = ([1,2,2] if heavy else [0,1,0,0,1])[i]
		if e.design<0: size=-1
		if wanted and not wanted.has(i):
			actor.build_variant(size,heavy,rng)
			actor.free()
			continue
		var shades = posmod(e.id+i*3+e.faction,5) < 2
		# Without replacement within a section. Neither role nor complexion is
		# tied to faction. Stagger the opening strides, then pace by distance.
		var face = identity(e.id,i)
		actor.carriage = i
		actor.fit(actors[e.faction].instantiate(), cloth(e.faction, face), slots[i]+shift, size, shades, heavy, rng)
		actor.gear.fit(actor,e.design,e.faction)
		if e.design>=0:
			actor.posture=preload("res://code/people/posture.gd").new()
			actor.posture.fit(actor)
		actor.cycle = fposmod(e.id*.369 + i*.39 + actor.cycle*.068, 1.0)
		actor.visible = i < e.count
		group.add_child(actor)
		group.members.append(actor)
	return group

# [FICTIONAL] A pause for the map reader on the display circuit. The
# skirmish always uses the movement and stop orders from the match.
static func study_pace(clock:float,pace:float):
	var t=fposmod(clock,12.8)
	var approach=1.-smoothstep(1.44,2.42,t)
	var restart=smoothstep(5.66,6.85,t)
	var settle=smoothstep(10.25,12.62,t)
	var stroll=minf(1.38,pace)
	return approach*stroll+restart*lerpf(minf(3.2,pace),stroll,settle)

func pose(node: Node3D, e: Dictionary, terrain, dt: float, clock: float, distance: float):
	var group: Section = node
	var origin = Vector2(node.global_position.x, node.global_position.z)
	var yaw = node.global_rotation.y
	# A reversal changes facing, not everybody's place in line. Fold an about
	# turn into the nearest equivalent stance so paths never cross at the centre.
	var error = wrapf(yaw-group.alignment, -PI*.5, PI*.5)
	var pace: float = e.vel.length()
	# Measure the real approach even when the camera skipped the walk.
	var spread=.0
	if group.muster.is_finite():
		var gone=maxf(group.muster.distance_to(origin),e.get("travel",.0))
		spread=1.-smoothstep(.0,2.8,gone)
		if spread<=.0: group.muster=Vector2.INF
	var cue=group.observation
	if cue.remaining>.0: cue.update(dt)
	var slew = dt*1.3*smoothstep(.26, 1.94, pace)
	group.alignment += clampf(error, -slew, slew)
	var dug=e.get("dug_in",false)
	if dug and not group.crossing:
		group.crossing=preload("res://code/people/trench_walk.gd").new()
		group.crossing.start(group,e.pos,e.yaw,e.door,true,e.count)
	if group.crossing and group.crossing.update(group): group.crossing=null
	var age=e.get("toss_age",-1.)
	if age<.0 or age>.875: group.tosser=null
	elif not is_instance_valid(group.tosser) or not group.tosser in group.members:
		group.tosser=null
		for i in mini(e.count,group.members.size()):
			var member=group.members[i]
			if not group.tosser: group.tosser=member
			if member.gear.kit.begins_with("carry"):
				group.tosser=member
				break
	for i in group.members.size():
		var actor = group.members[i]
		if i >= e.count:
			actor.hide()
			continue
		actor.visible = group.featured<0 or group.featured==i
		var offset=actor.offset
		if spread>.0: offset+=MUSTER[i]*spread
		var goal = origin + offset.rotated(-group.alignment)
		var facing=yaw
		var line=e.get("line",Vector2.ZERO)
		if not line.is_zero_approx() and not group.crossing:
			# Walk the last steps into two staggered files. Keep the same
			# side of the section through a turn to avoid crossing paths.
			var side=-line.orthogonal()
			if side.dot(Vector2.from_angle(-group.alignment))<.0: side=-side
			var slot=([0,-2,2,-1,1] if group.members.size()>3 else [0,-2,2])[i]
			goal=origin+side*(slot*.517)+line*(.266 if slot%2==0 else -.61)
			facing=atan2(-line.x,-line.y)
		var local_pace=pace
		var filing=false
		if group.crossing:
			goal=group.crossing.aim(actor,goal)
			filing=group.crossing.active(actor)
			if filing: local_pace=1.573
			elif dug: local_pace=.0
			actor.short_walk=filing
			if dt<=.0 and not actor.waiting: actor.anchor()
		if actor.posture:
			var watching=cue.pointing and actor.posture.carry and not filing
			var raised=watching and cue.age>=actor.posture.delay and cue.clear_view(group,actor,goal)
			actor.posture.focus=cue.point if raised else Vector3.INF
			if watching:
				var gap=Vector2(cue.point.x,cue.point.z)-goal
				if gap.length_squared()>2.25: facing=atan2(-gap.x,-gap.y)-(actor.scan if pace<.05 else .0)
			var reacting=actor.posture.signal_cover(clock)
			actor.posture.rim=e.get("rim",.0) if not line.is_zero_approx() and not filing else .0
			actor.posture.bank=(dug or actor.posture.rim>.0) and not filing
			actor.posture.low=watching or actor.posture.rim>.0 or e.get("cover",1.)<.999 or reacting
			actor.posture.alert=raised if watching else (e.get("hold",false) or (reacting and clock-actor.posture.react_at>1.15))
		actor.toss_age=age if actor==group.tosser else -1.
		if actor.toss_age>=.0 and age<.529 and not filing and e.has("cast_yaw"):
			# Let this one person plant the lead foot until release. Keep
			# the rest of the section moving, including on a reversal.
			facing=e.cast_yaw-actor.scan
			local_pace=.0
			if not actor.waiting: goal=actor.location
		actor.advance(goal, facing, local_pace, terrain, dt, clock, distance)
	if cue.pending.is_valid(): cue.present(group,dt)
