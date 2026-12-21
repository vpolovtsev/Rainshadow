extends "res://tests/aircrew.gd"
# [FICTIONAL] Trace live panel triangles and preserve the hit through the
# hinge, closing stroke and transfer to an independently moving fragment.
const Pick=preload("res://code/sandbox_pick.gd")
const Wear=preload("res://code/aftermath.gd")
const Split=preload("res://code/flight/split.gd")
var wear=Wear.new()
var surfaces=0


func _aim(craft,e,part,index:int):
	# Aim a short ray through the centre of a real triangle away from
	# the pivot. Keep the complete airframe, including the opposite wing,
	# in the trace. Other geometry can occlude the first candidate.
	var faces=part.mesh.get_faces()
	var best=.0
	var choice={}
	var count=0
	var hinge=craft.jet.joints[index]
	for i in range(0,faces.size(),3):
		var a=faces[i]
		var b=faces[i+1]
		var c=faces[i+2]
		var p=(a+b+c)/3.
		var n=(b-a).cross(c-a)
		var distance=(p-hinge).cross(craft.jet.axes[index]).length()
		if n.length_squared()<1.e-12 or distance<maxf(.061,best): continue
		var normal=part.global_basis*n.normalized()
		var q=part.to_global(p)
		var out={eye=q+normal*.029,dir=-normal,nearest=.004,group=-1}
		Pick._airframe(out,craft,e,wear)
		count+=1
		if out.group==index and out.skin.distance_to(p)<.001:
			best=distance
			choice=out
		if best>.143 and count>5: break
	return choice


func _controls(craft,e):
	var jet=craft.jet
	var inputs=Vector4(.68,-.91,.72,.84)
	var names=["Flaps","Canards","Twin fins","Slotted tail"]
	var hinge=.0
	var error=.0
	var hits=0
	var chosen={}
	jet.move(inputs,.94)
	for i in jet.parts.size():
		var part=jet.parts[i]
		var joint=jet.joints[i]
		hinge=maxf(hinge,(part.transform*joint).distance_to(joint))
		error=maxf(error,absf(part.basis.determinant()-1.))
		var out=_aim(craft,e,part,i)
		if out.is_empty():
			print("Missed ",e.faction," / ",part.name)
			continue
		if part.name==&"RollL": chosen=out
		hits+=1
	surfaces+=hits
	expect(hits==jet.parts.size() and hits==[9,7,6,7][e.faction] and hinge<.00001 and error<.00001,
		names[e.faction]+" / visible triangles, rigid pivots, %d hits"%hits)
	if chosen.is_empty():
		expect(false,"Pick the port wing")
		return
	var p:Vector3=chosen.skin
	var section=jet.parts[chosen.group]
	e.strikes=1
	e.hp=61.
	wear.pin(craft,0,p,0,chosen.group)
	wear.apply(craft,e)
	var moved=wear.contact(craft)
	jet.move(-inputs,.576)
	var mark:Vector4=section.get_instance_shader_parameter(&"strike0")
	expect(moved.distance_to(chosen.contact)<.0001 and
		wear.contact(craft).distance_to(section.to_global(p))<.0001 and
		wear.contact(craft).distance_to(moved)>.003 and Vector3(mark.x,mark.y,mark.z).distance_to(p)<.001,
		"Strike follows the moving material %d"%e.faction)
	var split=Split.new().request(craft,7,e.faction)
	jet.initial=jet.demand
	jet.drift(.36,.0,.58)
	var pose=craft.body.to_global(p)
	var off=split.release(craft,1)
	var saved:Vector4=off.get_instance_shader_parameter(&"strike0")
	expect(jet.separated and jet.parts.all(func(part): return not part.visible) and
		saved.is_equal_approx(mark) and off.to_global(p).distance_to(pose)<.0001,
		"Transfer mark once across the break %d"%e.faction)


func _trace(_style,_index,_head): pass


func _jet(style:int):
	var e={id=405+style*13,air=true,kind=7,design=7,faction=style,vel=Vector2(0.,-53.),hp=100.,max_hp=100.,strikes=0}
	var craft=stage.spawn(e)
	root.add_child(craft)
	craft.position=Vector3(3.,31.,-4.)
	stage.pose(craft,e,null,.0,.0,123.)
	var count=2 if style==3 else 1
	expect(craft.pilots.is_empty() and craft.jet.parts.size()>4,"Far aircraft, no crew, moving wings %d"%style)
	stage.pose(craft,e,null,.0,.0,27.)
	await process_frame
	expect(craft.pilots.size()==count,"Crew aboard %d"%style)
	var glass=_glass(craft)
	var gap=INF
	var peak=.0
	var near=.0
	var smallest=1000000
	var length=Vector2(INF,-INF)
	var roll=Vector2(INF,-INF)
	var glance=Vector2(INF,-INF)
	var hose=.0
	var before=craft.pilots[0].eye_point()
	var drift=.0
	for step in 1206:
		var t=float(step+1)/60.
		var theta=.886*sin(t*.749)
		craft.rotation.y=theta
		craft.jet.glance=cos((t+.179)*.749)
		craft.jet.throttle=.741+.25*sin(t)
		craft.jet.airbrake=maxf(.0,sin(t*.75))
		e.vel=Vector2(-sin(theta),-cos(theta))*(48.+t*.516)
		stage.pose(craft,e,null,1./60.,t,26.)
		drift=maxf(drift,before.distance_to(craft.pilots[0].eye_point()))
		before=craft.pilots[0].eye_point()
		roll.x=minf(roll.x,craft.attitude.z)
		roll.y=maxf(roll.y,craft.attitude.z)
		for j in count:
			var d=craft.pilots[j]
			driven+=1
			peak=maxf(peak,maxf(d.misses.x,d.misses.y))
			glance.x=minf(glance.x,d.gaze_yaw)
			glance.y=maxf(glance.y,d.gaze_yaw)
			hose=maxf(hose,(d.bone(&"Head")*d.Hose.STEM).distance_to(d.oxygen.valve))
			var l=d.oxygen.valve.distance_to(d.oxygen.chest)
			length.x=minf(l,length.x)
			length.y=maxf(l,length.y)
			if step%3==0: _trace(style,j,d.bone(&"Head"))
			if step%27==0: gap=minf(gap,_clearance(d,glass))
			if step in [0,271,487,728,1067]:
				for i in 2:
					var touch=_touch(d,i)
					near=maxf(near,absf(touch.x))
					smallest=mini(smallest,int(touch.y))
	var t=1206./60.
	var head=craft.pilots[0].bone(&"Head")
	var angles=craft.jet.angles.duplicate()
	stage.pose(craft,e,null,.0,t,137.)
	expect(craft.pilots.is_empty() and craft.jet.parts.size()>4,"Release pilots only %d"%style)
	stage.pose(craft,e,null,.0,t,17.)
	expect(craft.pilots[0].bone(&"Head").is_equal_approx(head) and craft.jet.angles==angles,"Frozen reentry %d"%style)
	print("Seat ",style," gap ",gap," reach ",peak," glove ",near," ",smallest," turn ",glance," step ",drift," line ",length)
	expect(peak<.001 and near<.005 and smallest>=20,"Track both pilot grips %d"%style)
	expect(glass.size()>256 and gap>.002 and hose<.0001 and length.x>.031 and length.y<.431,"Mask and canopy %d"%style)
	expect(glance.y-glance.x>1.2 and drift<.049 and roll.y-roll.x>1.8,"Look through both turns %d"%style)
	_controls(craft,e)
	craft.free()


class Ground:
	func height(p:Vector2): return 4.127*sin(.06*p.x)+1.23*cos(.048*p.y)


func _circuit():
	var land=Ground.new()
	var path=preload("res://code/flight/flyby.gd").new().place(land,Vector2.UP,Vector2.RIGHT)
	var e={id=3601,air=true,kind=7,design=7,faction=1,vel=Vector2.ZERO,hp=100.,max_hp=100.,strikes=0}
	var baseline=[]
	var gap=.0
	for hz in [30,90]:
		var craft=stage.spawn(e)
		root.add_child(craft)
		var jet=craft.jet
		jet.course=path
		var step=1./hz
		var closest=INF
		var brake=.0
		var drive=Vector2(INF,-INF)
		var turn=Vector2(INF,-INF)
		var travel=.0
		var first
		var corner=.0
		var last_heading=.0
		for i in range(24*hz+1):
			var h=path.sample(i*step,e,jet)
			var at=Vector3(e.pos.x,h+land.height(e.pos),e.pos.y)
			if i:
				travel=maxf(travel,at.distance_to(craft.position)/step)
				corner=maxf(corner,absf(angle_difference(e.yaw,last_heading))/step)
			else: first=at
			last_heading=e.yaw
			craft.position=at
			craft.rotation.y=e.yaw
			stage.pose(craft,e,land,step,i*step,149.)
			closest=minf(h,closest)
			brake=maxf(jet.demand.w,brake)
			drive=Vector2(minf(jet.power,drive.x),maxf(jet.power,drive.y))
			turn=Vector2(minf(craft.attitude.z,turn.x),maxf(craft.attitude.z,turn.y))
			if hz==30: baseline.append(craft.attitude)
			elif i%3==0: gap=maxf(gap,baseline[i/3].distance_to(craft.attitude))
		expect(travel<67. and corner<1.3 and closest>20. and craft.position.distance_to(first)<.001,
			"Unbroken figure eight at %d Hz"%hz)
		expect(brake>.84 and drive.x<.45 and drive.y>.92 and turn.x<-1. and turn.y>1.,
			"Independent power, deceleration and bank at %d Hz"%hz)
		var power=jet.power
		var angles=jet.angles.duplicate()
		var clock=jet.clock
		var attitude=craft.attitude
		stage.pose(craft,e,land,.0,28.,137.)
		expect(clock==jet.clock and power==jet.power and angles==jet.angles and attitude==craft.attitude,
			"Freeze all aircraft systems at %d Hz"%hz)
		craft.free()
	print("Flight rates 30/90 max attitude delta ",gap)
	expect(gap<.031,"Tracking at different rates")


func exercise():
	_circuit()
	for style in 4: await _jet(style)
	wear.close()
	Stage.Hangar.close()
	await process_frame
	print("END failures=",failures," poses=",driven," surfaces=",surfaces)
	quit(1 if failures else 0)
