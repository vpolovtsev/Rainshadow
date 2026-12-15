extends "res://pipeline/cards/extract.gd"
# [FICTIONAL] Bake actual game geometry and suspension poses at 24 Hz for
# the offline bodywork study. All positions are cosmetic and body-local.
const Ground=preload("res://code/terrain.gd")
const Wear=preload("res://code/aftermath.gd")
const Panels=preload("res://code/column/panels.gd")
const DEST="panels/"
var game=Match.new()
var factory=preload("res://code/column.gd").new()
var damage=Wear.new()
var land=Ground.new()
var center:Vector2
var base:Vector3
var frames=[]
var stages=[]

func _track(unit,e,distance:float,speed:float):
	var yaw=-.66+.037*distance
	var start=Vector2(4.12,3.46)
	var head=-.66+.0185*distance
	var arc=sin(.0185*distance)/.0185
	e.pos=center+start-Vector2(sin(head),cos(head))*arc
	e.yaw=yaw
	e.vel=-Vector2(sin(yaw),cos(yaw))*speed
	unit.position=Vector3(e.pos.x,land.height(e.pos),e.pos.y)
	unit.rotation.y=yaw
	unit.place(e,land,1./24.,4.)

func _stage(unit,e,level):
	e.strikes=level
	e.hp=e.max_hp*Wear.PREVIEW_HEALTH[level]
	if level==4:
		damage.wreck(unit,e)
		unit.rest_on(land)
		for j in unit.scatter.pieces.size():
			unit.scatter.pieces[j].node.set_meta(&"loose_index",j)
		unit.fall(10.)
	else:
		damage.apply(unit,e)
	# Authoring exports each pose exactly once. Wait for every requested LOD.
	while not Panels.pending.is_empty(): await process_frame
	var k=stages.size()
	_start()
	_geometry(unit,e)
	var live=0
	for part in parts:
		if part.type=="tyre":
			part.age=unit.wheel_tint(live)
			live+=1
	_save(DEST+"pose%d"%k)
	var marks=[]
	var state=unit.get_meta("surface_wear",{})
	var loss=state.get("loss",0.)
	for j in 4:
		var v=Vector4.ZERO
		if state and state.marks[j]!=null: v=state.marks[j]
		marks.append([v.x,v.y,v.z,v.w*(.85+.8*loss)])
	var up=unit.carriage.global_basis.y
	var slot=panel_seed(e)
	var tint=unit.wheels.material_override.get_shader_parameter(&"enamel").srgb_to_linear()
	var cab=unit.salvage.get_meta(&"interior").get_meta(&"focus")
	stages.append({creased=true,cab=[cab.x,cab.y,cab.z],tint=[tint.r,tint.g,tint.b],up=[up.x,up.y,up.z],loss=loss,seed=slot,patina=fposmod(e.id*.61803399,1.),
		marks=marks,base=[base.x,base.y,base.z],wheels=live})
	print("Set ",k," level ",level," main ",marks[0]," paint ",floori(slot*17.+.125)&15)

func panel_seed(e):
	return fposmod(e.id*7.719+e.kind*3.391,30.)

func _shot(unit,index):
	var skin=_matrix(unit.body.global_transform)
	var wheels=[]
	for hub in unit.hubs:
		wheels.append(_matrix(unit.wheels.global_transform*unit._hub_transform(hub)))
	var loose=[]
	if unit.scatter:
		for part in unit.scatter.pieces: loose.append(_matrix(part.node.global_transform))
	var up=unit.carriage.global_basis.y
	frames.append({k=index,body=skin,up=[up.x,up.y,up.z],wheels=wheels,loose=loose})

func _drive(key,id,count,speed):
	var e=game.create(game.players[0],key/10,false,center+Vector2(4.12,3.46),-.66)
	e.faction=key%10
	e.id=id
	var unit=factory.spawn(e)
	root.add_child(unit)
	for i in range(-12,count):
		var d=(i-0.5*count)*speed/24.
		_track(unit,e,d,speed)
		if i<0: continue
		if key==130:
			if i==0: await _stage(unit,e,0)
			if i==36: await _stage(unit,e,1)
			if i==96: await _stage(unit,e,3)
		elif i==0: await _stage(unit,e,3)
		_shot(unit,stages.size()-1)
	if key==92:
		await _stage(unit,e,4)
		for k in 60: _shot(unit,4)
	unit.free()

# [FICTIONAL] Continue the real study patch to the next ridges. The two
# inner grids are rendered at their original resolution by the soil studio.
func _horizon():
	var data=PackedFloat32Array()
	data.resize(321*321*2)
	var n=0
	for y in range(-160,161):
		for x in range(-160,161):
			var p=center+Vector2(x,y)
			data[n]=land.height(p)-base.y
			data[n+1]=land.road(p)
			n+=2
	FileAccess.open(OUT+DEST+"horizon.bin",FileAccess.WRITE).store_buffer(data.to_byte_array())

func make():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT+DEST))
	Book.configure()
	game.setup({faction=0,region=0,weather=1,light=1,seed=17091,players=2,ffa=false})
	root.add_child(land)
	land.setup(game)
	var front=-game.starts[0].normalized()
	center=game.starts[0]+front*37.+front.orthogonal()*13.
	base=Vector3(center.x,land.height(center),center.y)
	land.stamp(center,4.,.912)
	_horizon()
	await _drive(130,917,144,1.27)
	await _drive(92,233,84,1.86)
	FileAccess.open(OUT+DEST+"poses.json",FileAccess.WRITE).store_string(JSON.stringify(frames))
	FileAccess.open(OUT+DEST+"pose.json",FileAccess.WRITE).store_string(JSON.stringify(stages))
	print("Frames ",frames.size()," poses ",stages.size())
	land.free()
	quit(0 if frames.size()==288 and stages.size()==5 else 1)
