extends SceneTree
# [FICTIONAL] Measure sampled contact through live worksite animation.
# Syntax checks alone cannot find a visible gap or a sudden rotation.
const People=preload("res://code/people.gd")
const Site=preload("res://code/hamlet/worksite.gd")
const Book=preload("res://code/book.gd")
const Glove=preload("res://tests/glove_points.gd")
const Joinery=preload("res://code/people/joinery.gd")
const Props=preload("res://code/fieldwork.gd")
const SHAPES=[Vector3(.88,.938,.938),Vector3(1.109,1.028,1.028),Vector3(.969,1.028,1.028),Vector3(1.01,.938,.938)]
var earth_revision=1
var failures=0
var slope=Vector2.ZERO
var people=People.new()
var contact={}
var drift=.0
var jump=.0
var popped=.0
var handoff=0
var samples=0
var valid=true
var pause_ok=true
var heard=[]
var cues_ok=true
var reach={}
var strokes=[]
var covered=0
var hits=0
var seat=.0
var face_ok=true
var aligned=.0
var clearance=INF
var fingers=PackedVector3Array()
var stalls={}
var widest=[.0,.0,.0,.0,.0]
var sweep=preload("res://tests/trestle.gd").new()
var bench_pose=true
var cradle=[{},{}]
var support=[.0,.0,.0,.0,.0]
var release=true
var below=INF

func _initialize(): call_deferred("exercise")
func height(p:Vector2): return p.dot(slope)
func expect(ok,label):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",label)

# Distance to the solid work piece in its own coordinates. Carry and
# brace planes span the width of the timber. The handle is an oval.
func _glove(name:String,actor,side:int,data:Array,pose:Transform3D):
	var to_object=pose.affine_inverse()*actor.rig.global_transform
	var matrices={}
	var nearest=INF
	var inside=.0
	var deep=0
	var held=0
	var pads=[INF,INF,INF,INF,INF]
	for vertex in data.size():
		var weights=data[vertex]
		var foot=Vector3.ZERO
		for influence in weights:
			var id=influence[0]
			if not matrices.has(id):
				matrices[id]=to_object*actor.rig.get_bone_global_pose(id)
			foot+=(matrices[id]*influence[1])*influence[2]
			if id==actor.bones[8+side*3] and influence[2]>.97: held+=1
		var gap=.0
		if name=="handle":
			gap=(Vector2(foot.x/.017,foot.z/.02).length()-1.)*.018
			gap=maxf(gap,absf(foot.y)-.088)
			if vertex in stalls:
				var index=stalls[vertex]
				pads[index]=minf(pads[index],absf(gap))
		else:
			var ext=Vector2(.0325,.061) if name=="board" else Vector2(.03,.0675)
			var q=Vector2(absf(foot.y),absf(foot.z))-ext
			gap=q.max(Vector2.ZERO).length()+minf(.0,maxf(q.x,q.y))
			gap=maxf(gap,absf(foot.x)-.626)
			if name=="board":
				# The held model is half a turn from the pose axes.
				below=minf(below,foot.y+.0325+.052)
				if vertex in cradle[side] and absf(foot.z)<.054:
					var digit=cradle[side][vertex]
					var shelf=.0325 if digit==4 else -.0325
					pads[digit]=minf(pads[digit],absf(foot.y-shelf))
		nearest=minf(nearest,absf(gap))
		inside=maxf(inside,-gap)
		if gap<-.012: deep+=1
	if name=="handle":
		for pad in 5: widest[pad]=maxf(widest[pad],pads[pad])
	if name=="board":
		for pad in 5: support[pad]=maxf(support[pad],pads[pad])
	var r=contact[name]
	if nearest>r.gap: r.at=[actor.build,side,actor.offset_time]
	r.gap=maxf(r.gap,nearest)
	r.deep=maxf(r.deep,inside)
	r.fraction=maxf(r.fraction,float(deep)/data.size())
	r.total+=1
	r.valid=r.valid and held>100
	r.points+=data.size()

func _load(actor) -> Transform3D:
	return actor.rig.global_transform*actor.rig.get_bone_global_pose(actor.bones[2])*actor.gear.model.transform

func _raised(job):
	var pegs=job.bench.get_instance_shader_parameter(&"seating")
	var guide=job.crew.members[1].gear.job
	if pegs!=guide.heads: return false
	for j in 4:
		if pegs[j]<.00165 or pegs[j]>.02105: return false
	return true

func _board(work,carrier,gloves: Array,previous,clock:float,index:int):
	var load_model=_load(carrier)
	sweep.sample(carrier,work,index,load_model)
	var held=carrier.gear.handling
	valid=valid and held==carrier.gear.model.visible
	valid=valid and held==(clock>=.77 and clock<4.865)
	var shape=carrier.gear.job.shape
	var weight=carrier.body.get_blend_shape_value(shape) if shape>=0 else -1.
	if carrier.gear.job.hands==.0: release=release and weight==.0
	if held:
		release=release and weight==1.
		if gloves.is_empty(): gloves.append_array(Glove.gloves(carrier,{},cradle))
		if index%8==0 or (clock<.82 or clock>4.81):
			for hand in 2: _glove("board",carrier,hand,gloves[hand],load_model)
		if previous!=null:
			jump=maxf(jump,load_model.origin.distance_to(previous.origin))
			for x in [-.638,.638]:
				var point=Vector3(x,.031,.053)
				popped=maxf(popped,(load_model*point).distance_to(previous*point))
	if absf(clock-.77)<.024 or absf(clock-4.865)<.024:
		var target=work.stock if clock<1. else work.fitted
		for point in [Vector3(-.638,.0325,.061),Vector3(.638,-.0325,.061),Vector3(.345,.031,-.061)]:
			drift=maxf(drift,(load_model*point).distance_to(target.global_transform*point))
		handoff+=1
	return load_model if held else null

# A correct grip can still run through the torso. Test the swept
# handle, both ends and actual glove points against the work smock.
func _free(point:Vector3,radius:float=.0):
	if absf(point.y)>.222+radius: return
	var ellipse=Vector2(point.x/.244,point.z/.217).length()
	var d=(ellipse-1.)*.217-radius
	clearance=minf(clearance,d)

func _clear(joiner):
	var local=joiner.gear.model.transform
	for i in 12:
		_free(local*Vector3(.0,-.12+.03*i,.0),.021)
	for i in 8:
		_free(local*Vector3(.0,.231,-.075+.021*i),.022)
	var wrist=joiner.rig.get_bone_global_pose(joiner.bones[11])
	var torso=joiner.rig.get_bone_global_pose(joiner.bones[2])
	var to_body=torso.affine_inverse()*wrist
	for point in fingers: _free(to_body*point)

func _nail(work,joiner,hands:Array,idx:int):
	var gesture=joiner.gear.job
	var tool=_load(joiner)
	_clear(joiner)
	var station=work.bench.global_transform
	valid=valid and _raised(work)
	var p=station.affine_inverse()*(tool*Joinery.HEAD)
	if idx%7==0: _glove("handle",joiner,1,hands[1],tool)
	if gesture.stroke<.00001:
		hits+=1
		var step=idx/60.
		for j in Joinery.STRIKES.size():
			if absf(step-Joinery.STRIKES[j]-.026)<.027:
				strokes[j]+=1
		var k=gesture.stop
		var pin=Vector3(Joinery.fixing(k),Joinery.SURFACE+gesture.heads[k],Joinery.AXIS)
		seat=maxf(seat,p.distance_to(pin))
		var slab=station.translated_local(Vector3(-.019,.914,.114))
		_glove("brace",joiner,0,hands[0],slab)
		var normal=(station.basis.inverse()*tool.basis*Vector3.FORWARD).normalized()
		face_ok=face_ok and normal.dot(Vector3.DOWN)>.999
	else:
		face_ok=face_ok and p.y>=Joinery.SURFACE-.001
	samples+=1

func _contact(point:Vector3,take:String,level:float):
	heard.append([point,take,level])

func _synchronised(work,clock:float):
	var was=clock-1./60.
	var expected=[]
	for k in Joinery.STRIKES.size():
		var strike=Joinery.STRIKES[k]
		if strike>was and strike<=clock:
			var face=_load(work.crew.members[1])*Joinery.HEAD
			expected.append([face,"nail"])
	if .77>was and .77<=clock: expected.append([work.stock.global_position,"plank"])
	if 4.865>was and 4.865<=clock: expected.append([work.fitted.global_position,"plank"])
	if was*.11<.635 and clock*.11>=.635: expected.append([work.hoist.bundle.global_position,"cradle"])
	if heard.size()!=expected.size():
		print("contact count at ",clock,heard,expected)
		return false
	for j in heard.size():
		if heard[j][1]!=expected[j][1] or heard[j][2]>=.0: return false
		if heard[j][0].distance_to(expected[j][0])>.0035:
			print("sound location ",clock,heard,expected)
			return false
	return true

func _run(i:int):
	slope=Vector2(.046,-.037).rotated(i*.84)
	var e={id=-302-i*37,kind=1+i%3,faction=i%4,yaw=i*.87,progress=.018,pos=Vector2(241.-19.*i,-159.+7.*i)}
	var work=Site.new()
	root.add_child(work)
	work.position=Vector3(e.pos.x,height(e.pos),e.pos.y)
	work.rotation.y=e.yaw
	work.setup(people,e)
	work.cycle=.0
	work.contact.connect(_contact)
	var a=work.crew.members[0]
	var b=work.crew.members[1]
	if i<4:
		a.build=SHAPES[i]
		b.build=SHAPES[(i+1)%4]
	sweep.setup(a)
	var gloves=[]
	cradle=[{},{}]
	stalls.clear()
	var palm=Glove.gloves(b,stalls)
	var key=b.body.find_blend_shape_by_name(&"BenchGrip")
	bench_pose=bench_pose and key>=0 and b.body.get_blend_shape_value(key)==1. and a.body.get_blend_shape_value(key)==0.
	fingers.clear()
	for weights in palm[1]:
		for influence in weights:
			if influence[0]==b.bones[11] and influence[2]>.97: fingers.append(influence[1])
	strokes.resize(Joinery.STRIKES.size())
	strokes.fill(0)
	var before=null
	var dt=1./60.
	var total=roundi(Joinery.CYCLE/dt)
	for j in total:
		var clock=dt*j
		e.progress=clampf(clock*.11,.018,.978)
		heard.clear()
		work.advance(e,self,dt,clock,work.position)
		cues_ok=cues_ok and _synchronised(work,clock)
		before=_board(work,a,gloves,before,clock,j)
		_nail(work,b,palm,j)
		if a.gear.handling:
			reach.board=maxf(reach.board,a.gear.job.reaching.max())
		if b.gear.job.stroke==.0: reach.brace=maxf(reach.brace,b.gear.job.reaching[0])
		reach.tool=maxf(reach.tool,b.gear.job.reaching[1])
		if j==93 or j==308:
			var state=[_load(a),_load(b),a.transform,b.transform,a.gear.job.hands,b.gear.job.heads]
			work.advance(e,self,.0,clock,work.position)
			pause_ok=pause_ok and state==[_load(a),_load(b),a.transform,b.transform,a.gear.job.hands,b.gear.job.heads]
	heard.clear()
	for jump_to in [1.47,1.99,3.13]:
		work._contacts(jump_to,.0,1.,e.progress)
	work._contacts(3.142,.012,87.,e.progress)
	work._contacts(3.97,.016,1.,e.progress)
	work._contacts(1.01,.016,1.,e.progress)
	if not heard.is_empty(): print("backlog ",heard)
	cues_ok=cues_ok and heard.is_empty()
	if strokes.min()>=3: covered+=1
	work.free()

# Read the baked art back. This also catches a moved striking face,
# an old bench in the player or a new installation curve on the rack.
func _geometry():
	var hammer=Props.mesh("mallet").surface_get_arrays(0)
	var lip=0
	var face=Vector3.ZERO
	var radius=0.
	var collar=0
	for i in hammer[Mesh.ARRAY_VERTEX].size():
		var p=hammer[Mesh.ARRAY_VERTEX][i]
		var n=hammer[Mesh.ARRAY_NORMAL][i]
		if absf(p.z-Joinery.HEAD.z)<.00005 and n.z<-.99:
			face+=p
			lip+=1
			radius=maxf(radius,p.distance_to(Joinery.HEAD))
		if absf(p.y)<.079 and roundi(hammer[Mesh.ARRAY_TEX_UV][i].x)==10:
			collar+=1
			aligned=maxf(aligned,absf(Vector2(p.x/.017,p.z/.020).length()-1.))
	expect(lip>=24 and (face/maxi(1,lip)).distance_to(Joinery.HEAD)<.0002 and radius>.017 and radius<.019,
		"hammer face centred on the animated point with %.2f mm radius"%(1000.*radius))
	expect(collar>240 and aligned<.032,"turned oval handle follows the measured hand surface")
	var steady=true
	var seated=true
	var bearers=0
	for name in ["timber","rack","bench"]:
		var surface=Props.mesh(name).surface_get_arrays(0)
		var tops=[0,0,0,0]
		for i in surface[Mesh.ARRAY_VERTEX].size():
			var p=surface[Mesh.ARRAY_VERTEX][i]
			var k=roundi(surface[Mesh.ARRAY_TEX_UV][i].x)-11
			steady=steady and surface[Mesh.ARRAY_TEX_UV2][i].y>=1.99
			if name!="timber" and absf(absf(p.x)-.457)<.04 and absf(p.z+.114)<.065:
				var level=(Site.STOCK_Y if name=="rack" else Site.FITTED_Y)-.0325
				if absf(p.y-level)<.00005: bearers+=1
			if k<0: continue
			if name!="bench" or k>3:
				seated=false
				continue
			var offset=Vector2(p.x-Joinery.fixing(k),p.z-Joinery.AXIS)
			seated=seated and p.y<=Joinery.SURFACE+.00001 and offset.length()<.0056
			if absf(p.y-Joinery.SURFACE)<.00001: tops[k]+=1
		if name=="bench": seated=seated and tops.min()>=15
	expect(bearers>=16,"the load seats on the raised bearers at each station")
	expect(steady and seated,"four nail caps, aligned with the stationary trestles at handoff")

func exercise():
	Book.configure()
	_geometry()
	for name in ["board","brace","handle"]:
		contact[name]={gap=.0,deep=.0,fraction=.0,at=[],total=0,points=0,valid=true}
	reach={board=.0,brace=.0,tool=.0}
	for i in 8: _run(i)
	print("Shoulder ranges ",reach)
	for name in contact:
		var r=contact[name]
		print(name," ",r)
		var enough=r.total==hits if name=="brace" else r.total>=560
		expect(enough and r.valid and r.gap<.00155 and r.deep<.0035 and r.fraction==0.,
			"%s %d glove poses, %.2f mm maximum gap, %.2f mm maximum overlap, %.2f%% deep points"%[name,r.total,1000.*r.gap,1000.*r.deep,r.fraction*100.])
	print("Trestle overlap ",sweep.worst," / largest hand step on frame ",sweep.turn)
	expect(sweep.shape_ok,"carrier keeps a walking stride and follows the imported shape throughout the cycle")
	expect(sweep.count>5000 and sweep.bench_depth<.0001 and sweep.load_depth<.0035 and sweep.travel<.102 and reach.board<.48,
		"%d station hand poses, %.2f mm maximum overlap on timber, %.2f mm on stations, %.2f mm maximum 60 Hz hand step"%[sweep.count,1000.*sweep.load_depth,1000.*sweep.bench_depth,1000.*sweep.travel])
	print("Worst underside and thumb gaps, mm ",support.map(func(d):return snappedf(1000.*d,.01)))
	expect(release and support.max()<.005 and below>.009,"four fingers underneath, thumb above, return relaxed and %.2f mm of station clearance"%(1000.*below))
	print("Worst contact gap per finger, mm ",widest.map(func(d):return snappedf(1000.*d,.01)))
	expect(bench_pose and widest.max()<.007,"bench pose is isolated and all four fingers and the thumb approach the handle")
	expect(cues_ok,"no missed, spurious or distant work cues, each inside the 60 Hz contact frame")
	expect(pause_ok and valid and samples==4008,"work pose, visible piece and four fasteners stay on the same clock during pauses and replays")
	expect(covered==8 and hits>=288 and seat<.00025 and face_ok,"%d samples of seated face with %.3f mm worst error"%[hits,seat*1000.])
	expect(fingers.size()>100 and clearance>.004 and reach.tool<.48 and reach.brace<.48,
		"hand and tool clear of the torso with %.1f mm minimum margin"%(1000.*clearance))
	expect(handoff>35 and drift<.00025,"board identity at pickup and handoff, worst corner %.4f mm"%(drift*1000.))
	expect(jump<.083 and popped<.153,"continuous travel with largest 60 Hz frame step at centre %.1f mm and tips %.1f mm"%[1000.*jump,1000.*popped])
	print("END failures=",failures)
	quit(failures)
