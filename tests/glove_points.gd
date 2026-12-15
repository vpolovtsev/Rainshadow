extends RefCounted
# [FICTIONAL] Inspect the actual weighted glove vertices in a prop's frame.
static func gloves(actor,stalls:Dictionary={},both:Array=[]):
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
		var pattern=a[Mesh.ARRAY_CUSTOM0]
		# Blend shape deltas are applied before skinning. Read the actual
		# imported pose instead of measuring the neutral carrier's grip.
		for shape in node.get_blend_shape_count():
			var amount=node.get_blend_shape_value(shape)
			if amount<=0.: continue
			var arrays=node.mesh.surface_get_blend_shape_arrays(surface)
			var target=arrays[shape][Mesh.ARRAY_VERTEX]
			var absolute=node.mesh.blend_shape_mode==Mesh.BLEND_SHAPE_MODE_NORMALIZED
			for i in vertices.size():
				vertices[i]+=amount*(target[i]-(vertices[i] if absolute else Vector3.ZERO))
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
				if pattern and pattern[i*4+3]>4.:
					var width=pattern[i*4]
					var depth=pattern[i*4+1]
					if depth>.131 or width>.065:
						var digit=4 if width>.065 else (3 if width>.018 else (2 if width>-.016 else (1 if width>-.055 else 0)))
						if side==1: stalls[hands[side].size()]=digit
						if not both.is_empty(): both[side][hands[side].size()]=digit
				hands[side].append(influence)
	return hands


