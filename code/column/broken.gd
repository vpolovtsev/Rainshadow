extends MultiMeshInstance3D
# [FICTIONAL] Separate the end run of a belt at the current travel phase.
# Other links continue to use the contour shader. All released shoes
# reuse the corresponding model's mesh, finish, LODs and local marks.
const Pins=preload("res://code/column/chain.gd")
const Closed=0
const Split=1
const Shed=2
var unit
var belt
var field
var mode=Closed
var split=Pins.new()
var slot=PackedInt32Array()
var pins=PackedVector3Array()
var stored=PackedColorArray()
var poses:Array[Transform3D]=[]
var rims=PackedVector3Array()
var sign_x=1
var side=0
var direction=1
var seed_value=0
var elapsed=.0
var running=false
var strength=.0
var reference=Transform3D.IDENTITY
var duration=.0
var ready_pose=false
var anchor_index=0
var chord_cache:Array[Transform3D]=[]

func _base():
	var base=unit.carriage.transform
	base.origin.y+=unit.position.y
	return base

func capture(ride):
	unit=ride
	belt=unit.band
	name="BrokenTrack"
	visible=false
	# This instance has its own coarse reflection chords, since the
	# width and length of every link are still applied in the shader.
	set_meta(&"open_run",true)
	gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	material_override=unit.belts.material_override
	var mm=MultiMesh.new()
	mm.mesh=belt.shoe
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_custom_data=true
	multimesh=mm
	set_instance_shader_parameter(&"stripped",true)
	set_instance_shader_parameter(&"pickup",unit.pickup)
	set_instance_shader_parameter(&"burnout",1.)
	for i in 6:
		var scar=unit.belts.get_instance_shader_parameter("chip%d"%i)
		if scar!=null: set_instance_shader_parameter("chip%d"%i,scar)
	var hit=unit.get_meta(&"last_hit",Vector3.ZERO)
	var select=belt.target
	if select.x==1:
		hit=unit._hub_transform(unit.hubs[select.y]).origin
	elif select.x==2:
		hit=belt.sample(unit,select.y/belt.count,select.y%belt.count).origin
	seed_value=unit.unit_id*731+unit.mount.design.subject*661+roundi(hit.z*247.+hit.x*883.)
	var rng=RandomNumberGenerator.new()
	rng.seed=seed_value
	sign_x=1 if (hit.x>.0 if absf(hit.x)>.154 else rng.randf()>.5) else -1
	side=(sign_x+1)/2
	direction=1 if (hit.z>.0 if absf(hit.z)>.37 else rng.randf()>.5) else -1
	# A marked wheel or link forces a break at that end. A high loss
	# can leave the loop in place. Keep every choice reproducible.
	strength=rng.randf()
	if select.x>0: strength=maxf(strength,.78)
	elif hit.y<.91: strength=maxf(strength,.51)
	mode=Shed if strength>.576 else (Split if strength>.208 else Closed)
	var slack=rng.randf_range(-.211,.499)
	var section=belt.section(unit,side,direction,slack)
	slot=section[0]
	pins=section[1]
	var row=unit.hubs.size()/2
	anchor_index=side*row+row-(1 if direction>0 else 2)
	for i in slot:
		stored.append(belt.data(i))
	multimesh.instance_count=slot.size()
	poses.resize(slot.size())
	for j in slot.size(): multimesh.set_instance_custom_data(j,stored[j])
	split.horn=clampf(belt.shoe.get_aabb().end.y,.045,.178)
	duration=float(Pins.LIMIT)/Pins.HZ

# Reserve a strip of road beyond the failed end for the whipping
# return and its possible loose length. Preserve the other landing
# sites when the catalogue changes between break patterns.
func clearance(at:Vector2,radius:float):
	var end=unit.hubs[anchor_index]
	var start=Vector2(end.x,end.z)
	var stop=start+Vector2(sign_x*1.991,direction*2.037)
	var near=Geometry2D.get_closest_point_to_segment(at,start,stop)
	return at.distance_to(near)-radius-.794

func _set_links(show:bool):
	# Zero hides a link on the original run. Recreate its exact custom
	# payload on closing the loop, including a carried scar if present.
	for j in slot.size():
		var data=stored[j]
		if show: data.a=.0
		belt.offsets[slot[j]]=data.a
		unit.belts.multimesh.set_instance_custom_data(slot[j],data)
	visible=show
	belt.sections.clear()

func reset(choice:int):
	mode=choice
	elapsed=.0
	running=choice!=Closed
	ready_pose=false
	if visible!=running: _set_links(running)
	if not field or not running: return
	var initial=reference*pins
	split.begin(unit.scatter,field,direction,sign_x,initial,rims,belt.span.x,belt.span.z,seed_value,choice==Shed)
	for j in slot.size():
		poses[j]=reference*belt.sample(unit,side,slot[j]%belt.count)
	_display()

func settle(terrain):
	var initial=not field
	field=terrain
	var was=reference
	reference=_base()
	split.guide=reference.basis.x
	var row=unit.hubs.size()/2
	rims.clear()
	for i in [anchor_index,side*row+(row-3 if direction>0 else 0)]:
		var hub=unit.hubs[i]
		var p=reference*unit._hub_transform(hub).origin
		rims.append(Vector3(p.z,p.y,hub.w+.019))
	# Keep the two pins on the fixed belt even if a new crater has
	# changed individual wheel travel since capture. Replays open on
	# the new contour, while a loose strip keeps its landing site.
	for j in pins.size():
		pins[j]=belt.sample(unit,side,slot[0]%belt.count+direction*(j-.5)).origin
	if initial:
		reset(mode)
		return
	if mode==Closed: return
	split.rims=rims
	var moved=false
	for j in [0,pins.size()-1]:
		var p=reference*pins[j]
		var at=0 if j==0 else split.n-1
		moved=moved or p.distance_squared_to(split.positions[at])>.000001
		split.positions[at]=p
		split.previous[at]=p
	split.seat(moved or not was.is_equal_approx(reference))
	_display()

func advance(delta:float):
	if not running or not field or delta<=.0: return
	elapsed=minf(elapsed+delta,duration)
	var count=split.taps
	var before=split.tick
	split.advance(elapsed)
	if before==split.tick: return
	if split.taps!=count and delta<=.5 and split.taps<=3:
		var p=to_global(split.hit)
		var speed=global_basis*split.slide
		unit.scatter.clatter.emit(Vector2(p.x,p.z),Vector2(speed.x,speed.z).limit_length(.48),split.taps)
	running=not split.settled
	_display()

func _display():
	chord_cache.clear()
	var weight=smoothstep(.0,.054,elapsed)
	var bounds=AABB(poses[0].origin,Vector3.ZERO)
	for line in split.sequences:
		for i in range(line.x,line.y):
			var j=i-line.x+line.z
			var pose=split.pose(i)
			if weight<1.:
				var start=reference*belt.sample(unit,side,slot[j]%belt.count)
				pose=start.interpolate_with(pose,weight)
			poses[j]=pose
			multimesh.set_instance_transform(j,pose)
			bounds=bounds.expand(pose.origin)
	multimesh.custom_aabb=bounds.grow(.62)
	ready_pose=true

func focus() -> Vector3:
	var p=unit.carriage.to_global(unit._hub_transform(unit.hubs[anchor_index]).origin)
	# Keep the same lens for the loop and a single break. Follow
	# the centre of a free length without inheriting its full spin.
	if mode!=Shed or not ready_pose: return p+Vector3.DOWN*.094
	var b=(split.first+split.last-1)/2
	var c=(split.first+split.last)/2
	return p.lerp(to_global((poses[b].origin+poses[c].origin)*.5),.492)

func chords() -> Array[Transform3D]:
	if chord_cache.is_empty() and ready_pose:
		for p in poses:
			var scale=Vector3(belt.span.x,.093,belt.span.z*1.013)
			chord_cache.append(Transform3D(p.basis.scaled_local(scale),p.origin))
	return chord_cache
