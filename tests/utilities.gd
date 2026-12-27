extends SceneTree
# [FICTIONAL] The test landscape bends under the posts. Exercise the
# current mesh at every click and the local art clock at every pause.
const Match=preload("res://code/match.gd")
const Hamlet=preload("res://code/hamlet.gd")
const Cards=preload("res://code/desk/cards.gd")
const Fixtures=Hamlet.Furniture
var village
var manager
var cuts=PackedVector2Array()
var failures=0
var _incline=.027

func expect(ok,label):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",label)

func height(p:Vector2):
	var h=p.x*_incline-.0173*p.y
	for hole in cuts:
		var d=p.distance_to(hole)
		if d<3.47: h-=.452*(1.-smoothstep(.51,2.16,d))-.084*exp(-7.*(d-2.39)**2)
	return h

func _initialize(): call_deferred("exercise")

func _trace(target:Vector3,eye:Vector3):
	var out={eye=eye,dir=eye.direction_to(target),nearest=eye.distance_squared_to(target)*1.03,id=1,lot=1,
		contact=Vector3.INF,skin=Vector3.ONE,pos=Vector2.INF}
	manager.pick(out)
	return out

func _mounted(link) -> bool:
	var a=manager.items[link.ends[0]]
	var b=manager.items[link.ends[1]]
	var x=Fixtures.points(a.key,a.home)
	var y=Fixtures.points(b.key,b.home)
	var correct=link.count>=18 and link.draw.multimesh.instance_count==link.count*3
	for j in 3:
		var run=link.strokes[j]
		correct=correct and run.location(run.points[0]).distance_to(x[j])<.0001 and run.location(run.points[-1]).distance_to(y[j])<.0001
		correct=correct and run.points[link.count/2].y<minf(x[j].y,y[j].y)-.09
	return correct

func _fit(item):
	var mesh=item.node.mesh
	var near=INF
	var contact=0
	var total=0
	for p in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		var q=item.node.transform*p
		var gap=q.y-height(Vector2(q.x,q.z))
		if gap<.036: contact+=1
		near=minf(near,gap)
		total+=1
	print("FIT ",item.key," lower ",snappedf(near,.0001)," near ",contact,"/",total)
	return near<.036 and near>-.031 and contact>=2

func _slack(link,free:bool):
	var start=Time.get_ticks_usec()
	var drift=.0
	var grade=.0
	var floor_points=0
	var max_len=.0
	for run in link.strokes:
		for i in run.points.size():
			var p=run.location(run.points[i])
			var elevation=height(Vector2(p.x,p.z))+run.radius
			if not p.is_finite(): return false
			grade=minf(grade,p.y-elevation)
			if absf(p.y-elevation)<.043: floor_points+=1
			if i: max_len=maxf(max_len,run.points[i].distance_to(run.points[i-1])/run.section)
		if not free:
			var node=manager.items[link.ends[1]]
			drift=maxf(drift,run.location(run.points[-1]).distance_to(Fixtures.points(node.key,node.node.transform)[link.strokes.find(run)]))
	print("WIRE free ",free," on ground ",floor_points," worst multiplier ",max_len," below ",grade," drift ",drift," in ",Time.get_ticks_usec()-start)
	return floor_points>(link.count*2 if free else 9) and grade>-.044 and drift<.001 and max_len<1.21

func _advance(to:float):
	var performance=Time.get_ticks_usec()
	var count=0
	while village.clock<to:
		village.clock=minf(to,village.clock+1./45.)
		manager.update(village.clock)
		count+=1
	print("CLOCK ",snappedf(to,.001)," spent ",(Time.get_ticks_usec()-performance)/1000.," ms in ",count," frames")

func _drop(link):
	var first=manager.items[link.ends[0]]
	var second=manager.items[link.ends[1]]
	var initial=first.home
	cuts.append(first.spot)
	manager.impact(village,first.spot,1.15,false)
	var start=village.clock
	var length=first.duration
	expect(link.open==1 and first.down and not second.down and first.node.transform==initial,"A clicked tip releases exactly one end")
	_advance(start+length*.61)
	var held=first.node.transform
	var wire=link.strokes[1].points.duplicate()
	for i in 10: manager.update(village.clock)
	expect(held==first.node.transform and held!=initial and link.strokes[1].points==wire and
		held.basis.y.dot(Vector3.UP)>.14 and held.basis.y.dot(Vector3.UP)<.94,"Pausing preserves orientation and the exact chain")
	_advance(start+4.)
	expect(manager.loose.is_empty() and manager.falling.is_empty() and _fit(first) and _slack(link,false),
		"Settle on sloped cut with the other end attached")
	var previous=first.node.transform
	var p=first.node.transform*(Vector3.UP*first.height)
	cuts.append(Vector2(p.x,p.z))
	manager.impact(village,cuts[-1],3.,false)
	expect(previous!=first.node.transform and _fit(first),"The displaced slope supports the tip after a later edit")
	cuts.append(second.spot)
	manager.impact(village,second.spot,1.15,true)
	expect(link.open==3 and manager.loose.is_empty() and manager.falling.is_empty() and _fit(second) and _slack(link,true),
		"An unseen change skips motion and leaves both ends settled")

func _delayed(link):
	var a=manager.items[link.ends[0]]
	var b=manager.items[link.ends[1]]
	var start=Time.get_ticks_usec()
	cuts.append(a.spot)
	manager.impact(village,a.spot,1.3,true)
	var elapsed=Time.get_ticks_usec()-start
	var stable=a.node.transform
	var ok=_slack(link,false) and _fit(a)
	manager.impact(village,a.spot,1.,false)
	ok=ok and stable==a.node.transform and not manager.falling.has(link.ends[0])
	cuts.append(b.spot)
	manager.impact(village,b.spot,1.3,true)
	print("DELAYED pole and three lines ",elapsed," microseconds")
	return ok and _slack(link,true) and _fit(b) and manager.loose.is_empty()

func _shades():
	var emitted=[]
	village.glazing.heard.connect(func(at,t,n,landed,raised): emitted.append([at,t,n,landed,raised]))
	var ok=true
	var total=0
	for key in ["light","dual","lantern"]:
		var p=Vector2(-79.+total*.1,25.)
		var node=village.furnish(key,p,.49,height(p))
		var item=manager.items[manager._id]
		var old=node.mesh
		var start=village.clock
		manager.impact(village,p,1.15,false)
		var time=start+item.duration
		manager.update(time-.001)
		ok=ok and not item.landed and old==node.mesh and emitted.is_empty()
		for i in 4: manager.update(time+.00001)
		ok=ok and item.landed and item.damage==node.mesh and node.mesh!=old
		if village.glazing.active.size()!=1 or emitted.size()!=1: return false
		var batch=village.glazing.active.front()
		ok=ok and absf(time-emitted[0][1])<.0001 and not emitted[0][3] and batch.count>4
		var chips=batch.node.mesh.surface_get_arrays(0)[Mesh.ARRAY_CUSTOM0]
		var markers=Fixtures.BULBS[key]
		for index in range(0,chips.size(),4):
			var point=node.to_local(Vector3(chips[index],chips[index+1],chips[index+2]))
			var dist=INF
			for marker in markers: dist=minf(dist,point.distance_to(marker))
			if dist>.478: ok=false
		village.glazing.update(batch.landing+.001)
		ok=ok and emitted.size()==2 and emitted[-1][3]
		village.clock=time+5.
		village.glazing.update(village.clock)
		manager.update(village.clock)
		manager.clear_plot(village,Rect2(p-Vector2.ONE*10.,Vector2.ONE*20.))
		total+=batch.count
		emitted.clear()
	print("Released ",total," fragments across three housings")
	return ok and village.glazing.active.is_empty()

# [FICTIONAL] Several independent contacts share one authored source,
# never a cut, direction, topology or newly bent support surface.
func _bend_sources():
	var ok=true
	var n=0
	for item in manager.items.values():
		var original=item.node.mesh
		var data=original.surface_get_arrays(0)
		var verts=data[Mesh.ARRAY_VERTEX]
		var triangles=data[Mesh.ARRAY_INDEX]
		ok=ok and original.has_meta(&"bend_source") and Fixtures.Bent.support(original)==verts
		if item.damage: ok=ok and item.damage.has_meta(&"bend_source")
		var first=PackedVector3Array()
		for k in [-1.,1.]:
			var node=MeshInstance3D.new()
			node.mesh=original
			var state={node=node,key=item.key,spot=item.spot,height=item.height,damage=item.damage,
				axis=Vector3(1.,.0,.317*k).normalized()}
			Fixtures.Bent.fit(state,{pos=item.spot+Vector2.RIGHT*.521*k,speed=3.7+1.96*k})
			if state.has("bent"):
				n+=1
				ok=ok and node.mesh.get_blend_shape_count()==0
				ok=ok and (node.mesh==original)==(item.key!="rail")
				ok=ok and (state.flex.w<.0)==(item.key=="rail")
				ok=ok and Vector2(state.flex.x,state.flex.y).is_normalized()
				var support=Fixtures.Bent.support(state.bent)
				ok=ok and support==state.bent.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
				ok=ok and support!=first and not state.bent.has_meta(&"bend_source")
				first=support
			node.free()
		ok=ok and Fixtures.Bent.source(original)[Mesh.ARRAY_INDEX]==triangles
		ok=ok and Fixtures.Bent.support(original)==verts
		if not ok:
			print("Broken ",item.key," n ",n," first ",first.size()," source ",verts.size()," orig ",Fixtures.Bent.support(original).size())
			break
	print("Bent contacts ",n)
	expect(ok and n>=16,"Independent cuts keep exact CPU support and intact source vertices")


func exercise():
	var sim=Match.new()
	sim.setup({faction=0,region=1,seed=17091,players=2,ffa=false,light=3,weather=1},true)
	village=Hamlet.new()
	root.add_child(village)
	village._terrain=self
	village._sim=sim
	village._material.shader=Hamlet.Masonry
	manager=village.furniture
	var lab=sim.sandbox
	lab.props.setup(village)
	lab.category=lab.SCENERY
	lab.props.choice=4
	var card=lab.title()
	lab.category=lab.STREETS
	var assets={}
	var ok=true
	for i in lab.props.slots.size():
		lab.props.choice=i
		var yaw=PI*.5*(i%4)
		var p=Vector2(-121.+42.*(i%6),-70.+140.*(i/6))
		var box=lab.footprint(p,yaw)
		var error=lab.place(sim,p,yaw)
		if error!="": print("REFUSED ",lab.title()," ",error)
		var image=Cards.scenery_frame(lab.props.atlas(lab.props.chosen()))
		ok=ok and Rect2(0,0,1200,768).encloses(image) and not assets.has(image)
		var turn=lab.footprint(p,yaw+PI*.5).size
		ok=ok and box.size.is_equal_approx(Vector2(turn.y,turn.x))
		ok=ok and error.is_empty() and not lab.blocked(sim,p,yaw).is_empty()
		assets[image]=lab.title()
	lab.category=lab.SCENERY
	ok=ok and lab.title()==card
	lab.category=lab.STREETS
	expect(ok and assets.size()==12 and manager.items.size()==15 and manager.spans.size()==3 and
		lab.props.choice==11 and village._lamps.size()==4 and village.obstacles.is_empty() and
		sim.ground.plots.is_empty() and sim.events.is_empty(),"Twelve new pictures, two remembered choices and fifteen visual objects")
	if manager.items.size()!=15:
		village.free()
		quit(1)
		return
	_bend_sources()
	var anchors=true
	for link in manager.spans: anchors=anchors and _mounted(link)
	expect(anchors,"Three runs, three ceramic offsets and local sag")
	lab.props.choice=1
	_incline=.69
	expect(lab.blocked(sim,Vector2.ZERO,PI*.5)=="Find a gentler slope","Reject an unsupported vertical step")
	_incline=.027
	var hits=0
	for id in manager.items:
		var item=manager.items[id]
		var axis=.565 if item.key=="linetwin" else (.769 if item.key=="rail" else .0)
		var v=Vector3(axis,.31,.0)
		var click=_trace(item.home*v,item.home*(v+Vector3.FORWARD*6.))
		if click.id==0 and click.lot==0 and click.pos.is_equal_approx(item.spot) and click.contact.is_finite(): hits+=1
	var rail=manager.items[14].home
	var miss=_trace(rail*Vector3.UP*.28,rail*Vector3(0.,.28,-3.))
	expect(hits==15 and not miss.contact.is_finite(),"All fifteen mesh clicks land and the clear space below a rail stays open")
	_drop(manager.spans[0])
	expect(_delayed(manager.spans[2]),"Unseen falls settle in one pass and a new edit keeps the pole down")
	var lamps=village._lamps.duplicate()
	var fits=true
	for id in range(7,16):
		var item=manager.items[id]
		manager.impact(village,item.spot,1.15,true)
		fits=_fit(item) and fits
		if item.key in Fixtures.BULBS:
			fits=fits and item.node.get_instance_shader_parameter(&"loadout")< -1.5
	expect(fits and lamps.size()==4 and village._lamps.is_empty(),"Both lamps of a twin, the single and lantern are cold. Every shape settles")
	var link=manager.spans[1]
	manager.impact(village,manager.items[3].spot,1.4,false)
	manager.clear_plot(village,Rect2(manager.items[3].spot-Vector2.ONE*1.8,Vector2.ONE*3.6))
	expect(not manager.items.has(3) and manager.items[4].links.is_empty() and link.draw.is_queued_for_deletion() and
		manager.falling.is_empty() and manager.loose.is_empty(),"Building during motion retires the span and its remaining attachment")
	expect(_shades(),"Each lamp releases one batch from the seated glass with one departure and one landing")
	village.free()
	print("END failures=",failures)
	quit(1 if failures else 0)
