extends SceneTree
# [FICTIONAL] Repeated contacts are geometric game tests. No rendered
# scene, time of day, level of detail or camera is needed for the sweep.
const Ground=preload("res://code/sim/ground.gd")
const Motion=preload("res://code/sim/motion.gd")
const Sheet=preload("res://code/sim/folding.gd")
var failures=0
var half=384.
var events=[]
var unseen_cuts=[]
var ground=Ground.new()
var tick=0
var entities={}
var visible=true

func visible_at(_point:Vector2)->bool: return visible

func check(value,label):
	if not value: failures+=1
	print("PASS " if value else "FAIL ",label)

func _initialize(): call_deferred("exercise")

func _start():
	events.clear()
	unseen_cuts.clear()
	visible=true
	ground.setup(384.,[Vector2(-173.,108.),Vector2(173.,-108.)])
	ground.rebuild(entities)

func _unit(kind:int,at:Vector2):
	return {kind=kind,design=kind,faction=0,pos=at,vel=Vector2.UP*6.,yaw=.0,
		order="move",path=PackedVector2Array(),dest=Vector2(0.,-13.),cursor=-1,
		delay=0,air=false,circles=false,hold=false,travel=.0,surface=1.,
		flow=Vector2.ZERO,steer=1.23,pace=9.,accel=3.1}

func _lane(x:float,group=2,back=false):
	var angle=PI if back else .0
	var step=Motion.forward(angle)*.175
	var e=_unit(group,Vector2(x,9. if not back else -9.))
	e.yaw=angle
	for i in 103:
		tick+=1
		e.vel=step*30.
		e.pos+=step
		ground.crossing.sweep(self,e,e.pos-step,angle)
	ground.crossing.flush(self)
	return e

func _car(p=Vector2.ZERO,yaw=.0,model="saloon"):
	var size=Vector2(1.87,4.71)
	var angle=Vector2.from_angle(-yaw)
	var span=angle.abs()*size.x+angle.orthogonal().abs()*size.y
	var id=ground.register_plot(Rect2(p-span*.5,span),Vector2.UP.rotated(-yaw),size,0,true,model,.0,yaw)
	ground.rebuild(entities)
	return id

func _mean(sheet,lo,hi):
	var out=.0
	for j in Sheet.D:
		for i in range(lo,hi): out+=sheet.strain[j*Sheet.W+i].y
	return out/((hi-lo)*Sheet.D)

func _folds():
	_start()
	var id=_car()
	var box=ground.plots[0].box
	var stock=ground.register_stock(Rect2(-1.,-7.,2.,1.))
	ground.rebuild(entities)
	var serial=ground.revision
	check(not ground.open(Vector2.ZERO) and ground.open(Vector2.ZERO,true) and
		not ground.clear_path(Vector2(0.,10.),Vector2(0.,-10.)) and
		ground.clear_path(Vector2(0.,10.),Vector2(0.,-10.),true),"Soft lanes remain closed to normal traffic")
	_lane(0.,9)
	check(events.is_empty() and ground.plots.size()==1 and ground.stock.has(stock),"Wheeled vehicles cannot fold a parked body or force a loaded stack")
	var unit=_lane(1.48)
	check(events.size()>2 and events[0].key==id and events[0].first and events[0].type=="roll","Moving tread releases one parked body")
	if not events or not events[0].has("sheet"): return
	var sheet=events[0].sheet
	var right=_mean(sheet,10,13)
	var left=_mean(sheet,0,3)
	check(ground.plots.is_empty() and not ground.stock.has(stock) and not ground.stock_shapes.has(stock)
		and ground.open(Vector2.ZERO) and box not in ground.houses and serial+1==ground.revision,
		"Clear plot, stock and pedestrian route in one navigation update")
	check(not unit.has("beds") and sheet.height(Vector2(0.,9.))==.0 and sheet.version>4 and sheet.peak>.63
		and sheet.height(Vector2.ZERO)>.063,"Travel over the folded body and come off the far edge")
	var im=sheet.image()
	var mid=im.get_pixel(Sheet.W/2,Sheet.D/2)
	var cell=sheet.sample(Vector2.ZERO)
	check(cell.is_equal_approx(Vector4(mid.r,mid.g,mid.b,mid.a)) and cell.y>.58 and cell.w<.0,
		"Pressure, paint, glass and suspension read the same dent %.3f"%cell.y)
	var first=sheet.weight
	var aged=sheet.bed.duplicate()
	var before=events.size()
	_lane(1.47,2,true)
	var retained=true
	for j in Sheet.COUNT:
		if sheet.bed[j]>aged[j]+.00001: retained=false
	var repeated=false
	for event in events.slice(before):
		if event.kind==&"car" and not event.first: repeated=true
	check(repeated and retained and sheet.weight>first+.014,"A second pass creases the old channel further %.3f to %.3f"%[first,sheet.weight])
	check(sheet.shift.length()<=.396 and absf(sheet.twist)<.205 and sheet.weight<.93 and right+left>.34,
		"Shear and yaw stay bounded through two passes")
	ground.crossing.clear_plot(box)
	check(ground.crossing.shapes.is_empty(),"Construction clears the support of the removed car")
	_start()
	_car()
	_lane(2.44)
	if events.is_empty():
		check(false,"Corner contact must arrive")
		return
	sheet=events[0].sheet
	left=_mean(sheet,0,3)
	right=_mean(sheet,10,13)
	check(right>left+.28,"A clipped corner retains the far side %.3f / %.3f"%[left,right])
	_start()
	_car()
	_lane(2.97)
	check(events.is_empty() and not ground.plots.is_empty(),"An adjacent pass leaves the kerbside car alone")

func _obstacles():
	_start()
	var wall=ground.register_border(Vector2(-9.,0.),Vector2(9.,0.),true,9)
	var post=ground.crossing.add(&"post",137,Vector2(1.72,3.),.0,Vector2(.061,.061))
	var near=ground.crossing.add(&"post",138,Vector2(2.31,3.),.0,Vector2(.061,.061))
	var e=_unit(2,Vector2(0.,-7.))
	ground.crossing.sweep(self,e,Vector2(0.,7.),.0)
	var seen={}
	for item in events:
		if item.kind==&"bay": seen[item.index]=true
	check(seen.size()==3 and seen.has(4) and wall.intact and wall.spans[1] and not wall.spans[4]
		and e.vel.length()<5.9,"Large translation crosses only the three touching bays and loses speed")
	check(not ground.crossing.shapes.has(post) and ground.crossing.shapes.has(near),"Narrow post caught between end poses without claiming a neighbour")
	var intact=ground.crossing.shapes.size()
	ground.mark(Vector2(2.31,3.),.62)
	check(ground.crossing.shapes.size()==intact-1,"A blast retires the same foot from the moving grid")
	_start()
	var point=Vector2(2.68,2.68)
	ground.crossing.add(&"post",2,point,.0,Vector2.ONE*.07)
	e=_unit(2,Vector2.ZERO)
	e.vel=Vector2.ZERO
	e.yaw=PI*.5
	ground.crossing.sweep(self,e,Vector2.ZERO,.0)
	check(events.size()==1 and events[0].direction.dot(Vector2(1.,-1.).normalized())>.9,"Turning in place contacts a post outside both end poses")
	_start()
	wall=ground.register_border(Vector2(-6.,0.),Vector2(6.,0.),false,2,2.31)
	_lane(.0)
	check(events.is_empty() and wall.intact,"An open gateway stays clear")
	_lane(.88)
	check(events.size()==1 and wall.spans[0] and not wall.spans[1],"One jamb catches the guard")
	_start()
	ground.register_plot(Rect2(-3.,-4.,6.,8.),Vector2.UP,Vector2(6.,8.),1,false)
	ground.rebuild(entities)
	check(not ground.open(Vector2.ZERO,true) and not ground.open(Vector2.ZERO),"Buildings remain solid for both lanes")

func _discovery():
	_start()
	visible=false
	_car(Vector2.ZERO,PI*.5,"van")
	_lane(.0)
	_lane(.0,2,true)
	check(events.is_empty() and unseen_cuts.size()==1 and unseen_cuts[0].get("quiet",false)
		and unseen_cuts[0].sheet.weight>.369 and not unseen_cuts[0].has("unit"),
		"Two unseen presses produce one quiet discovery with no moving unit attached")
	_start()
	_car(Vector2.ZERO,PI*.5,"wagon")
	var e=_unit(3,Vector2(0.,12.))
	var loaded=0
	var count=0
	for i in 213:
		tick+=1
		Motion.step(self,e,1./30.)
		if e.has("beds"): loaded+=1
		ground.crossing.flush(self)
		count+=1
		if e.order=="stop": break
	check(loaded>4 and count<211 and e.pos.y<-12.2 and ground.crossing.touched==1,"Movement reaches the order through the estate car, %d supported ticks"%loaded)

func exercise():
	_folds()
	_obstacles()
	_discovery()
	print("END failures=",failures)
	quit(1 if failures else 0)
