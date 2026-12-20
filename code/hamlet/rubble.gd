extends RefCounted
# [FICTIONAL] Live structural deposits and fallback heaps for minor props.
# Units walk over the sampled surface. Deposits never close a cleared route.
const Deposit=preload("res://code/hamlet/deposit.gd")
const Surface=preload("res://code/hamlet/rubble.gdshader")
const DIRECTORY="res://assets/structures/loose/"
const SMALL=["station4","station5","station6","station7","station8"]
var profiles={}

# The low utility deposit has a single form. Every windowed shell has a
# matched front and full pile with a separate settled surface for each.
static func profile(theme:String,split:bool) -> String:
	if theme in SMALL: return "low"
	if theme=="station1": return "front" if split else "housing"
	if theme=="station2": return "bay" if split else "workshop"
	return "ruin-"+theme+("-front" if split else "")

func prime(theme:String):
	for split in [false,true]:
		var name=profile(theme,split)
		if not profiles.has(name):
			var model=load(DIRECTORY+name+".res")
			assert(model and model.get_meta("shell")==("station4" if name=="low" else theme))
			assert(model.get_meta("partial")==bool(split and name!="low"))
			profiles[name]=model

const CELL=16.
var field
var soft=false
var snow=false
var can_cache=false
var finish=ShaderMaterial.new()
var bins={}
var current={}
var pending=[]
var clock=0.

func setup(terrain,winter=false):
	field=terrain
	snow=winter
	soft=terrain.has_method(&"tread_height")
	can_cache=terrain.has_method(&"support_revision")
	finish.shader=Surface
	finish.set_shader_parameter("pigments",preload("res://assets/structures/stone.dds"))
	finish.set_shader_parameter("surface_detail",preload("res://assets/structures/relief.dds"))
	finish.set_shader_parameter("mortar",preload("res://assets/structures/chips/mortar.dds"))
	finish.set_shader_parameter("grit",preload("res://assets/structures/chips/grit.dds"))
	finish.set_shader_parameter("frost",winter)
	if field.has_method("bind_relief"): field.bind_relief(finish)

func release(node,start:float):
	node.set_instance_shader_parameter("deposited",start)
	node.set_meta("deposited",start)

func retire(node,t:float):
	node.set_instance_shader_parameter("buried",t)
	node.set_meta("buried",t)

func place(parent:Node3D,span:Vector2,split:bool,theme:String,when:float,preview=false):
	var pile=MeshInstance3D.new()
	var key=profile(theme,split)
	if not profiles.has(key): prime(theme)
	pile.mesh=profiles[key]
	pile.material_override=finish
	pile.scale=Vector3(span.x*.1,minf(1.,span.y*.26),span.y*.125)
	pile.extra_cull_margin=2.4
	pile.set_meta("partial",split)
	pile.set_meta("foundation",true)
	release(pile,when)
	parent.add_child(pile)
	if not preview: pending.append(pile)
	return pile

# A permanent mesh uses the same cut geometry as the moving draw.
# Its transform is independent of the building node and survives removal.
func receive(parent,source,batch,material,quiet):
	var pile=source.get_meta(&"pieces_pile",null) if source.has_meta(&"pieces_pile") else null
	if not is_instance_valid(pile) or pile.is_queued_for_deletion():
		pile=MeshInstance3D.new()
		pile.name="SettledPanels"
		var data=Deposit.new(batch.graph)
		var surface:ShaderMaterial=material.duplicate()
		surface.set_shader_parameter(&"movement",data.final)
		surface.set_shader_parameter(&"resting",true)
		if field.has_method("bind_relief"): field.bind_relief(surface)
		pile.mesh=batch.node.mesh
		pile.material_override=surface
		pile.set_meta(&"deposit",data)
		pile.set_meta(&"partial",false)
		pile.set_meta(&"foundation",true)
		pile.set_meta(&"shader_debris",true)
		pile.extra_cull_margin=6.25
		pile.visibility_range_end=259.
		pile.visibility_range_end_margin=20.
		parent.add_child(pile)
		pile.global_transform=source.global_transform
		for name in [&"entry",&"pivot",&"opening",&"completion",&"burned",&"banner"]:
			var value=batch.node.get_instance_shader_parameter(name)
			if value!=null: pile.set_instance_shader_parameter(name,value)
		source.set_meta(&"pieces_pile",pile)
		_track(pile)
	var data=pile.get_meta(&"deposit")
	data.collect(batch,field,pile.global_transform)
	data.publish(pile,field,batch.key,snow)
	batch.deposit=data
	if quiet:
		data.settle(batch)
	else:
		batch.node.reparent(pile,false)
	return pile

func _cell(p:Vector2):
	return Vector2i((p/CELL).floor())

func _forget(id:int):
	if not current.has(id): return
	for bin in current[id].cells:
		bins[bin].erase(id)
		if bins[bin].is_empty(): bins.erase(bin)
	current.erase(id)

func _track(node):
	var transform=node.global_transform
	var pos=Vector2(transform.origin.x,transform.origin.z)
	var size=Vector2(transform.basis.x.length()*6.,transform.basis.z.length()*5.)
	var key=node.get_instance_id()
	var entry={node=node,at=pos,inverse=transform.affine_inverse(),lift=transform.basis.y.length(),
		grade=node.mesh.get_meta("grade",PackedFloat32Array()),cells=[],extent=size.length()}
	if node.has_meta(&"deposit"):
		entry.deposit=node.get_meta(&"deposit")
		entry.extent=entry.deposit.reach.length()*maxf(transform.basis.x.length(),transform.basis.z.length())
	var first=_cell(pos-Vector2.ONE*entry.extent)
	var last=_cell(pos+Vector2.ONE*entry.extent)
	for z in range(first.y,last.y+1):
		for x in range(first.x,last.x+1):
			var cell=Vector2i(x,z)
			if not bins.has(cell): bins[cell]={}
			bins[cell][key]=entry
			entry.cells.append(cell)
	current[key]=entry
	node.tree_exiting.connect(_forget.bind(key),CONNECT_ONE_SHOT)

# [FICTIONAL] The model viewer has separate hidden and visible piles.
# Index each visible surface once, outside the match's spatial bins.
func track_preview(node:MeshInstance3D):
	if not node or not node.is_visible_in_tree() or current.has(node.get_instance_id()): return
	_track(node)

func update(t:float):
	clock=t
	if pending.is_empty(): return
	for node in pending:
		if is_instance_valid(node) and node.is_inside_tree() and not node.is_queued_for_deletion():
			_track(node)
	pending.clear()

func clear_plot(at:Vector2,span:Vector2,yaw:float):
	# Retire the previous ruin only when a new visible foundation replaces it.
	# A standing rear half keeps its own attached debris until it is removed.
	# A replacement can be accepted during the same placement pass as
	# destruction. Register any pending heaps before clearing this plot.
	if not pending.is_empty(): update(clock)
	for entry in current.values():
		if entry.node.get_meta("partial"): continue
		var d=(entry.at-at).rotated(yaw).abs()
		if d.x<span.x*.51 and d.y<span.y*.51: entry.node.queue_free()

func _sample(entry,q:Vector2,when:float) -> float:
	if entry.has("deposit"):
		var pt=entry.inverse*Vector3(q.x,.0,q.y)
		return entry.deposit.sample(pt.x,pt.z,when)
	var a:PackedFloat32Array=entry.grade
	if a.is_empty(): return 0.
	var p:Vector3=entry.inverse*Vector3(q.x,0.,q.y)
	var u=(p.x+6.)*(64./12.)
	var v=(p.z+5.)*(52./10.)
	if u<0. or v<0. or u>=64. or v>=52.: return 0.
	var i=floori(u)+65*floori(v)
	var k=u-floorf(u)
	var h=lerpf(lerpf(a[i],a[i+1],k),lerpf(a[i+65],a[i+66],k),v-floorf(v))
	var age=when-float(entry.node.get_meta("deposited",-10.))
	var buried=float(entry.node.get_meta("buried",1.e7))
	return h*entry.lift*smoothstep(.22,.71,age)*(1.-smoothstep(.22,.71,when-buried))

# A pile can rise, settle, be concealed or be retired independently.
# Keep fitting through the whole animation when any cell under the
# carriage contains a pile. Other parked models use the field revision.
func support_revision(p:Vector2) -> Vector2i:
	if not can_cache: return Vector2i(-1,-1)
	if not bins.is_empty():
		var a=_cell(p-Vector2.ONE*5.)
		var b=_cell(p+Vector2.ONE*5.)
		for z in range(a.y,b.y+1):
			for x in range(a.x,b.x+1):
				if bins.has(Vector2i(x,z)): return Vector2i(-1,-1)
	return field.support_revision(p)

func height(p:Vector2) -> float:
	return height_at(p,clock)

# [FICTIONAL] A falling flake samples the growing pile at its arrival.
# Only the ordinary clock determines the ground under a moving actor.
func height_at(p:Vector2,when:float) -> float:
	var ground=field.tread_height(p) if soft else field.height(p)
	if bins.is_empty(): return ground
	var local=bins.get(_cell(p))
	if not local: return ground
	var top=0.
	for entry in local.values():
		if not entry.node.is_visible_in_tree() or entry.node.is_queued_for_deletion(): continue
		top=maxf(top,_sample(entry,p,when))
	return ground+top
