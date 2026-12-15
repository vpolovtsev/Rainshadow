extends "res://pipeline/cards/extract.gd"
# [FICTIONAL] Record actual F4 doorway and member poses at 24 frames a second.
const Site=preload("res://code/site_study.gd")
const Hamlet=preload("res://code/hamlet.gd")
const Company=preload("res://code/company.gd")
var camera
var terrain
var company
var hamlet
var _artists=[]
const FOLDER="visits/"

func make():
	Book.configure()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT+FOLDER))
	camera=Camera3D.new()
	camera.position=Vector3(2.,1.55,-8.)
	terrain=self
	hamlet=Hamlet.new()
	hamlet._terrain=self
	hamlet._material.shader=Hamlet.Masonry
	company=Company.new()
	company.hamlet=hamlet
	company.add_child(company.garrisons)
	_artists=[preload("res://code/people.gd").new()]
	for item in [camera,hamlet,company]: root.add_child(item)
	var site=Site.new()
	root.add_child(site)
	site.setup(self,1,4,0,Vector2.ZERO,.0)
	# Keep the neighbouring frontage and the far end of the street in the
	# studio frame. They are ordinary game meshes with no actors or events.
	_start()
	for stand in [["station0",18.,4.,0.],["supply",18.,4.,0.],
			["lime",-16.,2.4,.055],["chapel",-28.,2.6,.06],["works",34.,2.5,0.],
			["van",-10.,-3.83,.43],["picket",-19.,-4.2,.015],["birch",-42.,3.15,.043]]:
		var mesh=load(Hamlet.DATA+stand[0]+".res")
		if not mesh: continue
		var trans=Transform3D(Basis(Vector3.UP,stand[3]),Vector3(stand[1],0.,stand[2]))
		_bind(mesh,null,0,trans,"masonry")
	_save(FOLDER+"street")
	var frames=[]
	_start()
	for frame in 288:
		var t=frame/24.
		site.pose(self,t,1./24.,t)
		await process_frame
		parts=[]
		_bind(site.piece.mesh,site.piece,0,site.piece.global_transform,"masonry")
		var hinge:Vector2=site.piece.mesh.get_meta(&"hinge")
		parts[0].hinge=[hinge.x,hinge.y]
		parts[0].entry=site.passage.open
		var visible=0
		for member in site.party.members:
			# Keep a fixed vertex order while changing who is in the doorway.
			var seen=member.visible
			var first=parts.size()
			member.show()
			_geometry(member,site.party_unit)
			if seen: visible+=1
			else:
				for i in range(first,parts.size()): parts[i].matrix[10]-=32.
				member.hide()
		if frame==0: _save(FOLDER+"arrival")
		if frame%24==0: print("Time ",frame," open ",site.passage.open," active ",visible)
		frames.append(parts)
	var file=FileAccess.open(OUT+FOLDER+"movement.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(frames))
	file.close()
	for item in [site,camera,company,hamlet]: item.free()
	quit()
