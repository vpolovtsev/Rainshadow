extends SceneTree
# [FICTIONAL] Use the live rolling gear, both banks and both ends.
# A rising ridge and a second cut under the loose length expose drift.
const Fleet=preload("res://code/column.gd")
const Mount=preload("res://code/column/traverse.gd")
const Book=preload("res://code/book.gd")
const Rays=preload("res://code/rays/scene.gd")
var failures=0
var fleet=Fleet.new()
var rays=Rays.new()
var centre=Vector2(3.67,-3.48)
var cut=false
var taps=[]
var checks=0
var worst=.0
var time_us=0
var cases=0
var intact=0
var peak=.0
var low=INF
var high=.0
var cues=0
var drift=.0

func _initialize(): call_deferred("exercise")

func _tap(at,slide,count):
	taps.append([at,slide,count])

func height(at:Vector2):
	var p=at-centre
	var floor_y=2.31+.089*p.x-.053*p.y+.072*sin(p.x*1.7+.39*p.y)
	if cut: floor_y-=.463*smoothstep(2.61,4.29,p.length())
	return floor_y

func check(ok,label):
	checks+=1
	if not ok:
		failures+=1
		print("FAIL ",label)

func _pick(unit,p:Vector3,side:int):
	var outward=unit.carriage.global_basis.x*(-1. if side==0 else 1.)
	var out={eye=unit.carriage.to_global(p)+outward*2.6,dir=-outward,nearest=24.}
	if not unit.band.pick(out,unit): return {}
	return out

func _choose(unit,side:int,rear:bool,tag:String):
	var belt=unit.band
	var row=unit.hubs.size()/2
	var mid=side*row+2
	var hub=unit._hub_transform(unit.hubs[mid])
	var wheel=_pick(unit,hub.origin,side)
	check(wheel.get("running")==Vector2i(1,mid),tag+" actual road wheel")
	if wheel:
		belt.mark(unit,wheel.running,wheel.iron,1)
		check(wheel.iron.is_finite() and belt.target==wheel.running,tag+" wheel strike")
	var far=-1
	var edge=.0
	var heading=1 if rear else -1
	for i in belt.count:
		var z=belt.sample(unit,side,i).origin.z*heading
		if z>edge:
			edge=z
			far=i
	var index=side*belt.count+far
	var shoe=belt.sample(unit,side,far)
	var hit=_pick(unit,shoe.origin,side)
	if hit.get("running")!=Vector2i(2,index):
		# A central opening may separate the pad from its metal rail.
		for offset in [-.021,.026,.039,-.042]:
			hit=_pick(unit,shoe*Vector3(.0,offset,.0),side)
			if hit.get("running")==Vector2i(2,index): break
	check(hit.get("running")==Vector2i(2,index),tag+" outermost shoe %d got "%index+str(hit.get("running")))
	if hit:
		belt.mark(unit,hit.running,hit.iron,1)
		check(hit.id==unit.unit_id and hit.contact.is_finite() and hit.iron.is_finite(),tag+" resolved click")
	belt.mark(unit,Vector2i(2,index),Vector3(.0,.0,.021),1)
	return index

func _rays(unit):
	var loose=unit.broken
	rays.instances.clear()
	rays.additions.clear()
	rays._rigid(unit)
	var count=0
	for row in rays.instances:
		if row.key==rays._tread_key: count+=1
	var fixed=unit.band.chords(unit)
	var visible=0.
	for draw in fixed: visible+=draw.basis.z.length()
	var expected=unit.perimeter*2.-(loose.slot.size()*unit.band.span.z if loose.visible else .0)
	return count==fixed.size()+(loose.slot.size() if loose.visible else 0) and absf(visible-expected)<.69

func _strain(strip):
	var strain=.0
	for line in strip.sequences:
		for i in range(line.x,line.y):
			var length=strip.positions[i].distance_to(strip.positions[i+1])
			strain=maxf(strain,absf(length/strip.pitch-1.))
	return strain

func _margin(strip):
	var mid=strip.sequences[1]
	var gap=INF
	for j in range(mid.x,mid.y+1): gap=minf(gap,strip.positions[j].y-strip.floor_y[j])
	return gap

func _motion(unit,marked:int,tag:String,choice:int):
	var loose=unit.broken
	loose.mode=choice
	unit.replay(self)
	var original=unit.band
	check(loose.visible==(choice>0) and loose.running==(choice>0),tag+" visibility at release")
	if choice==0:
		intact+=1
		check(not loose.ready_pose and _rays(unit),tag+" closed in reflection")
		check(absf(original.data(marked).a-.1)<.001,tag+" restored scar")
		return
	var strip=loose.split
	var clean=loose.slot.size()>=10 and loose.slot.size()+1==loose.pins.size()
	var seen={}
	for i in loose.slot.size():
		var index=loose.slot[i]
		var at=loose.reference*unit.band.sample(unit,loose.side,index%unit.band.count)
		clean=clean and not seen.has(index) and at.is_equal_approx(loose.poses[i])
		clean=clean and original.data(index).a==.0 and loose.stored[i].a>.0
		seen[index]=true
	check(clean and seen.has(marked) and _rays(unit),tag+" hidden once, live pose and rays")
	check(loose.stored[loose.slot.find(marked)].a<.2,tag+" chip stays on shoe")
	taps.clear()
	var good=true
	var start=Time.get_ticks_usec()
	for j in 75:
		loose.advance(1./30.)
		for pose in loose.poses:
			good=good and pose.is_finite() and absf(pose.basis.determinant()-1.)<.0001
		if j==11:
			var saved=loose.poses.duplicate()
			unit.fall(.0)
			good=good and saved==loose.poses
	time_us+=Time.get_ticks_usec()-start
	cases+=1
	check(good and not loose.running and strip.settled and loose.ready_pose,tag+" finite, held and settled")
	var strain=_strain(strip)
	worst=maxf(worst,strain)
	check(strain<.076,tag+" pin spacing %.5f"%strain)
	if choice==2:
		var unsupported=_margin(strip)
		check(unsupported<.014,tag+" loose section reached ground %.5f"%unsupported)
		peak=maxf(peak,unsupported)
	for event in taps: good=good and event[0].is_finite() and event[1].length()<.481
	cues+=taps.size()
	check(good and taps.size()<=3,tag+" short contact sounds")
	var end=loose.poses.duplicate()
	loose.reset(choice)
	for i in 96: loose.advance([.042,.009,.079,.016][i%4])
	check(end==loose.poses,tag+" irregular playback")
	unit.replay(self)
	taps.clear()
	unit.fall(10.)
	check(end==loose.poses and taps.is_empty(),tag+" silent skip")
	if choice!=2: return
	var p=strip.positions[strip.sequences[1].x]
	cut=true
	unit.rest_on(self)
	var descent=p.y-strip.positions[strip.sequences[1].x].y
	low=minf(low,descent)
	high=maxf(high,descent)
	var after=loose.poses.duplicate()
	unit.rest_on(self)
	var moved=.0
	for i in after.size(): moved=maxf(moved,after[i].origin.distance_to(loose.poses[i].origin))
	drift=maxf(drift,moved)
	check(_margin(strip)<.023 and moved<.0001,tag+" seat again, %.5f gap %.5f"%[moved,_margin(strip)])
	cut=false
	unit.rest_on(self)

func exercise():
	# A rotating station also fits the wheeled patrols. Only tracked
	# subjects have the linked belts and separable turret under test.
	var tracked=0
	for key in Mount.POINTS:
		if not Book.UNITS[key/10].tracked: continue
		tracked+=1
		for variant in 4:
			var side=variant%2
			var rear=variant>=2
			var tag="%d side %d rear %d "%[key,side,int(rear)]
			var e={id=key+variant*251,kind=key/10,design=key/10,faction=key%10,vel=Vector2.ZERO}
			var unit=fleet.spawn(e)
			root.add_child(unit)
			unit.position=Vector3(centre.x,height(centre),centre.y)
			unit.rotation.y=.37*key+variant*1.743
			unit.place(e,self,.016,9.)
			unit.path=Vector2(.112+.093*variant,.264+.387*variant)*key
			unit._rollers()
			var index=_choose(unit,side,rear,tag)
			unit.retire(unit.body.transform)
			unit.rest_on(self)
			var loose=unit.broken
			unit.scatter.clatter.connect(_tap)
			check(loose.side==side and (loose.direction>0)==rear and loose.mode==loose.Shed,tag+" clicked end")
			for choice in [1,2,0]: _motion(unit,index,tag+"mode %d "%choice,choice)
			unit.free()
	check(tracked==8 and cases==tracked*8 and intact==tracked*4,
		"two releases and one intact replay at four corners of every tracked subject")
	check(cues>=16 and high>.19,"distinct taps and changed terrain")
	print("Controlled releases ",cases," pin strain ",worst," unsupported ",peak," cut ",low," ... ",high," drift ",drift," audible ",cues," time ms ",time_us/1000.)
	print("PASS ",checks-failures,"/",checks)
	print("END failures=",failures)
	quit(failures)
