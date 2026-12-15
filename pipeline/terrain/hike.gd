extends "res://pipeline/cards/extract.gd"
# [FICTIONAL] Export the same two boot passes as the terrain viewer. Keep the
# posed geometry, footprint transforms and actual pressure pages together.
const Terrain=preload("res://code/terrain.gd")
const Steps=preload("res://code/terrain/strides.gd")

var folder="soles/"
var crossing=false
const Frames=[204,144]

class Moraines extends "res://code/atmos/fragments.gd":
	var keys=[]
	func _kick(mm:MultiMesh,i:int,pose:Transform3D,cue:Color):
		super._kick(mm,i,pose,cue)
		var local=pose.origin
		local.y+=patches[0].node.position.y
		var data=[i,cue.a,cue.r,cue.g,cue.b]
		for v in [local,pose.basis.x,pose.basis.y,pose.basis.z]:
			data.append_array([v.x,v.y,v.z])
		keys.append(data)

func v2(p): return [p.x,p.y]

func sample(map,p,key):
	var pixels=Image.create(384,384,false,Image.FORMAT_RGBA8)
	var mid=Vector2i((p*map.RATE).round())
	for cell in map.pages:
		var start=cell*map.TILE-mid+Vector2i.ONE*192
		pixels.blit_rect(map.pages[cell].image,Rect2i(map.PAD,map.PAD,map.TILE,map.TILE),start)
	FileAccess.open(OUT+folder+key+".bin",FileAccess.WRITE).store_buffer(pixels.get_data())

func record(game,field,people,at,front,pace:int):
	var e=game.create(game.players[0],Steps.ROLE,false,at,0.)
	game.entities.erase(e.id)
	e.id=27
	var lead=people.spawn(e)
	root.add_child(lead)
	var clip=Steps.new()
	var chips=Moraines.new()
	root.add_child(chips)
	chips.setup(field)
	chips.scatter(at,4.,"earth",0.,2,true)
	clip.chips=chips
	field.ruts.clear()
	var lens=Vector3(at.x,4.,at.y)
	if crossing: field.rain.resolve(lens,true)
	clip.arrange(field,e,lead,people,at,front,4.,2+pace,pace,0.,false,crossing)
	var base=JSON.parse_string(FileAccess.get_file_as_string("res://.work/soil31/map.json"))
	assert(at==Vector2(base.center[0],base.center[1]))
	var tag="step%d"%pace
	var data={axis=v2(clip.axis),offset=clip.offset,origin=v2(at),motion=[],steps=[]}
	if crossing:
		var bed=field.rain.nearby[0].survey
		assert(bed and not bed.pools.is_empty())
		var water={throws=[],marks=[],vertices=[],faces=Array(bed.indices),rings=[],wait=field.Rain.WAIT,soak=field.Rain.SOAK}
		for j in bed.vertices.size():
			var v=bed.vertices[j]
			water.vertices.append([v.x+bed.rect.position.x-at.x,v.z+bed.rect.position.y-at.y,v.y-base.base,bed.depths[j].x,bed.depths[j].y])
		data.water=water
		print("Water ",water.vertices.size()," vertices ",bed.pools.size()," connected components")
	var last=-1
	for i in Frames[pace]:
		if crossing and i: field.rain.advance(lens,1./24.)
		if i: clip.advance(1./24.)
		if crossing:
			var waves=[]
			for ring in field.rain.nearby[0].rings:
				waves.append([ring.x-at.x,ring.y-at.y,ring.z,ring.w])
			data.water.rings.append(waves)
			var marks=clip.walker.water_marks
			data.water.marks.append([marks.x,marks.y,marks.z,marks.w])
		var name=tag+"-%03d"%i
		_start()
		await process_frame
		_geometry(lead,e)
		for part in parts:
			if crossing and part.type=="cloth" and part.has("uv2"):
				part.soaked=data.water.marks[i]+[i/24.]
			part.matrix[9]-=at.x
			part.matrix[10]-=base.base
			part.matrix[11]-=at.y
		_save(folder+name)
		var actor=clip.walker
		var a=actor.location-at
		data.motion.append([a.x,a.y,actor.ground-base.base,actor.heading,clip.touched,
				v2(actor.left.foot-at),v2(actor.right.foot-at),actor.left.bearing,actor.right.bearing])
		if clip.touched!=last:
			last=clip.touched
			sample(field.ruts,at,tag+"_%02d"%last)
	for pair in clip.path:
		var sole=pair[1]
		var point=sole.center-at
		if crossing:
			var heel=Steps.Splash.outer_heel(sole)
			var cue=Steps.Splash.step_parameters(field,sole,heel)
			if cue.y==2.:
				var pos=heel-at
				data.water.throws.append([pair[0],pos.x,pos.y,cue.x-base.base,
						sole.side,sole.across.x,sole.across.y,cue.z])
		data.steps.append([pair[0],point.x,point.y,sole.scale,sole.side,sole.across.x,sole.across.y,
				sole.load_factor,sole.strength])
	for impact in chips.keys: impact[6]-=base.base
	data.moved=chips.keys
	print("Moved ",chips.keys.size()," pieces of soil")
	chips.free()
	var file=FileAccess.open(OUT+folder+tag+".json",FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()
	print(tag," ",data.steps.size()," contacts ",data.motion.size()," poses ",clip.axis)
	clip.soles.node.free()
	lead.free()

func make():
	Book.configure()
	crossing=filter_ids.has("pool")
	if crossing: folder="water/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT+folder))
	var game=Match.new()
	game.setup({faction=0,region=0,weather=2,light=1,seed=17091,players=2,ffa=false})
	var field=Terrain.new()
	root.add_child(field)
	field.setup(game)
	var front=-game.starts[0].normalized()
	var at=game.starts[0]+front*37.+front.orthogonal()*13.
	field.stamp(at,4.,.912)
	var artist=preload("res://code/people.gd").new()
	for pace in (1 if crossing else 2): await record(game,field,artist,at,front,pace)
	field.free()
	quit()
