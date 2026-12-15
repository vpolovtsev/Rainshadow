extends SceneTree
# [FICTIONAL] Animation. Measure actual posed glove vertices in the frame
# of the decorative hand-held item rather than testing the target alone.
const People=preload("res://code/people.gd")
const Book=preload("res://code/book.gd")
const Glove=preload("res://tests/glove_points.gd")
var failures=0
var seat_checks=0
var seat_misses=0

func _initialize(): call_deferred("exercise")
func height(p): return p.x*.026+.08*sin(p.y*1.3)

func expect(ok,label):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",label)

func measure(actor,hands):
	var rig=actor.rig
	var fixed=(rig.get_bone_global_pose(actor.bones[2])*actor.gear.model.transform).affine_inverse()
	var centers=[]
	var matrices={}
	for hand in hands:
		var center=Vector3.ZERO
		var outside=0
		var underneath=0
		var spread=AABB()
		for weights in hand:
			var point=Vector3.ZERO
			for item in weights:
				var key=item[0]
				if not matrices.has(key): matrices[key]=fixed*rig.get_bone_global_pose(key)
				point+=(matrices[key]*item[1])*item[2]
			center+=point
			# Check the outside row of fingers and underside of the glove.
			# A rigidly attached hand can still hang off the wrong edge.
			if centers.is_empty():
				if point.z<-.044 and point.z>-.059 and absf(point.y)<.036 and absf(point.x+.23)<.082:
					spread=AABB(point,Vector3.ZERO) if outside==0 else spread.expand(point)
					outside+=1
				if point.y<-.041 and point.y>-.060 and absf(point.z)<.042: underneath+=1
			else:
				if point.x>.06 and point.x<.141 and point.z<-.022 and point.z>-.048: outside+=1
				if point.x>.05 and point.x<.085 and absf(point.z)<.02 and point.y<-.06: underneath+=1
		seat_checks+=1
		var seated=(outside>=25 and spread.size.x>=.078) if centers.is_empty() else outside>=54
		if underneath<19 or not seated:
			seat_misses+=1
		centers.append(center/maxi(1,hand.size()))
	return centers

func exercise():
	Book.configure()
	var people=People.new()
	var peak=0.
	var slip=0.
	var contact_error=0.
	var shoulder=0.
	var settles=0.
	var bodies=0
	for f in 4:
		var unit={id=277+f*71,design=0,kind=0,spec=Book.unit(0,f),count=5,yaw=0.,faction=f}
		var section=people.spawn(unit)
		root.add_child(section)
		for actor in section.members:
			bodies+=1
			var hands=Glove.gloves(actor)
			var baseline=[]
			var peak_pack=.0
			var peak_hands=.0
			var p=Vector2.ZERO
			var held=false
			for i in 186:
				var step=1./30.
				var speed=1.24 if i<45 else (3.16 if i<108 else .0)
				var yaw=smoothstep(1.44,2.33,step*i)*1.07
				p+=Vector2.UP.rotated(-yaw)*speed*step
				var t=5.41+step*i
				actor.advance(p,yaw,speed,self,step,t,5.)
				var r=actor.rig
				var gear=actor.gear
				var chest=r.get_bone_global_pose(actor.bones[2])
				var prop=chest*gear.model.transform
				var load_shift=r.get_bone_pose_position(actor.bones[5])-actor.load_rest
				peak_pack=maxf(peak_pack,load_shift.length())
				peak_hands=maxf(peak_hands,actor.carry_lag.length())
				shoulder=maxf(shoulder,gear.cloth_delta.length())
				if i%12==0:
					var means=measure(actor,hands)
					if baseline.is_empty(): baseline=means
					for side in 2:
						slip=maxf(slip,means[side].distance_to(baseline[side]))
						var palm=r.get_bone_global_pose(actor.bones[8+3*side])
						contact_error=maxf(contact_error,palm.origin.distance_to(prop*gear.CUFF[side]))
				if i==89:
					var a=[prop,actor.pack_lag,gear.cloth_delta]
					actor.advance(p,yaw,speed,self,.0,t,5.)
					held=a==[r.get_bone_global_pose(actor.bones[2])*gear.model.transform,actor.pack_lag,gear.cloth_delta]
			peak=maxf(peak,peak_pack)
			settles=maxf(settles,actor.pack_lag.length())
			expect(held and peak_pack>.001 and peak_pack<=.033 and peak_hands>.005 and peak_hands<=.088,
				"bounded load, moving hands and frozen pose %d/%d"%[f,actor.carriage])
		section.free()
	print("Actors ",bodies," pack ",peak," palm drift ",slip," wrist error ",contact_error," webbing ",shoulder," settled ",settles)
	expect(bodies==20 and shoulder<.25 and shoulder>.02,"all variants and continuous shoulder attachment")
	expect(seat_checks==640 and seat_misses==0,"glove placement in %d sampled poses, misses %d"%[seat_checks,seat_misses])
	expect(slip<.003 and contact_error<.002,"weighted gloves hold their relative pose during changes of pace")
	expect(settles<.012,"secondary motion settles at rest")
	print("END failures=",failures)
	quit(1 if failures else 0)
