extends SceneTree
# [FICTIONAL] Inspect the two captured performances against actual window
# and glove meshes, then leave and return to the seat with the clock frozen.
const Stage=preload("res://code/flight.gd")
const Hands=preload("res://tests/drivers.gd")
var failures=0
var driven=0
var cache={}
var stage=Stage.new()

func expect(good,label):
	if not good: failures+=1
	print("PASS " if good else "FAIL ",label)

func _initialize(): exercise.call_deferred()

func _touch(pilot,i):
	var hand=pilot.bone(&"LHand" if i==0 else &"RHand")
	var place=pilot.control[i].transform.affine_inverse()*hand
	var best=INF
	var count=0
	for v in Hands.palm_surface(pilot,i,cache):
		var q=place*v
		var dy=maxf(.0,absf(q.y)-.053)
		var dist=Vector3(q.x,dy,q.z).length()-.020
		best=minf(best,dist)
		if absf(dist)<.006: count+=1
	return Vector2(best,count)

func _glass(a):
	var data=PackedVector3Array()
	for part in a.body.get_child(0).find_children("*","MeshInstance3D",true,false):
		for i in part.mesh.get_surface_count():
			var mat=part.mesh.surface_get_material(i)
			if not mat.resource_name.ends_with("_glass"): continue
			var arrays=part.mesh.surface_get_arrays(i)
			var v=arrays[Mesh.ARRAY_VERTEX]
			for j in arrays[Mesh.ARRAY_INDEX]:
				data.append(v[j])
	return data

func _triangle(p:Vector3,a:Vector3,b:Vector3,c:Vector3):
	var n=(b-a).cross(c-a).normalized()
	var q=p-n*(p-a).dot(n)
	if (b-a).cross(q-a).dot(n)>=0. and (c-b).cross(q-b).dot(n)>=0. and (a-c).cross(q-c).dot(n)>=0. and n.length_squared()>.991:
		return q
	var v=Geometry3D.get_closest_point_to_segment(p,a,b)
	var w=Geometry3D.get_closest_point_to_segment(p,b,c)
	var u=Geometry3D.get_closest_point_to_segment(p,c,a)
	if w.distance_squared_to(p)<v.distance_squared_to(p): v=w
	return u if u.distance_squared_to(p)<v.distance_squared_to(p) else v

func _clearance(pilot,glass):
	# A swept ball around the helmet crown including modest lateral tilt.
	var p=pilot.bone(&"Head")*Vector3(.002,.122,-.027)
	var gap=INF
	for i in range(0,glass.size(),3):
		var a=glass[i]
		if absf(a.z-p.z)>1.5: continue
		var x=_triangle(p,a,glass[i+1],glass[i+2])
		gap=minf(gap,x.distance_to(p))
	return gap-.121*pilot.size

func _fly(style):
	var e={kind=8,id=210+17*style,faction=style,vel=Vector2.ZERO}
	var craft=stage.spawn(e)
	root.add_child(craft)
	var glass=_glass(craft)
	stage.pose(craft,e,null,.0,.0,132.)
	expect(craft.pilots.is_empty() and glass.size()>=72,"Distant airframe %d"%style)
	stage.pose(craft,e,null,.0,.0,21.)
	await process_frame
	expect(craft.pilots.size()==2,"Board at rest %d"%style)
	if craft.pilots.size()!=2:
		craft.free()
		return
	var gap=Vector2(INF,INF)
	var eye=Vector2(INF,INF)
	var top=Vector2(-INF,-INF)
	var near=.0
	var peak=.0
	var varied=.0
	var smallest=1000000
	var drift=.0
	for step in 1211:
		var t=(step+1)/60.
		var old:Vector3=craft.pilots[0].eye_point()
		craft.rotation.y=.71*sin(t*1.633)
		e.vel=Vector2(12.*sin(t),16.*cos(1.433*t))
		stage.pose(craft,e,null,1./60.,t,27.)
		drift=maxf(drift,old.distance_to(craft.pilots[0].eye_point()))
		for j in 2:
			var d=craft.pilots[j]
			driven+=1
			eye[j]=minf(eye[j],d.gaze_yaw)
			top[j]=maxf(top[j],d.gaze_yaw)
			peak=maxf(peak,maxf(d.misses.x,d.misses.y))
			varied=maxf(varied,absf(craft.pilots[0].gaze_yaw-craft.pilots[1].gaze_yaw))
			if step%7==0: gap[j]=minf(gap[j],_clearance(d,glass))
			if step in [0,447,1023]:
				for i in 2:
					var touch=_touch(d,i)
					near=maxf(near,absf(touch.x))
					smallest=mini(smallest,int(touch.y))
					if not step: print(style,"/",j,"/",i," grip ",touch)
	print("Pose ",style," glass ",gap," reach ",peak," delta ",drift," sight ",top-eye," glove ",near," ",smallest)
	expect(minf(gap.x,gap.y)>.002,"Helmet interior clearance %d"%style)
	expect(peak<.001 and near<.005 and smallest>=20,"Both hands stay on controls %d"%style)
	expect(drift<.034 and varied>.26 and minf(top.x-eye.x,top.y-eye.y)>.62,"Continuous separate takes %d"%style)
	var pose=craft.pilots[0].bone(&"Head")
	stage.pose(craft,e,null,.0,1211./60.,82.)
	expect(craft.pilots.is_empty(),"Release both seats at distance %d"%style)
	stage.pose(craft,e,null,.0,1211./60.,30.)
	expect(craft.pilots[0].bone(&"Head").is_equal_approx(pose),"Reenter during freeze %d"%style)
	craft.retired=true
	craft.vacate()
	stage.pose(craft,e,null,.1,22.,17.)
	expect(craft.pilots.is_empty(),"No boarding a wreck %d"%style)
	craft.free()

func exercise():
	for i in 4: await _fly(i)
	Stage.Hangar.close()
	await process_frame
	print("END failures=",failures," poses=",driven)
	quit(1 if failures else 0)
