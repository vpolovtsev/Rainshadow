extends SceneTree
# [FICTIONAL] Test only the envelopes, slots and light used to show
# the game smoke. Observability comes from the existing command rules.
const Pack=preload("res://code/atmos/screen_pack.gd")
const Field=preload("res://code/atmos/screen_volume.gd")
var failures=0
var camera=Camera3D.new()


func expect(ok,description):
	if not ok:
		failures+=1
		print("FAIL ",description)


func _initialize():
	_probe.call_deferred()


func _add(pack,index:int,n:int,center:Vector3):
	for j in n:
		var prop={item={key=index*4+j}}
		var source=center+Vector3([.0,4.,-4.][j],.2*j,.0)
		pack.collect(prop,source,Vector4(3.137,1.798,4.63,.91-j*.1),
			Vector4(.34,.912,.57,25.),Vector3(.181,.047,.13))


func _probe():
	root.add_child(camera)
	camera.position=Vector3(.0,2.,15.)
	var pack=Pack.new()
	pack.device={ready=true}
	var sun=DirectionalLight3D.new()
	root.add_child(sun)
	sun.position=Vector3(1.,2.,-1.)
	var light={node=sun,power=2.,at=4.}
	var scene={glows=[light],now=4.01}
	_add(pack,10,3,Vector3.ZERO)
	_add(pack,11,1,Vector3(5.,.0,-18.))
	_add(pack,13,2,Vector3(91.,.0,.0))
	_add(pack,14,1,Vector3(.0,.0,67.))
	expect(pack.pending.size()==4 and pack.pending[10].items.size()==3,"An entire launch shares one transport field")
	pack._select(camera)
	expect(pack.groups.size()==2 and pack.groups[0].key==10,"Pick by projected area and reject off-axis and rear sources")
	var group=pack.groups[0]
	var center=group.bounds.get_center()
	var ok=true
	for entry in group.items:
		for dx in [-1.,1.]:
			for dz in [-1.,1.]:
				for h in [-.3,1.81]:
					var y=h+entry.grade.x*dx+entry.grade.y*dz
					ok=ok and group.bounds.has_point(entry.center+Vector3(dx,y,dz)*entry.bank.z)
	expect(ok,"Slope and full growing width fit the box")
	pack.records.resize(Field.STRIDE*2)
	pack.records.fill(.0)
	for j in 2: pack._pack(j,pack.groups[j],scene)
	var frame=pack.records
	for j in 3:
		var n=8+16*j
		var p=Vector3(frame[n],frame[n+1],frame[n+2])+center
		expect(p.is_equal_approx(group.items[j].center) and is_equal_approx(frame[n+11],.912/4.63)
			and is_equal_approx(frame[n+12],.57),"Local offset, source and feed for %d"%j)
	expect(is_equal_approx(frame[3],3.) and frame[59]>.0 and frame[Field.STRIDE+27]==.0,
		"Near flash and empty slot")
	var lamp=Field.new()
	expect(lamp.changed(pack.records,Vector3.UP) and not lamp.changed(pack.records,Vector3.UP),
		"Cache an equal frame without a compute update")
	var in_view={item={age=1.,seen=true,center=Vector2.ZERO,radius=3.,key=40}}
	var hidden={item={age=1.,seen=false,center=Vector2.ZERO,radius=3.,key=44}}
	var cold={item={age=-.1,seen=true,center=Vector2.ZERO,radius=3.,key=52}}
	pack.disturb({1:in_view,2:hidden,3:cold},Vector3(1.,.5,.0),9.,2.4,Vector3.LEFT,4.)
	expect(pack.impulses.size()==1 and pack.impulses[0].touched.keys()==[10],
		"Only a visible, already released screen catches a blast")
	var fixed=frame.duplicate()
	scene.now+=.28
	pack._pack(0,group,scene)
	expect(pack.records[63]==9. and pack.records[64]>.27 and pack.records[66]==-1.,
		"The shock survives its original flash")
	expect(lamp.changed(pack.records,Vector3.UP) and lamp.changed(pack.records,Vector3.RIGHT),
		"Repacking the same array and changing the sun each refresh the field")
	expect(pack.records[59]==.0 and fixed[59]>.0,"Flash fades without moving the source")
	scene.now+=2.43
	pack.records.fill(.0)
	pack._pack(0,group,scene)
	expect(pack.records[63]==.0,"The pulse has a separate end time")
	for i in 35: pack.disturb({1:in_view},Vector3.ZERO,7.,2.,Vector3.ZERO,float(i))
	expect(pack.impulses.size()==16 and pack.impulses.back().born==34.,"A burst remains bounded")
	_add(pack,19,1,Vector3(-1.,.0,-19.))
	_add(pack,20,1,Vector3(-1.,.0,-10.))
	_add(pack,21,3,Vector3(1.,.0,-7.))
	for j in 14: _add(pack,31+j,1,Vector3(.0,.0,-9.-j))
	pack._reset()
	pack._select(camera)
	expect(pack.groups.size()==Field.CAP and pack.groups[0].key==10,"Nearby screen gets priority under saturation")
	var tiles=[]
	for i in Field.CAP:
		var slot=Field.brick(i)
		var size=Vector3(Field.GRID)*slot.w
		var first=Vector3(slot.x,slot.y,slot.z)*Vector3(Field.GRID)
		var box=AABB(first,size)
		expect(Vector3i(size)%Vector3i(8,4,4)==Vector3i.ZERO and size==Vector3(Vector3i(size)),
			"Whole workgroups in tile %d"%i)
		expect(box.end.z<=Field.GRID.z*Field.SLABS and box.end.x<=Field.GRID.x and box.end.y<=Field.GRID.y,
			"Tile stays in bounds")
		for taken in tiles: expect(not box.intersects(taken),"Exclusive voxels for each group")
		tiles.append(box)
	expect(tiles.back().end==Vector3(Field.GRID)*Vector3(1.,1.,Field.SLABS),"Use the final corner")
	var stream=preload("res://code/atmos/streamers.gd").new()
	for i in 32:
		for j in 43: stream.visible.append({depth=80.-i+.2*j,id=i*64+j})
	stream._budget()
	var selected={}
	for c in stream.visible: selected[c.id/64]=selected.get(c.id/64,0)+1
	expect(selected.size()==18 and not selected.has(0) and selected.has(31) and
		stream.visible.size()==stream.LIMIT and selected.values().min()==43,"Keep every segment from the nearest paths")
	pack.clear()
	expect(not pack.retained,"A field change forgets the camera ranking")
	pack.enabled=false
	_add(pack,26,3,Vector3.ZERO)
	expect(not pack.groups and not pack.pending and pack.records.is_empty(),"Fast and field change release the list")
	pack.enabled=true
	pack.device.ready=false
	_add(pack,26,3,Vector3.ZERO)
	expect(not pack.pending,"Unsupported devices keep the other draw path")
	camera.free()
	sun.free()
	print("END failures=",failures)
	quit(1 if failures else 0)
