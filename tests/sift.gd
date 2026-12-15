extends SceneTree
# [FICTIONAL] Ground breakup accepts only the same game paths as the field.
# Read uploaded pose inputs here. The headless driver cannot read the GPU.
const Clod=preload("res://code/terrain/clod.gd")
const Plumes=preload("res://code/atmos/billows.gd")
const Sift=preload("res://code/atmos/sift.gd")
var failures=0

class Bed:
	var _region=0
	var _surface=ShaderMaterial.new()
	var softness=1.
	var drop=0.
	func _init(): _surface.shader=preload("res://code/terrain/surface.gdshader")
	func height(point): return .042*point.x-.03*point.y-drop*smoothstep(-2.,4.,point.y)
	func soft_ground(_p): return softness
	func _clods(_p): return .0

class Patch extends "res://code/atmos/fragments.gd":
	var samples=[]
	func _put(mm:MultiMesh,i:int,pose:Transform3D,color:Color,cue:Color):
		samples.append([pose,color,cue])
		super._put(mm,i,pose,color,cue)

func expect(condition,msg):
	print("PASS " if condition else "FAIL ",msg)
	if not condition: failures+=1

func _initialize(): call_deferred("test")

func close_mesh():
	var data=Clod.mesh().surface_get_arrays(0)
	var positions=data[Mesh.ARRAY_VERTEX]
	var normals=data[Mesh.ARRAY_NORMAL]
	var ids=data[Mesh.ARRAY_INDEX]
	var valid=positions.size()==50 and ids.size()==96*3
	var edges={}
	var volume=0.
	for i in range(0,ids.size(),3):
		var a=positions[ids[i]]
		var b=positions[ids[i+1]]
		var c=positions[ids[i+2]]
		volume+=a.dot(c.cross(b))/6.
		valid=valid and (c-a).cross(b-a).length_squared()>.0000001
		for j in 3:
			var u=ids[i+j]
			var v=ids[i+(j+1)%3]
			var key=Vector2i(u,v)
			valid=valid and not edges.has(key) and normals[u].is_normalized()
			edges[key]=true
	for e in edges: valid=valid and edges.has(Vector2i(e.y,e.x))
	expect(valid and volume>.23 and volume<.86,"closed chipped shelf, consistent winding, positive volume %.4f and %d shared positions"%[volume,positions.size()])
	expect(Clod.mesh()==Clod.mesh() and Sift.grains().surface_get_array_len(0)==6*Sift.COUNT,"clod and grain surfaces are shared")

func motion(stage,bed,clouds,eye):
	var patch=Patch.new()
	stage.add_child(patch)
	patch.setup(bed)
	patch.billows=clouds
	var here=Vector2(-3.,2.)
	clouds.level(2)
	clouds.draw(10.,eye)
	var saved=clouds.rng.state
	patch.scatter(here,4.,"earth",10.,2)
	var batch=patch.patches.back()
	var light=0
	var heavy=0
	var fine=0
	var thick=0
	var high=true
	for i in batch.bases.size():
		var basis=batch.bases[i]
		var span=maxf(basis.x.length(),basis.z.length())
		var flight:Color=patch.samples[i][2]
		var distance=Vector2(batch.offsets[i].x,batch.offsets[i].z).length()
		if span>=.182:
			heavy+=1
			if flight.a<=.51 and distance>3.15 and distance<5.45: thick+=1
		if span<.055:
			light+=1
			if flight.a>.73: fine+=1
		if flight.a>.76: high=high and span<.143
	expect(heavy>2 and thick==heavy and high and light>320 and fine>126,
			"%d heavy clods on low arcs, %d small chips and %d fine chips aloft longer"%[heavy,light,fine])
	var number=batch.fallout.size()
	var timed=clouds.rng.state==saved
	var touched={}
	var exact=0
	for i in batch.fallout:
		var clip=batch.fallout[i]
		if not clip.has("cloud"): continue
		var c=clip.cloud.get_ref()
		if not c:
			timed=false
			continue
		var pose=patch.samples[i][0]
		var start=10.+.093*patch.samples[i][1].a+patch.samples[i][2].a
		var origin=pose.origin+batch.node.position+Vector3.UP*.036
		timed=timed and absf(start-c.start)<.000002 and origin.distance_to(c.origin)<.00001
		touched[i]=origin
		exact+=1
	expect(timed and number>10 and number<=40 and exact>2 and exact<=10 and clouds.sift.mesh.visible_instance_count==number,
		"%d grain fans, %d contact puffs at the parent terrain position and time, independent random sequence"%[number,exact])
	clouds.draw(10.22,eye)
	expect(clouds.visible.is_empty(),"no puff with the initial lift")
	bed.drop=.7
	patch.resettle(here,8.)
	var changed=0
	for i in touched:
		var c=batch.fallout[i].cloud.get_ref()
		if c and c.origin.y<touched[i].y-.1: changed+=1
		if c: touched[i]=c.origin
	expect(changed>0,"another cut repositions waiting grains and puffs")
	clouds.draw(10.87,eye)
	var frozen={}
	for c in clouds.visible:
		frozen[c.key]=[c.packet,c.position,c.size]
	eye.position+=Vector3(.65,.4,-1.)
	eye.look_at(Vector3.ZERO)
	clouds.draw(10.87,eye)
	var steady=frozen.size()>0 and clouds.visible.size()==frozen.size()
	for c in clouds.visible:
		steady=steady and frozen.get(c.key)==[c.packet,c.position,c.size]
	expect(steady,"orbit while paused holds every visible plume")
	bed.drop=.1
	patch.resettle(here,8.)
	var still=true
	for i in touched:
		var c=batch.fallout[i].cloud.get_ref()
		if c and c.released: still=still and c.origin==touched[i]
	expect(still,"later cuts cannot move an airborne plume")
	clouds.draw(13.,eye)
	expect(clouds.sift.mesh.visible_instance_count==0 and clouds.plumes.is_empty(),"both transient layers retire with permanent ground debris intact")
	var empty=true
	for arg in [["earth",0,false],["earth",2,true],["stone",2,false],["earth",1,false]]:
		if arg[1]==1: clouds.eye=Vector3.ONE*98.
		patch.scatter(here,4.,arg[0],13.,arg[1],arg[2])
		empty=empty and patch.patches.back().fallout.is_empty()
	expect(empty and clouds.sift.mesh.visible_instance_count==0 and clouds.plumes.is_empty(),"Fast, quiet, masonry and far deposits skip the additional effects")
	patch.free()

func weather(stage,bed,clouds):
	var patch=Patch.new()
	stage.add_child(patch)
	patch.setup(bed)
	var materials=[]
	for mode in [0,1,2,3]:
		bed._region=[0,2,3,4][mode]
		bed.softness=.0 if mode==1 else 1.
		patch.setup(bed)
		materials.append(patch._soil(Vector2.ZERO))
	expect(materials==[0.,1.,-.5,-1.],"loam, paving, desert sand and winter surface use different materials")
	var cue=Color(.8,-.6,.2,.354)
	var alpha=[]
	for climate in 4:
		clouds.climate=climate
		clouds.loosen(Vector3.ZERO,cue,17.,.39,.0,.24,true)
		alpha.append(clouds.plumes.back().alpha)
	expect(alpha[2]<alpha[0]*.35 and alpha[2]<alpha[3],"rain suppresses dry powder")
	clouds.clear()
	var stamp=clouds.sift
	var ticket=stamp.release(Vector3.ZERO,cue,20.,.4,.0)
	var last=ticket
	for i in Sift.LIMIT: last=stamp.release(Vector3.ZERO,cue,20.,.4,.0)
	expect(stamp.mesh.visible_instance_count==Sift.LIMIT and not stamp.follow(ticket,Vector3.UP) and stamp.follow(last,Vector3.UP),"old patch cannot displace reused slots")
	clouds.level(0)
	expect(not stamp.follow(last,Vector3.UP) and stamp.mesh.visible_instance_count==0,"changing to Fast clears motion and invalidates all tickets")
	patch.free()

func test():
	close_mesh()
	var stage=Node3D.new()
	root.add_child(stage)
	var bed=Bed.new()
	var clouds=Plumes.new()
	clouds.bind(stage,bed,0)
	var eye=Camera3D.new()
	stage.add_child(eye)
	eye.position=Vector3(10.,9.,-15.)
	eye.look_at(Vector3.ZERO)
	motion(stage,bed,clouds,eye)
	weather(stage,bed,clouds)
	stage.free()
	print("END failures=",failures)
	quit(1 if failures else 0)
