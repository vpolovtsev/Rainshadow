extends RefCounted
# [FICTIONAL] Measure the roof of the actual display mesh under each
# bearing. Separate the live load and the remaining deck. The lowest
# angle is a limit for two cosmetic joints, independent of match rules.
const COUNT=180
const Mount=preload("res://code/column/traverse.gd")

func measure(source:ArrayMesh,key:int):
	var fixed=PackedVector3Array()
	var gear=PackedVector3Array()
	var plan=Mount.POINTS[key]
	var hinge=Vector3(.0,plan[1].x,plan[1].y)
	var length=hinge.distance_to(plan[2])
	for i in source.get_surface_count():
		var slot=source.surface_get_material(i).resource_name
		if Mount.Design.section(slot)!=Mount.HULL: continue
		var dest=gear if slot.begins_with("textile") or slot.begins_with("trim") else fixed
		var arrays=source.surface_get_arrays(i)
		var v=arrays[Mesh.ARRAY_VERTEX]
		var f=arrays[Mesh.ARRAY_INDEX]
		for j in range(0,f.size(),3):
			var a=v[f[j]]
			var b=v[f[j+1]]
			var c=v[f[j+2]]
			if maxf(maxf(a.y,b.y),c.y)<hinge.y-.603: continue
			dest.append(a)
			dest.append(b)
			dest.append(c)
	var hull=TriangleMesh.new()
	var extras=TriangleMesh.new()
	var built=hull.create_from_faces(fixed) and (gear.is_empty() or extras.create_from_faces(gear))
	assert(built)
	var casters=[hull] if gear.is_empty() else [hull,extras]
	var roof=PackedVector2Array()
	var high=Vector2(-1.,-1.)
	var low=-.391
	for i in COUNT:
		var yaw=Basis(Vector3.UP,TAU*i/COUNT)
		var at=Vector3(.0,.0,plan[0])+yaw*Vector3(.0,hinge.y,hinge.z-plan[0])
		var bound=Vector2(low,low)
		for j in 35:
			var r=lerpf(.327,length+.008,float(j)/34.)
			for shift in [-.043,.0,.043]:
				var head=at+yaw*Vector3(shift,.543,-r)
				var foot=head-Vector3.UP*1.154
				for t in casters.size():
					var hit=casters[t].intersect_segment(head,foot)
					if hit.is_empty(): continue
					bound[t]=maxf(bound[t],atan2(hit.position.y+.067-hinge.y,r))
		bound.y=maxf(bound.x,bound.y)
		roof.append(bound)
		high=high.max(bound)
	# Blend within a padded envelope. On narrow rails a bilinear lookup
	# between unpadded samples could otherwise skim straight through.
	var guard=PackedVector2Array()
	for i in COUNT:
		guard.append(roof[i].max(roof[(i+1)%COUNT]).max(roof[(i+COUNT-1)%COUNT]))
	print("Clearance ",key," peak bare/loaded ",high)
	return guard
