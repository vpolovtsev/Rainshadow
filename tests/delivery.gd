extends SceneTree
# [FICTIONAL] Test both arm poses and the change from moving to fitted bags.
const People=preload("res://code/people.gd")
const Dressing=preload("res://code/hamlet/quarters.gd")
const Props=preload("res://code/fieldwork.gd")
const Book=preload("res://code/book.gd")
var failures=0
const Glove=preload("res://tests/glove_points.gd")

# Use the stitched mesh itself. Cast toward the near underside from the
# contact side so a glove over an open fold is counted as a real gap.
func gloves(actor,bag,sets,cage,sample):
	var poses={}
	var normal=Vector3(0.,-.84,-.55).normalized()
	var shift=bag.affine_inverse()*actor.rig.global_transform
	for hand in sets:
		var nearest=INF
		var internal=0
		for weights in hand:
			var point=Vector3.ZERO
			for item in weights:
				if not poses.has(item[0]):
					poses[item[0]]=shift*actor.rig.get_bone_global_pose(item[0])
				point+=(poses[item[0]]*item[1])*item[2]
			var hit=cage.intersect_segment(point+normal*.25,point-normal*.21)
			if hit.is_empty() or hit.normal.dot(normal)<.28: continue
			var out=normal.dot(point-hit.position)
			nearest=minf(nearest,absf(out))
			if out<-.035: internal+=1
		sample.gap=maxf(nearest,sample.gap)
		sample.internal=maxf(float(internal)/hand.size(),sample.internal)
		sample.n+=1

# Match the vertex displacement on the full-resolution bag. Measure the
# stitched glove against triangles, including the fibres below the palm.
func slumped(mesh:ArrayMesh,sag:float):
	var faces=mesh.get_faces()
	for i in faces.size():
		var p=faces[i]
		var x=clampf(1.-absf(p.x)*4.89,.0,1.)
		var load=x*x*(3.-2.*x)
		p.y-=sag*load*(.028+.019*(1.-smoothstep(.039,.155,p.y)))
		p.z+=sag*load*p.z*.081
		faces[i]=p
	var result=TriangleMesh.new()
	result.create_from_faces(faces)
	return result

func _initialize(): call_deferred("exercise")
func height(p): return p.x*.056+p.y*.062
func expect(ok,label):
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures+=1

func exercise():
	Book.configure()
	var people=People.new()
	for f in 4:
		var display=Dressing.new()
		root.add_child(display)
		var extent=Book.BUILDINGS[[1,2,4,3][f]].size
		var number=100+f
		var room={id=number,facility=[1,2,4,3][f],span=extent,yaw=.79*f,progress=0.,working=true,box=Rect2(-extent*.5,extent)}
		var events=[]
		display.contact.connect(func(p,take,level): events.append([p,take,level,room.progress]))
		var e={id=number+1,visible=true,count=3,faction=f}
		var eye=Vector3(0.,2.,-12.)
		var mismatch=0.
		var hand_gap=0.
		var switch=0
		var last=[Vector3.INF,Vector3.INF]
		var jump=0.
		var sets=[]
		var cages=[]
		var sample={gap=0.,internal=0.,n=0}
		var held=0
		var sizing=.0
		var contact=[false,false]
		var spread=[false,false]
		var settled=[false,false]
		var inactive=0
		var first_high=[.0,.0]
		var lowest=[1.,1.]
		var prev=[Vector3.INF,Vector3.INF,Vector3.INF,Vector3.INF]
		var helm=[.0,.0]
		var fastest=.0
		var spin=.0
		var turning=.0
		var count=0
		var swing=.0
		for i in 241:
			var t=i/240.
			room.progress=t
			display.show_work(room,self,0)
			display.supply(room,people,self,e.faction,e.count,1./40.,6.*t,eye)
			var decor=display.signs[number]
			if i==240: break
			var crew=decor.delivery.crew
			for k in 2:
				var actor=crew.members[k]
				var g=actor.gear
				var rig=actor.rig
				var chest=rig.global_transform*rig.get_bone_global_pose(actor.bones[2])
				var bag=chest*g.model.transform
				var seated=decor.delivery.stands[k].global_transform
				var time=Props.HANDOFF[k]
				var press=decor.parts[k*2].get_instance_shader_parameter(&"press")
				var age=t-time
				if age>=.019 and age<.0232: contact[k]=press.x==.0 and press.y<.052
				if age>=.027 and age<.0312: spread[k]=press.y>.09 and press.x==.0
				if age>=.067: settled[k]=press.x==.0 and press.y==.0
				if absf(t-time)<.0001 or (t>time-.019 and t<time):
					mismatch=maxf(mismatch,bag.origin.distance_to(seated.origin))
					for v in [Vector3(.31,.06,.1),Vector3(-.23,-.11,-.15)]:
						mismatch=maxf(mismatch,(bag*v).distance_to(seated*v))
					switch+=1
				if i==0:
					expect(is_equal_approx(decor.parts[k*2].get_instance_shader_parameter(&"handoff"),time) and decor.parts[k*2+1].get_instance_shader_parameter(&"handoff")==-1.,"only the carried course gets a long drop")
					expect(g.model.get_instance_shader_parameter(&"cloth_pivot").is_equal_approx(Props.seats[k]),"cloth follows fitted grain")
					sets.append(Glove.gloves(actor))
					cages.append(g.model.mesh.generate_triangle_mesh())
					var indices=decor.parts[k*2].mesh.get_meta("distant_indices")
					expect(indices>0 and indices<decor.parts[k*2].mesh.get_faces().size()/3,"distant rows omit cords and retain a closed shell")
				var sag=g.model.get_instance_shader_parameter(&"sag")
				if i==0: first_high[k]=actor.hip_height
				else: spin=maxf(spin,absf(angle_difference(helm[k],actor.heading)))
				helm[k]=actor.heading
				lowest[k]=minf(lowest[k],actor.hip_height)
				if absf(t-time)<.03: swing=maxf(swing,float(sag))
				if time<t: turning=maxf(turning,absf(angle_difference(actor.heading,decor.parts[k*2].rotation.y+PI)))
				if i==239: count+=actor.left.strikes+actor.right.strikes
				for j in 2:
					var wrist=rig.global_transform*rig.get_bone_global_pose(actor.bones[8+3*j])
					var n=2*k+j
					if i>0: fastest=maxf(fastest,prev[n].distance_to(wrist.origin))
					prev[n]=wrist.origin
				if t<time:
					if i%7==0 or t>time-.025:
						var surface=cages[k] if sag<.0001 else slumped(g.model.mesh,sag)
						gloves(actor,bag,sets[k],surface,sample)
					held+=int(g.model.visible)
					sizing=maxf(sizing,bag.basis.get_scale().distance_to(seated.basis.get_scale()))
					if last[k].is_finite(): jump=maxf(jump,last[k].distance_to(bag.origin))
					last[k]=bag.origin
					for j in 2:
						var wrist=rig.global_transform*rig.get_bone_global_pose(actor.bones[8+3*j])
						var point=bag*(g.SEAMS[k][j]*Vector3(-1.,1.,-1.))
						hand_gap=maxf(hand_gap,wrist.origin.distance_to(point))
				else: inactive+=int(not g.model.visible)
		print("Gloves ",sample)
		print("Bend ",first_high[0]-lowest[0]," ",first_high[1]-lowest[1]," turn ",turning," delta ",spin," wrist ",fastest," steps ",count," stick ",swing)
		expect(first_high[0]-lowest[0]>.131 and first_high[1]-lowest[1]>.131 and count>=6,"both captured bends and loaded steps")
		expect(turning>.77 and spin<.16 and fastest<.156,"turn and hand withdrawal are continuous")
		expect(swing<.05,"the drooping centre settles before the change of owner")
		var sounded=events.size()==4
		for n in events.size():
			var cue=events[n]
			sounded=sounded and cue[0].is_finite() and cue[1]==("sack" if n%2==0 else "sacking") and cue[2]<.0
			if n%2==0: sounded=sounded and absf(cue[3]-Props.HANDOFF[1-n/2]-.019)<.005
		expect(sounded,"one ground contact and pull per worker in wall order")
		print("House ",f," transfer ",mismatch," grip ",hand_gap," frame step ",jump," held ",held," placed ",inactive)
		expect(sample.n>=100 and sample.gap<.002 and sample.internal<.02,"both skinned gloves contact the fabric")
		expect(false not in contact+spread+settled,"cloth stops, spreads at the base and recovers after each thump")
		expect(sizing<.0002,"sack dimensions stay fixed from stride to release")
		expect(switch>=8 and mismatch<.001,"carried shape meets sloped course")
		expect(hand_gap<.005 and jump<.13,"both hands within reach throughout delivery")
		expect(held+inactive==480 and display.signs[number].delivery==null,"single owner at transfer, workers leave at completion")
		room.progress=.8
		display.show_work(room,self,0)
		display.supply(room,people,self,f,1,.05,5.,eye)
		display.supply(room,people,self,f,1,.0,5.,eye)
		expect(events.size()==4,"cold arrival and a paused pose never repeat the thump")
		room.progress=.48
		display.show_work(room,self,0)
		display.supply(room,people,self,f,1,.05,5.,eye)
		var decor=display.signs[number]
		expect(decor.delivery.crew.members.size()==1,"single remaining occupant")
		display.supply(room,people,self,f,1,.06,5.,Vector3(270.,1.,9.))
		expect(not decor.delivery and decor.parts[0].get_instance_shader_parameter(&"handoff")==-1.,"distant crew retired")
		display.free()
	quit(failures)
