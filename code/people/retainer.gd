extends RefCounted
# [FICTIONAL] Eight webbing spans join the two actual loops to the
# moving shoulder. The shader draws the same curved strip as in a walk.
const KEYS=[&"fold_a",&"fold_b",&"fold_c",&"fold_d",&"fold_e",&"fold_f",&"fold_g"]
const COUNT=9
var start:Vector3
var end:Vector3
var links=PackedVector3Array()
var before=PackedVector3Array()
var lengths=PackedFloat32Array()
var amount=.0
var reach=.0
var tension=.0
var slack=.0


func fit(model,prop:Transform3D,chest:Transform3D,scale:Vector3):
	start=model.mesh.get_meta(&"loop_a")*scale
	end=model.mesh.get_meta(&"loop_b")*scale
	var head=prop*start
	var tail=prop*end
	var top=chest*Vector3(.204,.319,-.092)
	var low=chest*Vector3(-.019,.114,-.279)
	links=PackedVector3Array([head,head.lerp(top,.54)+chest.basis*Vector3(.006,.025,-.019),
		top,chest*Vector3(.137,.342,-.137),chest*Vector3(.094,.256,-.24),
		chest*Vector3(.046,.186,-.266),low,
		low.lerp(tail,.52)+chest.basis*Vector3(-.009,-.012,-.014),tail])
	before=links.duplicate()
	for i in COUNT-1:
		var measure=links[i+1].distance_to(links[i])
		lengths.append(measure)
		reach+=measure
	reach+=.154
	return self


func mount(chest:Transform3D):
	return chest*Vector3(.164,.334,-.121)


func pull(body,chest:Transform3D):
	var tie=mount(chest)
	var item=body.frame()
	var a=item*start-tie
	var b=item*end-tie
	var remaining=a.length()+b.length()-reach-slack
	tension=clampf((remaining+.081)/.115,.0,1.)
	if remaining<=.0: return
	var direction=a.normalized()+b.normalized()
	var normal=direction.normalized()
	body.point-=normal*minf(.008 if body.on_ground and remaining<.054 else .069,remaining/maxf(.83,direction.length()))
	var r=(a+b)*.5+tie-body.point
	var outward=normal.dot(body.velocity_at(body.point+r))
	if outward>.0:
		body.impulse(r,-normal,minf(3.2,outward*.81))


func _span(k:int):
	var delta=links[k+1]-links[k]
	var length=delta.length()
	if length<.0001: return
	var change=delta*((length-lengths[k])/length)
	if k==0 or k==3: links[k+1]-=change
	elif k==2 or k==7: links[k]+=change
	else:
		links[k]+=change*.5
		links[k+1]-=change*.5


func advance(field,body,chest:Transform3D,height:Vector3,dt:float):
	var tr=body.frame()
	links[0]=tr*start
	links[8]=tr*end
	links[3]=mount(chest)
	# Allow the two ends to feed over the shoulder. The loop's
	# overall length remains fixed even if the muzzle swings away.
	var d1=links[3].distance_to(links[0])
	var d2=links[3].distance_to(links[8])
	var total=reach+slack
	var first=clampf((total-d1-d2)*.37+d1,.29,total-.26)
	for i in 8: lengths[i]=first/3. if i<3 else (total-first)/5.
	for i in [1,2,4,5,6,7]:
		var x=links[i]
		links[i]+=(x-before[i]).limit_length(.114)*.923+Vector3.DOWN*(12.27*dt*dt)
		before[i]=x
	for k in 5:
		for j in 8: _span(7-j if k%2 else j)
		for j in [1,2,4,5,6,7]:
			var offset=links[j]-height
			var radius=.189 if j!=2 else .166
			if offset.length_squared()<radius*radius:
				links[j]=height+offset.normalized()*radius
	for k in [1,2,4,5,6,7]:
		var x=links[k]
		x.y=maxf(x.y,field.height(Vector2(x.x,x.z))+.009)
		links[k]=x
	amount=minf(1.,amount+dt*9.1)


func render(model,transform:Transform3D):
	var inverse=transform.affine_inverse()
	var w=smoothstep(.0,1.,amount)
	for j in 7:
		var p=inverse*links[j+1]
		model.set_instance_shader_parameter(KEYS[j],Vector4(p.x,p.y,p.z,w))
