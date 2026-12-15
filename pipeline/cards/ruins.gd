extends "res://pipeline/cards/extract.gd"
# [FICTIONAL] Read the actual standing and failure meshes after packaging.
# The standing, open and animated geometry supply both cuts of the barracks study.
const BASE="res://assets/structures/"

func make():
	Book.configure()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT+"decay/"))
	var span=Book.BUILDINGS[1].size
	_start()
	for key in ["station1","open/station1","loose/station1","breach","debris"]:
		var asset={"breach":"loose/front","debris":"loose/housing"}.get(key,key)
		var mesh=load(BASE+asset+".res")
		var scale=Vector3.ONE if key.ends_with("station1") else Vector3(span.x*.1,minf(1.,span.y*.26),span.y*.125)
		_bind(mesh,null,0,Transform3D(Basis.from_scale(scale),Vector3.ZERO),"masonry")
		parts[-1].layer=key
		if key in ["breach","debris"]:
			parts[-1].anchors=_add(mesh.surface_get_arrays(0)[Mesh.ARRAY_CUSTOM0])
		if key=="loose/station1":
			var arr=mesh.surface_get_arrays(0)
			parts[-1].centers=_add(arr[Mesh.ARRAY_CUSTOM0])
			assert(arr[Mesh.ARRAY_CUSTOM0].size()==4*arr[Mesh.ARRAY_VERTEX].size())
	_save("decay/barracks")
	quit()
