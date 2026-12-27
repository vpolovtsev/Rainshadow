extends RefCounted
# [FICTIONAL] Movement meets the foot of each fixture. Only visible
# contacts publish the falling shaft, lamps and connected lines.
const Bent=preload("res://code/hamlet/bent.gd")
const Span=preload("res://code/hamlet/line.gd")
const MODELS=["linewood","linetwin","linecast","lantern","light","dual","stake","guide","waystone","bollard","rail"]
const SIGNS=["sign9","sign12","sign14"]
const HEADS={"linewood":Vector2(.872,7.863),"linetwin":Vector2(1.216,8.218),"linecast":Vector2(.806,7.526)}
const BULBS={"lantern":[Vector3(0.,3.694,0.)],"light":[Vector3(0.,6.49,-1.88)],
	"dual":[Vector3(0.,6.49,-1.88),Vector3(0.,6.49,1.88)]}
const RUN=16.
signal changed(node:MeshInstance3D)
var items={}
var spans=[]
var falling={}
var loose={}
var _surface={}
var _support={}
var _strand:Mesh
var _terrain
var _id=0

static func points(key:String,pose:Transform3D) -> PackedVector3Array:
	var head=HEADS[key]
	return PackedVector3Array([pose*Vector3(-head.x,head.y+.06,.0),pose*Vector3(head.x,head.y+.06,.0),
		pose*Vector3(.565 if key=="linetwin" else .0,head.y-1.27,-.253)])

func install(parent,key:String,node:MeshInstance3D) -> int:
	_terrain=parent._terrain
	_id+=1
	node.set_meta(&"street_fitting",_id)
	var lamps=PackedVector3Array()
	for point in BULBS.get(key,[]):
		lamps.append(node.transform*point)
		parent._lamps.append(node.transform*point)
	var damage:Mesh
	if lamps.size():
		parent._last_eye=Vector3.INF
		damage=parent._model("roadside/"+key+"_broken")
	Bent.source(node.mesh)
	if damage: Bent.source(damage)
	var spot=Vector2(node.position.x,node.position.z)
	items[_id]={home=node.transform,node=node,key=key,spot=spot,lamps=lamps,down=false,damage=damage,landed=false,
		height=node.mesh.get_aabb().end.y,links=[]}
	var size=node.mesh.get_aabb().size
	var radius=.162 if key in HEADS else (.236 if key in ["bollard","waystone"] else .111)
	var base=Vector2(size.x,size.z)*.5 if key=="rail" else Vector2.ONE*radius
	if parent.get("_sim") and parent._sim.get("ground"):
		items[_id].shape=parent._sim.ground.crossing.add(&"post",_id,spot,node.rotation.y,base,0,null,key)
	if parent.get("pointer"): parent.pointer.add(parent.pointer.Group.POST,items[_id],items[_id].height+2.38)
	return _id

func join_posts(parent,first:int,second:int):
	var a=items[first]
	var b=items[second]
	if not _strand: _strand=Span.strand()
	var wire=Span.new()
	wire.link(parent,_strand,points(a.key,a.home),points(b.key,b.home),first,second)
	spans.append(wire)
	a.links.append(wire)
	b.links.append(wire)

func _extinguish(parent,entry):
	if entry.lamps.is_empty(): return
	for point in entry.lamps:
		var index=parent._lamps.find(point)
		if index>=0: parent._lamps.remove_at(index)
	entry.lamps.clear()
	entry.node.set_instance_shader_parameter(&"loadout",-2.)
	parent._last_eye=Vector3.INF

func _outline(entry,flat:Basis) -> PackedVector3Array:
	# Cache the low edge of each part of the silhouette once per direction.
	# Use the actual scroll, shade, fasteners and arm on the slope, too.
	var key=entry.key+str(entry.side)+str(entry.get("course",-1))
	var mesh:Mesh=entry.get("bent",entry.node.mesh)
	if entry.has("bent"):
		key=str(mesh.get_instance_id())
	if _support.has(key): return _support[key]
	var grid={}
	for v in Bent.support(mesh):
		var p=flat*v
		var bin=Vector2i(floori(p.x*6.),floori(p.z*6.))
		if not grid.has(bin) or grid[bin].y>p.y: grid[bin]=p
	_support[key]=PackedVector3Array(grid.values())
	return _support[key]

func _bed(entry):
	var ground=entry.home
	ground.origin.y=.0
	var flat=Basis(entry.axis,PI*.5)
	var direction=flat.y
	var bed=PackedVector2Array()
	var middle=entry.height*.47
	for v in _outline(entry,flat):
		var p=ground*v
		bed.append(Vector2(direction.dot(v),_terrain.height(Vector2(p.x,p.z))+.004-v.y))
	# Find a low pitch supported on both sides of the centre. A tall
	# shaft can bridge the newly cut hollow or rest on the raised lip.
	var lower=-.57
	var upper=.57
	var slope=.0
	var lift=-INF
	for i in 12:
		lift=-INF
		var support=.0
		slope=(lower+upper)*.5
		for p in bed:
			var height=p.y-slope*p.x
			if height>lift:
				lift=height
				support=p.x
		if support<middle: upper=slope
		else: lower=slope
	entry.angle=PI*.5-atan(slope)
	entry.lift=lift

func _pose(entry,clock:float) -> bool:
	var phase=(clock-entry.start)/entry.duration
	var t=clampf(phase,.0,1.)
	var tilt=.24*t+.76*t*t
	if phase>1.:
		var off=phase-1.
		tilt=1.-.049*absf(sin(off*11.3))*exp(-5.7*off)*(1.-smoothstep(.49,.84,off))
	var pose:Transform3D=entry.home
	pose.basis*=Basis(entry.axis,tilt*entry.angle)
	pose.origin.y=lerpf(entry.home.origin.y,entry.lift,smoothstep(.0,.94,t))
	entry.node.transform=pose
	if entry.has("bent") and not entry.landed:
		var flex:Vector4=entry.flex
		flex.w*=smoothstep(.0,.76,phase) if phase<1. else .0
		entry.node.set_instance_shader_parameter(&"post_flex",flex)
	if phase>=1. and not entry.landed:
		entry.landed=true
		entry.node.set_instance_shader_parameter(&"powder",.171)
		if entry.damage:
			var parent=entry.node.get_parent()
			var rest:Transform3D=entry.home
			rest.basis*=Basis(entry.axis,entry.angle)
			rest.origin.y=entry.lift
			var at=entry.start+entry.duration
			if clock-at<.28:
				parent.glazing.shatter_light(parent,entry.node,entry.key,_terrain,at,parent.global_transform*rest)
			entry.node.mesh=entry.damage
		elif entry.has("bent"): entry.node.mesh=entry.bent
	return phase<1.84

func impact(parent,center:Vector2,radius:float,quiet:bool,contact=null):
	if contact and not items.has(contact.key): return
	var now=parent.clock
	var displaced={}
	var react={}
	for id in ([contact.key] if contact else items):
		var item=items[id]
		if contact and item.down: return
		var distance=center.distance_to(item.spot)
		if item.down:
			if distance>item.height+radius*1.6+2.4: continue
			_bed(item)
			displaced[id]=true
			continue
		if not contact and distance>radius+.15: continue
		if item.has("shape"): parent._sim.ground.crossing.retire(item.shape)
		var crosswise=item.key in ["light","dual"]
		var local=Vector3.RIGHT if crosswise else Vector3.BACK
		var forward=item.home.basis*local
		var away=Vector2(forward.x,forward.z).dot(item.spot-center)
		item.side=signf(away) if absf(away)>.03 else (1. if id%2==0 else -1.)
		item.axis=Vector3.UP.cross(local)*item.side
		item.start=now
		item.duration=.19+sqrt(item.height)*.301
		if contact:
			var push:Vector2=contact.direction
			var flat=item.home.basis.inverse()*Vector3(push.x,.0,push.y)
			# Quantize only the local direction so the terrain fit can
			# reuse its silhouette across similar light fittings.
			item.course=posmod(roundi(atan2(flat.z,flat.x)*96./TAU),96)
			var theta=item.course*TAU/96.
			item.axis=Vector3(sin(theta),.0,-cos(theta))
			item.duration*=clampf(.643-.034*contact.speed,.293,.69)
			Bent.fit(item,contact)
		item.down=true
		item.node.set_meta(&"downed_post",true)
		_extinguish(parent,item)
		_bed(item)
		displaced[id]=true
		for link in item.links:
			var end=1 if id==link.ends[0] else 2
			react[link]=react.get(link,0)|end
	for link in ([] if contact else spans):
		if not link.open or react.has(link) or not link.near(center,radius*1.66): continue
		react[link]=0
	for link in react:
		link.disturb(now,react[link],_terrain)
		if quiet:
			link.settle()
			loose.erase(link)
		else: loose[link]=true
	for id in displaced:
		var item=items[id]
		# A later visible edit must not rewind a pole already laid to rest.
		if quiet: item.start=now-4.
		if _pose(item,now): falling[id]=item
		else: falling.erase(id)
		changed.emit(item.node)

func update(clock:float):
	if not falling.is_empty():
		for id in falling.keys():
			if not _pose(falling[id],clock):
				changed.emit(falling[id].node)
				falling.erase(id)
	if not loose.is_empty():
		for link in loose.keys():
			if not link.advance(clock): loose.erase(link)

func _bounds(item) -> Rect2:
	var box:AABB=item.node.transform*item.node.mesh.get_aabb()
	return Rect2(Vector2(box.position.x,box.position.z),Vector2(box.size.x,box.size.z))

func overlaps(area:Rect2) -> bool:
	for item in items.values():
		if not item.down and area.grow(2.62).has_point(item.spot) and area.intersects(_bounds(item)):
			return true
	return false

func _crosses(box:Rect2,a:Vector2,b:Vector2) -> bool:
	if box.has_point(a) or box.has_point(b): return true
	for corner in [Vector2(box.position.x,box.end.y),Vector2(box.end.x,box.position.y)]:
		if Geometry2D.segment_intersects_segment(a,b,box.position,corner)!=null: return true
		if Geometry2D.segment_intersects_segment(a,b,corner,box.end)!=null: return true
	return false

func clear_plot(parent,area:Rect2):
	# The crew removes encroaching objects and their connected spans.
	var retire={}
	for id in items.keys():
		var item=items[id]
		if not area.grow(11.).has_point(item.spot) or not area.intersects(_bounds(item)): continue
		for link in item.links: retire[link]=true
		if item.has("shape"): parent._sim.ground.crossing.retire(item.shape)
		_extinguish(parent,item)
		item.node.hide()
		item.node.queue_free()
		falling.erase(id)
		if parent.get("pointer"): parent.pointer.remove(item.node)
		items.erase(id)
	for link in spans:
		var a=link.strokes[0].start
		var b=a+link.strokes[0].axis*link.strokes[0].width
		if _crosses(area.grow(1.32),Vector2(a.x,a.z),Vector2(b.x,b.z)):
			retire[link]=true
	for link in retire:
		for id in link.ends:
			if items.has(id): items[id].links.erase(link)
		loose.erase(link)
		spans.erase(link)
		link.draw.hide()
		link.draw.queue_free()
	changed.emit(null)

func pick(out:Dictionary,nearby=null):
	# Query triangles only after a coarse reject. The space below a
	# shade, beside a stem or inside a rail remains a clear click.
	for item in (items.values() if nearby==null else nearby):
		var node:MeshInstance3D=item.node
		if not node.is_visible_in_tree() or node.is_queued_for_deletion(): continue
		var pose=node.global_transform
		var from:Vector3=out.eye-pose.origin
		var length=from.dot(out.dir)
		var range2=node.visibility_range_end
		if range2>0. and from.length_squared()>(range2+10.)**2: continue
		var reach=item.height+2.36
		if absf(length)>sqrt(out.nearest)+reach or (from-out.dir*length).length_squared()>reach*reach: continue
		var frame=pose.basis.transposed()
		var origin:Vector3=frame*from
		var ray:Vector3=frame*out.dir
		if node.mesh.get_aabb().intersects_ray(origin,ray)==null: continue
		if not _surface.has(node.mesh): _surface[node.mesh]=node.mesh.generate_triangle_mesh()
		var hit:Dictionary=_surface[node.mesh].intersect_segment(origin,origin+ray*sqrt(out.nearest))
		if hit.is_empty(): continue
		out.contact=pose*hit.position
		out.nearest=out.eye.distance_squared_to(out.contact)
		out.id=0
		out.lot=0
		out.skin=Vector3.INF
		out.pos=Vector2(out.contact.x,out.contact.z) if item.down else item.spot
