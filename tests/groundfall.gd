extends SceneTree
# [FICTIONAL] Real people rigs on test grades and the visible match handoff.
const Book=preload("res://code/book.gd")
const Match=preload("res://code/match.gd")
const People=preload("res://code/people.gd")
const Company=preload("res://code/company.gd")
const Fall=preload("res://code/people/groundfall.gd")
const Spray=preload("res://code/atmos/spray.gd")
const CONFIG={faction=0,region=0,weather=1,light=1,seed=17091,players=2,ffa=false}
var failures=0
var map=0
var center=Vector2.ZERO
var art=People.new()
var cues=[]
var rain=null
var water=.0
var soil=1.
var _region=0


func height(p:Vector2):
	match map:
		1: return sin(p.x*2.51)*.043+cos(p.y*2.12)*.065+p.y*.119
		2: return -1.48*exp(-(p-center).length_squared()/2.76)
		3: return .142*sin(p.x*3.5)+.107*cos(p.y*2.89)+.231*p.y
		4: return p.x*.27+p.y*.047
	return .0


func depth_at(_p): return water
func soft_ground(_p): return soil
func _initialize(): call_deferred("_run")


func expect(passed,label):
	if not passed: failures+=1
	print("PASS " if passed else "FAIL ",label)


func contact(p,cue,rate):
	if p.is_finite() and rate>.0: cues.append(cue)


func gaps(state):
	# Independently sample every point on the local box and the kit
	# against the terrain rather than trusting the selected supports.
	var worst=INF
	var support=state.support
	for j in support.WIDTH:
		var tr=support.frame[j]
		for v in support.probes[j]:
			var p=tr*v
			worst=minf(worst,p.y-height(Vector2(p.x,p.z)))
	if state.gear.free:
		var prop=state.gear.body.frame()
		for v in state.gear.body.probe:
			var p=prop*v
			worst=minf(worst,p.y-height(Vector2(p.x,p.z)))
	return worst


func landing():
	var game=Match.new()
	game.setup(CONFIG,true)
	var player=game.players[0]
	var settled=0
	var good_sound=0
	var supports=20
	var fastest=.0
	var minimum=INF
	var drop=.0
	var height_lost=INF
	var span=.0
	var rolls=0
	var exact=0
	var kits={}
	for job in 8:
		var role=[0,0,1,11,10,0,12,1][job]
		player.faction=job%4
		var e=game.create(player,role,false,Vector2.ZERO,.0)
		var model=art.spawn(e)
		root.add_child(model)
		for k in 10:
			e.vel=Vector2(.0,-2.7 if job%2 else .0)
			e.pos=e.vel*((k-9)*.0167)
			model.position=Vector3(.0,.0,e.pos.y)
			art.pose(model,e,self,.0167,k*.0167,3.2)
		for i in 10:
			var actor=model.members[1 if i>=5 else 0]
			map=i%5
			var spot=actor.global_position
			center=Vector2(spot.x,spot.z)*(.61 if i<5 else .16)+Vector2(.31,.0)
			model.position.y=height(Vector2(spot.x,spot.z))
			var tr=actor.rig.get_bone_global_pose(actor.bones[0])
			var state=Fall.new().begin(actor,self,e.vel,Vector3.ZERO,job*14+2,job,int(i>=5))
			var gear=state.gear
			kits[gear.tag]=true
			state.touch.connect(contact)
			cues.clear()
			var last=state.center()
			var history=[]
			for frame in 480:
				state.advance(1./60.)
				if frame%6==0 or state.finished: minimum=minf(minimum,gaps(state))
				if gear.loop and gear.free:
					span=maxf(span,gear.body.point.distance_to(gear.loop.mount(state.support.frame[2])))
				var now=state.center()
				if frame>4: fastest=maxf(fastest,now.distance_to(last)*60.)
				last=now
				if frame in [23,53,89]:
					history.append([now,gear.body.frame(),state.support.frame[4]])
				if state.finished: break
			if state.finished:
				settled+=1
				supports=mini(supports,state.support.planted)
			if cues.count("weight")==1 and cues.count("shift")==1 and "sleeve" in cues: good_sound+=1
			if not map:
				var c=state.center()
				center=Vector2(c.x,c.z)+Vector2(.31,.12)
				map=2
				var heard=cues.size()
				state.settle()
				state.advance(1./60.)
				drop=maxf(drop,c.y-state.center().y)
				state.advance(6.)
				height_lost=minf(height_lost,c.y-state.center().y)
				if state.finished and cues.size()==heard and gaps(state)>-.015: rolls+=1
			state.rewind()
			if not tr.is_equal_approx(actor.rig.get_bone_global_pose(actor.bones[0])) or gear.piece.top_level:
				expect(false,"Restore precise entry pose")
			if map==1:
				var again=Fall.new().begin(actor,self,e.vel,Vector3.ZERO,job*14+2,job,int(i>=5))
				for frame in 135:
					again.advance(1./90.)
					if frame in [35,80,134]:
						var sample=history.pop_front()
						if again.center().is_equal_approx(sample[0]) and again.gear.body.frame().is_equal_approx(sample[1]) and again.support.frame[4].is_equal_approx(sample[2]):
							exact+=1
				again.rewind()
			map=0
		model.free()
	print("Surfaces x80, rest ",settled," min supports ",supports," gap ",minimum," torso speed ",fastest," sound ",good_sound," reach ",span)
	print("Craters x16, first step ",drop," height loss ",height_lost," quiet ",rolls," rate matches ",exact)
	expect(settled==80 and supports>=3 and minimum>-.012,"four duties and all reflections share real clothed contacts")
	expect(fastest<8.3 and span<.86 and kits.size()==8,"motion, all eight load shapes and sling reach stay bounded")
	expect(good_sound==80,"once-only body and sleeve cues")
	expect(rolls==16 and drop<.04 and height_lost>.60,"new excavation lowers a resting pose without snap or repeated sound")
	expect(exact==48,"same centre, head and kit at 60 and 90 Hz")


func ground_material():
	var e=Spray.new()
	root.add_child(e)
	rain=self
	soil=.0
	e.cast_contact(self,Vector2.ZERO,.67,.146,0,.0)
	var ok=e.serial==0
	soil=1.
	for kind in [0,1,2,3]:
		water=.06 if kind==2 else .0
		var weather=[1,2,2,3][kind]
		var index=e.cursor
		e.cast_contact(self,Vector2.ZERO,.67,.146,weather,.0)
		ok=ok and e.cursor==index+3
		# The dummy renderer does not provide readback. Test pool
		# allocation and wet routes here, and colour in Vulkan replays.
	soil=.0
	e.cast_contact(self,Vector2.ZERO,.67,.03,3,.0)
	ok=ok and e.serial==13
	expect(ok,"dry concrete stays clear, grass, mud, water and snow throw particles")
	rain=null
	soil=1.
	e.free()


func scenario():
	var game=Match.new()
	game.setup(CONFIG,true)
	game.entities.clear()
	var player=game.players[0]
	var e=game.create(player,0,false,Vector2.ZERO,.344)
	e.vel=Vector2(.0,-1.4)
	var company=Company.new()
	root.add_child(company)
	company.setup(game,null,self,[art,art])
	company.place(1.)
	var field=company.fallen
	var group=company.roots[e.id]
	for k in 4: company.pose_subject(e.id,1./30.,k/30.,3.)
	var before=group.members.duplicate()
	var first=before[1]
	var follow=before[2]
	var pose=first.rig.get_bone_global_pose(first.bones[0])
	var world=first.global_transform
	var hit=first.global_position+Vector3.UP
	var team=player.credits
	game.sandbox.impact=0
	for i in 2:
		game.sandbox.fire(game,e.pos,e.id,0,hit)
		game.flush_sandbox()
		game.events.clear()
		company.snapshot(false)
		if not i:
			expect(field.entries.is_empty() and e.count==before.size(),"surviving hit preserves strength")
			expect(first.startle and first.startle.get_script()==preload("res://code/people/recover.gd") and
					not follow.startle,"surviving contact reaches only the picked member")
	company.snapshot(false)
	company.place(1.)
	company.pose_subject(e.id,.0,.0,2.)
	var ready=e.count==4 and field.entries.size()==1 and group.members.size()==4
	expect(ready,"held hits and duplicate snapshots transfer one visible member")
	if not ready:
		company.free()
		return
	var entry=field.entries[0]
	expect(follow.startle and follow.startle.start>.0,"survivors react to the nearby loss")
	expect(entry.actor==first and first.global_transform.is_equal_approx(world) and
			first.rig.get_bone_global_pose(first.bones[0]).is_equal_approx(pose) and
			not first.has_meta("member") and first.get_parent()==field,"same actor and displayed pose leave the selection")
	expect(company.subject(e.id,follow.carriage).is_equal_approx(follow.global_position+Vector3.UP*1.06) and
			group.members==[before[0],before[2],before[3],before[4]],"surviving identities, slots and follow camera")
	field.advance(.0,Vector3.ZERO)
	expect(entry.time==.0 and not entry.gear.free,"hold cannot start a fall")
	field.advance(1./30.,Vector3.ZERO)
	expect(is_equal_approx(entry.time,1./30.),"one Sandbox frame is two body steps")
	field.advance(5.,Vector3.ZERO)
	var start=entry.center()
	center=Vector2(start.x,start.z)
	map=2
	company.settle(center+Vector2(40.,.0),2.)
	expect(entry.finished,"remote soil edit does not wake a resting pose")
	company.settle(center,2.)
	field.advance(6.,Vector3.ZERO)
	expect(entry.finished and entry.center().y<start.y-.45,"field excavation wakes the local pose")
	game.sandbox.impact=2
	game.sandbox.fire(game,e.pos,e.id,0,hit)
	game.flush_sandbox()
	for event in game.events:
		if event.type=="lost": company.lost(event)
	game.events.clear()
	company.snapshot(false)
	var styles={}
	for take in field.entries: styles[take.take]=true
	expect(not game.entities.has(e.id) and not company.roots.has(e.id) and
			field.entries.size()==before.size() and player.credits==team and styles.size()>1,
			"whole outdoor loss stays visual, no extra map entity or cash")
	map=0
	field.advance(.0,Vector3(500.,1.,.0))
	expect(not first.visible,"distant presentation culling")
	field.advance(.0,Vector3.ZERO)
	expect(first.visible,"return to same resting performer")
	var hidden=game.create(player,0,false,Vector2.ZERO,.0)
	company.snapshot(false)
	company.place(1.)
	company.pose_subject(hidden.id,.033,.1,4.)
	hidden.visible=false
	game.damage(hidden,hidden.max_hp*.47)
	company.snapshot(false)
	hidden.visible=true
	company.snapshot(false)
	company.place(1.)
	company.pose_subject(hidden.id,.033,.1,4.)
	company.frames[hidden.id].room=17
	hidden.room=17
	game.damage(hidden,hidden.max_hp*.31)
	company.snapshot(false)
	expect(field.entries.size()==before.size(),"hidden and indoor changes never transfer an outdoor performer")
	hidden.room=0
	company.frames[hidden.id].room=0
	# Move past the old destructive cap, then force distance and skinning
	# budget transitions both ways while preserving the pose and its kit.
	var full=first.body.mesh
	var pack=first.rucksack.mesh
	for i in 8:
		var next=game.create(player,0,false,Vector2(float(i)*4.,15.),.0)
		company.snapshot(false)
		company.place(1.)
		company.pose_subject(next.id,.033,.0,4.)
		company.lost({building=false,kind=0,id=next.id})
		game.entities.erase(next.id)
		company.snapshot(false)
	field.advance(7.,Vector3.ZERO)
	field.advance(.0,Vector3.ZERO)
	var active=0
	var all_alive=field.entries.size()==45 and field.moving.is_empty()
	for item in field.entries:
		all_alive=all_alive and is_instance_valid(item.actor) and not item.actor.is_queued_for_deletion()
		if not item.detail: active+=1
	expect(all_alive and active==field.NEAR_LIMIT,"nearly fifty remain after the near skin budget fills")
	var final=entry.center()
	var kit=entry.gear.piece.global_transform
	field.advance(.0,Vector3(91.,.0,.0))
	var middle=first.body.mesh.surface_get_array_len(0)
	expect(entry.detail==1 and middle<9000 and first.visible,"lighter skinned uniform at distance")
	field.advance(.0,Vector3(252.,.0,.0))
	expect(entry.detail==2 and first.visible and first.body.mesh.surface_get_array_len(0)<middle and
			first.rucksack.mesh!=pack,"formation-scale poses and packs stay in view")
	field.advance(.0,Vector3(512.,.0,.0))
	expect(not first.visible and entry.center()==final and entry.gear.piece.global_transform==kit,
			"culling preserves settled pose and gear exactly")
	map=0
	company.settle(center,2.)
	company.settle(center,2.)
	expect(field.moving.size()==before.size(),"only the edited patch wakes and wakes once")
	field.advance(6.,Vector3(512.,.0,.0))
	field.advance(.0,Vector3.ZERO)
	expect(first.visible and first.body.mesh==full and first.rucksack.mesh==pack and
			field.entries.size()==45 and entry.center().y>final.y+.45 and entry.finished,
			"restoring soil off camera keeps the original member, pack and full-detail mesh")
	var quick=game.create(player,0,false,Vector2(-40.,-12.),.12)
	company.snapshot(false)
	company.lost({building=false,kind=0,id=quick.id})
	expect(field.entries.size()==50 and field.entries.back().center().x< -37.,
			"loss on the first displayed tick stays at its spawn")
	company.free()


func _run():
	Book.configure()
	ground_material()
	landing()
	scenario()
	await process_frame
	print("END failures=",failures)
	quit(int(failures>0))
