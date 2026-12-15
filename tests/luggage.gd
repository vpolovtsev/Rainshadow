extends SceneTree
# [FICTIONAL] Compare the visible cloth to its bind-space labels and
# measure the travel of the two loose ends independently of the shoulder.
const Match=preload("res://code/match.gd")
const People=preload("res://code/people.gd")
const Book=preload("res://code/book.gd")
const Walker=preload("res://code/people/walker.gd")
const Weave=preload("res://code/people/weave.gd")
var failures=0
var checked=0
var poses=0

func _initialize(): call_deferred("exercise")

func expect(ok,label):
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures+=1

func height(p:Vector2):
	return .044*sin(1.5*p.y)-.04*p.x

func _pattern(actor,style:int,size:int):
	var node=actor.rucksack
	var label="Wardrobe %d, pack %d"%[style,size]
	var valid=node and actor.load_size==size and node.name==["Day","Haul","Expedition"][size]
	expect(valid and node.mesh.get_surface_count()==1 and node.material_override.get_shader_parameter("canvas")==Weave.pattern("canvas"),label+" uses one surface and a shared weave")
	if not valid: return
	var data=node.mesh.surface_get_arrays(0)
	var points:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array=data[Mesh.ARRAY_NORMAL]
	var cloth=data[Mesh.ARRAY_CUSTOM0]
	var colour=data[Mesh.ARRAY_COLOR]
	var tags=data[Mesh.ARRAY_TEX_UV2]
	var texture=data[Mesh.ARRAY_TEX_UV]
	if not cloth is PackedFloat32Array or cloth.size()!=points.size()*4 or not colour or not tags:
		expect(false,label+" missing the pattern")
		return
	var count=PackedInt32Array()
	count.resize(12)
	var teeth=0
	var roots=[0,0]
	var ends=[0,0]
	var links=[0,0]
	var error=.0
	var uv=AABB()
	var high=.0
	var low=10.
	for j in points.size():
		var p=points[j]
		var tag=cloth[4*j+3]
		var kind=roundi(tag)
		if kind<0 or kind>=count.size():
			valid=false
			continue
		count[kind]+=1
		if absf(tag-6.354)<.001: teeth+=1
		var bind=Vector3(cloth[4*j],cloth[4*j+1],cloth[4*j+2])
		error=maxf(error,p.distance_to(bind))
		valid=valid and tags[j].x<=.04 and tags[j].y>.87 and texture[j].is_finite() and normals[j].is_normalized()
		if kind==7:
			var side=int(bind.x>.0)
			var portion=colour[j].a
			valid=valid and tag>7.032 and tag<7.267 and portion>=0. and portion<=1.
			if portion<.006: roots[side]+=1
			elif portion>.996: ends[side]+=1
			else: links[side]+=1
		if kind>=8:
			uv=uv.expand(Vector3(texture[j].x,texture[j].y,.0))
			high=maxf(high,p.y)
			low=minf(low,p.y)
	checked+=points.size()
	print("PACK ",style," ",size," count ",count," roots ",roots," ends ",ends," height ",high-low," error ",error)
	expect(valid and error<.00021 and high-low>.391 and count[6]>80 and count[8]>150 and count[9]>800 and count[11]+count[10]>60 and uv.size.x>.93 and uv.size.y>.93,label+" panel charts, buckles and bind coordinates")
	expect(teeth>1160 and count[4]>140,label+" raised track, slider and worn bands")
	expect(roots.min()>=4 and ends.min()>=8 and links.min()>=28,label+" two pinned roots and two turned ends")

func _march(actor,style:int,size:int):
	var value=Vector2.ZERO
	var strongest=.0
	var separate=.0
	var run=.0
	var stop=.0
	var valid=true
	var k=0
	for i in 162:
		var pace=1.26 if i<39 else (3.26 if i<110 else .0)
		var dt=1./30.
		var yaw=.32*sin(i*.028)
		value+=Vector2.UP.rotated(-yaw)*pace*dt
		actor.advance(value,yaw,pace,self,dt,i*dt,1.31)
		var travel=actor.swing
		var l=Vector2(travel.x,travel.y)
		var r=Vector2(travel.z,travel.w)
		var swing=maxf(l.length(),r.length())
		valid=valid and travel.is_finite() and actor.swing_speed.is_finite() and actor.pack_focus().is_finite()
		valid=valid and actor.rucksack.get_instance_shader_parameter("strap_swing")==travel
		strongest=maxf(strongest,swing)
		separate=maxf(separate,l.distance_to(r))
		if i>53 and i<110: run+=swing
		if i>=145: stop+=swing
		if i==81:
			var before=[actor.swing,actor.swing_speed,actor.pack_focus()]
			actor.advance(value,yaw,pace,self,.0,i*dt,1.31)
			valid=valid and before==[actor.swing,actor.swing_speed,actor.pack_focus()]
		k+=1
	poses+=k
	run/=56.
	stop/=17.
	actor.waiting=true
	actor.advance(value,.0,.0,self,1./30.,6.,1.31)
	expect(valid and actor.swing==Vector4.ZERO and actor.swing_speed==Vector4.ZERO and separate>.018 and strongest>.05 and strongest<=.954 and stop<run*.54,
		"Wardrobe %d, pack %d left and right %.3f apart, run %.3f rest %.3f"%[style,size,separate,run,stop])

func _step():
	# Analytic damped motion should give the same state after two
	# half intervals as after one full interval at constant forcing.
	var a=Vector2(-.028,.116)
	var v=Vector2(.6,-.28)
	var target=Vector2(.052,.212)
	var full=Walker._flutter(a,v,target,12.12,1./24.)
	var mid=Walker._flutter(a,v,target,12.12,1./48.)
	var two=Walker._flutter(Vector2(mid.x,mid.y),Vector2(mid.z,mid.w),target,12.12,1./48.)
	expect(full.distance_to(two)<.00001,"Subdividing a frame preserves angular position and velocity")

func exercise():
	Book.configure()
	_step()
	var sim=Match.new()
	sim.setup({faction=0,region=0,seed=17091,players=2,ffa=false,light=1,weather=1},true)
	var people=People.new()
	for i in 4:
		var player=sim.players[0]
		player.faction=i
		for design in [0,1]:
			var e=sim.create(player,design,false,Vector2.ZERO,.0)
			var model=people.spawn(e)
			root.add_child(model)
			for j in ([0,1] if design==0 else [1]):
				var actor=model.members[j]
				_pattern(actor,i,design+j)
				_march(actor,i,design+j)
			model.free()
	print("TOTAL ",checked," vertices, ",poses," animated poses")
	print("END failures=",failures)
	quit(1 if failures else 0)
