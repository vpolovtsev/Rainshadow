extends RefCounted
# [FICTIONAL] Inspect the actual weighted glove vertices in a prop's frame.
static func gloves(actor):
	var node=actor.rig.find_child("Walker",true,false)
	var skin=node.skin
	var lookup=[]
	for j in skin.get_bind_count():
		var key=skin.get_bind_bone(j)
		if key<0: key=actor.rig.find_bone(skin.get_bind_name(j))
		lookup.append(key)
	var hands=[[],[]]
	for surface in node.mesh.get_surface_count():
		var a=node.mesh.surface_get_arrays(surface)
		var vertices=a[Mesh.ARRAY_VERTEX]
		var joints=a[Mesh.ARRAY_BONES]
		var weights=a[Mesh.ARRAY_WEIGHTS]
		var step=int(joints.size()/float(vertices.size()))
		for i in vertices.size():
			for j in step:
				var k=i*step+j
				if weights[k]<.77: continue
				var side=[actor.bones[8],actor.bones[11]].find(lookup[joints[k]])
				if side<0: continue
				var influence=[]
				for n in range(i*step,(i+1)*step):
					if weights[n]<=0.: continue
					influence.append([lookup[joints[n]],skin.get_bind_pose(joints[n])*vertices[i],weights[n]])
				hands[side].append(influence)
	return hands


