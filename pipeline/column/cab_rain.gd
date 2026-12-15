extends SceneTree
# [FICTIONAL] Export both actual cab meshes to check the animated wipers.
const Fleet=preload("res://code/column.gd")
const FOLDER="res://.work/rain48/"
func _initialize():
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var table:Image=load("res://assets/units/column/rain.res")
	var lookup=FileAccess.open(FOLDER+"sweep.rgba",FileAccess.WRITE)
	lookup.store_buffer(table.get_data())
	lookup.close()
	var c=Fleet.new()
	var rows=[]
	for id in [90,91,92,93,130,131,132,133,140,141,142,143,150,151,152,153]:
		var donor=Fleet.DONORS[id/10][id%10] if Fleet.DONORS.has(id/10) else id
		var base=c._mesh("body%d"%id)
		var rig=preload("res://code/column/windscreen.gd").SETTINGS.get(donor)
		var values=[]
		if rig:
			for v:Vector4 in rig: values.append_array([v.x,v.y,v.z,v.w])
		rows.append([id,donor,values])
		var dense=load("res://assets/units/column/shaped/body%d.res"%id)
		for j in base.get_surface_count():
			var key=base.surface_get_material(j).resource_name
			var tags=["trim","glazing"]
			if id in [91,92,93] and (key.begins_with("paint") or key=="textile"):
				tags.append(key)
			for tag in tags:
				if not key.begins_with(tag): continue
				for m in [base,dense]:
					if m==dense and tag not in ["trim","glazing"]: continue
					var a=m.surface_get_arrays(j)
					var result="body%d_%s%s"%[id,tag,"_fine" if m==dense else ""]
					_save(result,a)
					print(result," ",j," ",key," ",a[Mesh.ARRAY_VERTEX].size()," verts")
		if id in [91,92,93]:
			var clips=preload("res://code/column/blades.gd").for_cab(id)
			_save("body%d_springs"%id,clips.surface_get_arrays(0))
	var profile=FileAccess.open(FOLDER+"cabs.json",FileAccess.WRITE)
	profile.store_string(JSON.stringify(rows))
	profile.close()
	quit()

func _save(stem:String,a:Array):
	var f=FileAccess.open(FOLDER+stem+".bin",FileAccess.WRITE)
	f.store_32(a[Mesh.ARRAY_VERTEX].size())
	f.store_32(a[Mesh.ARRAY_INDEX].size())
	for k in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_COLOR,Mesh.ARRAY_INDEX]:
		f.store_buffer(a[k].to_byte_array())
	f.close()
