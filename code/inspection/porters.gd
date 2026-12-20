extends RefCounted
# [FICTIONAL] F4 structure inspection. Use normal playback and camera
# controls to follow both deliveries at the full wall and the smaller bay.
var rig
var v
var game
var film=false
var pair=false

func _frame(zoom:float,orbit:float,up:float):
	v.zoom=zoom
	v.theta=orbit
	game.camera.elevation=up
	v._reframe=true
	game.camera.cut()

func _start(faction:int,place:int,index:int):
	v._rate(0)
	v._force(faction)
	v._role(place)
	await rig.key(KEY_P)
	if v.porter!=index: await rig.key(KEY_N)
	await rig.draw(4)
	rig.check(v.phase==2 and v.playback==0 and v.site.detail_camera and v.site.porter==index and v.site.room.progress==.0,
		"Ready for crew %d at structure %d"%[index+1,place])
	var decor=v.site._course()
	rig.check(decor and decor.delivery and decor.delivery.crew.members.size()==2,"Both occupants at work")

func _at(t:float):
	v._rate(2)
	var remaining=roundi(30.*(t*v.site.bags_time-v.stream))
	# Step over the exact cycle boundary even if the accumulated clock
	# is a fraction of a sample short of it.
	if t>=1.: remaining+=2
	if remaining>0: await rig.draw(remaining)
	v._rate(0)

func _take(key:String,t:float,zoom:float,orbit:float,up:float):
	await _at(t)
	_frame(zoom,orbit,up)
	await rig.draw(5)
	await rig.shot(key)
	rig.check(absf(v.site.room.progress-t)<.011 and game.camera.global_transform.is_finite(),key+" held")

func _course(f:int,place:int,i:int):
	var key=str(f)
	await _start(f,place,i)
	var handoff=v.site.Bags.Props.HANDOFF[i]
	var angle=1.-2.*i
	await _take(key+"-walk",.29,1.,.109*angle,.092)
	await _take(key+"-weight",.343,.328,.049*angle,.132)
	await _take(key+"-reach",handoff-.096,.812,.18*angle,.127)
	await _take(key+"-rest",handoff-.021,.36,-.018*angle,.293)
	await _take(key+"-hands",handoff+.014,.286,.025*angle,.106)
	await _take(key+"-back",handoff+.081,.925,-.143*angle,.122)
	await _take(key+"-cloth",1.,.409,-.211*angle,.337)
	rig.check(v.site._course().delivery==null,"The load remains after the walkers leave")
	if pair: return
	var home=v.site._course().returning
	if not home:
		rig.check(false,"Follow the two empty-handed occupants to the door")
		return
	var line=home.passage
	var pause=line.elapsed
	await rig.draw(2)
	rig.check(line.elapsed==pause and line.from_wall,"Frozen return path")
	_frame(1.147,.0,.154)
	v._rate(2)
	await rig.draw(34 if place in [2,3] else 14)
	await rig.shot(key+"-home")
	var near_door=false
	var open=.0
	var max_time=0.
	for tick in 254:
		if line.finished: break
		open=maxf(open,line.open)
		max_time=maxf(max_time,line.elapsed)
		# Short entrances can be fully open long before the worker
		# reaches them. Time the still from the actual crossing.
		var front=line.line[0].person.location
		if not near_door and line.open>.92 and (front-line.door).dot(line.outward)<=.05:
			near_door=true
			await rig.shot(key+"-door")
		await rig.draw(1)
	v._rate(0)
	rig.record("%s entrance %.3f  door %.3f  passed %d"%[key,max_time,open,line.passed])
	rig.check(near_door and line.passed==2 and line.finished and line.open==.0 and open>.97 and
		v.site._course().returning==null,"Occupants returned on foot and closed the door")
	if v.site.frame_range()*v.zoom>1.62: await rig.key(KEY_H)
	await rig.key(KEY_H)
	await rig.key(KEY_R)
	await rig.draw(3)
	var mark=v.site.mark()
	rig.check(v.stream==.0 and v.site.detail_camera and v.porter==i and v.zoom==1.,"Frozen replay follows the same worker")
	await rig.key(KEY_F3)
	rig.check(v.next_crew.visible and v.hand_key.visible and not v.next_crew.get_global_rect().intersects(v.hand_key.get_global_rect()),"Independent next and hands controls")
	await rig.click(v.next_crew.get_global_rect().get_center())
	await rig.draw(2)
	rig.check(v.site.mark().distance_to(mark)>1. and v.site.porter!=i and v.stream==.0,"Second delivery without changing time")
	await rig.click(v.hand_key.get_global_rect().get_center())
	await rig.draw(3)
	rig.check(game.camera.range_m<1.54,"Hands lens")
	await rig.shot(key+"-controls")
	await rig.key(KEY_F3)
	await rig.key(KEY_C)
	await rig.draw(3)
	rig.check(not v.site.detail_camera and game.camera.range_m>14.,"Return to whole site")

func run(inspection):
	rig=inspection
	game=rig.game
	film="--motion" in rig.args
	pair="--pair" in rig.args
	await rig.choose("Unit viewer")
	if game.mode!="study":
		rig.check(false,"Enter the structure viewer")
		return
	v=game.studies
	await rig.key(KEY_TAB)
	await rig.key(KEY_F3)
	if "--study-seams" in rig.args:
		for f in 2:
			await _start(f,1+f,f)
			var handoff=v.site.Bags.Props.HANDOFF[f]
			var sign=1.-2.*f
			for stage in 2:
				await _at(.366 if stage==0 else handoff+.014)
				for j in 8:
					var q=[-.99,-.624,-.32,.13,.5,.73,1.,-1.43][j]
					var up=[.42,.11,.376,.541,.206,.287,.346,.876][j]
					_frame(.322,sign*q,up)
					await rig.draw(6)
					await rig.shot("seam-%d%d%d"%[f,stage,j])
		await rig.key(KEY_ESCAPE)
		return
	var old=[game.sim.time,game.sim.entities.keys(),game.terrain.earth_revision]
	for f in (4 if film or "--all" in rig.args else 2):
		var i=f%2
		var plot=[1,2,3,4][f]
		if not film:
			await _course(f,plot,i)
			continue
		await _start(f,plot,i)
		_frame([1.,.338,.926,.302][f],[.19,-.046,.075,.016][f],[.096,.185,.084,.114][f])
		await rig.draw(8)
		v._rate(2)
		await rig._clip("crew%d"%f,180)
		rig.check(v.site.room.progress>=.998 and absf(v.stream-6.)<.001,"One complete placement")
		if f==0:
			await rig._clip("home",168)
			rig.check(v.site._course().returning==null,"Return take ends with the door shut")
	rig.check(old==[game.sim.time,game.sim.entities.keys(),game.terrain.earth_revision],"Inspection leaves the field untouched")
	await rig.key(KEY_ESCAPE)
