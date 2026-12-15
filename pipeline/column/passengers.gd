extends SceneTree
# [FICTIONAL] Export driver and vehicle poses from the same visible actor.
# Same bindings as the portrait study. No image data comes from a camera.
const DIR="res://.work/driver50/"
const Fleet=preload("res://code/column.gd")
const Driver=preload("res://code/column/driver.gd")
var fleet=Fleet.new()
var data={}

func height(_p): return .0

func _initialize(): call_deferred("save")

func matrix(v:Transform3D):
	var seq=[]
	for p in [v.basis.x,v.basis.y,v.basis.z,v.origin]: seq.append_array([p.x,p.y,p.z,.0])
	seq[15]=1.
	return seq

func vector(v): return [v.x,v.y,v.z]

func mesh(name:String,shape:Mesh):
	var a=shape.surface_get_arrays(0)
	var out=FileAccess.open(DIR+name+".bin",FileAccess.WRITE)
	out.store_32(a[Mesh.ARRAY_VERTEX].size())
	out.store_32(a[Mesh.ARRAY_INDEX].size())
	for element in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_COLOR,Mesh.ARRAY_INDEX]:
		out.store_buffer(a[element].to_byte_array())
	out.close()

func record(id:int):
	var cfg={id=41+id*3,design=id/10,faction=id%10,vel=Vector2(.0,-4.2)}
	var car=fleet.spawn(cfg)
	root.add_child(car)
	fleet.pose(car,cfg,self,.0,.0,4.)
	var d=car.driver
	var p=d.profile
	var material=d.body.material_override
	var iris=material.get_shader_parameter("iris_dye")
	var dye:Color=material.get_shader_parameter("dye")
	var cadence=d.body.get_instance_shader_parameter(&"cadence")
	var rig=d.rig
	var skin=d.body.skin
	var index=[]
	for k in skin.get_bind_count():
		var target=skin.get_bind_bone(k)
		if target<0: target=rig.find_bone(skin.get_bind_name(k))
		index.append(target)
	var folder={donor=p.donor,chair=matrix(d.person.transform),size_m=d.size,face=d.face,
		dye=[dye.r,dye.g,dye.b],iris=vector(iris),cadence=vector(cadence),hub=vector(p.hub),poses=[]}
	mesh("seat%d"%p.donor,Driver.Trim.cabin(p))
	mesh("spokes%d"%p.donor,d.controls.mesh)
	var dt=1./48.
	var yaw=.0
	for tick in 192:
		var t=tick*dt
		var speed=4.2-3.93*smoothstep(2.93,3.86,t)
		var bend=smoothstep(.14,.78,t)*(1.-smoothstep(1.31,1.86,t))-.72*smoothstep(1.84,2.48,t)*(1.-smoothstep(2.59,3.14,t))
		yaw+=bend*dt*(.64 if id%2==0 else -.64)
		cfg.vel=Vector2(-sin(yaw),-cos(yaw))*speed
		car.rotation.y=yaw
		car.position+=Vector3(cfg.vel.x,.0,cfg.vel.y)*dt
		fleet.pose(car,cfg,self,dt,t+dt,4.)
		if tick%2: continue
		var bones=[]
		for j in index.size():
			bones.append_array(matrix(rig.get_bone_global_pose(index[j])*skin.get_bind_pose(j)))
		var q=d.head_frame
		var bulbs=car.lamps.signals
		var motion=d.instruments.get_instance_shader_parameter(&"motion")
		folder.poses.append({time=t,body=matrix(car.carriage.transform*car.body.transform),angle=d.angle,motion=[motion.x,motion.y],
			head=[q.x,q.y,q.z,q.w],wheel=matrix(d.controls.transform),
			eye=vector(d.eye_point()),left=vector(d.grips[0]),right=vector(d.grips[1]),bones=bones,
			signals=[bulbs.x,bulbs.y,bulbs.z,bulbs.w],travel=[car.position.x,car.position.z,yaw]})
	data[id]=folder
	print("Recorded ",id," driver ",d.face," ",index.size()," bones at ",folder.poses.size()," frames")
	car.free()

func save():
	DirAccess.make_dir_recursive_absolute(DIR)
	for id in [90,91,92,93]: record(id)
	var log_file=FileAccess.open(DIR+"seating.json",FileAccess.WRITE)
	log_file.store_string(JSON.stringify(data))
	log_file.close()
	quit()
