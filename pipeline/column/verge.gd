extends SceneTree
# [FICTIONAL] Export several game plants for the vehicle study horizon.
const OUT="res://.work/cards/"
const Folder="panels/"

func _initialize():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT+Folder))
	verge()
	quit()

func verge():
	var scans=preload("res://code/growth/scans.gd")
	var atlas=preload("res://assets/vegetation/canopy.res").duplicate()
	if atlas.is_compressed(): assert(atlas.decompress()==OK)
	var written={}
	for name in ["alder","oak","lime","fir","hedge"]:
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
