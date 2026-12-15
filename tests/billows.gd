extends SceneTree
# [FICTIONAL] Check the visual cloud packets, clocks and cut-surface playback.
const Puffs=preload("res://code/atmos/billows.gd")
const Cuts=preload("res://code/hamlet/pieces.gd")
const Streets=preload("res://code/hamlet/streets.gd")
var failures=0

func height(p): return .03*p.x-.015*p.y

func expect(ok,msg):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",msg)

func snapshot(f):
	var keys={}
	for p in f.visible:
		keys[p.key]=[p.position,p.size,p.packet]
	return keys

func _initialize(): call_deferred("exercise")

func exercise():
	var stage=Node3D.new()
	root.add_child(stage)
	var eye=Camera3D.new()
	stage.add_child(eye)
	eye.position=Vector3(7.,8.,-26.)
	eye.look_at(Vector3.ZERO)
	var f=Puffs.new()
	f.bind(stage,self,1)
	var library=Cuts.new()
	library.released.connect(f.collapse)
	library.prime("station1")
	var model=MeshInstance3D.new()
	model.mesh=load("res://assets/structures/station1.res")
	stage.add_child(model)
	var seq=FileAccess.get_file_as_bytes(Puffs.PATH).decompress(Puffs.LAYERS*Puffs.STRIDE,FileAccess.COMPRESSION_DEFLATE)
	var edges=0
	var least=256
	var pages={}
	for k in Puffs.LAYERS:
		var layer=seq.slice(k*Puffs.STRIDE,(k+1)*Puffs.STRIDE)
		pages[hash(layer)]=true
		var top=0
		for y in Puffs.SIZE:
			for x in [0,Puffs.SIZE-1]:
				edges+=layer[(y*Puffs.SIZE+x)*4]+layer[(x*Puffs.SIZE+y)*4]
			for x in range(0,Puffs.SIZE,5): top=maxi(top,layer[(y*Puffs.SIZE+x)*4])
		least=mini(least,top)
	expect(Puffs.atlas!=null and edges==0 and least>12 and pages.size()==96,"96 distinct layers, transparent borders, all have a visible core")
	var right=true
	for i in 512:
		var touch=f._landing(library.moves,i)
		var at=roundi(touch.y*50.)
		var p=library.moves.get_pixel(at,2*i+1)
		var next=library.moves.get_pixel(at+1,2*i+1)
		right=right and touch.is_finite() and at>0 and at<library.moves.get_width()-2 and p.a>=.9995 and next.a<.9995 and touch.x==p.r and touch.z==p.b
	expect(right,"first ground key follows all 512 clips without drift")
	var ids=[]
	for group in Streets.COLLECTIONS:
		for name in group:
			if name not in ids: ids.append(name)
	for k in 6: ids.append("station%d"%k)
	var seen=0
	var sources=0
	var aligned=true
	var sorted=true
	var max_visible=0
	var lingering=0
	for name in ids:
		library.prime(name)
		model.mesh=load("res://assets/structures/"+name+".res")
		model.position=Vector3(sin(seen*.36)*1.15,.0,cos(seen*.38)*1.71)
		model.rotation.y=seen*.761
		for part in ([0] if name in ["station4","station5"] else [0,1,2]):
			f.clear()
			f.level(1+(seen%2))
			f.draw(8.,eye)
			library.release(model,10.,part,1.,-1.,.65)
			seen+=1
			if not f.plumes.is_empty(): sources+=1
			for p in f.plumes:
				var x=Vector2(p.origin.x,p.origin.z)
				aligned=aligned and p.start>10. and p.start<10.+library.LIFETIME
				aligned=aligned and absf(p.color)>=2. and absf(p.color)<3.
				if p.flow.y>=0. and p.span>1. and p.shape>.8:
					var lift=p.origin.y-height(x)
					aligned=aligned and (is_equal_approx(lift,.29) or is_equal_approx(lift,.82))
			f.draw(10.,eye)
			aligned=aligned and f.visible.is_empty()
			for j in 13:
				f.draw(10.+j*.235,eye)
				var prev=INF
				max_visible=maxi(max_visible,f.visible.size())
				for p in f.visible:
					sorted=sorted and p.distance<=prev and p.packet.r>=24.*p.bank and p.packet.r<24.*p.bank+23.
					sorted=sorted and p.size.is_finite() and p.position.is_finite()
					prev=p.distance
				sorted=sorted and f.visible.size()==f.mesh.visible_instance_count
			library.update(16.)
			f.draw(15.,eye)
			if not f.visible.is_empty(): lingering+=1
			f.draw(19.,eye)
			aligned=aligned and f.plumes.is_empty() and f.visible.is_empty()
	print("Releases ",seen," with clouds ",sources," peak ",max_visible)
	expect(aligned and sources>=63 and seen==65,"delayed local cells across all 23 shells, rotated slopes and three releases")
	expect(sorted and max_visible<=58,"sorted, bounded draws and valid frame pairs")
	print("Late veils ",lingering)
	expect(lingering>22,"wall dust lingers after moving faces clear")
	f.clear()
	f.ignition(Vector3.UP,16.,5.2,true)
	f.draw(17.,eye)
	var a=snapshot(f)
	var count=f.plumes.size()
	var before=f.visible.front().key
	eye.position=-eye.position
	eye.look_at(Vector3.ZERO)
	f.draw(17.,eye)
	expect(a==snapshot(f) and count==f.plumes.size() and f.visible.front().key!=before,"orbit while frozen only changes draw order")
	var flame=false
	var soot=false
	for p in f.visible:
		flame=flame or p.bank==Puffs.FIRE
		soot=soot or p.bank==Puffs.SOOT
	expect(flame and soot,"wreck has separate fire and soot")
	f.draw(26.,eye)
	expect(f.columns.is_empty() and f.visible.is_empty() and f.mesh.visible_instance_count==0,"preview clears after the burn")
	f.clear()
	f.ignition(Vector3.UP,16.,5.2,true)
	for i in 31: f.draw(16.+float(i)/30.,eye)
	expect(a==snapshot(f),"same poses after 30 short updates or one long update")
	f.clear()
	f.level(2)
	f.loft(self,Vector2(3.,-1.),4.,.0)
	var lip=true
	for p in f.plumes:
		var x=Vector2(p.origin.x,p.origin.z)
		lip=lip and is_equal_approx(p.origin.y,height(x)+.16)
	expect(lip and f.plumes.size()==10,"ten cinematic lip sources use the sampled field")
	f.clear()
	f.draw(23.,eye)
	var point=Vector2(7.,-3.)
	var slide=Vector2(.23,.15)
	f.panel_contact(self,point,slide,.13,false,23.4)
	f.panel_contact(self,point+Vector2(144.,.0),slide,.79,false,23.4)
	expect(f.plumes.is_empty(),"very small or distant debris adds no contact cloud")
	f.panel_contact(self,point,slide,.73,false,23.4)
	var trace=f.plumes.size()==2
	var dry=f.plumes[0].alpha
	for i in f.plumes.size():
		var plume=f.plumes[i]
		var spot=point+slide*float(i)*.73
		trace=trace and is_equal_approx(plume.start,23.4+.045*i)
		trace=trace and plume.origin.distance_to(Vector3(spot.x,height(spot)+.027,spot.y))<.00001
		trace=trace and plume.flow.dot(Vector3(slide.x,.0,slide.y))>.0
	f.draw(23.39,eye)
	expect(trace and f.visible.is_empty(),"two terrain-following puffs wait for first touch and drift with the slide")
	f.draw(23.62,eye)
	var still=snapshot(f)
	f.draw(23.62,eye)
	expect(still.size()==2 and still==snapshot(f),"paused panel contact keeps both packets still")
	f.draw(24.6,eye)
	expect(f.plumes.is_empty(),"brief dust clears after the panel stops")
	f.level(1)
	f.climate=2
	f.panel_contact(self,point,slide,.73,false,25.)
	f.panel_contact(self,point,slide,.73,true,25.)
	expect(f.plumes.size()==2 and f.plumes[0].alpha<dry*.3 and f.plumes[1].alpha<f.plumes[0].alpha,"rain suppresses both contacts, with lighter traces from fabric")
	f.clear()
	f.climate=3
	f.panel_contact(self,point,slide,.73,false,25.)
	expect(f.plumes.size()==1 and f.plumes[0].color>1.99,"snow palette follows the ground")
	f.clear()
	f.level(2)
	f.climate=1
	for i in 50:
		f.ignition(Vector3.ZERO,.0,23.)
		f.loft(self,Vector2.ZERO,4.,.0)
	var throttled=f.plumes.size()==Puffs.LIMIT and f.plumes.front().key==f.serial-Puffs.LIMIT
	f.draw(.90,eye)
	print("Simultaneous after cooling ",f.plumes.size()," live columns ",f.columns.size())
	expect(throttled and f.plumes.size()<=Puffs.LIMIT and f.plumes.size()>100 and f.columns.size()==8 and f.mesh.visible_instance_count<=Puffs.LIMIT,"overflow recycles oldest effects")
	f.level(0)
	f.panel_contact(self,point,slide,.73,false,0.)
	f.ignition(Vector3.UP,0.,3.)
	f.loft(self,Vector2.ZERO,4.,0.)
	library.release(model,0.,0,1.,-1.,.36)
	f.draw(.91,eye)
	expect(f.plumes.is_empty() and f.columns.is_empty() and f.mesh.visible_instance_count==0,"Fast uses the simple material alone")
	stage.queue_free()
	await process_frame
	print("END failures=",failures)
	quit(1 if failures else 0)
