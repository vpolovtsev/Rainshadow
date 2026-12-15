extends "res://pipeline/cards/extract.gd"
# [FICTIONAL] The studio uses a room frame as the local origin. Export the
# exact removed glass triangles, fitted interior, member skinning and prop
# poses separately. This also permits a sweep against every occupied surface.
const Site=preload("res://code/site_study.gd")
const Hamlet=preload("res://code/hamlet.gd")
const Company=preload("res://code/company.gd")
const Persons=preload("res://code/people.gd")
const FOLDER="rooms/"
const TICKS=[144,120,120]
var _elapsed=0.
var terrain
var camera
var company
var hamlet
var _artists=[]

func _frame(source,view,id):
	var inside=view.furniture
	var label=FOLDER+"place%d"%id
	var xform=inside.global_transform.affine_inverse()
	_start()
	var mesh=source.mesh
	var data=mesh.surface_get_arrays(0)
	var labels=data[Mesh.ARRAY_CUSTOM1]
	var triangles=data[Mesh.ARRAY_INDEX]
	var open=PackedInt32Array()
	for n in range(0,triangles.size(),3):
		if int(labels[4*triangles[n]])==int(view.layout.tag.x): continue
		open.append(triangles[n])
		open.append(triangles[n+1])
		open.append(triangles[n+2])
	assert(open.size()<triangles.size())
	_bind(mesh,source,0,xform*source.global_transform,"masonry")
	parts[0].i=_add(open)
	_save(label)
	_start()
	_bind(inside.mesh,inside,0,Transform3D.IDENTITY,"interior")
	_save(label+"-room")
	var shell=view.sheet.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var tag=view.layout.tag
	var lamp=view.lamp.position
	var point=xform*source.to_global(view.layout.center)
	var info={id=view.sheet.get_instance_shader_parameter(&"building_id"),
		tag=[tag.x,tag.y,tag.z,tag.w],light=[-lamp.x,lamp.z,lamp.y],damage=view.previous.y,
		time=view.previous.x,mesh=mesh.resource_path,
		center=[-point.x,point.z,point.y],
		width=shell[0].distance_to(shell[1]),height=shell[1].distance_to(shell[2])}
	FileAccess.open(OUT+label+"-window.json",FileAccess.WRITE).store_string(JSON.stringify(info))
	print(label,"  ",info)

func _record(id):
	var site=Site.new()
	root.add_child(site)
	var view
	var actor
	var e
	var facade
	hamlet._dark=[.0,.933,.16][id]
	if id<2:
		site.setup(self,1+id,6,id,Vector2.ZERO,.0)
		e=site.party_unit
		view=site.inside
		facade=site.piece
	else:
		facade=hamlet.furnish("birch",Vector2(-1.,-2.),-.41,.0)
		e={id=79,faction=3,design=11,kind=0,count=4,spec=Book.unit(11,3),yaw=-.41}
		site.party=_artists[0].spawn(e)
		site.add_child(site.party)
		for m in site.party.members: m.hide()
		view=company.inhabited.open(hamlet,facade,site.party.members[0])
		var col=int(view.layout.tag.x)-1
		hamlet.windows.image.set_pixel(col,0,Color(.54,0.,0.))
		facade.set_instance_shader_parameter("window_row",0)
	actor=view.member
	var data=[]
	var tag=FOLDER+"actor%d"%id
	for i in TICKS[id]:
		var t=float(i)/24.
		var dt=.0 if i==0 else 1./24.
		if id<2: site.pose(self,t,dt,t)
		else: view.pose(hamlet,dt,t,4.)
		await process_frame
		if i==0:
			_frame(facade,view,id)
			_start()
		parts=[]
		_geometry(actor,e)
		for part in parts:
			var m=part.matrix
			var world=Transform3D(Basis(Vector3(m[0],m[1],m[2]),Vector3(m[3],m[4],m[5]),Vector3(m[6],m[7],m[8])),Vector3(m[9],m[10],m[11]))
			part.matrix=_matrix(view.furniture.global_transform.affine_inverse()*world)
		if i==0: _save(tag)
		data.append(parts)
	FileAccess.open(OUT+tag+"-motion.json",FileAccess.WRITE).store_string(JSON.stringify(data))
	if id==2: facade.free()
	site.free()

func make():
	Book.configure()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT+FOLDER))
	camera=Camera3D.new()
	camera.position=Vector3(2.,1.55,-8.)
	terrain=self
	hamlet=Hamlet.new()
	hamlet._terrain=self
	hamlet._material.shader=Hamlet.Masonry
	hamlet.windows.prepare(hamlet._material,1)
	company=Company.new()
	company.hamlet=hamlet
	company.add_child(company.garrisons)
	_artists=[Persons.new()]
	for item in [camera,hamlet,company]: root.add_child(item)
	for id in 3: await _record(id)
	for item in [camera,hamlet,company]: item.free()
	print("PASS recorded ",TICKS[0]+TICKS[1]+TICKS[2]," interior poses")
	quit()
