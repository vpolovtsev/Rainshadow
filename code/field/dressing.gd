extends Node3D
# [FICTIONAL] Standing, broken and retired field cover. A hidden loss
# changes the simulation immediately but only alters these visible records
# once the corresponding field edit is delivered to the observer.
const Book=preload("res://code/book.gd")
const Cover=preload("res://code/sim/field_cover.gd")
const Layout=preload("res://code/sim/field_layout.gd")
const Fall=preload("res://code/field/fall.gd")
const Finish=preload("res://code/field/finish.gdshader")
const ART="res://assets/field/"
const COLUMNS=96
var ground
var terrain
var models={}
var entries=[]
var motion={}
var settled={}
var live_rows=0
var pixels:Image
var poses:ImageTexture
var material=ShaderMaterial.new()
var touched={}
var hard=[]
var brush=SphereMesh.new()
var splinter=BoxMesh.new()


func setup(game,land,yards):
	ground=game.ground
	terrain=land
	brush.radial_segments=9
	brush.rings=4
	brush.radius=.5
	brush.height=1.
	material.shader=Finish
	material.set_shader_parameter("base_map",preload("res://assets/field/paint.dds"))
	material.set_shader_parameter("grain_map",preload("res://assets/field/detail.dds"))
	material.set_shader_parameter("distance_crown",preload("res://assets/field/crowns.res"))
	material.set_shader_parameter("snowfall",1. if Book.weather(game.cfg)==3 else .0)
	_grow(16)
	var pads=Layout.survey(game,land,yards)
	install(ground.field.records)
	terrain.grade_changed.connect(_grade)
	return pads


func _grow(height:int):
	var next=Image.create(COLUMNS,height,false,Image.FORMAT_RGBAF)
	if pixels:
		next.blit_rect(pixels,Rect2i(Vector2i.ZERO,pixels.get_size()),Vector2i.ZERO)
	pixels=next
	poses=ImageTexture.create_from_image(pixels)
	material.set_shader_parameter("falls",poses)


func _model(region:int,kind:int,variant:int):
	var key="z%dk%dv%d"%[region,kind,variant]
	if not models.has(key): models[key]=load(ART+key+".res")
	return models[key]


func _seat(p:Vector2,yaw:float,size:Vector3,type:int,zone:int):
	var pose=Basis(Vector3.UP,yaw)
	var h=terrain.height(p)
	var x=Vector2(pose.x.x,pose.x.z)*(.5*size.x)
	var z=Vector2(pose.z.x,pose.z.z)*(.5*size.z)
	var right=terrain.height(p+x)
	var left=terrain.height(p-x)
	if type==Cover.FENCE or zone==2 and type==Cover.STONE:
		pose.x.y=(right-left)/size.x
		h=.5*(right+left)
	elif type==Cover.STONE:
		pose.x.y=(right-left)*.51/size.x
		pose.z.y=(terrain.height(p+z)-terrain.height(p-z))*.51/size.z
		h-=.041
	else:
		pose.x.y=(right-left)*.7/size.x
		pose.z.y=(terrain.height(p+z)-terrain.height(p-z))*.7/size.z
	pose.y.y=size.y/Cover.size_of(type,zone).y
	return Transform3D(pose,Vector3(p.x,h,p.y))


func _stand(entry):
	var item=entry.item
	entry.node.transform=_seat(item.spot,item.angle,item.size,item.kind,item.region)


func install(items):
	for item in items:
		var model=MeshInstance3D.new()
		model.mesh=_model(item.region,item.kind,item.variant)
		model.material_override=material
		var shade=float(item.salt%997)/997.
		model.set_instance_shader_parameter("run",Vector4(item.region,item.kind,shade,item.size.y))
		model.visibility_range_end=427. if item.kind==Cover.STONE else 377.
		model.visibility_range_end_margin=21.
		model.lod_bias=1.16
		add_child(model)
		var entry={item=item,node=model,lost=false,cleared=false}
		_stand(entry)
		assert(item.id==entries.size())
		entries.append(entry)
		if item.kind==Cover.STONE: hard.append(model)


func preview(region:int,kind:int):
	var row=Node3D.new()
	var count=Cover.length_of(kind,region)
	for i in count:
		var child=MeshInstance3D.new()
		var end=kind==Cover.FENCE and i==count-1
		child.mesh=_model(region,kind,4 if end else i%4)
		row.add_child(child)
	row.set_meta("kind",kind)
	row.set_meta("region",region)
	return row


func project(row:Node3D,p:Vector2,yaw:float,grade:float):
	var kind=row.get_meta("kind")
	var zone=row.get_meta("region")
	var size=Cover.size_of(kind,zone)
	var inverse=Transform3D(Basis(Vector3.UP,yaw),Vector3(p.x,grade,p.y)).affine_inverse()
	var axis=Vector2.from_angle(-yaw)
	for i in row.get_child_count():
		var point=p+axis*((i-(row.get_child_count()-1)*.5)*size.x)
		row.get_child(i).transform=inverse*_seat(point,yaw,size,kind,zone)


func clear_plot(e):
	for index in e.get("cleared",[]):
		_remove(index)
	# Crushed material is already absent from the live shelter index.
	for bank in [motion,settled]:
		for index in bank.keys():
			if entries[index].item.box.grow(.421).intersects(e.box): _remove(index)


func _remove(index):
	var entry=entries[index]
	if entry.cleared: return
	entry.cleared=true
	entry.node.hide()
	motion.erase(index)
	settled.erase(index)


func impact(hit,now:float,quiet=false):
	var index=hit.key
	var entry=entries[index]
	if entry.cleared or entry.lost: return
	var model=entry.node
	var item=entry.item
	var q=Cover.local(item,hit.pos).clamp(-item.half,item.half)
	if item.kind==Cover.STONE:
		_stand(entry)
		model.set_instance_shader_parameter("response",Vector4(.0,.818,q.x,q.y))
		return
	entry.lost=true
	var fall=Fall.new()
	live_rows+=1
	if live_rows>=pixels.get_height(): _grow(pixels.get_height()*2)
	fall.release(live_rows,model,terrain,item,hit,now-(3. if quiet else 0.))
	motion[index]=fall
	var burn=.716 if hit.get("blast",false) else .072
	model.set_instance_shader_parameter("response",Vector4(live_rows,burn,q.x,q.y))
	var along=hit.direction.dot(item.axis)
	var push=hit.direction.dot(item.rear)
	var time=now-2. if quiet or hit.get("quiet",false) else now
	model.set_instance_shader_parameter("crush",Vector4(along,push,clampf(hit.speed*.139,.472,1.24),time))


func disturb(at:Vector2,radius:float,now:float,quiet:bool):
	for fall in motion.values(): fall.disturb(at,radius,now,quiet)
	for key in settled.keys():
		var fall=settled[key]
		if fall.disturb(at,radius,now,quiet):
			motion[key]=fall
			settled.erase(key)


# [FICTIONAL] Many craters can arrive in one frame. Re-seat the
# affected area once, including objects still visible through the fog.
func _grade(area:Rect2):
	for item in ground.field.around(area,true):
		if item.id<entries.size(): touched[item.id]=true
	for index in settled:
		if settled[index].footprint.intersects(area,true): touched[index]=true


func update(now:float):
	var changed=false
	for index in touched:
		var entry=entries[index]
		if entry.cleared: continue
		if not entry.lost: _stand(entry)
		elif settled.has(index) and settled[index].advance(now,pixels): changed=true
	touched.clear()
	for index in motion.keys():
		var fall=motion[index]
		if fall.advance(now,pixels): changed=true
		if fall.resting:
			fall.measure()
			settled[index]=fall
			motion.erase(index)
	if changed: poses.update(pixels)


# [FICTIONAL] The coarse list includes the full orbit margin.
# It holds the entries themselves so a new break, excavation, a moving
# shard or a hidden model still affects the very next ray pass.
var _query_eye=Vector2.INF
var _query_size=-1
var _query_items=[]


func gather(scene,eye:Vector3):
	# [FICTIONAL] Ray visibility follows the observed break, not the
	# hidden simulation. Use reduced opaque silhouettes, soft crowns
	# and the current transforms of the nearest downed rails.
	var center=Vector2(eye.x,eye.z)
	if _query_size!=entries.size() or _query_eye.distance_squared_to(center)>29.*29.:
		_query_size=entries.size()
		_query_eye=center
		_query_items.clear()
		for entry in entries:
			if entry.item.spot.distance_squared_to(center)<193.*193.: _query_items.append(entry)
	for entry in _query_items:
		if entry.cleared: continue
		var item=entry.item
		var d2=item.spot.distance_squared_to(center)
		if d2>163.*163.: continue
		var model=entry.node
		if entry.lost:
			if d2>51.*51. or item.kind==Cover.HEDGE: continue
			var pile=motion.get(item.id,settled.get(item.id))
			if not pile: continue
			var key=scene._surface(splinter)
			for i in pile.pieces.size():
				if i==0 and item.region==2: continue
				var b=pile.pieces[i]
				if item.region==2 and i==1: continue
				var frame=b.mass_basis.scaled_local(b.corner*2.)
				scene.instances.append({key=key,pose=Transform3D(frame,b.center),tint=scene.CLOTH,category=scene.HARD})
			continue
		var pose=model.global_transform
		if item.kind==Cover.HEDGE:
			pose.origin+=pose.basis.y*item.size.y*.514
			pose.basis=pose.basis.scaled_local(Cover.size_of(item.kind,item.region)*.925)
			scene.instances.append({key=scene._surface(brush),pose=pose,tint=scene.LEAVES,category=scene.SOFT})
		else:
			var tone=scene.STONE if item.kind==Cover.STONE else Color(.146,.108,.073)
			scene.instances.append({key=scene._surface(model.mesh),pose=pose,tint=tone,category=scene.HARD})
