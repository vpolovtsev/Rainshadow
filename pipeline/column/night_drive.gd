extends SceneTree
# [FICTIONAL] Chassis, lights and mounts for an offline wet-road study.
# Start with the imported game geometry. No graphics readback required.
const Fleet=preload("res://code/column.gd")
const FOLDER="res://.work/light49/"

func _initialize():
	DirAccess.make_dir_recursive_absolute(FOLDER)
	_optics()
	var fleet=Fleet.new()
	var summary={}
	for id in [90,91,92,93,130,131,132,133,140,141,142,143,150,151,152,153]:
		var donor=Fleet.DONORS[id/10][id%10] if Fleet.DONORS.has(id/10) else id
		var profile=fleet._profile(id)
		var rig=profile.lights
		var lamps=[]
		for mark in rig.marks:
			var p=mark[0]
			lamps.append([p.x,p.y,p.z,mark[1],mark[2],mark[3].x,mark[3].y])
		var front=[]
		var back=[]
		for v in rig.front: front.append([v.x,v.y,v.z])
		for v in rig.rear: back.append([v.x,v.y,v.z])
		var ride=Fleet.Ride.new()
		ride.fit(profile,id)
		var wheels=[]
		for hub in ride.hubs: wheels.append([hub.x,hub.y,hub.z,hub.w])
		summary[id]={donor=donor,style=rig.style,marks=lamps,front=front,rear=back,wheels=wheels,width=ride.tyre_width}
		if id in [90,92,93,150]: summary[id].take=_take(ride,id)
		ride.free()
		_save("lens%d"%rig.style,rig.mesh.surface_get_arrays(0),true)
		var base=profile.shell
		for j in base.get_surface_count():
			_save("body%d_%s"%[id,base.surface_get_material(j).resource_name],base.surface_get_arrays(j))
		if profile.wipers: _save("body%d_springs"%id,profile.wipers.surface_get_arrays(0))
		print("Cab ",id," uses ",rig.style," with ",rig.lamps," lights")
	_save("tyre",fleet._mesh("tyre").surface_get_arrays(0))
	var data=FileAccess.open(FOLDER+"mounts.json",FileAccess.WRITE)
	data.store_string(JSON.stringify(summary))
	data.close()
	quit()

func _save(stem:String,a:Array,labels=false):
	var f=FileAccess.open(FOLDER+stem+".bin",FileAccess.WRITE)
	f.store_32(a[Mesh.ARRAY_VERTEX].size())
	f.store_32(a[Mesh.ARRAY_INDEX].size())
	for k in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_COLOR]:
		if a[k]==null and k==Mesh.ARRAY_TEX_UV:
			var uv=PackedVector2Array()
			uv.resize(a[Mesh.ARRAY_VERTEX].size())
			f.store_buffer(uv.to_byte_array())
		else: f.store_buffer(a[k].to_byte_array())
	if labels: f.store_buffer(a[Mesh.ARRAY_TEX_UV2].to_byte_array())
	f.store_buffer(a[Mesh.ARRAY_INDEX].to_byte_array())
	f.close()

# Same road layers and stamped projector profile. Decode only the two
# needed sheets into a compact array the software renderer can upload.
func _optics():
	var color=FileAccess.open(FOLDER+"photos.rgba",FileAccess.WRITE)
	var detail=FileAccess.open(FOLDER+"detail.rgba",FileAccess.WRITE)
	var scans=FileAccess.open("res://assets/terrain/surfaces.bin",FileAccess.READ)
	var stride=scans.get_length()/42
	for index in [7,15]:
		for slot in 2:
			scans.seek((2*index+slot)*stride)
			var page=Image.create_from_data(1024,1024,false,Image.FORMAT_BPTC_RGBA,scans.get_buffer(1048576))
			assert(page.decompress()==OK)
			page.convert(Image.FORMAT_RGBA8)
			var output=detail if slot else color
			output.store_buffer(page.get_data())
	detail.close()
	color.close()
	var wear=FileAccess.open("res://assets/terrain/weathering.bin",FileAccess.READ)
	var film=Image.create_from_data(2048,2048,false,Image.FORMAT_BPTC_RGBA,wear.get_buffer(4194304))
	assert(film.decompress()==OK)
	film.convert(Image.FORMAT_RGBA8)
	var blend=FileAccess.open(FOLDER+"weathering.rgba",FileAccess.WRITE)
	blend.store_buffer(film.get_data())
	blend.close()
	var profile=preload("res://code/column/road_light.gd").projector()
	profile.clear_mipmaps()
	profile.convert(Image.FORMAT_RGBA8)
	var pattern=FileAccess.open(FOLDER+"beam.rgba",FileAccess.WRITE)
	pattern.store_buffer(profile.get_data())
	pattern.close()

func _matrix(t:Transform3D):
	var result=[]
	for p in [t.basis.x,t.basis.y,t.basis.z,t.origin]:
		result.append_array([p.x,p.y,p.z,.0])
	result[15]=1.
	return result

func height(_p): return .0

# A controlled curve and a stop on flat pavement. Store the game body's
# suspension and every hub pose. Only the studio camera is set elsewhere.
func _take(ride,subject:int):
	var take=[]
	var speed=4.2
	var yaw=.0
	var dt=1./48.
	ride.place({vel=Vector2(0.,-speed)},self,.0,8.)
	for tick in 192:
		var t=tick*dt
		var braking=smoothstep(1.26,2.33,t)
		speed=lerpf(4.2,.0,braking)
		if subject==92: speed=4.25
		if subject==150: speed-=1.13*smoothstep(3.25,3.9,t)
		var yaw_rate=smoothstep(.04,.54,t)*(1.-smoothstep(1.17,1.53,t))*.279
		if subject==90: yaw_rate*= -1.
		if subject==92: yaw_rate*=.32
		yaw+=yaw_rate*dt
		var speed2=Vector2(-sin(yaw),-cos(yaw))*speed
		ride.rotation.y=yaw
		ride.position+=Vector3(speed2.x,.0,speed2.y)*dt
		ride.place({vel=speed2},self,dt,5.)
		if tick%2: continue
		var lamps=ride.lamps
		var current=lamps.signals
		var pose=ride.carriage.transform*ride.body.transform
		var wheels=[]
		for v in ride.hubs:
			wheels.append(_matrix(ride.carriage.transform*ride._hub_transform(v)))
		take.append({time=t,travel=[ride.position.x,ride.position.z,yaw],speed=speed,body=_matrix(pose),
			signals=[current.x,current.y,current.z,current.w],wheels=wheels})
	return take
