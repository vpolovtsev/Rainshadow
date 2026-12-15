extends SceneTree
# [FICTIONAL] Exercise the vertex payload used by gloss rays. Only isolated
# native comparisons can prove that a driver actually shades the hit.
const Field=preload("res://code/rays/scene.gd")
var failures=0
var bytes=0
var inspected=0

func check(ok,message):
	print("PASS " if ok else "FAIL ",message)
	if not ok: failures+=1

func valid(data:Dictionary,broken:bool):
	var n:int=data.vertices.size()
	var payload:PackedByteArray=data.paint
	if n<=0 or data.indices.size()%3 or payload.size()!=n*32: return false
	for index in data.indices:
		if index<0 or index>=n: return false
		if broken and payload.decode_float(24*n+8*index)>=16.: return false
	bytes+=payload.size()
	inspected+=1
	return true

func examine(name:String,stage:bool):
	var mesh:Mesh=load("res://assets/structures/"+name+".res")
	var field=Field.new()
	var arrays=mesh.surface_get_arrays(0)
	var key=field._surface(mesh)
	if field._surface(mesh)!=key or field.additions.size()!=1: return false
	var raw=field.additions[0]
	if not valid(raw,false): return false
	var n=raw.vertices.size()
	var idx=n/3
	var p=raw.paint
	if p.decode_float(16*idx)!=arrays[Mesh.ARRAY_COLOR][idx].r: return false
	if p.decode_float(16*n+8*idx+4)!=arrays[Mesh.ARRAY_TEX_UV][idx].y: return false
	if p.decode_float(24*n+8*idx)!=arrays[Mesh.ARRAY_TEX_UV2][idx].x: return false
	for broken in [true,false]:
		field.additions.clear()
		var courses=field._plan(mesh,broken,stage)
		var live=0
		for course in courses:
			if course.key: continue
			var count=course.vertices.size()
			var payload=Field._paint_data(count,course.colors,course.uv,course.tags)
			field._publish(course.vertices,course.indices,payload)
		for data in field.additions:
			if not valid(data,broken): return false
			live+=data.indices.size()
		if live<=0 or live>raw.indices.size(): return false
	return true

# A K inspection uses a plain mesh for the selected finish. The preview
# has no facility script, even for the first four production exteriors.
func wall_studies():
	var field=Field.new()
	var wall=MeshInstance3D.new()
	root.add_child(wall)
	wall.position=Vector3(14.,1.,2.)
	wall.rotation.y=.715
	var preview={site={phase=8},model=wall,earth_mode=false}
	var checked=0
	for name in preload("res://code/hamlet/scenery.gd").CIVIC+["station0","station1","station2","station3"]:
		wall.mesh=load("res://assets/structures/"+name+".res")
		field.instances=[]
		field.additions=[]
		field._study(preview)
		var first=field.instances
		var good=not first.is_empty() and field._plans.has(wall.mesh)
		for draw in first:
			good=good and draw.key>0 and draw.pose.is_finite() and draw.category==Field.HARD
		field.instances=[]
		field.additions=[]
		field._study(preview)
		good=good and first==field.instances and field.additions.is_empty()
		if good: checked+=1
	field.instances=[]
	wall.visible=false
	field._study(preview)
	check(checked==21 and field.instances.is_empty(),"21 raw wall-study shells supply stable ray geometry and respect visibility")
	wall.free()

func _initialize(): call_deferred("exercise")

func exercise():
	wall_studies()
	check(Field._paint_data(5,null,null,null).is_empty(),"Unpainted geometry uses simple material")
	for building in ["town","pine","stone","tin","adobe","station0","station4"]:
		check(examine(building,building.begins_with("station")),building+" positions, UVs and breach cuts")
	var count=0
	for filename in DirAccess.get_files_at("res://assets/structures/fittings/"):
		if not filename.ends_with(".res"): continue
		var field=Field.new()
		field._surface(load("res://assets/structures/fittings/"+filename))
		if valid(field.additions[0],false): count+=1
	check(count==24,"24 roof and porch meshes keep their own finishes")
	print(inspected," painted meshes and submeshes, ",bytes," attribute bytes across all plans")
	print("END failures=",failures)
	quit(1 if failures else 0)
