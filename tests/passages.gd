extends SceneTree
# [FICTIONAL] Occupation in the match and in F4 uses the same section rig.
# Check the continuous walk, stairs, doorway, visibility and release cases.
const Gather=preload("res://code/rays/scene.gd")
const Company=preload("res://code/company.gd")
const Site=preload("res://code/site_study.gd")
const Hamlet=preload("res://code/hamlet.gd")
const Match=preload("res://code/match.gd")
const Book=preload("res://code/book.gd")
const Passage=preload("res://code/hamlet/passage.gd")
const People=preload("res://code/people.gd")
const Column=preload("res://code/column.gd")
var failures=0
var company
var sim
var camera
var hamlet
var people
var _artists=[]
var terrain

func expect(ok,label):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",label)

func height(p): return p.x*.012+p.y*.009
func tread_height(p): return height(p)
func stamp(_p,_r,_d): pass
func _initialize(): call_deferred("exercise")

func shutters():
	var homes={}
	for region in Hamlet.Streets.COLLECTIONS:
		for key in region: homes[key]=true
	for id in 5: homes["station%d"%id]=true
	var hinged=0
	var bays=0
	var valid=true
	for key in homes:
		if key=="station4": continue
		var mesh=load(Hamlet.DATA+key+".res")
		var arrays=mesh.surface_get_arrays(0)
		var points=arrays[Mesh.ARRAY_VERTEX]
		var uv=arrays[Mesh.ARRAY_TEX_UV2]
		var door=0
		var glass=0
		var gate=0
		for i in points.size():
			if uv[i].y==9.: door+=1
			if uv[i].y==10.: glass+=1
			if uv[i].y==3.: gate+=1
		if mesh.has_meta(&"hinge"):
			var hinge=mesh.get_meta(&"hinge")
			valid=valid and door>=32 and glass>=4 and hinge.x>.38 and hinge.y<0.
			hinged+=1
		elif gate>=4: bays+=1
		else: valid=false
	expect(valid and hinged==18 and bays==3,"hinges and glass on %d fronts, operable gates on %d bays"%[hinged,bays])

func visit(index,faction):
	var site=Site.new()
	root.add_child(site)
	var pos=Vector2(17.,-11.)
	site.setup(self,index,4,faction,pos,.47)
	var inbound=false
	var outbound=false
	var full=false
	var done=false
	var ok=true
	var opened=false
	var held=false
	var walkers=site.party.members
	var maximum=0.
	var fastest=-1
	var narrow=0.
	var closest=INF
	var positions={}
	for tick in 288:
		var time=tick/24.
		site.pose(self,time,1./24.,time)
		var path=site.passage
		opened=opened or path.open>.96
		if time<6.:
			if path.passed>0 and path.passed<walkers.size(): inbound=true
			full=full or (path.finished and path.passed==walkers.size() and is_zero_approx(path.open))
		else:
			if path.passed>0 and path.passed<walkers.size(): outbound=true
			done=done or (path.finished and path.passed==walkers.size() and is_zero_approx(path.open))
		var seen=[]
		for actor in walkers:
			if not actor.visible:
				positions.erase(actor)
				continue
			var p=actor.location
			if actor in positions and p.distance_to(positions[actor])>maximum:
				maximum=p.distance_to(positions[actor])
				fastest=tick
			positions[actor]=p
			var delta=p-site.room.threshold
			var depth=delta.dot(site.room.front)
			if absf(depth)<.35:
				narrow=maxf(narrow,absf(delta.cross(site.room.front)))
				ok=ok and path.open>.86 and absf(actor.ground-path.landing)<.04
			for other in seen: closest=minf(closest,p.distance_to(other))
			seen.append(p)
			ok=ok and actor.global_transform.is_finite()
		if tick==54:
			var pose=walkers[0].global_transform
			var door=path.open
			site.pose(self,time,0.,time)
			held=walkers[0].global_transform==pose and path.open==door
	ok=ok and inbound and outbound and opened and full and done and held
	print("Site ",index," force ",faction," max step ",maximum," at ",fastest," clearance ",narrow," closest ",closest," status ",[inbound,outbound,opened,full,done,held,ok])
	expect(ok and maximum<.194 and narrow<.31 and closest>.37,"continuous threshold, slots and paused pose %d / %d"%[index,faction])
	site.free()

func real_match():
	var unit=sim.entities[3]
	var id=2
	var room=sim.quarters.rooms[id]
	var actor=company.frames[unit.id]
	var accepted=sim.shelter(unit.id,"enter",id)==""
	expect(accepted and Passage.aligned(room,unit.dest),"first clear reservation prefers the front of the actual barracks")
	unit.pos=unit.dest
	company.snapshot()
	company.place(1.)
	company.pose_subject(unit.id,1./30.,.1,4.)
	expect(not actor.node.muster.is_finite(),"arrival releases the initial spread even on a first camera visit")
	var people_before=actor.node.members.duplicate()
	sim.quarters.advance(sim,unit)
	company.snapshot()
	company.place(1.)
	var real=actor.passage!=null
	for i in 168: company.pose_subject(unit.id,1./30.,.1+i/30.,4.)
	for person in people_before: real=real and person.visible==(person==people_before[0])
	var window=actor.room_view
	expect(real and actor.passage==null and unit.room==id and room.occupant==unit.id and window and window.member==people_before[0],"actual section walks inside, leaving one original member visible through the sash")
	company.pose_subject(unit.id,1./30.,5.71,58.)
	var held=actor.room_view==window
	company.pose_subject(unit.id,1./30.,5.75,60.)
	var faded=window and window.closed and not actor.room_view and not people_before[0].visible
	company.pose_subject(unit.id,1./30.,5.8,51.)
	var stayed=not actor.room_view
	company.pose_subject(unit.id,1./30.,5.85,48.)
	expect(held and faded and stayed and actor.room_view and actor.room_view!=window and actor.room_view.member==people_before[0],"retain to 58, retire beyond it and reopen only at 48 with the same walker")
	window=actor.room_view
	expect(sim.shelter(unit.id,"leave")=="" and not unit.room,"departure keeps the live control immediate")
	company.snapshot()
	company.place(1.)
	real=actor.passage!=null
	for i in 160: company.pose_subject(unit.id,1./30.,6.+i/30.,4.)
	for person in people_before: real=real and person.visible and person in actor.node.members
	expect(real and actor.passage==null and room.occupant==0 and window and window.closed and not actor.room_view,"same section members come back out and the room retires")
	sim.shelter(unit.id,"enter",id)
	unit.pos=unit.dest
	sim.quarters.advance(sim,unit)
	company.snapshot()
	company.place(1.)
	for i in 32: company.pose_subject(unit.id,1./30.,12.+i/30.,4.)
	var prior=actor.passage
	unit.visible=false
	company.snapshot()
	expect(prior!=null and prior.open==0. and not actor.node.visible and actor.passage==null,"losing visibility retires the performance and closes the entry")
	unit.visible=true
	company.snapshot()
	company.place(1.)
	company.pose_subject(unit.id,1./30.,13.6,4.)
	var inside=actor.room_view
	expect(actor.passage==null and inside,"regaining visibility shows the occupant without replaying the arrival")
	unit.visible=false
	company.snapshot()
	expect(inside and inside.closed and not actor.room_view and not company.roots[id].has_meta(&"sash_owner"),"lost visibility closes the opening even while the building stays visible")
	unit.visible=true
	company.snapshot()
	company.place(1.)
	company.pose_subject(unit.id,.0,13.6,4.)
	inside=actor.room_view
	sim.quarters.remove(sim,id)
	company.snapshot()
	company.place(1.)
	company.pose_subject(unit.id,1./30.,13.7,4.)
	expect(inside and inside.closed and not actor.room_view and actor.passage==null and not unit.room and actor.node.members[0].visible,"evacuation closes the room and bypasses a lost doorway")

func shade_motion():
	# The same opening is used by the visible doorway, the independently
	# collected shadow geometry and the first frame of a loose panel.
	var scene=Gather.new()
	for index in [1,2]:
		var site=Site.new()
		root.add_child(site)
		site.setup(self,index,4,1,Vector2(13.,-23.),.37)
		site.pose(self,1.14,1./30.,1.14)
		var node=site.piece
		var amount=Passage.open_at(node)
		var rays=[]
		scene._architecture(rays,node,false)
		var moving=0
		var match_pose=true
		for item in rays:
			var local=node.global_transform.affine_inverse()*item.pose
			if local.is_equal_approx(Transform3D.IDENTITY): continue
			moving+=1
			if index==1:
				var at=node.mesh.get_meta(&"hinge")
				var pivot=Vector3(at.x,0.,at.y)
				match_pose=match_pose and (local*pivot).distance_to(pivot)<.0001 and absf(local.basis.get_euler().y-amount*1.48)<.00001
			else:
				match_pose=match_pose and local.basis.y.y<.5 and local.origin.y>2.5
		expect(match_pose and amount>.94 and moving==1,"the moving shadow follows the entrance on site %d"%index)
		var key="station%d"%index
		hamlet.panels.prime(key)
		var start=hamlet.panels.release(node,1.14,hamlet.Pieces.FRONT,1.,-1.,.79)
		site.passage.stop()
		expect(start and Passage.open_at(node)==0. and is_equal_approx(hamlet.panels.active.back().entry,amount),"detached front retains its opening when the live entrance is gone %d"%index)
		hamlet.panels.update(3.)
		site.free()

func walk_in(unit,id):
	if sim.shelter(unit.id,"enter",id)!="": return false
	unit.pos=unit.dest
	company.snapshot()
	company.place(1.)
	# Bring the field section up to its approach before crossing.
	for person in company.roots[unit.id].members: person.waiting=true
	company.pose_subject(unit.id,1./30.,15.,9.)
	sim.quarters.advance(sim,unit)
	company.snapshot()
	company.place(1.)
	return unit.room==id

func mixed_orders():
	var unit=sim.entities[3]
	var actor=company.frames[unit.id]
	var p=sim.starts[0]-sim.starts[0].normalized()*49.
	var house=hamlet.furnish("lime",p,.68,height(p))
	var span=house.mesh.get_meta("plot")
	var face=Vector2.UP.rotated(-house.rotation.y)
	hamlet.register_lot(house,Rect2(p-span*.5,span),face,false)
	var id=sim.quarters.at(p)
	var room=sim.quarters.rooms[id]
	unit.pos=p+face*(span.y*.5+11.)
	var occupied=walk_in(unit,id)
	expect(id<0 and occupied and actor.passage and actor.passage.site==house,"a street address uses the entrance on the furnished house")
	if not actor.passage: return
	var ok=sim.shelter(unit.id,"fortify")==""
	var eye=Vector3(p.x,8.,p.y)
	var signs=company.garrisons
	signs.sync(sim,self,people,.03,15.,eye,company.frames)
	expect(ok and signs.signs.has(id) and not signs.signs[id].delivery,"the working pair is not duplicated during arrival")
	var visible={}
	for i in 180:
		company.pose_subject(unit.id,1./30.,15.+i/30.,9.)
		if actor.passage and actor.passage.passed==2: break
	for person in actor.node.members:
		if person.visible: visible[person]=person.global_transform
	signs.sync(sim,self,people,.03,18.,eye,company.frames)
	expect(visible.size()==unit.count-2 and signs.signs[id].delivery,"the first two arrivals can start the exterior work")
	var scene=Gather.new()
	scene._eye=eye
	scene._neighborhood(hamlet)
	scene._frontages()
	expect(scene._fronts.size()==1 and scene.instances.size()==2,"one moving civilian leaf and the rest of the house cast separate shadows")
	var leave=sim.shelter(unit.id,"leave")==""
	company.snapshot()
	company.place(1.)
	company.pose_subject(unit.id,.0,18.,9.)
	ok=leave and actor.passage and not actor.passage.traveling_in and actor.passage.open>.96
	for person in visible:
		ok=ok and person.visible and person.global_transform.is_equal_approx(visible[person])
	expect(ok,"cancelling with members in the doorway preserves their exact world poses")
	signs.sync(sim,self,people,.03,18.,eye,company.frames)
	var path=actor.passage
	var biggest=.0
	for i in 170:
		company.pose_subject(unit.id,1./30.,18.+i/30.,9.)
		for person in actor.node.members:
			if not person.visible: continue
			if person in visible: biggest=maxf(biggest,visible[person].origin.distance_to(person.global_position))
			visible[person]=person.global_transform
	expect(path.finished and path.elapsed<5.6 and path.passed==unit.count and visible.size()==unit.count and biggest<.22 and not signs.signs[id].delivery,"the whole party turns back without a jump or duplicate worker")
	scene.instances.clear()
	scene._frontages()
	expect(scene.instances.size()==1,"a closed house returns to one cached shadow")
	occupied=walk_in(unit,id)
	for i in 180: company.pose_subject(unit.id,1./30.,24.+i/30.,9.)
	var crew=actor.node.members
	var reserved=room.working and actor.room_view and actor.room_view.member==crew[2] and not crew[0].visible and not crew[1].visible
	var original_count=actor.sample.count
	actor.sample.count=2
	company.pose_subject(unit.id,1./30.,29.98,9.)
	var hidden=not actor.room_view and not crew[2].visible and not house.has_meta(&"sash_owner")
	actor.sample.count=original_count
	company.pose_subject(unit.id,1./30.,29.99,9.)
	expect(reserved and hidden and actor.room_view and actor.room_view.member==crew[2],"reserve both porters while fortifying and close the window when nobody else is left")
	room.progress=.99999
	sim.quarters.advance(sim,unit)
	company.pose_subject(unit.id,1./30.,30.,9.)
	expect(not room.working and actor.room_view and actor.room_view.member==crew[0] and not crew[2].visible,"when work ends a porter can return inside")
	leave=sim.shelter(unit.id,"leave")==""
	company.snapshot()
	company.place(1.)
	path=actor.passage
	# A move around the side of the building before the last person has
	# emerged should never turn someone back through the closed door.
	unit.vel=-face*2.6
	for i in 155:
		unit.pos+=unit.vel/30.
		company.snapshot()
		company.place(1.)
		company.pose_subject(unit.id,1./30.,30.+i/30.,9.)
		if not actor.passage: break
	expect(occupied and leave and path.finished and path.passed==unit.count and path.elapsed<5.1 and not house.has_meta(&"entry_motions"),"a follow-up move releases the whole section beyond the steps")
	unit.vel=Vector2.ZERO
	unit.pos=p+face*(span.y*.5+11.)
	occupied=walk_in(unit,id)
	for i in 35: company.pose_subject(unit.id,1./30.,36.+i/30.,9.)
	sim.ground._block(Rect2(room.threshold+face*3.,face*9.).abs().grow(.52))
	leave=sim.shelter(unit.id,"leave")==""
	company.snapshot()
	company.place(1.)
	company.pose_subject(unit.id,1./30.,37.3,9.)
	expect(occupied and leave and unit.pos==unit.door and not Passage.aligned(room,unit.door) and not actor.passage and actor.node.members[0].location.distance_to(unit.pos)<2.,"blocked frontage falls back to a clear exit without walking through masonry")

# [FICTIONAL] A visible loss on the apron belongs to the displayed
# walker, even while the room flag already says "inside" or "outside".
func losses():
	var id=2
	var room=sim.quarters.rooms[id]
	var unit=sim.create(sim.players[0],0,false,room.threshold+room.front*5.,room.yaw)
	company.snapshot()
	company.place(1.)
	var actor=company.frames[unit.id]
	var field=company.fallen
	var arrived=walk_in(unit,id)
	expect(arrived and actor.passage!=null,"the near section takes the stairs")
	var start=field.entries.size()
	for pass_id in 2:
		if pass_id:
			expect(sim.shelter(unit.id,"leave")=="","leave with remaining members")
			company.snapshot()
			company.place(1.)
		var path=actor.passage
		var lost=null
		var kept=null
		var valid=true
		if not path:
			expect(false,"passage still available")
			break
		for tick in 198:
			company.pose_subject(unit.id,1./30.,16.+pass_id*7.+tick/30.,4.)
			if not lost:
				for person in actor.node.members:
					if person.waiting or not person.is_visible_in_tree(): continue
					var depth=path.outward.dot(person.location-path.door)
					if depth<.13 or depth>.95: continue
					lost=person
					sim.damage(unit,unit.max_hp*.228,person.global_position+Vector3.UP)
					company.snapshot()
					company.place(1.)
					if field.entries.size()>start+pass_id: kept=field.entries.back()
					break
			if kept:
				valid=valid and kept.actor==lost and kept.threshold==path.steps and lost.is_visible_in_tree()
				for item in path.line:
					valid=valid and item.person!=lost and actor.node.members[item.k]==item.person
			field.advance(1./30.,Vector3(unit.pos.x,4.,unit.pos.y))
		expect(kept!=null and valid and kept.finished and actor.passage==null and path.finished and path.passed==unit.count and not lost in actor.node.members,"stairs retain the original actor and release the other walkers %d"%pass_id)
		if kept:
			var c=kept.center()
			var foot=Vector2(c.x,c.z)
			var level=path.height(foot)
			expect(path.outward.dot(foot-path.door)>.128 and c.y>level-.07 and c.y<level+.8,"the resting pose clears the door and rests on the built steps %d"%pass_id)
	expect(field.entries.size()==start+2 and unit.count==unit.spec.count-2 and not room.occupant,"both losses persist after the room empties")
	sim.entities.erase(unit.id)
	company.snapshot()

func exercise():
	Book.configure()
	shutters()
	sim=Match.new()
	sim.setup({faction=0,region=0,weather=1,light=1,seed=17091,players=2,ffa=false})
	terrain=self
	hamlet=Hamlet.new()
	hamlet._terrain=self
	hamlet._sim=sim
	hamlet._material.shader=Hamlet.Masonry
	root.add_child(hamlet)
	company=Company.new()
	root.add_child(company)
	people=People.new()
	var column=Column.new()
	_artists=[people,people,column,column,null,null,null,null,null,column]
	company.setup(sim,hamlet,self,_artists)
	expect(company.roots[3].muster==sim.entities[3].pos,"assemble around the current starting point")
	camera=Camera3D.new()
	root.add_child(camera)
	camera.position=Vector3(17.,4.,-17.)
	for index in 5:
		for faction in ([0,1,2,3] if index==1 else [index%4]): visit(index,faction)
	shade_motion()
	losses()
	real_match()
	mixed_orders()
	company.free()
	hamlet.free()
	camera.free()
	print("END failures=",failures)
	quit(1 if failures else 0)
