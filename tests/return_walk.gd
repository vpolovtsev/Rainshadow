extends SceneTree
# [FICTIONAL] Follow the same workers from their last loaded steps through
# the doorway. Check visible clearance, foot speed and interruption separately.
const Book=preload("res://code/book.gd")
const People=preload("res://code/people.gd")
const Dressing=preload("res://code/hamlet/quarters.gd")
const Rooms=preload("res://code/sim/quarters.gd")
const Passage=preload("res://code/hamlet/passage.gd")
var failures=0
var people=People.new()
func _initialize(): call_deferred("run")
func height(p:Vector2): return p.x*.031-p.y*.042
func expect(ok,label):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",label)

func walk(plot:int,rate:int,duration:float,abort=false):
	var span=Book.BUILDINGS[plot].size if plot>=0 else (Vector2(8.,6.) if plot==-1 else Vector2(13.,9.2))
	var room={id=89,occupant=5,box=Rect2(-span*.5,span),span=span,yaw=.54*plot,progress=.0,working=true,facility=plot,workshop=plot==-2}
	Rooms.frontage(room)
	var site=MeshInstance3D.new()
	root.add_child(site)
	var display=Dressing.new()
	root.add_child(display)
	var step=1./rate
	var nearest=INF
	var edge=INF
	var fastest=.0
	var highest=.0
	var path
	var group
	var previous=[Vector2.INF,Vector2.INF]
	var lens=Vector3(3.,3.,-7.)
	var unseen=false
	var ordered=true
	var at_pair=.0
	var at_wall=.0
	for tick in roundi((duration+10.)*rate):
		var clock=step*tick
		room.progress=minf(1.,clock/duration)
		display.show_work(room,self,0)
		display.supply(room,people,self,posmod(plot,4),2,step,clock,lens,site)
		var decor=display.signs[room.id]
		if tick==0: group=decor.delivery.crew
		if room.progress>=1.:
			if not decor.returning: break
			if not path: path=decor.returning.passage
			ordered=ordered and display.reserved(room.id) and decor.returning.crew==group and not decor.delivery
			highest=maxf(highest,path.open)
			if abort and path.open>.18:
				display.supply(room,people,self,posmod(plot,4),2,step,clock,Vector3(360.,2.,14.),site)
				unseen=not decor.returning and not display.reserved(room.id)
				break
		var a=group.members[0]
		var b=group.members[1]
		if a.visible and b.visible:
			var gap=a.location.distance_to(b.location)
			if gap<nearest:
				nearest=gap
				at_pair=clock
		for i in 2:
			var actor=group.members[i]
			if not actor.visible: continue
			if previous[i].is_finite(): fastest=maxf(fastest,previous[i].distance_to(actor.location)*rate)
			previous[i]=actor.location
			for block in decor.parts:
				var p=block.to_local(actor.global_position)
				var side=maxf(.0,absf(p.x)-1.69)*block.scale.x
				var depth=maxf(.0,absf(p.z-.038)-.214)
				var clear=Vector2(side,depth).length()
				if clear<edge:
					edge=clear
					at_wall=clock
	var note="plot %d at %d Hz, %.2f s"%[plot,rate,duration]
	print(note," gap %.3f @ %.2f, edge %.3f @ %.2f, speed %.3f"%[nearest,at_pair,edge,at_wall,fastest])
	if abort: expect(unseen and path.finished and Passage.open_at(site)==.0,"clear returning crew and doorway outside view")
	else:
		expect(ordered and path and path.passed==2 and path.finished and highest>.95 and Passage.open_at(site)==.0,"return and close "+note)
		expect(nearest>.52 and edge>.225 and fastest<2.11,"no overlap or snap "+note)
	display.free()
	site.free()

func run():
	Book.configure()
	for plot in [0,1,2,3,4,-1,-2]: walk(plot,30,6.)
	walk(1,60,4.62)
	walk(2,16,6.)
	walk(0,24,6.,true)
	print("END failures=",failures)
	quit(failures)
