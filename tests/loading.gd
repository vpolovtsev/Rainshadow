extends SceneTree
# [FICTIONAL] Check moving poses, contact continuity and temporary
# construction pieces with the same meshes and skeletons as the player.
const People=preload("res://code/people.gd")
const Site=preload("res://code/hamlet/worksite.gd")
const Hoist=preload("res://code/hamlet/hoist.gd")
const Book=preload("res://code/book.gd")
const Gloves=preload("res://tests/glove_points.gd")
var failures=0
var earth_revision=1

func _initialize(): call_deferred("exercise")
func height(p):
	return .023*p.x-.013*p.y

func expect(ok,label):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",label)

func _hands(state,r,sets,cage):
	var person=r.guide
	var actor=person.actor
	var poses={}
	var to_bundle=r.bundle.transform.affine_inverse()
	var above=Vector3(0.,.84,.543).normalized()
	var on_panel=person.phase>=.581 and person.phase<=.643
	for side in 2:
		var moving=fposmod(person.step+.61-side,2.)
		if not on_panel and (person.step<.5 or person.step>6.15 or moving<1.01): continue
		var nearest=INF
		var over=0
		for weights in sets[side]:
			var p=Vector3.ZERO
			for bone in weights:
				if not poses.has(bone[0]):
					poses[bone[0]]=actor.transform*actor.rig.get_bone_global_pose(bone[0])
				p+=(poses[bone[0]]*bone[1])*bone[2]
			if on_panel:
				# Cast into the real ribs and folded edge of the cladding.
				var at=to_bundle*p
				var hit=cage.intersect_segment(at+above*.168,at-above*.235)
				if hit.is_empty(): continue
				var gap=above.dot(at-hit.position)
				nearest=minf(nearest,absf(gap))
				if gap<-.006: over+=1
			else:
				var dx=p.x-person.rail(p.y)
				var dz=p.z-(.851+(2*side-1)*.292)
				nearest=minf(nearest,sqrt(dx*dx+dz*dz)-.026)
		if on_panel:
			state.panels+=1
			state.deep=maxf(state.deep,over/float(sets[side].size()))
			state.space=maxf(state.space,nearest)
		else:
			state.climbs+=1
			state.hand=maxf(state.hand,absf(nearest))

func _clearance(state,lift,a,leg,placed:bool):
	# [FICTIONAL] Test the path between supports as well as each landing.
	# The toe box extends beyond the point where the sole rests on a rung.
	var boot=a.transform*a.rig.get_bone_global_pose(leg.boot)
	var toe_box=boot*Vector3(0.,-.046,-.202)
	var knee=(a.transform*a.rig.get_bone_global_pose(leg.knee)).origin
	for i in 7:
		var y=(i+1)*lift.guide.STEP
		var rung=Vector2(lift.guide.rail(y),y-.018)
		state.knee=minf(state.knee,Vector2(knee.x,knee.y).distance_to(rung)-.018)
		state.tip=minf(state.tip,Vector2(toe_box.x,toe_box.y).distance_to(rung)-.018)
	if not placed and toe_box.x>-1.134:
		state.lip=minf(state.lip,toe_box.y-lift.guide.DECK)
	var shoulder=(a.transform*a.rig.get_bone_global_pose(a.bones[6 if leg==a.left else 9])).origin
	var clearance=Vector3(-1.225,minf(2.725,shoulder.y),.559 if leg==a.left else 1.143)
	state.post=minf(state.post,shoulder.distance_to(clearance)-.029)
	var local=lift.gate.transform.affine_inverse()*shoulder
	var gap=Vector3(.0,clampf(local.y,2.401,3.009),clampf(local.z,-1.11,.032))
	state.shield=minf(state.shield,local.distance_to(gap)-.024)
	state.sweeps+=1

func _steps(state,lift):
	var guide=lift.guide
	var a=guide.actor
	state.support=state.support and (guide.weight[0] or guide.weight[1])
	for side in 2:
		var leg=a.left if side==0 else a.right
		if guide.step>0. and guide.step<8.8: _clearance(state,lift,a,leg,guide.weight[side])
		var boot=a.transform*a.rig.get_bone_global_pose(leg.boot)*guide.SOLE
		var delta=boot.distance_to(guide.foot[side])
		state.error=maxf(state.error,delta)
		state.reach=maxf(state.reach,guide.reach[side])
		if guide.weight[side]:
			var step=guide.support[side]
			var y=mini(7,step)*guide.STEP
			state.error=maxf(state.error,absf(boot.y-y))
			if step in [1,2,3,4,5,6]:
				state.error=maxf(state.error,absf(boot.x+.072-guide.rail(y)))
				state.support=state.support and boot.z>.56 and boot.z<1.142
			elif step>=7:
				state.support=state.support and absf(boot.x)<1.12 and boot.z>.148 and boot.z<1.56
			state.contacts[step]=true
		var span=lift.falls[side].transform
		var sign_x=2.*side-1.
		var start=lift.head.transform*Vector3(sign_x*.061,.51,.0)
		var end=lift.rail.transform*Vector3(sign_x*.071,-.279,.0)
		var line=(span*Vector3.UP).distance_to(end)+span.origin.distance_to(start)
		state.line=maxf(state.line,line)
		state.wire=state.wire and span.basis.y.length()>.12 and absf(span.basis.x.length()-1.)<.0001
	state.count+=1

func exercise():
	Book.configure()
	var people=People.new()
	var stat={count=0,support=true,wire=true,error=.0,line=.0,reach=.0,space=.0,hand=.0,
		deep=.0,panels=0,climbs=0,contacts={},sweeps=0,tip=INF,knee=INF,lip=INF,post=INF,shield=INF}
	var fixtures=true
	var seating=true
	var timing=true
	var guard=true
	var stationary=true
	for i in 6:
		var kind=1+i%3
		var e={id=37+i*45,faction=i%4,kind=kind,pos=Vector2(361.+i*3.,-217.),yaw=.93*i,progress=.0}
		var work=Site.new()
		root.add_child(work)
		work.position=Vector3(e.pos.x,height(e.pos),e.pos.y)
		work.rotation.y=e.yaw
		work.setup(people,e)
		var lift=work.hoist
		fixtures=fixtures and lift and lift.parts.size()==9 and lift.crew.members.size()==1 and work.crew.members.size()==2
		if not lift: break
		var actor=lift.guide.actor
		if i==4: actor.build=Vector3(.88,.938,.938)
		if i==5: actor.build=Vector3(1.109,1.028,1.028)
		var palms=Gloves.gloves(actor)
		var cage=lift.bundle.mesh.generate_triangle_mesh()
		work.advance(e,self,.0,.0,work.global_position)
		var held_pose
		var rate=float(Book.BUILDINGS[kind].time)
		for j in 401:
			var t=j/400.
			lift.advance(t,t*rate,.0)
			_steps(stat,lift)
			if j%8==0 or (j>230 and j<259 and j%5==0):
				_hands(stat,lift,palms,cage)
			if t<.635:
				seating=seating and lift.held and lift.bundle.transform==lift.head.transform
			else:
				seating=seating and not lift.held and absf(lift.bundle.position.y-.208-2.784)<.00001
				if held_pose==null: held_pose=lift.bundle.transform
				seating=seating and lift.bundle.transform==held_pose
			if t<.223: seating=seating and absf(lift.bundle.position.y-.208-.261)<.00001
			if t>.687 and t<.822:
				seating=seating and absf(lift.jaws[0].position.z-lift.head.position.z)>.308
			if lift.guide.step>6. and lift.guide.step<9.:
				guard=guard and lift.gate.rotation.y>1.51
			if t>.443 and t<.661: guard=guard and absf(lift.gate.rotation.y)<.00001
			if t>.21 and t<.83: timing=timing and lift.bundle.visible
			if t<.18 or t>.86: timing=timing and not lift.bundle.visible
		lift.advance(.595,5.,.0)
		var snapshot=[lift.head.transform,lift.gate.transform,actor.transform,actor.rig.get_bone_global_pose(actor.bones[8])]
		lift.advance(.595,5.,.0)
		stationary=stationary and snapshot==[lift.head.transform,lift.gate.transform,actor.transform,actor.rig.get_bone_global_pose(actor.bones[8])]
		lift.advance(.719,6.,234.)
		stationary=stationary and not lift.visible
		lift.advance(.727,6.12,43.)
		stationary=stationary and lift.visible and not lift.held and not actor.waiting and lift.guide.step<10.
		var pos=lift.global_position
		stationary=stationary and absf(pos.y-height(Vector2(pos.x,pos.z)))<.0001
		work.free()
	for kind in [4,5,6,7,8]:
		var work=Site.new()
		root.add_child(work)
		work.setup(people,{id=11,faction=0,kind=kind,pos=Vector2.ZERO,yaw=.0})
		fixtures=fixtures and not work.hoist
		work.free()
	expect(fixtures,"three large work sites have an upper worker and two ground workers, compact sites keep their original crew")
	expect(stat.support and stat.contacts.size()==12 and stat.error<.0001,
		"%d poses cover all ladder and floor contacts at a maximum error of %.4f mm"%[stat.count,1000.*stat.error])
	expect(stat.sweeps>=2100 and stat.tip>.044 and stat.knee>.115 and stat.lip>.036 and stat.post>.083 and stat.shield>.19,
		"%d sweeps, minimum clearance in mm at toe %.1f, knee %.1f, deck %.1f, post %.1f and gate %.1f"%[stat.sweeps,1000.*stat.tip,1000.*stat.knee,1000.*stat.lip,1000.*stat.post,1000.*stat.shield])
	expect(stat.reach<.482 and stat.hand<.006 and stat.climbs>=72,
		"%d held glove poses touch the ladder within %.2f mm and keep the reach below %.1f mm"%[stat.climbs,stat.hand*1000.,stat.reach*1000.])
	expect(stat.panels>=72 and stat.space<.006 and stat.deep<.01,
		"%d palms on the panel, worst gap %.2f mm and %.3f deep fraction"%[stat.panels,stat.space*1000.,stat.deep])
	expect(stat.line<.00001 and stat.wire,"two full-width lines join the moving carriage and spreader")
	expect(seating and guard and timing,"runners open before the bar rises, the bundle rests on its pads and the gate clears the worker")
	expect(stationary,"freeze holds the pose, returning to a rotated work site restores the right stage and elevation")
	print("END failures=",failures)
	quit(1 if failures else 0)
