extends SceneTree
# [FICTIONAL] Integration of actual work sites, registration, occupation and removal.
const Book = preload("res://code/book.gd")
const Match = preload("res://code/match.gd")
const Company = preload("res://code/company.gd")
const Hamlet = preload("res://code/hamlet.gd")
const People = preload("res://code/people.gd")
const Column = preload("res://code/column.gd")
const Reticle = preload("res://code/reticle.gd")
const Gather = preload("res://code/rays/scene.gd")
var failures = 0

func expect(ok,label):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",label)
func height(_p): return 0.
var dug=.0
func cut_depth(_p): return .0
func dig(_p,_yaw,share): dug+=share
func stamp(_p,_r,_d): pass
func _initialize(): call_deferred("exercise")

func exercise():
	Book.configure()
	var sim = Match.new()
	sim.setup({faction=0,region=0,weather=1,light=1,seed=17091,players=2,ffa=false})
	var site = Hamlet.new()
	site._terrain = self
	site._sim = sim
	site._material.shader = Hamlet.Masonry
	root.add_child(site)
	var company = Company.new()
	root.add_child(company)
	var people = People.new()
	var fleet = Column.new()
	company.setup(sim,site,self,[people,people,fleet,fleet,null,null,null,null,null,fleet])
	var cam = Camera3D.new()
	root.add_child(cam)
	var home = sim.starts[0]
	cam.position=Vector3(home.x+20.,10.,home.y+20.)
	var rule = {camera=cam,terrain=self,sim=sim}
	var sight = Reticle.new()
	root.add_child(sight)
	sight.setup(rule)
	var plot = sim.entities[2].pos
	cam.look_at(Vector3(plot.x,2.,plot.y))
	var aim = cam.unproject_position(Vector3(plot.x,2.,plot.y))
	expect(sight.room_at(aim,plot)==2,"oblique ray picks barracks")
	var f = -home.normalized()
	var outside = home+f*49.
	var number = sim.quarters.register_room(Rect2(outside-Vector2(4.,3.),Vector2(8.,6.)),.68)
	cam.look_at(Vector3(outside.x,2.,outside.y))
	aim=cam.unproject_position(Vector3(outside.x,2.,outside.y))
	expect(sight.room_at(aim,outside)==number,"roof click resolves visible civilian address")
	var unit = sim.entities[3]
	unit.pos=outside+Vector2(9.,0.)
	expect(sim.shelter(unit.id,"enter",number)=="","reserve neutral house")
	expect(sim.shelter(unit.id,"enter",number)!="","only one reservation")
	unit.pos=unit.dest
	sim.quarters.advance(sim,unit)
	expect(unit.room==number and sim.shelter(unit.id,"fortify")=="","neutral occupation and reinforcement")
	var dressing=company.garrisons
	for tick in 33: sim.quarters.advance(sim,unit)
	dressing.sync(sim,self,people,.034,1.,cam.global_position)
	var half=dressing.signs[number]
	var worked=half.stage
	expect(half.delivery and half.delivery.crew.members.size()==2 and worked>0. and worked<1.,"occupied job presents two carriers")
	unit.visible=false
	dressing.sync(sim,self,people,.034,1.,cam.global_position)
	expect(not half.delivery,"hidden occupancy doesn't reveal the crew")
	unit.visible=true
	dressing.sync(sim,self,people,.034,1.,cam.global_position)
	expect(half.delivery and sim.shelter(unit.id,"leave")=="","crew resumes on reveal before an early exit")
	dressing.sync(sim,self,people,.034,1.,cam.global_position)
	expect(not half.delivery and half.stage==worked,"early departure keeps the partial courses without workers")
	expect(sim.shelter(unit.id,"enter",number)=="","reserve the unfinished exterior again")
	unit.pos=unit.dest
	sim.quarters.advance(sim,unit)
	for tick in 3: sim.quarters.advance(sim,unit)
	dressing.sync(sim,self,people,.034,1.2,cam.global_position)
	expect(half.delivery and half.stage>worked,"return resumes the existing work")
	# Preserve the crew through the visible change of duty.
	var entrance=MeshInstance3D.new()
	entrance.position=Vector3(outside.x,.0,outside.y)
	root.add_child(entrance)
	site.entrances[number]=entrance
	var actors=half.delivery.crew
	for tick in 180:
		sim.quarters.advance(sim,unit)
		dressing.sync(sim,self,people,1./30.,1.2+tick/30.,cam.global_position,null,company._doorway)
		if half.returning: break
	expect(half.returning and half.returning.crew==actors and not half.delivery and dressing.reserved(number),"the same carriers start home before the room can reuse them")
	unit.visible=false
	dressing.sync(sim,self,people,.034,7.,cam.global_position,null,company._doorway)
	expect(not dressing.reserved(number) and not entrance.has_meta(&"entry_motions"),"loss of visibility retires the crew and its door motion")
	unit.visible=true
	dressing.sync(sim,self,people,.034,7.04,cam.global_position,null,company._doorway)
	expect(not half.delivery and not half.returning,"revealing a completed room never recreates the delivery")
	site.entrances.erase(number)
	entrance.free()
	expect(company.garrisons.signs[number].stage==1. and company.garrisons.signs[number].parts.size()==4,"four visible courses assembled")
	var scene=Gather.new()
	scene._eye=cam.global_position
	var cover=company.garrisons.signs[number]
	cover.stage=.42
	scene._cover(company.garrisons)
	var courses=scene.instances.size()
	expect(courses>4 and courses<72,"only reached courses contribute to rays during stacking")
	scene.instances=[]
	cover.stage=1.
	scene._cover(company.garrisons)
	expect(scene.instances.size()==4,"finished rows reuse a single shape per stretch")
	expect(sim.shelter(unit.id,"leave")=="" and sim.quarters.rooms[number].progress==1.,"completed works remain on departure")
	sim.quarters.remove(sim,number)
	company.garrisons.sync(sim,self)
	expect(company.garrisons.signs.is_empty(),"demolition frees exterior dressing")
	scene.instances=[]
	scene._cover(company.garrisons)
	expect(scene.instances.is_empty(),"no retired cover in shadow scene")
	for k in range(1,9):
		var building = sim.create(sim.players[0],k,true,home+f*26.,.1)
		building.progress=.32
		company.snapshot()
		company.place(1.)
		company.animate(cam,.034,3.,0)
		var node=company.roots[building.id]
		var work = node.worksite
		if k==5: expect(is_equal_approx(dug,.6),"Partial construction emits three fifths of the terrain cut")
		expect(work.crew.members.size()==(2 if k<=4 else 1) and work.props.size()==([0,9,9,9,6,0,0,0,0][k]),"crews and temporary scenery at site "+str(k))
		scene.instances=[]
		scene._building(node)
		var count = scene.instances.size()
		var uploads=scene.additions.size()
		scene.instances=[]
		scene._building(node)
		expect(scene.instances.size()==count and scene.additions.size()==uploads and count>0,"repeat lighting gather reuses site geometry "+str(k))
		if k==2:
			var stagepiece=work.props[0]
			var timings=scene._furniture[stagepiece.mesh]
			var first=1.
			for segment in timings: first=minf(first,segment.start)
			scene.instances=[]
			scene._install(stagepiece,first-.001)
			scene._install(stagepiece,1.)
			expect(scene.instances.is_empty(),"scaffold invisible before erection and after removal")
			scene._install(stagepiece,first)
			var lift=stagepiece.global_transform*Vector3(0.,.21,0.)
			expect(not scene.instances.is_empty() and scene.instances[0].pose.origin.distance_to(lift)<.0001,"light follows installation lift")
			scene.instances=[]
			scene._install(stagepiece,.54)
			var full=scene.instances.size()
			expect(full>5 and full<=timings.size(),"middle of scaffold sequence is assembled")
			scene.instances=[]
			work.stock.hide()
			scene._install(work.stock,.54)
			expect(scene.instances.is_empty(),"hidden board at rack cannot cast duplicate shadow")
			work.stock.show()
			scene._install(work.stock,.54)
			expect(scene.instances.size()==1,"replacement board contributes once")
		var before = work.crew.members[0].transform
		company.animate(cam,0.,3.,0)
		expect(before==work.crew.members[0].transform,"pause freezes site "+str(k))
		for tick in 20: company.animate(cam,.034,3.+tick*.034,0)
		expect(before!=work.crew.members[0].transform,"crew in motion "+str(k))
		building.progress=1.
		company.snapshot()
		company.place(1.)
		company.animate(cam,.034,4.,0)
		expect(not node.worksite and work.is_queued_for_deletion(),"completion releases site "+str(k))
		if k==5:
			expect(is_equal_approx(dug,1.),"Repeated drawing never deepens the completed channel")
			var room=sim.quarters.rooms[building.id]
			room.progress=.5
			company.garrisons.show_work(room,self,0)
			scene.instances=[]
			scene._cover(company.garrisons)
			expect(scene.instances.size()==15,"The sloped banks contribute only their placed sacks to rays")
			room.progress=1.
			company.garrisons.show_work(room,self,0)
			scene.instances=[]
			scene._cover(company.garrisons)
			expect(scene.instances.size()==29,"The finished banks have individual shadow transforms")
	var valid=true
	var triangles=0
	for upload in scene.additions:
		var n=upload.vertices.size()
		if n<3 or upload.indices.size()%3!=0: valid=false
		for idx in upload.indices:
			if idx<0 or idx>=n: valid=false
		triangles+=upload.indices.size()/3
	expect(valid and triangles>0,"valid ray geometry for %d shapes and %d triangles"%[scene.additions.size(),triangles])
	root.remove_child(sight)
	sight.free()
	company.free()
	site.free()
	cam.free()
	quit(failures)
