extends SceneTree
# [FICTIONAL] Cosmetic Sandbox placement, including a moving actor,
# delayed panel swaps, sparse edits and a quiet final shape.
const Factory=preload("res://code/column.gd")
const Damage=preload("res://code/aftermath.gd")
const Pick=preload("res://code/sandbox_pick.gd")
const Panels=preload("res://code/column/panels.gd")
var failures=0
var damage=Damage.new()
var land=Vector2(17.3,-124.71)
var worst=.0
var hidden=true
var motion=true
var count=0
var cached=true

func height(p): return 1.6+Vector2(-.167,.093).dot(p-land)
func expect(ok,label):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",label)

func _initialize(): call_deferred("exercise")

func _pick(vehicle,eye:Vector3,goal:Vector3):
	var out={eye=eye,dir=eye.direction_to(goal),nearest=2500.,skin=Vector3.INF,id=0,lot=99}
	if not Pick._painted(out,vehicle,vehicle.unit_id,damage): return out
	count+=1
	var p=out.contact-eye
	worst=maxf(worst,p.cross(out.dir).length())
	motion=motion and out.id==vehicle.unit_id and out.lot==0 and out.nearest<=2500.
	motion=motion and vehicle.body.to_global(out.skin).is_equal_approx(out.contact)
	var behind=out.duplicate()
	behind.nearest*=.81
	behind.skin=Vector3.INF
	hidden=hidden and not Pick._painted(behind,vehicle,vehicle.unit_id,damage) and behind.skin==Vector3.INF
	# A nearer opaque volume can replace the provisional body mark.
	var roof=out.duplicate()
	Pick._check(roof,AABB(Vector3.ONE*-.5,Vector3.ONE),Transform3D(Basis.IDENTITY,eye+p*.47))
	hidden=hidden and roof.skin==Vector3.INF and roof.id==0 and roof.nearest<out.nearest
	return out

func exercise():
	var fleet=Factory.new()
	var variants=0
	var memory=true
	var quiet=true
	var first_cost=[]
	var funded=[]
	var cold=[]
	var cost=[]
	for series in [2,3,9,13,14,15]:
		for side in 4:
			var id=series*10+side
			var e={id=id,design=series,kind=mini(9,series),faction=side,air=false,hp=92.,max_hp=100.,
				strikes=0,yaw=id*.921,vel=Vector2.ZERO}
			var vehicle=fleet.spawn(e)
			root.add_child(vehicle)
			vehicle.position=Vector3(land.x,0.,land.y)
			vehicle.rotation.y=e.yaw
			vehicle.place(e,self,.016,8.)
			var obj=vehicle.body
			var source=obj.mesh
			var begin=Time.get_ticks_usec()
			damage.prepare(source,id)
			first_cost.append(Time.get_ticks_usec()-begin)
			var request=damage.surfaces[source]
			damage.prepare(source,id)
			cached=cached and damage.surfaces[source]==request
			begin=Time.get_ticks_usec()
			var tree=damage.surface(source)
			funded.append(Time.get_ticks_usec()-begin)
			begin=Time.get_ticks_usec()
			var control=source.generate_triangle_mesh()
			cold.append(Time.get_ticks_usec()-begin)
			cached=cached and tree!=control and tree.get_faces()==control.get_faces()
			var pins=[]
			var early=[]
			for j in 11:
				var center=source.get_aabb().get_center()
				var p=Vector3(center.x,1.32,center.z+(j-5)*.294)
				var eye=obj.to_global(p+Vector3(12. if (j%2==0) else -11.,2.7+j*.26,2.14-j*.43))
				begin=Time.get_ticks_usec()
				var hit=_pick(vehicle,eye,obj.to_global(p))
				cost.append(Time.get_ticks_usec()-begin)
				if hit.skin.is_finite(): pins.append(hit.skin)
				cached=cached and damage.surface(source)==tree
			if pins.size()<6:
				print("Insufficient contact points ",id," count ",pins.size())
				vehicle.free()
				continue
			variants+=1
			# Several edits can arrive before the pose is published.
			for j in 6:
				e.strikes+=1
				damage.pin(vehicle,j,pins[j],j%3)
				if j in [0,1,5]:
					damage.apply(vehicle,e)
					var frame=vehicle.get_meta(&"surface_wear")
					if j==1: early=frame.marks.slice(0,2)
					memory=memory and frame.local==pins[j]
					if j==5:
						memory=memory and frame.serials==[0,1,4,5] and frame.marks.slice(0,2)==early
						memory=memory and frame.marks[2]==Vector4(pins[4].x,pins[4].y,pins[4].z,.56)
			var old=damage.contact(vehicle)
			vehicle.position+=Vector3(1.66,-.56,5.4)
			vehicle.rotate_y(-.592)
			vehicle.place(e,self,.032,8.)
			var current=damage.contact(vehicle)
			motion=motion and current.distance_to(old)>1. and current.is_equal_approx(obj.to_global(pins[5]))
			# Skip several display samples, including a non-body edit.
			damage.pin(vehicle,6,Vector3.INF,1)
			damage.pin(vehicle,9,pins[1],0)
			e.strikes=10
			damage.wreck(vehicle,e)
			vehicle.rest_on(self)
			vehicle.fall(10.)
			var keys=vehicle.get_meta(&"pinned_paint")
			var state=vehicle.get_meta(&"surface_wear")
			memory=memory and keys.size()==3 and keys.has(0) and keys.has(1) and keys.has(9)
			quiet=quiet and state.marks.slice(0,2)==early and state.local==pins[1] and vehicle.scatter.finished
			vehicle.free()
	var deadline=Time.get_ticks_msec()+60000
	while not Panels.pending.is_empty() and Time.get_ticks_msec()<deadline:
		await process_frame
	expect(Panels.pending.is_empty(),"late meshes retire after the tests")
	expect(variants==24 and count>=213 and worst<.0002,"%d ground variants, %d surface picks, furthest offset %.8f"%[variants,count,worst])
	expect(cached and damage.surfaces.size()==24,"one background job per design matches the engine faces")
	var newest=ArrayMesh.new()
	damage.prepare(newest,22)
	var task=damage.surfaces[newest]
	var count_at_close=damage.surfaces.size()
	damage.close()
	expect(count_at_close==25 and damage.surfaces.is_empty() and task.job<0 and task.tree!=null,"field reset joins pending work and drops picking geometry")
	expect(memory and motion,"local marks survive motion and sparse serial changes in four slots")
	expect(hidden,"ray end and nearer opaque object both supersede a body mark")
	expect(quiet,"quiet final shell retains the earlier pair and last requested surface")
	funded.sort()
	cold.sort()
	first_cost.sort()
	cost.sort()
	print("Microseconds building on first edit min/median/max ",cold[0]," ",cold[12]," ",cold.back())
	print("Microseconds in worker and join min/median/max ",funded[0]," ",funded[12]," ",funded.back())
	print("Microseconds on main thread at spawn min/median/max ",first_cost[0]," ",first_cost[12]," ",first_cost.back())
	print("Microseconds two queries and occluder median/max ",cost[cost.size()/2]," ",cost.back())
	print("END failures=",failures)
	quit(failures)
