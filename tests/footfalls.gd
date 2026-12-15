extends SceneTree
# [FICTIONAL] Exercise the same sole masks, workers, rig contacts and private
# terrain pass as the field and F4. No renderer or real input is needed.
const Field=preload("res://code/terrain.gd")
const Sole=Field.Ruts.Sole
const People=preload("res://code/people.gd")
const Steps=preload("res://code/terrain/strides.gd")
const Match=preload("res://code/match.gd")
const Book=preload("res://code/book.gd")
const Weather=preload("res://code/atmos/weather.gd")
var failures=0

class TestSlope:
	var ruts=Field.Ruts.new()
	var soil=1.
	var _region=0
	func height(p): return .085*p.x-.126*p.y
	func tread_height(p): return height(p)+ruts.offset(p)
	func soft_ground(_p): return soil
	func road(_p): return 1.-soil
class NullAudio:
	var total=0
	func contact(_p,_road,_left): total+=1
	func begin_audition(): pass
	func finish_audition(_roots): pass

func expect(check,label):
	if not check: failures+=1
	print("PASS " if check else "FAIL ",label)

func _initialize(): call_deferred("exercise")

func lay(plane,center:Vector2,yaw:float,sign_value:float,weather=3):
	var s=Sole.new()
	if not s.plant(plane,center,yaw,sign_value,1.,weather): return null
	plane.ruts.publish()
	return s

func geometry():
	var field=TestSlope.new()
	var marks=field.ruts
	var p=Vector2(-6.,12.)
	var a=lay(field,p,.0,1.)
	var b=lay(field,p+Vector2(6.,0.),0.,-1.)
	var diff=0.
	var trough=0.
	var bank=0.
	for j in range(-24,25):
		for i in range(-14,15):
			var d=Vector2(i,j)*.008
			var h=marks.offset(p+d)
			diff=maxf(diff,absf(h-marks.offset(b.center+Vector2(-d.x,d.y))))
			trough=minf(trough,h)
			bank=maxf(bank,h)
	print("Reverse difference ",diff," min ",trough," bank ",bank)
	expect(diff<.00003 and trough<-.021 and bank>.0003,"right and left contacts mirror across signed tile edges")
	var heel=marks.offset(p+Vector2(0.,.107))
	var toe=marks.offset(p+Vector2(0.,-.079))
	var instep=marks.offset(p+Vector2(-.02,.041))
	expect(minf(heel,toe)<-.018 and maxf(heel,toe)<instep-.006,"heel and toe carry more than the arch")
	var obeys=true
	for x in [-1.,1.]:
		for z in [-1.,1.]:
			var q=a.pose*Vector3(x*.47,.0,z*.47)
			obeys=obeys and absf(q.y-field.height(Vector2(q.x,q.z)))<.00002
	expect(obeys,"projector shear matches the slope")
	var same=true
	for turn in 20:
		var angle=turn*.297
		var spot=Vector2(0.,-18.-6.*turn)
		lay(field,spot,angle,-1.)
		var cells={}
		for sx in [-1,0]:
			for sy in [-1,0]:
				var key=Vector2i(sx,-3-turn+sy)
				var image=marks.pages[key].image
				var origin=key*marks.TILE-Vector2i.ONE*marks.PAD
				for z in range(-4,4):
					for x in range(-4,4):
						var at=Vector2i(spot*marks.RATE)+Vector2i(x,z)
						var color=image.get_pixelv(at-origin)
						if not cells.has(at): cells[at]=color
						same=same and color==cells[at]
	expect(same,"rotated step masks agree in four overlapping page gutters")
	var page=marks.pages[Vector2i(-1,2)]
	var start=page.image.get_data()
	for j in 16: lay(field,p,.0,1.)
	expect(start==page.image.get_data(),"repeated contact is stable")
	marks.lay(p-Vector2(0.,.33),p+Vector2(0.,.37),.54,0.,.96,true)
	marks.publish()
	var before=marks.offset(p)
	lay(field,p,.42,-1.)
	expect(before<-.038 and is_equal_approx(before,marks.offset(p)),"boot cannot fill a deeper rut")
	marks.erase(p,.5)
	expect(marks.sample(p)==Color(0.,0.,0.,0.) and marks.offset(b.center+Vector2(0.,.1))<-.011,"a cut erases only nearby impressions")
	marks.clear_plot(b.center,Vector2(.65,1.),.38)
	expect(is_zero_approx(marks.offset(b.center+Vector2(0.,.1))),"new construction clears the pressed sole")
	marks.clear()
	field.soil=0.
	expect(lay(field,p,.3,1.,2)==null and marks.pages.is_empty(),"wet pavement leaves the elevation intact")
	var snow=lay(field,p,.3,1.,3)
	expect(snow and snow.load_factor>0. and not marks.pages.is_empty(),"a light snow impression can cross pavement")
	field.soil=1.
	var dry=lay(field,p,0.,1.,1)
	var damp=lay(field,p,.4,-1.,2)
	var full=lay(field,p,.8,1.,3)
	expect(dry.load_factor<damp.load_factor and damp.load_factor<full.load_factor,"dry soil, rain and snow use separate pressures")
	marks.clear()

func conduct(art,sim,field,p,orientation,faction:int,pace:int,increment:float):
	field.ruts.clear()
	sim.players[0].faction=faction
	var subject=sim.create(sim.players[0],10,false,p,0.)
	sim.entities.erase(subject.id)
	subject.id=27
	var walker=art.spawn(subject)
	root.add_child(walker)
	var course=Steps.new()
	course.arrange(field,subject,walker,art,p,orientation,4.,2+pace,pace,0.,true)
	while not course.finished: course.advance(increment)
	var good=course.touched>=8 and absi(course.left-course.right)<=2
	good=good and course.touched==course.soles.mesh.visible_instance_count and course.spray.serial>0
	var contacts=[]
	for hit in course.path:
		var mark=hit[1]
		var heel=mark.center+mark.along*.105*mark.scale
		var ball=mark.center-mark.along*.087*mark.scale
		good=good and field.ruts.offset(heel)<-.0001 and field.ruts.offset(ball)<-.0001
		contacts.append([hit[0],mark.side,mark.center])
	expect(good,"real steps / force %d pace %d / %d left %d right"%[faction,pace,course.left,course.right])
	course.soles.node.free()
	course.spray.free()
	walker.free()
	return contacts

func in_match(art,sim,field,center):
	field.ruts.clear()
	var actor=sim.create(sim.players[0],Steps.ROLE,false,center,.0)
	actor.count=1
	actor.visible=true
	var node=art.spawn(actor)
	root.add_child(node)
	node.position=Vector3(center.x,field.height(center),center.y)
	var left=node.members[0].left
	var right=node.members[0].right
	var effects=Weather.new()
	root.add_child(effects)
	effects.setup(sim,field,2)
	effects.eye=node.position+Vector3.UP*3.
	var roots={}
	roots[actor.id]=node
	var audio=NullAudio.new()
	effects._observe(roots,audio)
	left.contact=node.position-Vector3(.15,.0,.0)
	left.contact.y=field.height(Vector2(left.contact.x,left.contact.z))
	right.contact=node.position+Vector3(.15,.0,.0)
	right.contact.y=field.height(Vector2(right.contact.x,right.contact.z))
	left.strikes+=1
	right.strikes+=1
	effects._observe(roots,audio)
	effects._observe(roots,audio)
	field.ruts.publish()
	var marks=effects.prints.contacts
	expect(audio.total==2 and marks.size()==2 and effects.ejecta.serial==2,"two independent contacts in one observation and none on the duplicate")
	if marks.size()==2:
		var a:Vector2=marks[0]
		var b:Vector2=marks[1]
		expect(a.x<center.x-.157 and b.x>center.x+.157 and a.y<center.y and b.y<center.y,"left and right toes turn outward from the pose anchor")
		expect(field.ruts.offset(a+Vector2(.0,.093))<-.004,"match pressure reaches the same ground as the projected heel")
		field.prepare_plot(a,Vector2(.34,.51),.08)
		expect(not marks.has(0) and marks.has(1) and is_zero_approx(field.ruts.offset(a+Vector2(.0,.093))),"preparing a building plot clears just its own sole and dent")
		field.stamp(b,.4,.085)
		expect(marks.is_empty(),"new impact removes the remaining sole")
	actor.room=1
	left.strikes+=1
	effects._observe(roots,audio)
	actor.room=0
	effects._observe(roots,audio)
	actor.visible=false
	right.strikes+=1
	effects._observe(roots,audio)
	actor.visible=true
	effects._observe(roots,audio)
	expect(marks.is_empty() and audio.total==2,"hidden and garrisoned actors cannot leave delayed marks")
	effects.level(0)
	right.strikes+=1
	effects._observe(roots,audio)
	effects.level(2)
	effects._observe(roots,audio)
	left.contact.y+=.58
	left.strikes+=1
	effects._observe(roots,audio)
	effects.eye.y+=38.
	right.strikes+=1
	effects._observe(roots,audio)
	expect(marks.is_empty() and audio.total==5,"fast quality, raised floors and distant steps only play the contact cue")
	effects.free()
	node.free()
	sim.entities.erase(actor.id)
	field.ruts.clear()

func exercise():
	geometry()
	Book.configure()
	var sim=Match.new()
	sim.setup({faction=0,region=0,weather=2,light=1,seed=17091,players=2,ffa=false})
	var field=Field.new()
	root.add_child(field)
	field.setup(sim)
	var axis=-sim.starts[0].normalized()
	var center=sim.starts[0]+axis*37.+axis.orthogonal()*13.
	field.stamp(center,4.,.912)
	var people=People.new()
	var repeat=true
	for faction in 4:
		for pace in 2:
			var a=conduct(people,sim,field,center,axis,faction,pace,.03125)
			var b=conduct(people,sim,field,center,axis,faction,pace,10.)
			repeat=repeat and a==b
	expect(repeat,"walking and jogging through all four forces reproduce the paused pose")
	in_match(people,sim,field,center+Vector2(-5.,2.))
	field.ruts.clear()
	field.free()
	print("END failures=",failures)
	quit(1 if failures else 0)
