extends SceneTree
# [FICTIONAL] Isolate the display clock from decisions and hit resolution.
const Streaks=preload("res://code/atmos/streaks.gd")
const Styles=preload("res://code/atmos/signatures.gd")
const Burst=preload("res://code/atmos/discharge.gd")
var failures=0


func _initialize(): call_deferred("_test")


func expect(ok,label):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",label)


class Floor:
	func height(_v:Vector2): return .0
	func road(_v:Vector2): return .0


func _trail(tip,mark,axis,track,ray):
	var clouds=preload("res://code/atmos/billows.gd").new()
	clouds.ground=Floor.new()
	var valid=true
	for near in [true,false]:
		clouds.plumes.clear()
		clouds.liftoff(tip,axis,tip-axis*5.,.0,2,near,mark)
		var count=0
		for c in clouds.plumes:
			if c.color<4. or c.width>7.: continue
			var arrival=Styles.advance(c.start-(.263 if near else .0))
			var k=arrival/ray.distance
			valid=valid and k>=.0 and k<1. and track._place(ray,k).distance_to(c.origin)<.002
			count+=1
		expect(valid and count>1,"Billows share the curved release and stop short of the mark, near %s"%near)


func _test():
	var field=Node3D.new()
	root.add_child(field)
	var tracks=Streaks.new()
	var tip=Vector3(132.,.872,93.)
	var mark=tip+Vector3(2.,-.513,-32.)
	var heading=tip.direction_to(mark)
	var valid=true
	var seen={}
	var max_reach=.0
	var rifle=INF
	for i in Styles.TRACK.size():
		var axis=heading
		if i in [Styles.HOWITZER,Styles.EXHAUST]: axis=axis.rotated(Vector3.RIGHT,.51)
		tracks.launch(field,tip,axis,mark,i)
		var tr=tracks.active[0]
		if i==Styles.EXHAUST:
			_trail(tip,mark,axis,tracks,tr)
			expect(not tr.node.visible and tr.head==tip,"Backwash precedes the jet")
			for j in 18: tracks.draw(1./120.)
		var first=tr.node.global_transform
		valid=valid and tr.tail.is_equal_approx(tip) and tr.node.is_visible_in_tree() and tr.head.is_finite()
		valid=valid and (tr.head-tip).normalized().dot(axis)>.99
		var length=tr.head.distance_to(tr.tail)
		seen[i]=[length,tr.width,tr.span]
		tracks.draw(.0)
		valid=valid and tr.node.global_transform==first
		var far=.0
		var arrived=false
		for frame in 168:
			tracks.draw(1./120.)
			if tracks.active.is_empty(): break
			var reach=heading.dot(tr.head-tip)
			valid=valid and reach>far-.001 and reach<tip.distance_to(mark)+.001
			far=reach
			arrived=arrived or tr.head.is_equal_approx(mark)
			max_reach=maxf(max_reach,tr.head.distance_to(tr.tail))
		valid=valid and arrived and tracks.active.is_empty() and tr.head.is_equal_approx(mark) and not tr.node.visible
		if i<4: rifle=minf(rifle,seen[i][1])
	expect(valid,"all nine effects start at the socket, hold, travel forward and stop at the mark")
	var ratios=seen[5][0]>seen[4][0] and seen[5][1]>seen[4][1]
	for j in 4:
		ratios=ratios and seen[5][1]>seen[j][1]*2.6 and seen[5][0]>seen[j][0]*2.
	expect(ratios and rifle>.0 and max_reach<10.,"main flash streak wider and longer than a small arm")
	tracks.launch(field,tip,-heading,mark,0)
	tracks.launch(field,tip,heading,Vector3.INF,2)
	tracks.launch(field,tip,heading,tip,1)
	expect(tracks.active.is_empty(),"invalid, rearward and degenerate marks are silent")
	for i in 259:
		var axis=Vector3.UP if not i%2 else heading
		tracks.launch(field,tip,axis,tip+axis*(5.+i*.1),i%9)
	tracks.draw(.5)
	expect(tracks.active.size()==tracks.LIMIT and field.get_child_count()==tracks.LIMIT,
			"bounded pool keeps a first exposure even on a late frame")
	tracks.draw(.7)
	tracks.clear()
	expect(tracks.active.is_empty() and tracks.waiting.size()==tracks.LIMIT,"reset recycles the entire pool")
	var packet=tracks.reserve(7,{id=1})
	tracks.launch(field,tip,heading,mark,Styles.MAIN,packet)
	var delivered=[]
	for i in 35:
		if i%2==0: delivered.append_array(tracks.draw(.0))
		delivered.append_array(tracks.draw(1./60.))
		if not delivered.is_empty() and not packet.ray.head.is_equal_approx(mark): delivered.append(null)
	expect(delivered==[{id=1}] and tracks.arrivals.is_empty(),"One impact at the mark, no duplicate on hold")
	packet=tracks.reserve(8,{id=2})
	tracks.reserve(8,{id=3})
	expect(tracks.arrivals.size()==1 and tracks.arrivals[0].event.id==3,"Superseded cue discarded on the same actor")
	for i in 139: tracks.reserve(i+9,{id=i})
	expect(tracks.arrivals.size()==tracks.MAX_ARRIVALS and tracks.draw(5.).is_empty() and
			tracks.arrivals.is_empty(),"Bounded waiting room, no late dust for an interrupted actor")
	tracks.reserve(9,{id=4})
	tracks.clear()
	expect(tracks.arrivals.is_empty(),"Scene change retires a pending contact")
	valid=true
	var shot=Burst.new()
	shot.bind(field)
	var warm=[]
	for i in 5:
		var ok=shot.ignite(tip,heading,true,false,true,i)
		ok=ok and shot.gas.emit(tip,heading,i,true,1)
		if not ok:
			expect(false,"small arms pools")
			continue
		var light=shot.pieces[0]
		var smoke=shot.gas.banks[0]
		var scale=light.node.get_instance_shader_parameter(&"footprint")
		valid=valid and light.node.to_global(Vector3(.0,.0,1.57*scale)).distance_to(tip)<.001
		var before=smoke.node.global_position
		warm.append([scale,light.energy,light.span,before])
		shot.draw(.02,.02)
		var cue=smoke.node.get_instance_shader_parameter(&"cue")
		shot.draw(.02,.0)
		valid=valid and smoke.node.get_instance_shader_parameter(&"cue")==cue
		shot.draw(.27,.25)
		valid=valid and not shot.count and shot.gas.active==1 and smoke.node.visible and smoke.node.global_position==before
		shot.draw(3.,2.73)
		valid=valid and shot.gas.active==0 and not smoke.node.visible
	expect(valid and warm.size()==5,"gas drifts after the light and the source cannot drag the cloud")
	for i in 20: shot.ignite(tip,heading,false,false,true)
	var last=shot.count
	expect(shot.ignite(tip,heading,true),"crowded small-arms pool reserves heavy light slots")
	var main=shot.pieces[last]
	var heavy=true
	for row in warm:
		heavy=heavy and main.energy>row[1]*10. and main.span>row[2] and main.light.omni_range>=9.
	expect(heavy and not main.small,"different duration, energy and falloff at the main tube")
	shot.clear()
	expect(shot.count==0 and shot.gas.active==0,"new scene starts with no gunfire")
	field.free()
	print("END failures=",failures)
	quit(int(failures>0))
