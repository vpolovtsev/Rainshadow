extends SceneTree
# [FICTIONAL] Identity allocation, pose space and the two orbital surfaces
# on the real Godot imports. The software study also checks the closed lids.
const Book=preload("res://code/book.gd")
const People=preload("res://code/people.gd")
var failures=0

func expect(ok,label):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",label)

func _initialize(): call_deferred("exercise")
func height(p): return sin(p.x*.433)*.041

func _atlas(name):
	var image=Image.new()
	var bytes=FileAccess.get_file_as_bytes("res://assets/units/people/"+name+".png")
	if image.load_png_from_buffer(bytes)!=OK or image.get_size()!=Vector2i(2560,2048): return false
	if image.get_format()!=Image.FORMAT_RGBA8: return false
	var seen={}
	for i in 20:
		var x=(i%5)*512
		var y=floori(i/5.)*512
		var tile=image.get_region(Rect2i(x,y,512,512))
		var fingerprint=HashingContext.new()
		fingerprint.start(HashingContext.HASH_SHA256)
		fingerprint.update(tile.get_data())
		seen[fingerprint.finish().hex_encode()]=true
		if name=="portraits" and absf(tile.get_pixel(185,155).a-.502)>.006: return false
	return seen.size()==20

func _identity():
	for first in range(-28,111):
		var slots={}
		for unit in 4:
			for j in 5:
				var tag=People.identity(first+unit,j)
				if tag<0 or tag>=20: return false
				slots[tag]=true
		if slots.size()!=20: return false
	return true

func _domes(a):
	var arrays=a.body.mesh.surface_get_arrays(0)
	var uv=arrays[Mesh.ARRAY_TEX_UV]
	var skin=arrays[Mesh.ARRAY_TEX_UV2]
	var inside=[0,0]
	var mid=[Vector3.ZERO,Vector3.ZERO]
	for i in uv.size():
		if skin[i].x<.04: continue
		var dx=uv[i]-skin[i]
		if dx.is_zero_approx(): continue
		if not dx.is_equal_approx(Vector2.RIGHT): return false
		var side=int(skin[i].x>.5)
		inside[side]+=1
		mid[side]+=arrays[Mesh.ARRAY_VERTEX][i]
	for i in 2:
		if inside[i]!=529: return false
		mid[i]/=inside[i]
	return absf((mid[0]+mid[1]).y*.5-a.EYE_LINE.y)<.0002 and absf(mid[0].distance_to(mid[1])-.06515)<.0003

func exercise():
	Book.configure()
	var people=People.new()
	expect(_identity(),"four consecutive complete sections use twenty unique faces including negative preview IDs")
	expect(_atlas("portraits") and _atlas("skin"),"two full color and relief sheets, twenty distinct tiles each, neutral cornea offsets")
	var bound=true
	var correct=true
	var motion=true
	var reset=true
	var poses=0
	var actors=0
	for faction in 4:
		for id in range(-1,3):
			var e={id=id,faction=faction,kind=0,design=10,count=5,spec={count=5},yaw=.32}
			var group=people.spawn(e)
			root.add_child(group)
			if id==0: correct=correct and _domes(group.members[0])
			for a in group.members:
				var m=a.body.material_override
				var identity=People.identity(id,a.carriage)
				bound=bound and m==people.cloth(faction,identity) and int(m.get_shader_parameter("portrait"))==identity
				bound=bound and m.get_shader_parameter("iris_dye")==People.IRIS[identity]
				actors+=1
			group.isolate(3)
			for i in 48:
				var t=float(i)*.1
				e.yaw+=.024
				group.rotation.y=e.yaw
				e.vel=Vector2(.0,-2.81)
				group.position=Vector3(faction*25.,.0,-2.81*t)
				people.pose(group,e,self,.1,t,1.)
				for a in group.members:
					var frame=a.rig.global_transform*a.rig.get_bone_global_pose(a.bones[4])*a.rest_head
					var pos=frame*a.EYE_LINE
					var rotation=a.body.get_instance_shader_parameter(&"head_frame")
					var good=rotation is Vector4
					if good:
						var lens=Basis(Quaternion(rotation.x,rotation.y,rotation.z,rotation.w))
						var up=(a.rig.global_basis*lens.y).normalized()
						good=up.dot(frame.basis.y.normalized())>.99998
					motion=motion and good and pos.is_finite() and a.eye_line().distance_to(pos)<.00005
					motion=motion and a.visible==(a.carriage==3)
					poses+=1
			group.isolate(-1)
			var lead=group.members[0]
			var heat=lead.effort
			lead.expression(.0,true)
			reset=reset and heat>.14 and is_equal_approx(heat,lead.effort)
			lead.gait=.0
			lead.expression(3.,true)
			reset=reset and lead.effort<heat and lead.effort>.0
			for a in group.members: reset=reset and a.visible and a.effort>.0
			group.free()
	expect(bound and actors==80 and people.fabrics.size()==80,"each cast member has its own cloth and skin material in every wardrobe")
	expect(correct,"two separately tagged corneas with 529 vertices each in all four imports")
	expect(motion and poses==3840,"%d poses keep eyelids and camera reference on the moving head, including the map reader"%poses)
	expect(reset,"isolated group keeps moving, freeze stops exertion and rest cools it")
	print("END failures=",failures)
	quit(1 if failures else 0)
