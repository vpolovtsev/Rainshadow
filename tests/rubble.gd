extends SceneTree
# [FICTIONAL] Verify the actual packaged panels, motion keys, settled poses
# and the way walkers sample a rotated field across spatial cell boundaries.
const Scene=preload("res://code/rays/scene.gd")
var earth_revision=0
const Pieces=preload("res://code/hamlet/pieces.gd")
const Piles=preload("res://code/hamlet/rubble.gd")
const Streets=preload("res://code/hamlet/streets.gd")
var failures=0
var drop=0.
func height(p): return -.03*p.x+.014*p.y+drop
func expect(value,label):
	if not value: failures+=1
	print("PASS " if value else "FAIL ",label)
func _initialize(): call_deferred("exercise")

func panels():
	var data=FileAccess.get_file_as_bytes(Pieces.DIRECTORY+"motion.bin")
	var final_key=Pieces.COLUMNS-1
	var movie=Image.create_from_data(Pieces.COLUMNS,1024,false,Image.FORMAT_RGBAH,data)
	var intact=true
	var worst=0.
	var last_touch=0
	var fastest=final_key
	var heights=PackedFloat32Array()
	heights.resize(16)
	for row in 512:
		var i=row*2
		intact=intact and movie.get_pixel(0,i)==Color(0.,0.,0.,1.) and movie.get_pixel(0,i+1)==Color(0.,0.,0.,1.)
		intact=intact and movie.get_pixel(final_key,i+1).a==0. and movie.get_pixel(final_key,i+1).g< -2.
		# [FICTIONAL] Inspect every stored profile, including the longest
		# upper-floor descent and its closing keys after the first contact.
		var step=1
		while step<final_key and movie.get_pixel(step,i+1).a>=.9995: step+=1
		var tier=row/32
		if step>=final_key-1: intact=false
		heights[tier]+=float(step)*.02/32.
		fastest=mini(fastest,step)
		last_touch=maxi(last_touch,step)
		if tier>=3:
			var position=movie.get_pixel(20,i+1)
			intact=intact and absf(position.r)<.11 and absf(position.b)<.12
		for sample in range(0,Pieces.COLUMNS,3):
			var q=movie.get_pixel(sample,i)
			var rotation=Quaternion(q.r,q.g,q.b,q.a)
			worst=maxf(worst,absf(rotation.length()-1.))
	expect(intact and worst<.001,"512 turns start still, remain rigid and settle below grade")
	var ascending=heights[0]<.41 and heights[15]>1.9
	for h in range(1,16): ascending=ascending and heights[h]>heights[h-1]
	expect(ascending and fastest>4 and last_touch<Pieces.COLUMNS-10,"later upper-floor arrivals and enough time to settle")
	print("Contact by tier ",heights)
	var library=Pieces.new()
	var shadows=Scene.new()
	shadows._falling.open()
	var matched=0
	var keys=[]
	for group in Streets.COLLECTIONS:
		for key in group:
			if not key in keys: keys.append(key)
	for i in 6: keys.append("station%d"%i)
	var checked=0
	var triangles=0
	for key in keys:
		var source=load("res://assets/structures/"+key+".res")
		library.prime(key)
		var loose=library.prepared[key]
		var all=loose.get_meta("standing_count")==source.surface_get_array_len(0)
		var a=loose.surface_get_arrays(0)
		var pivot=a[Mesh.ARRAY_CUSTOM0]
		var ids=a[Mesh.ARRAY_INDEX]
		triangles+=floori(ids.size()/3.)
		all=all and pivot.size()==4*a[Mesh.ARRAY_VERTEX].size() and loose.get_meta("groups")>8
		# The render indexes one translation and quaternion per complete triangle.
		for i in range(0,ids.size(),3*31):
			for k in 4:
				var x=pivot[4*ids[i]+k]
				all=all and is_finite(x) and x==pivot[4*ids[i+1]+k] and x==pivot[4*ids[i+2]+k]
				if k==3: all=all and x>=0. and x<512. and x==floorf(x)
			checked+=1
		var table:PackedFloat32Array=shadows._falling.shapes[key]
		var owners={}
		for k in range(0,pivot.size(),4):
			owners[Vector4(pivot[k],pivot[k+1],pivot[k+2],pivot[k+3])]=true
		for k in range(0,table.size(),20):
			if not owners.has(Vector4(table[k],table[k+1],table[k+2],table[k+3])): all=false
			matched+=1
		expect(all,key+" has valid panels and corresponding shadow pivots")
	print(keys.size()," meshes, ",triangles," triangles, ",checked," sampled, ",matched," shadow shapes")
	var subject=MeshInstance3D.new()
	subject.mesh=load("res://assets/structures/station1.res")
	root.add_child(subject)
	expect(library.release(subject,2.,Pieces.FRONT,1.,.44,.72),"first panel released")
	shadows._falling.gather(shadows,library,2.)
	var starts=shadows.instances
	expect(starts.size()>20 and starts.size()<=252 and shadows.additions.size()==1,"nearby panels share one light blocker mesh")
	shadows.instances=[]
	shadows._falling.gather(shadows,library,2.42)
	var moving=shadows.instances
	var drift=0.
	var rigid=moving.size()>20
	for i in mini(starts.size(),moving.size()):
		var p:Transform3D=moving[i].pose
		rigid=rigid and p.is_finite() and absf(p.basis.determinant())>.000001
		drift=maxf(drift,p.origin.distance_to(starts[i].pose.origin))
	expect(drift>.4 and rigid,"moving shadow shapes remain finite and nonzero")
	shadows.instances=[]
	shadows._falling.gather(shadows,library,2.42)
	expect(shadows.instances==moving,"paused panel shadows have no drift")
	shadows.instances=[]
	shadows._falling.gather(shadows,library,2.+Pieces.LIFETIME-.01)
	expect(shadows.instances.is_empty(),"last motion sample leaves no airborne shadows")
	library.update(2.2)
	library.update(2.2)
	expect(library.active.size()==1,"a stopped clock holds loose panels")
	expect(library.release(subject,2.34,Pieces.BACK,1.,.44,.92),"back section can follow immediately")
	for i in 6:
		library.release(subject,2.34,Pieces.ALL,1.,.44,.92)
	shadows.instances=[]
	shadows._falling.gather(shadows,library,2.35)
	expect(shadows.instances.size()==shadows._falling.LIMIT,"overlapping events obey a shared shadow budget")
	for i in 6:
		var last=library.active.pop_back()
		last.node.free()
	library.update(2.+Pieces.LIFETIME+.01)
	expect(library.active.size()==1 and library.active[0].part==Pieces.BACK,"two cuts retire independently")
	subject.free()
	library.update(2.+Pieces.LIFETIME+.12)
	expect(library.active.is_empty(),"preview close discards invalidated panel references")

# [FICTIONAL] Exercise the real wheel and track suspension on a grade,
# including a stationary rig over a new pile and its replacement plot.
func support_revision(_p:Vector2) -> Vector2i:
	return Vector2i(0,earth_revision)

func carriage_checks(piles,scene,at:Vector2):
	var fleet=preload("res://code/column.gd").new()
	var resting={vel=Vector2.ZERO}
	var rigs=[]
	for design in [2,9]:
		var rig=fleet.spawn({id=27+design,design=design,faction=0})
		scene.add_child(rig)
		rigs.append(rig)
	var checks=[]
	for path in 2:
		checks.append({count=0,depth=0.,air=0.,both=0.,stops=0,fit=0.,ends=PackedFloat32Array()})
	var settled=true
	var motion=true
	var range_ok=true
	var highest=0.
	var raised=0
	var number=0
	for key in piles.profiles:
		var model=piles.profiles[key]
		var theme=model.get_meta("shell")
		var half=model.get_meta("partial")
		var turn=number*.791
		number+=1
		var size=Vector2(10.8,8.9)
		var pile=piles.place(scene,size,half,theme,1.)
		pile.position=Vector3(at.x,height(at),at.y)
		pile.rotation.y=turn
		piles.update(1.)
		var center=at+Vector2(.19,-1.63 if half else .19).rotated(-turn)
		var old=[]
		for rig in rigs:
			rig.position=Vector3(center.x,piles.height(center),center.y)
			rig.rotation.y=turn+.188
			rig.place(resting,piles,.033,4.)
			old.append(rig.carriage.global_position.y)
		piles.update(2.)
		for i in rigs.size():
			var rig=rigs[i]
			rig.position.y=piles.height(center)
			rig.place(resting,piles,.033,4.)
			var lift=rig.carriage.global_position.y-old[i]
			highest=maxf(lift,highest)
			if lift>.067: raised+=1
			motion=motion and rig.carriage.global_transform.is_finite() and lift>=-.015
			# Traverse the complete deposit, or follow the remaining wall.
			# Also stress the steep clipped edge from the closed side. The
			# second path is a suspension fixture outside normal navigation.
			for stress in ([false,true] if half else [false]):
				var side_path=half and not stress
				rig.rotation.y=turn+(PI*.5 if side_path else .188)
				for step in range(-14,15):
					var offset=Vector2(-.027*step,.446*step)
					if side_path: offset=Vector2(.546*step,-.714)
					var q=center+offset.rotated(-turn)
					rig.position=Vector3(q.x,piles.height(q),q.y)
					rig.place(resting,piles,.033,4.)
					var left=INF
					var right=INF
					var up=rig.carriage.global_basis.y
					for hub in rig.hubs:
						if rig.belts and hub.y>.5: continue
						var pose=rig.wheels.global_transform*rig._hub_transform(hub)
						var pt=pose.origin-up*hub.y
						var gap=pt.y-piles.height(Vector2(pt.x,pt.z))
						range_ok=range_ok and is_finite(gap)
						if hub.x<0: left=minf(left,absf(gap))
						else: right=minf(right,absf(gap))
						var travel=rig._height_at(hub.z,hub.x<0)
						var hanging=travel<rig.DROP+.0001 and gap>0.
						var last=is_equal_approx(hub.z,rig.front_station) or is_equal_approx(hub.z,rig.back_station)
						var series=checks[int(stress)]
						series.count+=1
						series.depth=minf(series.depth,gap)
						series.air=maxf(series.air,gap)
						if last:
							series.ends.append(absf(gap))
							if hanging: series.stops+=1
							else: series.fit=maxf(series.fit,absf(gap))
					checks[int(stress)].both=maxf(checks[int(stress)].both,maxf(left,right))
			rig.rotation.y=turn+.188
		# Park on top first, so disappearing material exercises the cache.
		for rig in rigs:
			rig.position=Vector3(center.x,piles.height(center),center.y)
			rig.place(resting,piles,.033,4.)
		piles.clear_plot(at,size,turn)
		if half:
			settled=settled and not pile.is_queued_for_deletion()
			piles.retire(pile,2.)
			piles.update(3.)
		for i in rigs.size():
			var rig=rigs[i]
			rig.position.y=piles.height(center)
			rig.place(resting,piles,.033,4.)
			settled=settled and absf(rig.carriage.global_position.y-old[i])<.0001
		if half: pile.queue_free()
		await process_frame
		settled=settled and piles.current.is_empty() and piles.bins.is_empty()
	for rig in rigs: rig.free()
	expect(motion and raised==86 and highest>.41,"wheels and tracks respond to rising deposits")
	for i in 2:
		var measure=checks[i]
		var ends=measure.ends
		ends.sort()
		var label="street" if i==0 else "closed edge"
		var p95=ends[floori(.95*ends.size())]
		print(label," / hubs ",measure.count," depth ",measure.depth," air ",measure.air," either side ",measure.both,
			" / ends ",ends.size()," p95 ",p95," at droop ",measure.stops," remaining peak ",measure.fit)
		expect(range_ok and ends.size()==[9976,4872][i] and measure.count==[22446,10962][i],"all wheel and track samples on "+label)
		expect(p95<.002 and measure.fit<.009 and measure.depth>-.015,"support agrees with tilted contact axes on "+label)
		# A crest lifts an outer roller at full droop. A different roller
		# must still support the rig on each side of every single frame.
		expect(measure.stops>0 and measure.both<.004,"every bridge has support on the left and right on "+label)
		if i==0: expect(measure.air<.47,"accessible paths keep end gaps below a half metre")
	expect(settled,"both carriages return after clearing or retiring all 43 slopes")

func exercise():
	panels()
	var piles=Piles.new()
	piles.setup(self)
	var scene=Node3D.new()
	root.add_child(scene)
	var rays=Scene.new()
	rays._terrain=self
	var at=Vector2(15.68,-16.34)
	var size=Vector2(13.,9.)
	var tested={}
	var signature={}
	for group in Streets.COLLECTIONS:
		for tag in group: tested[tag]=true
	for i in 9: tested["station%d"%i]=true
	for tag in tested: piles.prime(tag)
	expect(piles.profiles.size()==43,"unique front and complete piles for 21 shells plus a shared utility deposit")
	for key in piles.profiles:
		var pile=piles.profiles[key]
		var grade=pile.get_meta("grade")
		var crest=Array(grade).max()
		var theme=pile.get_meta("shell")
		var front_only=pile.get_meta("partial")
		var span=pile.get_aabb()
		var correct=theme in tested and Piles.profile(theme,front_only)==key
		correct=correct and (not front_only or span.end.z<.44)
		for sample in grade:
			if not is_finite(sample) or sample<0.: correct=false
		signature[hash(grade)]=true
		expect(correct and grade.size()==3445 and crest>.32 and crest<2.46 and pile.get_meta("pieces")>160,"settled surface "+key)
	expect(signature.size()==43,"all settled grades differ")
	for turn in [0.,.73,-1.57,2.61]:
		var node=piles.place(scene,size,false,"station1",3.)
		node.position=Vector3(at.x,height(at),at.y)
		node.rotation.y=turn
		piles.update(3.)
		expect(piles.bins.size()>1 and piles.height(at)==height(at),"no instant raised mound")
		rays._clock=3.
		rays.instances=[]
		rays._deposit(node)
		expect(rays.instances.is_empty(),"no shadow from an unformed heap")
		piles.update(4.)
		rays._clock=4.
		rays._deposit(node)
		var surface:Transform3D=rays.instances[0].pose
		var world=surface*Vector3(1.32,0.,-1.06)
		expect(absf(world.y-height(Vector2(world.x,world.z)))<.0001,"rotated heap shadow conforms to slope")
		var xz=at+Vector2(1.1,-.79).rotated(-turn)
		var rise=piles.height(xz)-height(xz)
		expect(rise>.23 and rise<1.71,"rotated footing at "+str(turn))
		drop-=.47
		earth_revision+=1
		rays.instances=[]
		rays._deposit(node)
		expect(is_equal_approx(surface.origin.y-.47,rays.instances[0].pose.origin.y),"retained shadow follows excavation")
		expect(is_equal_approx(rise,piles.height(xz)-height(xz)),"old rubble follows new excavation")
		node.visible=false
		expect(piles.height(xz)==height(xz),"suppressed rubble does not move visible units")
		node.visible=true
		piles.clear_plot(at+Vector2(40.,0.),size,turn)
		expect(not node.is_queued_for_deletion(),"other sites leave the pile intact")
		piles.clear_plot(at,size,turn)
		expect(node.is_queued_for_deletion() and piles.height(at)==height(at),"replacement foundation clears the pile")
		await process_frame
		expect(piles.bins.is_empty() and piles.current.is_empty() and rays._levels.is_empty(),"released all occupied grade cells and light data")
	await carriage_checks(piles,scene,at)
	var pending=piles.place(scene,size,false,"station1",3.)
	pending.position=Vector3(at.x,0.,at.y)
	piles.clear_plot(at,size,.73)
	expect(pending.is_queued_for_deletion(),"immediate replacement clears a pending pile")
	await process_frame
	var preview=piles.place(scene,size,false,"station2",3.,true)
	piles.update(5.)
	expect(preview and piles.bins.is_empty(),"F4 never edits the walking surface")
	var front=piles.place(scene,size,true,"station2",1.)
	piles.update(2.)
	piles.clear_plot(Vector2.ZERO,size,0.)
	expect(not front.is_queued_for_deletion() and piles.height(Vector2(0.,2.))==height(Vector2(0.,2.)),"partial collapse stops at the interior wall")
	piles.retire(front,2.)
	piles.update(3.)
	var pick=Vector2(0.,-1.6)
	expect(piles.height(pick)==height(pick),"old heap retires after the rest falls")
	scene.free()
	print("END failures=",failures)
	quit(failures)
