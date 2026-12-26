extends RefCounted
# [FICTIONAL] Several impacts can be in flight on the same block. Keep
# one settled draw and a local walk surface per lot. A later batch only
# adds its own pieces. Its first floor contacts control when support rises.
const WIDTH=65
const HEIGHT=53
const SIZE=WIDTH*HEIGHT
var reach:Vector2
var grade=PackedFloat32Array()
var arrival=PackedFloat32Array()
var stored:Image
var final:ImageTexture
var settled=0
var joined=0
var upstairs={}
var prior=PackedFloat32Array()

# [FICTIONAL] The smaller pieces use the same contact grid that supports
# feet and wheels. One material per pile survives all the successive cuts.
var cover:ImageTexture

func publish(pile,field,key:String,snow:bool):
	# [FICTIONAL] The soil stays in the landscape. Keep the sampled
	# foot contacts and loose timbers without adding broken masonry.
	if key=="station5": return
	var raw=prior.to_byte_array()
	raw.append_array(grade.to_byte_array())
	raw.append_array(arrival.to_byte_array())
	var record=Image.create_from_data(WIDTH,HEIGHT*3,false,Image.FORMAT_RF,raw)
	if cover:
		cover.update(record)
		return
	cover=ImageTexture.create_from_image(record)
	var skin=ShaderMaterial.new()
	skin.shader=preload("res://code/hamlet/aggregate.gdshader")
	skin.set_shader_parameter(&"rubble_color",preload("res://assets/structures/aggregate_color.dds"))
	skin.set_shader_parameter(&"rubble_detail",preload("res://assets/structures/aggregate_surface.dds"))
	skin.set_shader_parameter(&"extent",reach)
	skin.set_shader_parameter(&"landing",cover)
	skin.set_shader_parameter(&"wood",1. if key in ["timber","pine","lodge","birch","tin","byre"] else .0)
	skin.set_shader_parameter(&"snow",1. if snow else .0)
	if field.has_method(&"bind_relief"): field.bind_relief(skin)
	var chips=MeshInstance3D.new()
	chips.name="Aggregate"
	chips.mesh=preload("res://assets/structures/aggregate.res")
	chips.set_meta(&"shader_debris",true)
	chips.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	chips.material_override=skin
	chips.visibility_range_end=187.
	chips.visibility_range_end_margin=16.
	pile.add_child(chips)

func _init(graph):
	var end=Vector2.ZERO
	for p in graph.points: end=end.max(Vector2(p.x,p.z).abs())
	reach=end+Vector2(4.7,4.7)
	grade.resize(SIZE)
	prior.resize(SIZE)
	arrival.resize(SIZE)
	arrival.fill(-10.)
	stored=Image.create(1,graph.count*2,false,Image.FORMAT_RGBAH)
	stored.fill(Color(0.,0.,0.,0.))
	final=ImageTexture.create_from_image(stored)

static func landed(film:Image,i:int):
	var a=0
	var b=film.get_width()-1
	var row=i*2+1
	while b-a>1:
		var m=(a+b)>>1
		if film.get_pixel(m,row).a<.9995: b=m
		else: a=m
	return b

func _value(index:int,t:float):
	var dt=t-arrival[index]
	return lerpf(prior[index],grade[index],smoothstep(-.052,.136,dt))

func sample(x:float,z:float,when:float) -> float:
	var u=(x/reach.x+1.)*32.
	var v=(z/reach.y+1.)*26.
	if u<0. or v<0. or u>=64. or v>=52.: return 0.
	var i=floori(u)+WIDTH*floori(v)
	var k=u-floorf(u)
	var lo=lerpf(_value(i,when),_value(i+1,when),k)
	var hi=lerpf(_value(i+WIDTH,when),_value(i+WIDTH+1,when),k)
	return lerpf(lo,hi,v-floorf(v))

# Evaluate the projected footprint of the final oriented box. Fines fill
# the small spaces between angular pieces. Keep a second height while
# the next layer is landing instead of lowering an existing surface.
func _support(p:Vector3,dims:Vector3,when:float,now:float):
	var stride=reach/Vector2(32.,26.)
	var width=Vector2(dims.x,dims.z).clampf(.14,1.39)+stride*.81
	var top=clampf(p.y+dims.y*.74,.0,1.57)
	var at=Vector2(p.x,p.z)+reach
	var a=Vector2i(((at-width)/stride).ceil()).max(Vector2i.ONE)
	var b=Vector2i(((at+width)/stride).floor()).min(Vector2i(63,51))
	for z in range(a.y,b.y+1):
		var v=(z*stride.y-at.y)/width.y
		for x in range(a.x,b.x+1):
			var u=(x*stride.x-at.x)/width.x
			var fade=clampf(1.27-.92*(u*u+v*v),.0,1.)
			var height=fade*top
			var k=WIDTH*z+x
			if height<=grade[k]: continue
			var previous=_value(k,now)
			var start=minf(when,arrival[k]) if arrival[k]>=now else when
			prior[k]=previous
			grade[k]=height
			arrival[k]=start

# Keep pieces resting on an upper floor out of the street height map.
# If that support is subsequently lost, move their current poses to the
# next integration. A piece never appears in two draws simultaneously.
func unseat(cut,active:Array,clock:float):
	if upstairs.is_empty(): return cut
	var ids=PackedInt32Array()
	var resume=PackedFloat32Array()
	var dirty={}
	var update_floor=false
	for i in upstairs.keys():
		if cut.remaining[upstairs[i]]: continue
		var row=i*2
		var d=stored.get_pixel(0,row+1)
		var speed=Vector3.ZERO
		var q
		if d.a>1.01:
			d.a-=1.
			q=stored.get_pixel(0,row)
			stored.fill_rect(Rect2i(0,row,1,2),Color(.0,.0,.0,.0))
			settled-=1
			update_floor=true
		else:
			for index in active.size():
				var batch=active[index]
				if batch.get("deposit")!=self or not is_instance_valid(batch.node): continue
				var slot=batch.drawn.find(i)
				if slot<0: continue
				var film:Image=batch.motion
				var end=film.get_width()-1
				var frame=clampf(50.*(clock-batch.started),.0,end)
				var a=floori(frame)
				var b=mini(end,a+1)
				var before=film.get_pixel(a,row+1)
				var after=film.get_pixel(b,row+1)
				d=before.lerp(after,frame-a)
				q=film.get_pixel(a,row).lerp(film.get_pixel(b,row),frame-a)
				speed=Vector3(after.r-before.r,after.g-before.g,after.b-before.b)*50.
				film.fill_rect(Rect2i(0,row,end+1,2),Color(.0,.0,.0,.0))
				batch.drawn.remove_at(slot)
				dirty[index]=true
				break
		if q==null: continue
		ids.append(i)
		resume.append_array(PackedFloat32Array([i,q.r,q.g,q.b,q.a,d.r,d.g,d.b,d.a,speed.x,speed.y,speed.z]))
		upstairs.erase(i)
	if update_floor: final.update(stored)
	for index in dirty:
		var batch=active[index]
		batch.node.material_override.get_shader_parameter(&"movement").update(batch.motion)
	if ids.is_empty(): return cut
	var next=cut.duplicate()
	next.resume=resume
	next.dislodged=ids
	return next

func collect(batch,field,pose:Transform3D):
	var end=batch.motion.get_width()-1
	var changed=Image.create(1,stored.get_height(),false,Image.FORMAT_RGBAH)
	var ids=PackedInt32Array()
	var adding:PackedInt32Array=batch.cut.travel.duplicate()
	var extra:PackedInt32Array=batch.cut.get("dislodged",PackedInt32Array())
	adding.append_array(extra)
	for i in adding:
		var row=2*i
		var d:Color=batch.motion.get_pixel(end,row+1)
		if d.a<.001: continue
		var q:Color=batch.motion.get_pixel(end,row)
		var p:Vector3=batch.graph.points[i]+Vector3(d.r,d.g,d.b)
		var point=pose*p
		var ground=field.height(Vector2(point.x,point.z))-pose.origin.y
		var shelf=batch.graph.seat(p,batch.cut.remaining)
		var perched=shelf>=0 and (shelf>>16)/1024.>ground+.34
		if perched:
			upstairs[i]=shelf&65535
			d.a+=1.
		else:
			d.g-=ground
			p.y-=ground
		changed.set_pixel(0,row,q)
		changed.set_pixel(0,row+1,d)
		ids.append(i)
		if perched: continue
		var spin=Basis(Quaternion(q.r,q.g,q.b,q.a).normalized())
		var h:Vector3=batch.graph.half[i].clampf(.042,1.31)
		var size=spin.x.abs()*h.x+spin.y.abs()*h.y+spin.z.abs()*h.z
		size.y*=d.a
		var t=batch.started+.02*landed(batch.motion,i)
		_support(p,size,t,batch.started)
	batch.last_pose=changed
	batch.drawn=ids
	joined+=ids.size()-extra.size()

func settle(batch):
	for id in batch.drawn:
		stored.set_pixel(0,id*2,batch.last_pose.get_pixel(0,id*2))
		stored.set_pixel(0,id*2+1,batch.last_pose.get_pixel(0,id*2+1))
	settled+=batch.drawn.size()
	final.update(stored)
