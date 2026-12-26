extends SceneTree
# [FICTIONAL] Assemble indexed variations and their moving islands. Every
# level uses the same UVs, material indices, break groups and wind weights.
const WORK="res://.work/cover98/"
const OUT="res://assets/field/"

func _initialize():
	DirAccess.make_dir_recursive_absolute(OUT)
	var total=0
	for zone in 5:
		for kind in 3:
			for variant in 5:
				var key="z%dk%dv%d"%[zone,kind,variant]
				total+=read_piece(key)
	var sheet=Image.load_from_file(WORK+"plates/crowns.png")
	assert(sheet.get_size()==Vector2i(2048,2048))
	sheet.generate_mipmaps()
	var error=sheet.compress(Image.COMPRESS_BPTC)
	assert(error==OK and sheet.get_format()==Image.FORMAT_BPTC_RGBA)
	var texture=ImageTexture.create_from_image(sheet)
	var result=ResourceSaver.save(texture,OUT+"crowns.res",ResourceSaver.FLAG_COMPRESS)
	assert(result==OK)
	print("PASS 75 meshes, ",total," triangles, 25 crowns")
	quit()


func read_piece(key:String):
	var f=FileAccess.open(WORK+"mesh/"+key+".bin",FileAccess.READ)
	assert(f!=null)
	var n=f.get_32()
	var count=f.get_32()
	var levels=f.get_32()
	var parts=f.get_32()
	var a=[]
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX]=f.get_buffer(n*12).to_vector3_array()
	a[Mesh.ARRAY_NORMAL]=f.get_buffer(n*12).to_vector3_array()
	a[Mesh.ARRAY_TANGENT]=f.get_buffer(n*16).to_float32_array()
	a[Mesh.ARRAY_TEX_UV]=f.get_buffer(n*8).to_vector2_array()
	a[Mesh.ARRAY_TEX_UV2]=f.get_buffer(n*8).to_vector2_array()
	a[Mesh.ARRAY_COLOR]=f.get_buffer(n*16).to_color_array()
	a[Mesh.ARRAY_INDEX]=f.get_buffer(count*4).to_int32_array()
	var lod={}
	for l in levels:
		var scale=f.get_float()
		var amount=f.get_32()
		assert(amount<count and amount>0 and scale>.0)
		lod[scale]=f.get_buffer(amount*4).to_int32_array()
	var bounds=[]
	for i in parts:
		var points=f.get_buffer(24).to_vector3_array()
		bounds.append(AABB(points[0],points[1]))
	assert(f.get_position()==f.get_length())
	f.close()
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,[],lod)
	mesh.set_meta("members",bounds)
	if "k2" in key:
		mesh.set_meta("feet",_contact_points(a,bounds))
	if not "k1" in key:
		var points=PackedVector3Array()
		var faces=PackedInt32Array()
		var used={}
		var last=a[Mesh.ARRAY_INDEX] if lod.is_empty() else lod.values()[-1]
		for index in last:
			if a[Mesh.ARRAY_TEX_UV2][index].y>1.5: continue
			if not used.has(index):
				used[index]=points.size()
				points.append(a[Mesh.ARRAY_VERTEX][index])
			faces.append(used[index])
		assert(faces.size()%3==0)
		mesh.set_meta("ray_surfaces",[[points,faces]])
	var path=OUT+key+".res"
	var result=ResourceSaver.save(mesh,path,ResourceSaver.FLAG_COMPRESS)
	assert(result==OK)
	return count/3


func _contact_points(a,bounds):
	var buckets=[]
	var contacts=[]
	for member in bounds.size(): buckets.append(PackedVector3Array())
	var positions=a[Mesh.ARRAY_VERTEX]
	var groups=a[Mesh.ARRAY_COLOR]
	for j in positions.size():
		var k=roundi(groups[j].r*32.)-1
		if k<0: continue
		buckets[k].append(positions[j]-bounds[k].get_center())
	for k in bounds.size():
		var probes=PackedVector3Array()
		var span=bounds[k].size.max(Vector3.ONE*.001)
		var long_axis=span.max_axis_index()
		var material=buckets[k]
		for x in [-1.,1.]:
			for y in [-1.,1.]:
				for z in [-1.,1.]:
					var axis=Vector3(x,y,z)
					var direction=axis/span
					var hit=Vector3.ZERO
					var score=-INF
					for v in material:
						var value=v.dot(direction)
						if value>score:
							score=value
							hit=v
					probes.append(hit)
		# A long member can bridge a convex lip between both end faces.
		var bit=1<<(2-long_axis)
		if span[long_axis]>.719:
			for j in 8:
				if j&bit: continue
				probes.append((probes[j]+probes[j|bit])*.5)
		contacts.append(probes)
	return contacts
