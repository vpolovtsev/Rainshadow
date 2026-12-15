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
	var movie=Image.create_from_data(81,1024,false,Image.FORMAT_RGBAH,data)
	var intact=true
	var worst=0.
	for row in 512:
		var i=row*2
		intact=intact and movie.get_pixel(0,i)==Color(0.,0.,0.,1.) and movie.get_pixel(0,i+1)==Color(0.,0.,0.,1.)
		intact=intact and movie.get_pixel(80,i+1).a==0. and movie.get_pixel(80,i+1).g< -2.
		for sample in range(0,81,3):
			var q=movie.get_pixel(sample,i)
			var rotation=Quaternion(q.r,q.g,q.b,q.a)
			worst=maxf(worst,absf(rotation.length()-1.))
	expect(intact and worst<.001,"512 turns start still, remain rigid and settle below grade")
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
	shadows._falling.gather(shadows,library,3.561)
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
	library.update(3.58)
	expect(library.active.size()==1 and library.active[0].part==Pieces.BACK,"two cuts retire independently")
	subject.free()
	library.update(3.7)
	expect(library.active.is_empty(),"preview close discards invalidated panel references")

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
	for key in Piles.PILES:
		var pile=Piles.PILES[key]
		var grade=pile.get_meta("grade")
		var crest=Array(grade).max()
		expect(grade.size()==3445 and crest>.32 and crest<2.46 and pile.get_meta("pieces")>160,"settled surface "+key)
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
