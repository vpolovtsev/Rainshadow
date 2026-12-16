extends SceneTree
# [FICTIONAL] A moving, lit volume follows the game clock. The distant
# sprite sequence shares the same source and never takes over a dust puff.
const Puffs=preload("res://code/atmos/billows.gd")
const Plume=preload("res://code/atmos/plume.gd")
var failures=0

func height(p): return .021*p.x+.04*p.y

func expect(ok,msg):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",msg)

func _initialize(): call_deferred("exercise")

func _field():
	var n=Plume.SIZE
	var raw=FileAccess.get_file_as_bytes(Plume.FIELD).decompress(Plume.ROW*n,FileAccess.COMPRESSION_DEFLATE)
	expect(raw.size()==4*n*n*n,"Complete four-channel field")
	if raw.size()!=4*n*n*n: return
	for axis in 3:
		var stride=[4,4*n,4*n*n]
		var across=Vector4.ZERO
		var inside=Vector4.ZERO
		for i in n:
			for j in n:
				var base=stride[(axis+1)%3]*i+stride[(axis+2)%3]*j
				for c in 4:
					across[c]+=absi(raw[base+c]-raw[base+c+stride[axis]*(n-1)])
					inside[c]+=absi(raw[base+c]-raw[base+c+stride[axis]])
		var ok=true
		for c in 4:
			ok=ok and inside[c]>n*n*3 and across[c]>.66*inside[c] and across[c]<1.46*inside[c]
		expect(ok,"Continuous tiling across axis %d"%axis)

func _pose(volume):
	var box=volume.volumes[0]
	var bulb=volume.lamps[0]
	return [box.position,box.get_instance_shader_parameter(&"plume"),box.get_instance_shader_parameter(&"draft"),
		bulb.position,bulb.light_energy,bulb.omni_range]

func _fades(f,eye,point,now):
	var volume=f.volume
	var s=f.columns.front()
	var state=_pose(volume)
	var ps=f.plumes.size()
	var next=s.next
	var aligned=true
	for tier in [1,2]:
		f.level(tier)
		var far=Plume.FAR[tier]
		for weight in [1.,.5,.0,.5,1.]:
			eye.position=point+Vector3.BACK*lerpf(far,far*.65,weight)
			f.draw(now,eye)
			aligned=aligned and not volume.projections[0].is_visible_in_tree() and not volume.streaks[0].is_visible_in_tree()
			aligned=aligned and absf(s.blend-weight)<.0001 and ps==f.plumes.size() and next==s.next
			if weight==1.:
				aligned=aligned and volume.active==1 and f.mesh.visible_instance_count==0 and state==_pose(volume)
			elif weight==.0:
				aligned=aligned and not volume.volumes.front().visible and f.mesh.visible_instance_count==f.visible.size()
			else:
				aligned=aligned and f.mesh.visible_instance_count>0 and volume.active==1
				aligned=aligned and is_equal_approx(float(state[4])*.5,volume.lamps[0].light_energy)
	expect(aligned,"Both tiers trade opacity, keep age and release a distant lamp")

func exercise():
	_field()
	var stage=Node3D.new()
	root.add_child(stage)
	var eye=Camera3D.new()
	stage.add_child(eye)
	var point=Vector3(2.,1.38,-1.7)
	eye.position=point+Vector3.BACK*23.
	var f=Puffs.new()
	f.bind(stage,self,1)
	f.level(2)
	var v=f.volume
	expect(v.ready and v.lamps.size()==8 and v.volumes.size()==8 and Plume.breeze!=null,
		"Fixed pool and shared 3D flow texture")
	if not v.ready:
		stage.queue_free()
		await process_frame
		quit(1)
		return
	f.ignition(point,3.,24.)
	f.draw(2.9,eye)
	expect(v.active==0,"Future ignition stays hidden")
	for i in 117: f.draw(3.+float(i)/30.,eye)
	f.draw(6.9,eye)
	var state=_pose(v)
	var patch=v.projections[0]
	expect(patch.is_visible_in_tree() and patch.get_instance_shader_parameter(&"plume")==state[1] and
		patch.get_instance_shader_parameter(&"draft")==state[2],"Projection shares the moving volume at Cinematic")
	expect(v.active==1 and state[0]==point and state[4]>1. and v.lamps[0].is_visible_in_tree() and
		f.visible.size()>12 and f.mesh.visible_instance_count==0,"A single near volume replaces all its projected packets")
	var box=v.volumes.front()
	var clock=box.get_instance_shader_parameter(&"plume")
	expect(clock!=null and clock.is_finite() and is_equal_approx(clock.x,3.9) and clock.w>16. and clock.w<24.,
		"The top climbs on presentation time")
	var fuel=box.get_instance_shader_parameter(&"fuel")
	for tier in [1,2]:
		f.level(tier)
		for d in [11.,70.,213.,21.,23.]:
			eye.position=point+Vector3.BACK*d
			f.draw(6.9,eye)
			expect(v.active==1 and f.mesh.visible_instance_count==0 and
				v.sparks[0].is_visible_in_tree()==(d<84.) and v.streaks[0].is_visible_in_tree()==(d<35.) and patch.is_visible_in_tree()==(d<147.) and
				box.get_instance_shader_parameter(&"plume")==state[1],
				"Tier %d at %.1f m keeps the same column with local heat and shade"%[tier,d])
	eye.position=point-Vector3.BACK*23.
	eye.look_at(point)
	f.draw(6.9,eye)
	expect(state==_pose(v) and fuel==box.get_instance_shader_parameter(&"fuel"),"View reversal leaves the spatial sample and local light alone")
	eye.position=point+Vector3.BACK*23.
	eye.look_at(point)
	_fades(f,eye,point,6.9)
	eye.position=point+Vector3.BACK*23.
	f.climate=2
	f.draw(6.9,eye)
	expect(v.lamps[0].light_energy<state[4] and v.lamps[0].light_energy>.0,"Rain damps firelight")
	f.climate=1
	f.draw(6.9+1./30.,eye)
	expect(state!=_pose(v) and absf(box.get_instance_shader_parameter(&"plume").x-3.9-1./30.)<.0001,"One step advances the flow")
	f.smoulder(point,6.9,.61)
	f.draw(7.1,eye)
	expect(f.mesh.visible_instance_count==2 and v.active==1,"Independent short wisps keep their own opacity")
	f.draw(22.,eye)
	expect(v.active==1 and not v.lamps[0].visible and f.columns[0].blend<1. and f.columns[0].blend>.0,
		"Residual soot outlives the hot light")
	f.draw(33.,eye)
	expect(v.active==0 and not box.visible and f.columns.is_empty() and f.mesh.visible_instance_count==0,
		"Exhausted sources leave no stale light or geometry")
	f.clear()
	f.ignition(point,.0,5.2,true)
	f.draw(3.,eye)
	expect(v.active==1 and is_equal_approx(box.get_instance_shader_parameter(&"plume").w,12.4),"Shorter viewer ceiling")
	var old=f.columns[0]
	for i in 8: f.ignition(point+Vector3.RIGHT*i,3.,24.)
	f.draw(3.4,eye)
	expect(v.active==8 and old.blend==.0 and f.columns.size()==8 and v.volumes.back().visible,"Ninth source releases the oldest trail")
	f.level(0)
	f.ignition(point,4.,5.)
	f.draw(4.3,eye)
	expect(v.active==0 and f.columns.is_empty() and v.volumes.all(func(body):return not body.visible)
		and v.lamps.all(func(bulb):return not bulb.is_visible_in_tree()),"Fast mode releases all eight lights")
	stage.queue_free()
	await process_frame
	print("END failures=",failures)
	quit(1 if failures else 0)
