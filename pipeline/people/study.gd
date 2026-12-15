extends SceneTree
# [FICTIONAL] Export the imported bind mesh with the exact UVs, relief
# weights, tangents and occlusion used for close portrait review.
const DEST="res://.work/people46/"
var files=[]
var sequences=[]
const People=preload("res://code/people.gd")
const Full=384
func height(_p): return 0.

func matrix(m:Transform3D):
	var b=m.basis
	var p=m.origin
	return [b.x.x,b.x.y,b.x.z,.0,b.y.x,b.y.y,b.y.z,.0,b.z.x,b.z.y,b.z.z,.0,p.x,p.y,p.z,1.]

func triple(strip:Vector3): return [strip.x,strip.y,strip.z]

func record(people,n):
	# [FICTIONAL] At each cut take the same performance as the field. Only
	# the clock rate, isolated stage, light, starting beat and lens vary.
	var variant=[3,6,15,14][n]
	var e={id=variant,kind=0,spec={count=1},count=1,design=10 if n==1 else 0,
		yaw=.0,vel=Vector2.ZERO,faction=n}
	var section=people.spawn(e)
	root.add_child(section)
	var who=section.members[0]
	assert(who.rig.find_child("Shades",true,false)==null)
	var mat=who.body.material_override
	var shade=int(mat.get_shader_parameter("portrait"))
	var iris=mat.get_shader_parameter("iris_dye")
	var dye=mat.get_shader_parameter("dye").srgb_to_linear()
	var skin=who.body.skin
	var rig=who.rig
	var index=[]
	for k in skin.get_bind_count():
		var target=skin.get_bind_bone(k)
		if target<0: target=rig.find_bone(skin.get_bind_name(k))
		index.append(target)
	var hz=.83+1.8*who.idle_rate
	var start=[.18,.16,5.22,(2.95+.19*(shade%5))-.89][n]/hz
	who.sync_performance(start)
	var dt=[1.,.863,1.,.522][n]/24.
	var time=.0
	for tick in Full/4:
		var pace=[1.26,.0,.0,2.65][n]
		e.vel=Vector2(.0,-pace)
		section.position.z=-pace*time
		people.pose(section,e,self,dt,time,1.)
		rig.force_update_all_bone_transforms()
		var table=[]
		for j in index.size():
			table.append_array(matrix(rig.get_bone_global_pose(index[j])*skin.get_bind_pose(j)))
		var origin=rig.to_local(who.eye_line())
		var cadence=who.body.get_instance_shader_parameter(&"cadence")
		var turn=who.body.get_instance_shader_parameter(&"head_frame")
		var page=who.body.get_instance_shader_parameter(&"page_focus")
		var frame={pilot=n,id=shade,time=time,cadence=triple(cadence),iris=triple(iris),dye=[dye.r,dye.g,dye.b],
			eye=triple(origin),bind=table,page=page if page!=null else .0,
			extras={head_frame=[turn.x,turn.y,turn.z,turn.w],effort=who.effort}}
		sequences.append(frame)
		time+=dt
	section.free()
	print("Recorded portrait ",n," id ",shade," at ",dt," seconds per pose.")

func _initialize():
	call_deferred("save")

func mesh_data(mesh:ArrayMesh,n:int):
	var a=mesh.surface_get_arrays(0)
	var count=a[Mesh.ARRAY_VERTEX].size()
	var triangles=a[Mesh.ARRAY_INDEX]
	var tex=a[Mesh.ARRAY_TEX_UV2]
	var colors=a[Mesh.ARRAY_COLOR]
	var normals=a[Mesh.ARRAY_NORMAL]
	var pos=a[Mesh.ARRAY_VERTEX]
	var center=Vector3.ZERO
	var samples=0
	for i in count:
		if tex[i].x>.04 and colors[i].a>.8:
			var at=tex[i]*256.-Vector2(128.,77.)
			if absf(at.x)<49. and absf(at.y)<8.:
				center+=pos[i]
				samples+=1
	center/=samples
	var target=FileAccess.open(DEST+"crew%d.bin"%n,FileAccess.WRITE)
	var layout=[]
	for what in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TANGENT,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2,Mesh.ARRAY_COLOR,Mesh.ARRAY_INDEX,Mesh.ARRAY_BONES,Mesh.ARRAY_WEIGHTS]:
		var data=a[what].to_byte_array()
		layout.append([target.get_position(),data.size()])
		target.store_buffer(data)
	target.close()
	print("Crew ",n,": ",count," vertices, ",triangles.size()/3," triangles. Orbit ",center," across ",samples," points.")
	return {pilot=n,vertex_count=count,index_count=triangles.size(),eye=[center.x,center.y,center.z],layout=layout}

func save():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DEST))
	for i in 4:
		var source=load("res://assets/units/people/crew_%d.glb"%i).instantiate()
		var body=source.find_child("Walker",true,false)
		files.append(mesh_data(body.mesh,i))
		source.free()
	var index=FileAccess.open(DEST+"geometry.json",FileAccess.WRITE)
	index.store_string(JSON.stringify(files))
	index.close()
	if "--film" in OS.get_cmdline_user_args():
		var people=People.new()
		for n in 4: record(people,n)
		if sequences.size()!=Full:
			push_error("Incomplete pose capture")
			quit(1)
			return
		var poses=FileAccess.open(DEST+"poses.json",FileAccess.WRITE)
		poses.store_string(JSON.stringify(sequences))
		poses.close()
	quit()
