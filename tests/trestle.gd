extends RefCounted
# [FICTIONAL] Measure the swept hand at the two stations, including the
# transitions between the load pose and relaxed walking pose. The carrier's
# own mesh provides the bind points and the actual shape weight at each step.
const Glove=preload("res://tests/glove_points.gd")
var neutral
var closed
var previous=[]
var bench_depth=.0
var load_depth=.0
var travel=.0
var count=0
var turn=0
var shape_ok=true
var worst=[]

func setup(a):
	var key=a.body.find_blend_shape_by_name(&"TimberGrip")
	shape_ok=shape_ok and key>=0 and key==a.gear.job.shape and a.body.get_blend_shape_value(key)==.0
	neutral=Glove.gloves(a)
	a.body.set_blend_shape_value(key,1.)
	closed=Glove.gloves(a)
	a.body.set_blend_shape_value(key,.0)
	previous=[]

func sample(a,work,j:int,model:Transform3D):
	# Test the rack through the turn at the end of the performance, too.
	var stock=j<90 or j>=407
	var near=stock or (j>=238 and j<=385)
	var rack=work.stock if stock else work.fitted
	var rig=a.rig
	var weight=a.body.get_blend_shape_value(a.gear.job.shape)
	shape_ok=shape_ok and is_equal_approx(weight,a.gear.job.fold) and a.gait_mix==.0 and a.speed<2.07
	var to_rack=rack.global_transform.affine_inverse()*rig.global_transform
	var to_plank=model.affine_inverse()*rig.global_transform if a.gear.handling else to_rack
	var present=a.gear.handling or rack.visible
	var deck_y=.052+.0325+.029+(.0605 if stock else .0)
	var points=[]
	var bases={}
	for side in 2:
		var wrist=rig.get_bone_global_pose(a.bones[8+side*3])
		var centre=a.rig.global_transform*(wrist*Vector3(.09 if side==1 else -.09,-.046,-.048))
		points.append(centre)
		if previous:
			var step=previous[side].distance_to(centre)
			if step>travel:
				travel=step
				turn=j
		if not near: continue
		count+=1
		for k in neutral[side].size():
			var p=Vector3.ZERO
			var rest=neutral[side][k]
			var held=closed[side][k]
			for n in rest.size():
				var b=rest[n]
				if not b[0] in bases: bases[b[0]]=rig.get_bone_global_pose(b[0])
				p+=(bases[b[0]]*b[1].lerp(held[n][1],weight))*b[2]
			if present:
				var q=(to_plank*p).abs()-Vector3(.638,.0325,.061)
				load_depth=maxf(load_depth,-maxf(q.x,maxf(q.y,q.z)))
			var at=to_rack*p
			var deck=(at+Vector3(0.,deck_y,-.114)).abs()-Vector3(.7095,.029,.227)
			var depth=-maxf(deck.x,maxf(deck.y,deck.z))
			if stock:
				var lower=(at+Vector3(.0,.115,.0)).abs()-Vector3(.638,.0305,.0555)
				depth=maxf(depth,-maxf(lower.x,maxf(lower.y,lower.z)))
			var stop=(at+Vector3(.0,.0585,.0)).abs()
			stop.x=absf(stop.x-.457)
			stop-=Vector3(.038,.026,.064)
			depth=maxf(depth,-maxf(stop.x,maxf(stop.y,stop.z)))
			if depth>bench_depth:
				bench_depth=depth
				worst=[j,side,at,a.build]
	previous=points
