extends SceneTree
# [FICTIONAL] Extract the physical skin, finish and fitting coordinates
# from the complete and breached buildings used by the Windows player.
const ROOT="res://assets/structures/"
const WORK="res://.work/walls51/survey/"

func _initialize():
	DirAccess.make_dir_recursive_absolute(WORK)
	for f in DirAccess.get_files_at(ROOT+"open/"):
		if not f.ends_with(".res"): continue
		for folder in ["","open/"]:
			var src=load(ROOT+folder+f)
			var a=src.surface_get_arrays(0)
			var name=("open-" if folder else "")+f.get_basename()
			var out=FileAccess.open(WORK+name+".bin",FileAccess.WRITE)
			out.store_32(a[Mesh.ARRAY_VERTEX].size())
			out.store_32(a[Mesh.ARRAY_INDEX].size())
			for channel in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2,Mesh.ARRAY_COLOR,Mesh.ARRAY_INDEX]:
				out.store_buffer(a[channel].to_byte_array())
			out.close()
		print("Saved ",f)
	quit()
