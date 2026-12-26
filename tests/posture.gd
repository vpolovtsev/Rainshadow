extends "res://tests/carriage.gd"
# [FICTIONAL] Exercise the imported skin, feet, original capture channels
# and actual grip surfaces during a sustained change in load.
const Stance=preload("res://code/people/posture.gd")
var sole_drift=.0
var contact_drift=.0
var pad=.0
var lace=.0
var stride_gap=.0
var turns=.0
var peak=.0
var head_motion=.0
var holds=0
var touched=0
var step_flags={}
var cut_count=0

func _tracks():
	for key in [&"short",&"long"]:
		var v=Stance.Takes.get_meta(key)
		var close=true
		var variance=.0
		for i in 23:
			close=close and v[i].is_equal_approx(v[96*23+i])
			for j in 96:
				var a=v[j*23+i]
				var b=v[(j+1)*23+i]
				close=close and a.is_finite() and b.is_finite()
				if i not in [0,13,21]: close=close and a.dot(b)>.9
				if j<48 and i in [0,1,2]: variance=maxf(variance,a.distance_to(v[(j+48)*23+i]))
		expect(v.size()==97*23 and close and variance>.006,"Two distinct closed strides "+key)
	var low=Stance.Takes.get_meta(&"lower")
	var high=Stance.Takes.get_meta(&"rise")
	expect(low.size()==78 and high.size()==72 and low[0]==Vector4.ZERO and low[-2]==Vector4.ONE and
		high[-2]==Vector4.ONE and high[34].distance_to(low[38])>.2,"Separate descent and recovery with matching ends")

func _waist(p):
	# Regression for the spikes at the side seam. Test the glove copy and
	# the underlying uniforms, including the variants used by builders.
	var shape=p.body.mesh
	var skin=p.body.skin
	var lookup=[]
	for j in skin.get_bind_count():
		var k=skin.get_bind_bone(j)
		if k<0: k=p.rig.find_bone(skin.get_bind_name(j))
		lookup.append(k)
	var a=shape.surface_get_arrays(0)
	var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	var joints:PackedInt32Array=a[Mesh.ARRAY_BONES]
	var weights:PackedFloat32Array=a[Mesh.ARRAY_WEIGHTS]
	var inside=0
	var wrong=0
	for i in v.size():
		var h=v[i]/.915
		if absf(h.x)<.182 or absf(h.x)>.25 or h.y<1.084 or h.y>=1.38: continue
		inside+=1
		for j in 4:
			var k=4*i+j
			if weights[k]>.0001 and lookup[joints[k]] in [p.bones[6],p.bones[7],p.bones[9],p.bones[10]]: wrong+=1
	expect(inside>35 and wrong==0,"Waist follows the torso, %d vertices and %d attached to arms"%[inside,wrong])
	cut_count+=1

func _pose(p):
	return [p.frames.duplicate(),p.posture.down,p.posture.action,p.gear.model.transform,
		p.gear.cuffs.duplicate(),p.rig.get_bone_global_pose(p.bones[4]),p.left.foot,p.right.foot,
		p.rig.get_bone_global_pose(p.bones[6]),p.rig.get_bone_global_pose(p.bones[9])]

func _exercise(section,e,people,check_hands):
	var first=section.members[0]
	var levels=grid(first.gear.model.mesh) if check_hands else []
	var tips=[{},{}]
	var hands=Glove.gloves(first,{},tips) if check_hands else []
	var last={}
	var original=Vector2.ZERO
	var start=.0
	var drop=.0
	var both=true
	var counter=0
	var stop=false
	for i in 678:
		var t=float(i)/60.
		e.cover=.58 if t>=.66 and t<8.83 else 1.
		e.hold=t>=6.24 and t<8.47
		var pace=1.113*(smoothstep(1.88,2.55,t)-smoothstep(5.26,6.14,t))
		e.vel=Vector2.UP*pace
		original+=e.vel/60.
		section.position=Vector3(original.x,height(original),original.y)
		people.pose(section,e,self,1./60.,t,2.)
		if i==23: start=first.eye_line().y
		if i==105: drop=start-first.eye_line().y
		if i==473: stop=first.posture.action>.98 and first.left.bearing and first.right.bearing
		if check_hands and i in [45,53,58,64,72,120,167,267,388,435,486,569,580,590]:
			# The support hand travels along the fore-end, re-evaluate the
			# actual contact triangles at every stage of its travel.
			measure(first,hands,tips,levels,[[],[]])
		for p in section.members:
			var rig=p.rig
			var gear=p.gear
			var chest=rig.get_bone_global_pose(p.bones[2])
			var head=rig.get_bone_global_pose(p.bones[4]).origin
			var prop=chest*gear.model.transform
			if p.stepping and p.posture.down==1.: step_flags[p.posture.cycle]=true
			var shoulder=rig.get_bone_global_pose(p.bones[6])
			if p.posture.carry and p.posture.caution>.999:
				var end=gear.model.transform*Stance.BACK[gear.costume]
				pad=maxf(pad,end.distance_to(p.posture.seat))
				peak=maxf(peak,p.posture.caution)
			if i:
				var prev=last[p]
				turns=maxf(turns,rad_to_deg(prev[0].angle_to(prop.basis.get_rotation_quaternion())))
				head_motion=maxf(head_motion,prev[1].distance_to(head))
				stride_gap=maxf(stride_gap,absf(p.hip_height-prev[2]))
			for j in 2:
				if p.posture.carry:
					var v=rig.get_bone_global_pose(p.bones[8+3*j]).origin
					contact_drift=maxf(contact_drift,v.distance_to(prop*gear.cuffs[j]))
				var leg=p.left if j==0 else p.right
				if i>1 and i<112 and not leg.bearing: both=false
				if not leg.bearing: continue
				lace=maxf(lace,rig.get_bone_global_pose(leg.boot).origin.distance_to(leg.target))
				if i and last[p][3+j*2]:
					sole_drift=maxf(sole_drift,last[p][4+j*2].distance_to(leg.foot))
			last[p]=[prop.basis.get_rotation_quaternion(),head,p.hip_height,
				p.left.bearing,p.left.foot,p.right.bearing,p.right.foot]
			if not prop.is_finite() or not shoulder.is_finite() or not head.is_finite(): failures+=1
			if i%47==0:
				var stable=_pose(p)
				p.advance(p.location+Vector2.ONE,1.,.0,self,.0,t+1.,2.)
				if stable==_pose(p): holds+=1
				else: failures+=1
			counter+=1
	touched+=counter
	expect(stop and both and drop>.153 and first.posture.down==.0 and first.posture.action==.0,
		"Low walk, hold and recovery %d/%d, eye change %.4f"%[e.faction,e.design,drop])
	section.hide()
	for p in section.members:
		if p.posture.displaced or p.posture.caution!=.0: failures+=1
	section.free()

var seen=[]
var eye_match=1.
var flash_match=1.
var ripple=.0

func _observe(at:Vector3,axis:Vector3,end:Vector3):
	seen.append([at,axis,end])

func _front(section,e,people):
	var p=section.members[0]
	var q=p.posture
	var cue=section.observation
	section.isolate(0)
	e.vel=Vector2.ZERO
	e.cover=1.
	e.hold=false
	var saved=e.duplicate(true)
	var t=1./60.
	people.pose(section,e,self,t,.0,3.)
	var origin=p.location
	var place=Vector3(origin.x,1.117,origin.y)
	var first=place+Vector3(13.,.0,18.)
	var other=place+Vector3(-21.,.0,9.)
	for i in 116:
		cue.look(first)
		people.pose(section,e,self,t,t*i,3.)
	var pad=q.frame(p)
	eye_match=minf(eye_match,(-pad.basis.x.normalized()).dot(pad.origin.direction_to(first)))
	expect(q.caution>.999 and q.focus==first and cue.flashes==0 and seen.is_empty() and
		p.left.bearing and p.right.bearing,"A steady look turns the actor without an effect "+str(e.faction))
	var witness=section.members[1]
	witness.visible=true
	var gap=Vector2(first.x,first.z)-origin
	var offset=gap.normalized()*.92
	witness.location=origin+offset
	var blocks=not cue.clear_view(section,p,origin)
	witness.location=origin-offset
	var open=cue.clear_view(section,p,origin)
	witness.location=origin+offset
	witness.hide()
	expect(blocks and open and cue.clear_view(section,p,origin),"Only a visible neighbour ahead interrupts the movement")
	cue.cue(first,_observe)
	cue.cue(other,_observe)
	cue.look(first)
	var keep=_pose(p)
	people.pose(section,e,self,.0,10.,3.)
	expect(cue.pending.is_valid() and cue.point==other and cue.flashes==0 and keep==_pose(p),
		"A held click keeps the newest mark through hover and a frozen frame")
	var kicked=false
	var watched=false
	for i in 200:
		people.pose(section,e,self,t,t*(116+i),3.)
		if i==0: watched=cue.flashes==0
		if cue.flashes and not kicked:
			kicked=true
			var model=q.frame(p)
			var tip=model*q.ENDS[e.faction]
			var axis=-model.basis.x.normalized()
			var value=axis.dot(tip.direction_to(other))
			flash_match=minf(value,flash_match)
			expect(seen.size()==1 and tip.distance_to(seen[0][0])<.001 and axis.is_equal_approx(seen[0][1]) and
				seen[0][2]==other and q.jolt==.0,"The cue samples the posed tip before the rebound")
		ripple=maxf(ripple,q.jolt)
	expect(watched and kicked and cue.flashes==1 and seen.size()==1 and q.jolt==.0 and not cue.pointing and
		not q.focus.is_finite() and e==saved and p.location==origin,"Turn, rebound, expiry and unchanged field data")
	seen.clear()
	cue.cue(other,_observe)
	section.hide()
	section.show()
	for i in 60: people.pose(section,e,self,t,6.+i*t,3.)
	expect(cue.flashes==1 and seen.is_empty() and q.caution==.0 and q.follow==Quaternion.IDENTITY and
		not cue.pointing and not cue.pending.is_valid(),"Hiding the performer cancels every pending movement")
	section.free()

# [FICTIONAL] Hold a rail, bring one rifle up, then retreat into cover.
func _rail(people,data):
	var e=data.duplicate()
	var section=people.spawn(e)
	root.add_child(section)
	e.vel=Vector2.ZERO
	e.hold=false
	e.cover=.92
	e.rim=1.194
	e.line=Vector2.UP
	section.isolate(0)
	var p=section.members[0]
	var cue=section.observation
	var dt=1./60.
	var clearance=-INF
	var lowest=2.
	var high=.0
	var last=.0
	var peak_step=.0
	var start=[]
	var slide=.0
	seen.clear()
	for i in 384:
		if i==112:
			cue.cue(Vector3(.0,1.02,-22.),_observe)
		people.pose(section,e,self,dt,i*dt,4.)
		var root_y=p.hip_height
		if i>0: peak_step=maxf(peak_step,absf(root_y-last))
		last=root_y
		if i==111: start=[p.left.foot,p.right.foot]
		if i<110: lowest=minf(lowest,root_y)
		if i>111:
			high=maxf(high,root_y)
			slide=maxf(slide,maxf(p.left.foot.distance_to(start[0]),p.right.foot.distance_to(start[1])))
		if not seen.is_empty() and not is_finite(clearance):
			var tip=seen[0][0]
			var axis=seen[0][1]
			var edge=tip+axis*((-1.52-tip.z)/axis.z)
			clearance=edge.y-height(Vector2(edge.x,edge.z))-e.rim
		for leg in [p.left,p.right]:
			lace=maxf(lace,p.rig.get_bone_global_pose(leg.boot).origin.distance_to(leg.target))
	print("Rail ",e.faction," feet ",slide," up ",high-lowest," step ",peak_step," clear ",clearance," down ",last-lowest)
	expect(seen.size()==1 and clearance>.008 and high-lowest>.267 and last-lowest<.051,
		"The displayed shot clears the low rail before the carrier settles again")
	expect(slide<.015 and peak_step<.036,"Deep posture keeps two planted boots and a smooth change of height")
	seen.clear()
	section.free()


func exercise():
	_tracks()
	Book.configure()
	var people=People.new()
	for faction in 4:
		for design in [0,10,-1]:
			var role=maxi(0,design)
			var spec=Book.unit(role,faction)
			var e={id=873+faction*3,design=design,kind=0,spec=spec,count=spec.count,yaw=.0,faction=faction}
			var section=people.spawn(e)
			root.add_child(section)
			_waist(section.members[0])
			if design==0:
				_exercise(section,e,people,true)
				var watch=people.spawn(e)
				root.add_child(watch)
				_front(watch,e,people)
				_rail(people,e)
			else: section.free()
		print("Contact samples ",seat_checks," missed ",seat_misses," minima ",worst)
	print("Forward agreement ",eye_match," first cue ",flash_match," strongest rebound ",ripple)
	expect(eye_match>.97 and flash_match>.99949 and ripple>.94,"Stable lifted pose, visible arc and recoil")
	print("Locks ",sole_drift," boot ",lace," wrist ",contact_drift," pad ",pad," spine ",stride_gap," head ",head_motion," load ",turns)
	expect(cut_count==12 and touched>13000 and holds>200 and step_flags.size()==2,"Variants, freeze and both strides")
	expect(seat_misses==0 and seat_checks==112,"Three or more fingers and palm stay on both art levels")
	expect(peak>.99 and pad<.026 and contact_drift<.002,"Two hand contacts and a supported stock")
	expect(sole_drift<.0001 and lace<.004,"Stationary soles through weight transfer and both recovery steps")
	expect(stride_gap<.032 and head_motion<.047 and turns<6.,"No discontinuity on the loaded circuit")
	print("END failures=",failures)
	quit(1 if failures else 0)
