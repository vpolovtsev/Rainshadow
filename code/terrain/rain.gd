extends Node3D
# [FICTIONAL] Rainwater accumulates inside a recent cut. One small survey
# is spread over several frames in a match. A worker solves its outlets
# without touching the live graph. F4 uses the same solve synchronously.
const Basin=preload("res://code/terrain/puddle.gd")
const Surface=preload("res://code/terrain/rainwater.gdshader")
const SkyOnly=preload("res://code/terrain/skywater.gdshader")
const HISTORY=160
const ACTIVE=24
const SOURCES=14
const NEAR=152.
const FADE=18.
const WAIT=.77
const SOAK=9.35
const RINGS=[&"ring0",&"ring1",&"ring2",&"ring3",&"ring4",&"ring5"]
var field
var clock=.0
var basins=[]
var nearby=[]
var version=0
var budget=48
var sheet=ShaderMaterial.new()
var _camera=Vector3.INF
var _last_scan=-1.
var _task=-1
var _survey
var _subject
var _tier=1

func setup(owner_field,reflections=true):
	field=owner_field
	quality(field._quality,reflections)

func quality(tier:int,reflections=true):
	_tier=tier
	var shader=Surface if tier>0 and reflections else SkyOnly
	if sheet.shader!=shader:
		sheet.shader=shader
		sheet.set_shader_parameter(&"pool_clock",clock)
	visible=tier>0
	_camera=Vector3.INF

func _exit_tree():
	if _task>=0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task=-1

func _drop(batch):
	if batch.node:
		batch.node.hide()
		batch.node.queue_free()
		batch.node=null
	batch.rings.clear()
	batch.ring=0

func _forget(index:int):
	var previous=basins[index]
	previous.retired=true
	_drop(previous)
	nearby.erase(previous)
	basins.remove_at(index)

# Touching cuts must use the same bed sample and level. Keep the most
# recent traces for each compound depression, even if the camera was away.
func stamp(p:Vector2,radius:float,depth:float):
	var next=Vector4(p.x,p.y,radius,depth)
	var sources=PackedVector4Array([next])
	var region=Basin.area(next)
	var refresh=region.grow(.37*radius)
	for i in range(basins.size()-1,-1,-1):
		var old=basins[i]
		if not refresh.intersects(old.bounds): continue
		var linked=false
		for cut in old.cuts:
			if p.distance_squared_to(Vector2(cut.x,cut.y))<pow((radius+cut.z)*1.24,2.):
				linked=true
				break
		if not linked: continue
		for cut in old.cuts:
			if sources.size()>=SOURCES: break
			var union=region.merge(Basin.area(cut))
			if maxf(union.size.x,union.size.y)>38.: continue
			if p.distance_squared_to(Vector2(cut.x,cut.y))<.0576 and cut.z<=radius: continue
			region=union
			sources.append(cut)
		_forget(i)
	if sources.size()==1 and (radius<.63 or depth<.105): return
	if basins.size()>=HISTORY: _forget(0)
	basins.append({cuts=sources,bounds=region,born=clock,solved=false,retired=false,
			survey=null,node=null,fraction=.0,ring=0,rings=[],distance=.0})
	_camera=Vector3.INF
	version+=1

func clear_plot(p:Vector2,span:Vector2,yaw:float):
	var bounds=Rect2(-span*.5,span).grow(.26)
	for i in range(basins.size()-1,-1,-1):
		for cut in basins[i].cuts:
			var local=(Vector2(cut.x,cut.y)-p).rotated(yaw)
			if bounds.grow(cut.z*.6).has_point(local):
				_forget(i)
				version+=1
				break

func _scan(eye:Vector3):
	_camera=eye
	_last_scan=clock
	var list=[]
	var center=Vector2(eye.x,eye.z)
	for batch in basins:
		if batch.solved and batch.survey==null: continue
		var rect:Rect2=batch.bounds
		var q=center.clamp(rect.position,rect.end)
		var d2=center.distance_squared_to(q)
		if d2>NEAR*NEAR: continue
		batch.distance=d2
		list.append(batch)
	list.sort_custom(func(a,b): return a.distance<b.distance)
	if list.size()>ACTIVE: list.resize(ACTIVE)
	for old in nearby:
		if old not in list: _drop(old)
	nearby=list

func _begin(batch):
	_subject=batch
	_survey=Basin.new()
	_survey.survey(batch.cuts)

func _complete():
	if _task>=0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task=-1
	if not _subject.retired:
		_subject.solved=true
		if not _survey.pools.is_empty(): _subject.survey=_survey
	_survey=null
	_subject=null

func _pump():
	if _task>=0:
		if not WorkerThreadPool.is_task_completed(_task): return
		_complete()
	if _subject!=null and (_subject.retired or _subject not in nearby):
		_subject=null
		_survey=null
	if not _subject:
		for batch in nearby:
			if not batch.solved:
				_begin(batch)
				break
	if not _survey: return
	var end=Time.get_ticks_usec()+740
	for i in range(0,budget,6):
		if _survey.sample(field,mini(6,budget-i)):
			_task=WorkerThreadPool.add_task(_survey.solve,false,"Rainwater outlets")
			return
		if Time.get_ticks_usec()>=end: break

func _place(batch):
	var survey=batch.survey
	var node=MeshInstance3D.new()
	node.mesh=survey.geometry()
	node.name="Rainwater"
	node.material_override=sheet
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin=1.
	node.visibility_range_end=NEAR
	node.visibility_range_end_margin=FADE
	node.visibility_range_fade_mode=GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	node.position=Vector3(survey.rect.position.x,0.,survey.rect.position.y)
	add_child(node)
	batch.node=node
	batch.fraction=-1.

func _rise(batch):
	if batch.survey==null: return
	var fraction=smoothstep(WAIT,SOAK,clock-batch.born)
	if fraction<=.003: return
	if not batch.node: _place(batch)
	if batch.fraction!=fraction:
		batch.fraction=fraction
		batch.node.set_instance_shader_parameter(&"filling",fraction)

func advance(eye:Vector3,dt:float):
	if _tier==0 or basins.is_empty():
		if _task>=0 and WorkerThreadPool.is_task_completed(_task): _complete()
		return
	clock+=dt
	if _last_scan+.37<clock or _camera.distance_squared_to(eye)>3.2*3.2: _scan(eye)
	if dt>0.: _pump()
	if not nearby.is_empty():
		sheet.set_shader_parameter(&"pool_clock",clock)
		for batch in nearby: _rise(batch)

# Independent, repeatable catalogue steps and tests may ask for a complete
# survey. Match code always uses the limited pump above.
func resolve(eye:Vector3,filled=false):
	if _tier==0: return
	if _task>=0: _complete()
	_subject=null
	_survey=null
	_scan(eye)
	for batch in nearby:
		if not batch.solved:
			_begin(batch)
			_survey.sample(field,_survey.bed.size())
			_survey.solve()
			_complete()
		if filled: batch.born=clock-SOAK
		_rise(batch)

func _surface_at(batch,p:Vector2) -> float:
	if batch.survey==null or batch.fraction<=.003 or not batch.node: return -INF
	return batch.survey.height_at(p,batch.fraction)

func depth_at(p:Vector2) -> float:
	if _tier<=0: return .0
	for batch in nearby:
		var y=_surface_at(batch,p)
		if is_finite(y): return maxf(.0,y-field.height(p))
	return .0

func touch(p:Vector2,strength:float) -> bool:
	if _tier<=0: return false
	for batch in nearby:
		var y=_surface_at(batch,p)
		if not is_finite(y) or y-field.height(p)<.016: continue
		return _pulse(batch,p,strength)
	return false

func _pulse(batch,p:Vector2,strength:float) -> bool:
	for i in batch.rings.size():
		var wave:Vector4=batch.rings[i]
		if clock-wave.z<.138 and p.distance_squared_to(Vector2(wave.x,wave.y))<.24*.24:
			# A heel following the lighter swing strengthens the existing
			# wave in place without resetting its radius or using a slot.
			if wave.w<strength:
				wave.w=minf(strength,1.)
				batch.rings[i]=wave
				batch.node.set_instance_shader_parameter(RINGS[i],wave)
			return false
	var impact=Vector4(p.x,p.y,clock,clampf(strength,.12,1.))
	var slot=batch.ring
	batch.node.set_instance_shader_parameter(RINGS[slot],impact)
	if slot>=batch.rings.size(): batch.rings.append(impact)
	else: batch.rings[slot]=impact
	batch.ring=(slot+1)%RINGS.size()
	return true

# [FICTIONAL] A long wheelbase can bridge a hollow. Both ends displace
# water only when the posed contact is low enough. Keep the rear dry throw
# off the surface even if the wheel has cleared it.
const FRONT=1
const REAR=2
const ABOVE=4

func roll(pose,side:int,velocity:Vector2,spray,now:float) -> int:
	if _tier<=0 or nearby.is_empty() or velocity.length_squared()<.16: return 0
	var wet=0
	var tracked=pose.belts!=null
	for face in [FRONT,REAR]:
		var contact:Vector3=pose.front_contact(side) if face==FRONT else pose.rear_contact(side)
		var point=Vector2(contact.x,contact.z)
		for batch in nearby:
			var y=_surface_at(batch,point)
			if not is_finite(y): continue
			var column=y-field.height(point)
			if column<.014: continue
			var depth=minf(column,y-contact.y)
			if depth<.01:
				if face==REAR: wet|=ABOVE
				break
			wet|=face
			var strength=(.93 if tracked else .76)*(.64+.36*smoothstep(.0,.21,depth))
			if _pulse(batch,point,strength) and spray:
				spray.cast_wave(Vector3(contact.x,y,contact.z),pose.carriage.global_basis.x*side,velocity,depth,now)
			break
	return wet
