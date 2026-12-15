extends "res://pipeline/cards/extract.gd"
# [FICTIONAL] Capture the two F4 passes on the same height grid as the
# crater study. Only the inserted or changed pages are new in each pose.
const Field=preload("res://code/terrain.gd")
const Drive=preload("res://code/terrain/driving.gd")
const Folder="prints/"
const Frames=144
const Size=384

func crop(field,p,key):
	var pixels=Image.create(Size,Size,false,Image.FORMAT_RGBA8)
	var r=field.ruts
	var center=Vector2i((p*r.RATE).round())
	for id in r.pages:
		var at=id*r.TILE-center+Vector2i.ONE*(Size/2)
		pixels.blit_rect(r.pages[id].image,Rect2i(r.PAD,r.PAD,r.TILE,r.TILE),at)
	FileAccess.open(OUT+Folder+key+".bin",FileAccess.WRITE).store_buffer(pixels.get_data())

func v3(point): return [point.x,point.y,point.z]
func v4(point): return [point[0],point[1],point[2],point[3]]

func course(instance,kind,game,art,field,center,course_axis):
	var unit=game.create(game.players[0],kind,false,center,0.)
	unit.id=27
	var actor=art.spawn(unit)
	root.add_child(actor)
	var motion=Drive.new()
	var key="run%d"%instance
	field.ruts.clear()
	motion.arrange(field,unit,actor,center,course_axis,4.,Book.weather(game.cfg))
	_start()
	_geometry(actor,unit)
	_save(Folder+key)
	var data={frames=[],hubs=actor.hubs.size(),base=[center.x,field.height(center),center.y]}
	data.base[1]=JSON.parse_string(FileAccess.get_file_as_string("res://.work/soil31/map.json")).base
	var start=parts.size()-actor.hubs.size()
	if actor.belts:
		var mat=actor.belts.material_override
		var contour=mat.get_shader_parameter("contour").get_image()
		var entries=PackedFloat32Array()
		for j in contour.get_width(): entries.append_array(PackedFloat32Array(v4(contour.get_pixel(j,0))))
		FileAccess.open(OUT+Folder+"curve.bin",FileAccess.WRITE).store_buffer(entries.to_byte_array())
		data.primary=v4(actor.primary_z)
		data.middle=v3(actor.middle_z)
		data.pad=v3(mat.get_shader_parameter("scale_pad"))
		data.count=actor.belts.multimesh.instance_count
		data.span=actor.half_width
		start-=data.count
	data.first=start
	var previous=-1
	var draws=0
	var low=INF
	var high=-INF
	var floating=0
	var buried=0
	var pos=0
	var floating_frame=0
	for i in Frames:
		if i: motion.advance(1./24.,true)
		if motion.touched!=previous:
			draws+=1
			previous=motion.touched
			crop(field,center,key+"_%02d"%draws)
		var up=actor.carriage.global_basis.y
		var frame={body=_matrix(actor.body.global_transform),up=v3(up),wheels=[],print=draws}
		for hub in actor.hubs:
			var pose=actor.wheels.global_transform*actor._hub_transform(hub)
			frame.wheels.append(_matrix(pose))
			if actor.belts and hub.y>.5: continue
			var pt=pose.origin-up*hub.w*(1. if actor.belts else .953)
			var air=pt.y-field.tread_height(Vector2(pt.x,pt.z))-(.063 if actor.belts else 0.)
			if air>.057: floating+=1
			if air<-.092: buried+=1
			low=minf(low,air)
			if air>high:
				high=air
				floating_frame=i
			pos+=1
		if actor.belts:
			frame.belt=_matrix(actor.belts.global_transform)
			frame.scroll=[actor.path.x/actor.perimeter,actor.path.y/actor.perimeter]
			frame.lift=[v4(actor.left_ride),v4(actor.right_ride)]
			frame.inset=[v3(actor.left_inset),v3(actor.right_inset)]
		data.frames.append(frame)
	print(key,"  contacts ",pos," low ",low," high ",high," frame ",floating_frame," air ",floating," buried ",buried)
	print("curves ",motion.left,"  ",motion.right," maps ",draws)
	FileAccess.open(OUT+Folder+key+"-motion.json",FileAccess.WRITE).store_string(JSON.stringify(data))
	actor.free()

func verge():
	var scans=preload("res://code/growth/scans.gd")
	var atlas=preload("res://assets/vegetation/canopy.res").duplicate()
	if atlas.is_compressed(): assert(atlas.decompress()==OK)
	var written={}
	for name in ["blades","stubble","sward","oat","flint","bent"]:
		var sample=scans.mesh(name)
		var geom=sample.surface_get_arrays(0)
		preload("res://pipeline/terrain/boundary.gd").geometry(name,sample,OUT+Folder)
		var cells={}
		for point in geom[Mesh.ARRAY_TEX_UV2]:
			var id=roundi(point.x)
			cells[id]=true
			if id<0 or written.has(id): continue
			var rect=Rect2i((id%4)*1024,(id/4)*1024,1024,1024)
			if id>=14:
				var tile=id-14
				rect=Rect2i(2048+512*(2*(tile/4)+tile%2),3072+512*((tile/2)%2),512,512)
			var section=atlas.get_region(rect)
			assert(section.save_png(OUT+Folder+"leaf%d.png"%id)==OK)
			written[id]=true
		print(name," ",geom[Mesh.ARRAY_VERTEX].size()," ",sample.get_aabb()," cells ",cells)

func make():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT+Folder))
	Book.configure()
	verge()
	var game=Match.new()
	game.setup({faction=0,region=0,weather=2,light=1,seed=17091,players=2,ffa=false})
	var land=Field.new()
	root.add_child(land)
	land.setup(game)
	var front=-game.starts[0].normalized()
	var p=game.starts[0]+front*37.+front.orthogonal()*13.
	var profile=JSON.parse_string(FileAccess.get_file_as_string("res://.work/soil31/map.json"))
	assert(p==Vector2(profile.center[0],profile.center[1]) and absf(land.height(p)-profile.base)<.001)
	land.stamp(p,4.,.912)
	var art=preload("res://code/column.gd").new()
	for i in 2: course(i,Drive.ROLES[i],game,art,land,p,front)
	land.free()
	quit()
