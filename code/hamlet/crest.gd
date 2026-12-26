extends RefCounted
# [FICTIONAL] Fit each bag separately. A short low course faces the
# observation step, a second staggered course closes the rear gaps.
const Trench=preload("res://code/terrain/trench.gd")
const Props=preload("res://code/fieldwork.gd")
var rows=[]
var center:Vector2
var yaw:float
var parts=[]


func place(parent,room):
	center=room.box.get_center()
	yaw=room.yaw
	var rng=RandomNumberGenerator.new()
	rng.seed=room.id*3917+307
	for j in 3:
		var count=9 if j==2 else 10
		for k in count:
			var x=(k-(count-1)*.5)*.659+rng.randf_range(-.025,.025)
			var distance=1.271+rng.randf_range(-.043,.043)
			if j==2: distance+=.054
			if j==0: distance=-distance
			var p=Vector2(x,Trench.bend(x)+distance)
			var point=center+p.rotated(-yaw)
			var tangent=Vector2(.6,Trench.bend(x+.30)-Trench.bend(x-.30))
			var direction=yaw-tangent.angle()+rng.randf_range(-.093,.093)
			if (k+j)%2==0: direction+=PI
			rows.append({point=point,yaw=direction,side=j,roll=rng.randf_range(-.12,.12),
				width=rng.randf_range(.946,1.02),lift=rng.randf_range(.838,.984),shade=rng.randf_range(.704,.884)})
	# Two shared scanned variants. One draw per mesh, including during work.
	for i in 2:
		var prop=Props.mesh("sack%d"%i)
		var batch=MultiMesh.new()
		batch.transform_format=MultiMesh.TRANSFORM_3D
		batch.use_custom_data=true
		batch.use_colors=true
		batch.mesh=prop
		batch.instance_count=ceili(float(rows.size()-i)*.5)
		var node=MultiMeshInstance3D.new()
		node.name="RearCourse" if i else "BankCourse"
		node.multimesh=batch
		node.visibility_range_end=146.
		node.visibility_range_end_margin=13.
		node.position=Vector3(center.x,.0,center.y)
		parent.add_child(node)
		node.set_instance_shader_parameter(&"sacking",2.)
		node.set_instance_shader_parameter(&"cloth_pivot",Props.seats[i])
		parts.append(node)
		for n in batch.instance_count:
			var k=n*2+i
			var row=rows[k]
			var t=row.shade
			batch.set_instance_color(n,Color(t,t*.971,t*.908))
			batch.set_instance_custom_data(n,Color(float(k)/rows.size(),row.side*.33,.0,1.))


func grade(terrain):
	var support=[]
	for k in rows.size():
		var row=rows[k]
		var p=row.point
		var across=Vector2.from_angle(-row.yaw)*.258
		var a=terrain.height(p-across)
		var b=terrain.height(p+across)
		var ground=terrain.height(p)
		var height=minf(ground,(a+b)*.5)+.051
		if row.side==2:
			var j=k-10
			a=support[j]
			b=support[j+1]
			height=(a+b)*.5+.172
		support.append(height)
		var slope=clampf(atan2(b-a,across.length()*2.),-.339,.339)
		var basis=Basis(Vector3.UP,row.yaw)*Basis(Vector3.BACK,slope)*Basis(Vector3.RIGHT,row.roll)
		var offset=Vector3(p.x-center.x,height,p.y-center.y)
		var pose=Transform3D(basis.scaled_local(Vector3(row.width,row.lift,.896)),offset)
		parts[k%2].multimesh.set_instance_transform(k>>1,pose)
		row.pose=parts[k%2].global_transform*pose
