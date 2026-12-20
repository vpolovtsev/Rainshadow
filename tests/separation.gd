extends SceneTree
# [FICTIONAL] Compare the moving metal against the actual model and the
# visible grade, including a later excavation and a change of frame rate.
const Fleet=preload("res://code/column.gd")
const Mount=preload("res://code/column/traverse.gd")
const Book=preload("res://code/book.gd")
const Rays=preload("res://code/rays/scene.gd")
var failures=0
var fleet=Fleet.new()
var rays=Rays.new()
var centre=Vector2(3.67,-3.48)
var cut=false
var drops=[]
var samples=0
var peak=0.
var took=0
var highest=.0
var variation={}
var checks=0
var worst=.0
var variants=0

func _initialize(): call_deferred("exercise")

func _drop(at,slide,size,soft,offset):
	drops.append([at,slide,size,soft,offset])

func height(at:Vector2):
	samples+=1
	var p=at-centre
	var floor_y=2.31+.095*p.x-.061*p.y+.054*sin(p.x*1.7+.37*p.y)
	if cut: floor_y-=.483*smoothstep(1.62,3.87,p.length())
	return floor_y

func check(ok,label):
	checks+=1
	if not ok:
		failures+=1
		print("FAIL ",label)

func _fit(loss):
	var shell=loss.rig.parts[0].mesh.generate_triangle_mesh()
	var socket=loss.well.mesh.generate_triangle_mesh()
	var cap=loss.crown.mesh.generate_triangle_mesh()
	var sealed=true
	for i in 16:
		var a=i*TAU/16.
		var d=Vector3(cos(a),.0,sin(a))
		for r in [.17,.43,.67]:
			var start=d*r+Vector3.UP*.123
			var end=start-Vector3.UP*.771
			if shell.intersect_segment(start+loss.anchor,end+loss.anchor): return false
			if not socket.intersect_segment(start,end-.37*Vector3.UP): sealed=false
			if not cap.intersect_segment(start,end): return false
		var rim=d*.905
		if not socket.intersect_segment(rim+.14*Vector3.UP,rim-.237*Vector3.UP): return false
	return sealed

func _rays(unit,visible):
	rays.instances.clear()
	rays.additions.clear()
	rays._rigid(unit)
	var loss=unit.separation
	var found=0
	for part in rays._mobile[unit.get_instance_id()]:
		if part.node not in [loss.well,loss.crown,loss.lining]: continue
		for row in rays.instances:
			if row.key==part.key and row.pose==part.node.global_transform: found+=1
	return found==(3 if visible else 0)

func _motion(key:int,unit):
	var loss=unit.separation
	var rig=unit.mount
	var tag="%d "%key
	var rest=rig.upper.global_transform
	var tube=rig.tube.transform
	var seed=loss.seed_value
	for choice in [0,1,2]:
		loss.mode=choice
		unit.replay(self)
		drops.clear()
		check(rest.is_equal_approx(rig.upper.global_transform) and loss.ticks==0 and loss.seed_value==seed,tag+"registered start")
		var previous=rig.upper.to_global(loss.centre)
		var start=previous
		var max_y=start.y
		var running=true
		var dt=loss.STEP
		var shift=.0
		var before=Time.get_ticks_usec()
		for i in loss.LIMIT+1:
			loss.advance(dt)
			var point=rig.upper.to_global(loss.centre)
			var pose=rig.upper.global_transform
			max_y=maxf(max_y,point.y)
			shift=maxf(shift,point.distance_to(previous))
			previous=point
			running=running and pose.is_finite() and absf(pose.basis.determinant()-1.)<.0002 and tube==rig.tube.transform
			if i==32:
				unit.fall(.0)
				running=running and pose==rig.upper.global_transform
			if loss.finished: break
		took+=Time.get_ticks_usec()-before
		var end=rig.upper.global_transform
		check(running and shift<.19 and loss.finished,tag+"rigid carried tube and continuous centre, step %.4f"%shift)
		check(loss.well.visible==(choice!=0) and loss.crown.visible==(choice!=0),tag+"well and underside")
		check(_rays(unit,choice!=0),tag+"visible ring and cap in rigid ray queries")
		if choice<2:
			check(absf(loss.angle-loss.limit)<.0001 and (loss.limit>.201)==(choice==1) and drops.is_empty(),tag+"seat")
			continue
		peak=maxf(peak,shift)
		highest=maxf(highest,max_y-start.y)
		var fall=previous.distance_to(start)
		var count=drops.size()
		var prior=loss.place
		var length_before=loss.velocity.length()
		var contact=absf(loss._underfoot())
		check(count==1 and loss.contacts>0 and contact<.001 and fall>2. and max_y-start.y>.8,tag+"contact on ground")
		check(not count or (drops[0][0].is_finite() and drops[0][1].is_finite() and drops[0][2]>1. and drops[0][4]>=.0 and drops[0][4]<=dt+.00001),tag+"ground signal")
		unit.replay(self)
		for i in 164:
			unit.fall([.008,.063,.014,.051][i%4])
		check(end.is_equal_approx(rig.upper.global_transform) and count*2==drops.size(),tag+"irregular steps")
		unit.replay(self)
		drops.clear()
		unit.fall(10.)
		check(end.is_equal_approx(rig.upper.global_transform) and drops.is_empty(),tag+"quiet shortcut")
		cut=true
		unit.rest_on(self)
		unit.rest_on(self)
		var new_at=rig.upper.to_global(loss.centre)
		var descent=previous.y-new_at.y
		check(descent>.01 and loss.place.x==prior.x and loss.place.z==prior.z and end.basis.is_equal_approx(rig.upper.global_basis)
			and absf(loss._underfoot())<.001,tag+"adapt to a new crater without sliding")
		cut=false
		print("Free ",key," drop ",count," travel %.3f max step %.5f dig %.4f stop %.3f"%[fall,shift,descent,length_before])

# [FICTIONAL] Regression batch for improbable edge balancing. Vary the
# initial yaw and impulse across both banks on a ridged slope.
func _batch(loss,key:int):
	const SEEDS=[41440,46827,53255,59815,69724,75336,81918,87631]
	for i in 35:
		var k=(key/10-2)*4+key%10
		loss.seed_value=SEEDS[k]+i*146
		loss.left_edge=-1. if (i+k/4)%2==0 else 1.
		loss.direction=Vector3(loss.left_edge,0.,.39*sin(3.67*i+k)).normalized()
		loss.seat.basis=Basis(Vector3.UP,2.46*sin(i*1.84))
		loss.seat.origin=loss.rig.ring-loss.seat.basis*loss.rig.ring
		loss.launch=loss.deck*loss.seat
		loss.reset(2)
		loss.advance(10.)
		var offset=loss.overhang().length()
		var speed=loss.velocity.length()+loss.spin.length()
		worst=maxf(worst,offset)
		variants+=1
		check(loss.finished and loss.touched and offset<.135 and speed<.148,
			"%d sample %d offset %.3f residual %.3f"%[key,i,offset,speed])

func exercise():
	# A rotating station also fits the wheeled patrols. Only tracked
	# subjects have the linked belts and separable turret under test.
	var tracked=0
	for key in Mount.POINTS:
		if not Book.UNITS[key/10].tracked: continue
		tracked+=1
		var e={id=key,kind=key/10,design=key/10,faction=key%10,vel=Vector2.ZERO}
		var unit=fleet.spawn(e)
		root.add_child(unit)
		unit.position=Vector3(centre.x,height(centre),centre.y)
		unit.rotation.y=.37*key
		unit.place(e,self,.016,9.)
		var rig=unit.mount
		rig.yaw=sin(1.43*key)*1.67
		rig.pitch=.11 if key<30 else .353
		rig.recoil=.149
		rig.apply_pose()
		var first=rig.upper.global_transform
		var pose=unit.body.transform
		unit.body.position.y=-.087
		unit.body.rotation=Vector3(.031,-.024,-.089)
		unit.retire(pose)
		unit.rest_on(self)
		var loss=unit.separation
		variation[loss.mode]=true
		unit.scatter.dropped.connect(_drop)
		check(first.is_equal_approx(rig.upper.global_transform),"%d world release"%key)
		check(_fit(loss),"%d open deck, inner floor and covered base"%key)
		_motion(key,unit)
		_batch(loss,key)
		unit.free()
	check(tracked==8,"all eight tracked subjects")
	check(variation.size()>=2,"initial variation")
	print(variants," secondary falls on the slope. Maximum unsupported margin ",worst)
	print("PASS ",checks-failures,"/",checks," checks 8 rigs, modes ",variation.size()," samples ",samples," advance ",took/1000," ms max step ",peak," peak ",highest)
	print("END failures=",failures)
	quit(failures)
