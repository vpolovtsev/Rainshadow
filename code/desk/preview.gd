extends Node3D
# [FICTIONAL] A free-standing preview. It never joins the entity table,
# room ledger, streets, cover, terrain or hardware ray scene. Pose once
# on a level local plane. The parent then follows the pointer and grade.
const Book=preload("res://code/book.gd")
const Streets=preload("res://code/hamlet/streets.gd")
const Wall=preload("res://code/hamlet/scenery.gd")
var material=ShaderMaterial.new()
var subject:Node3D
var current=""
var allowed=true
var elevation=0.

func _init():
	material.shader=preload("res://code/desk/preview.gdshader")

# Height provider for the stationary rig, isolated from the live terrain.
func height(_point:Vector2) -> float: return 0.

func _geometry(node):
	if node is GeometryInstance3D:
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.material_override=material
	elif node is Light3D or node is Decal:
		node.hide()
	for child in node.get_children(): _geometry(child)

var preview_line

func _run(app,key:String):
	var group=Node3D.new()
	add_child(group)
	var heads=[]
	for sign_ in [-1.,1.]:
		var post=MeshInstance3D.new()
		post.mesh=app.hamlet._model(key)
		post.position.z=sign_*Wall.Furniture.RUN*.5
		heads.append(Wall.Furniture.points(key,post.transform))
		group.add_child(post)
	preview_line=Wall.Furniture.Span.new()
	preview_line.link(group,Wall.Furniture.Span.strand(),heads[0],heads[1],0,1)
	return group

func _slope(surface,p:Vector2,frame:Basis,origin:float):
	var step=Vector2(frame.z.x,frame.z.z)*Wall.Furniture.RUN*.5
	var left=surface.height(p-step)-origin
	var right=surface.height(p+step)-origin
	subject.get_child(0).position.y=left
	subject.get_child(1).position.y=right
	preview_line.fit(left,right)

func _piece(app,key:String):
	preview_line=null
	if key.begins_with("field"):
		var group=app.hamlet.outdoors.preview(int(key[5]),int(key[7]))
		add_child(group)
		return group
	if key in Wall.Furniture.HEADS: return _run(app,key)
	var model=MeshInstance3D.new()
	if key in ["wall","hedge"]:
		var street=Streets.new()
		street._land=self
		street._dressing.seed=1957
		var edge=Vector2.RIGHT*Wall.LINE_SPAN*.5
		model.mesh=street.border_mesh(-edge,edge,.68 if key=="wall" else .94,key=="wall").mesh
	else:
		model.mesh=app.hamlet._model("yards/"+key if key in Wall.Yards.KEYS else key)
		if key.begins_with("station"):
			var target=Book.BUILDINGS[int(key.trim_prefix("station"))].size
			var ratio=target/model.mesh.get_meta("plot")
			model.scale=Vector3(ratio.x,1.,ratio.y)
	add_child(model)
	return model

func _group(app,lab):
	var kind=Book.CHASSIS[lab.role]
	var spec=Book.unit(lab.role,lab.force)
	var sample={kind=kind,id=app.sim._next_id,faction=lab.force,design=lab.role,
		spec=spec,count=spec.count,yaw=.0,vel=Vector2.ZERO,pos=Vector2.ZERO}
	var artist=app.company.sources[kind]
	var node=artist.spawn(sample)
	add_child(node)
	artist.pose(node,sample,self,.0,.0,54.)
	# Aircraft show a low projection of their plan, even if their final
	# height would put them outside a close camera.
	if spec.air: elevation=1.32
	return node

func project(app,p:Vector2,yaw:float,valid:bool):
	var lab=app.sim.sandbox
	var key=""
	if app.tool=="build": key="station%d"%app.blueprint
	elif lab.structures: key="station%d"%lab.site
	elif lab.scenery: key=lab.props.chosen()
	else: key="unit%d/%d"%[lab.role,lab.force]
	if key!=current:
		if subject: subject.free()
		current=key
		transform=Transform3D.IDENTITY
		elevation=.0
		subject=_group(app,lab) if key.begins_with("unit") else _piece(app,key)
		_geometry(subject)
	if allowed!=valid:
		allowed=valid
		material.set_shader_parameter("valid",valid)
	var surface=app.terrain
	var origin=surface.height(p)
	var frame=Basis(Vector3.UP,yaw)
	if key in Streets.CARS:
		subject.position=Vector3(p.x,origin,p.y)
		subject.set_meta(&"yaw",yaw)
		var fit=app.hamlet.parking.stance(subject)
		subject.position=Vector3.ZERO
		frame=fit.pose.basis
		origin=fit.pose.origin.y
	elif key in ["wall","hedge"]:
		var step=Vector2(frame.x.x,frame.x.z)*Wall.LINE_SPAN*.5
		frame.x.y=(surface.height(p+step)-surface.height(p-step))/Wall.LINE_SPAN
	elif preview_line: _slope(surface,p,frame,origin)
	elif key.begins_with("field"):
		app.hamlet.outdoors.project(subject,p,yaw,origin)
	elif key in Wall.Yards.KEYS:
		app.hamlet.yards._seat({key=key,spot=p,yaw=yaw,node=subject,mesh=subject.mesh},surface)
		frame=subject.transform.basis
		origin=subject.position.y
		subject.transform=Transform3D.IDENTITY
	elif lab and lab.scenery and not lab.props.streets and key!="picket":
		var level=lab.props.street._foundation(lab.footprint(p,yaw))
		if is_finite(level): origin=level
	transform=Transform3D(frame,Vector3(p.x,origin+elevation,p.y))
	show()
