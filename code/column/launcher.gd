extends "res://code/column/traverse.gd"
# [FICTIONAL] The wheeled exhibits use a rising rack on a rotating bed.
# These are animation guides on the game art. The pose, lamp and smoke
# callbacks never determine a shot, a trajectory or a combat result.
# Ring, hinge and centre of the painted forward face in the folded mesh.
const RACKS={
	140:[2.044,Vector2(1.739,3.663),Vector3(0.,2.174,-.37)],
	141:[2.54,Vector2(2.207,4.818),Vector3(0.,3.107,-1.488)],
	142:[2.41,Vector2(1.899,3.845),Vector3(0.,2.452,-.102)],
	143:[2.182,Vector2(2.052,4.371),Vector3(0.,2.554,-1.185)],
}
# The two sides share a transverse axis. See Carrier.rams in the art bake.
const LINKS={
	140:[Vector3(0.,1.578,2.542),Vector3(0.,1.754,.987)],
	141:[Vector3(0.,2.113,3.218),Vector3(0.,2.394,1.117)],
	142:[Vector3(0.,1.861,2.878),Vector3(0.,2.028,1.061)],
	143:[Vector3(0.,1.956,3.159),Vector3(0.,2.145,1.201)],
}
const BACKS=[4.106,5.69,4.21,4.718]
const BEATS=[2.47,3.722,7.084,7.99]
const ELEVATION=[.471,.42,.479,.437]
var base_eye:Vector3
var tip_eye:Vector3
var front:Vector3
var last_tail=Vector3.INF
var last_axis=Vector3.FORWARD
var row=0
var apertures:Array[Vector3]=[]
# Two exact twenty-bit fields fit the largest graphic. The z component
# identifies the most recent aperture and w holds the dying inner glow.
var ports=PackedInt32Array()
var ports_used=Vector4.ZERO
var pass_index=0

static func rig(key:int,mesh:ArrayMesh,salvage:ArrayMesh):
	var spec=Design.new()
	spec.build(key,mesh,salvage,RACKS[key])
	return spec

func bind(value:Design,body:MeshInstance3D):
	super.bind(value,body)
	base_eye=LINKS[value.subject][0]
	tip_eye=LINKS[value.subject][1]
	row=value.subject-140
	axis=Vector3.FORWARD
	front=end
	# Visit a different visible opening on successive cues. Keep the
	# camera fixed on the centre, independent of the flash being shown.
	match row:
		0:
			for j in [3,2,5,0,4,1]:
				ports.append(j)
				apertures.append(Vector3((j%3-1)*.38,1.966+.416*(j/3),end.z))
		1:
			for h in [1,0,2]:
				for j in [-1,2,1,-2]:
					ports.append(h*4+(2 if j>0 else 0)+absi(j)-1)
					var x=signi(j)*(absi(j)+(.5 if h<2 else -.5))*.43
					apertures.append(Vector3(x,2.682+h*.425,end.z))
		2:
			for i in 40:
				var j=(i*17+32)%40
				ports.append(j)
				apertures.append(Vector3((j%10-4.5)*.183,2.179+(j/10)*.182,end.z))
		3:
			ports=PackedInt32Array([1,2,3,0])
			for x in [-.843,.303,.843,-.303]:
				apertures.append(Vector3(x,end.y,end.z))

func apply_pose():
	super.apply_pose()
	# Both eyes turn on their own pins. The polished shaft slides
	# through the dark collar without either half changing length.
	var lifted=tube.transform*tip_eye
	var turn=(tip_eye-base_eye).signed_angle_to(lifted-base_eye,Vector3.RIGHT)
	var tilt=Basis(Vector3.RIGHT,turn)
	parts[JACK].transform=_about(base_eye,tilt)
	parts[ROD].transform=Transform3D(tilt,lifted-tilt*tip_eye)

func _publish_ports():
	tube.set_instance_shader_parameter(&"used_ports",ports_used)

func clear():
	super.clear()
	# Keep the marks when culled, hidden or retired, without a frozen glow.
	if ports_used.w>.0:
		ports_used.w=.0
		_publish_ports()

func _fire():
	if pass_index==apertures.size():
		pass_index=0
		ports_used=Vector4.ZERO
	end=apertures[pass_index]
	var port=ports[pass_index]
	var bank=port/20
	ports_used[bank]=float(int(ports_used[bank]) | (1 << (port%20)))
	ports_used.z=float(port+1)
	ports_used.w=1.
	_publish_ports()
	pass_index+=1
	last=mouth()
	last_tail=tube.to_global(Vector3(end.x,end.y,BACKS[row]))
	last_axis=(last-last_tail).normalized()
	released+=1
	pending=false
	elapsed=.0
	remaining=1.637
	if flash.is_valid(): flash.call(last,last_axis,last_tail)
	if not demo: flash=Callable()

func simulate(dt:float,actor):
	if dt<=0.: return
	var delta=minf(dt,.32)
	var ticks=ceili(delta*90.)
	var part=delta/ticks
	var inverse=frame.global_basis.transposed()
	for i in ticks:
		remaining=maxf(.0,remaining-part)
		elapsed+=part
		var horizontal=.0
		var vertical=.0
		if demo:
			phase+=part
			var stage=fposmod(phase,EXERCISE)
			if stage<.34:
				cue=0
				# The catalogue loops to a fresh load while folded.
				if pass_index:
					pass_index=0
					ports_used=Vector4.ZERO
					_publish_ports()
			if stage<9.03:
				horizontal=.689 if stage<4.647 else -.96
				vertical=ELEVATION[row] if stage<4.647 else .361+.022*row
			if cue<BEATS.size() and stage>=BEATS[cue]:
				pending=true
				cue+=1
		elif target.is_finite() and (remaining>.0 or pending):
			var offset=inverse*(target-frame.global_position)
			horizontal=atan2(-offset.x,-offset.z+ring.z)
			vertical=ELEVATION[row]
		elif actor.get("order","")=="ground" and actor.get("owner",0)==0 and actor.has("dest"):
			var to:Vector2=actor.dest-actor.pos
			if to.length_squared()>4.:
				horizontal=angle_difference(actor.yaw,atan2(-to.x,-to.y))
				vertical=ELEVATION[row]
		else:
			target=Vector3.INF
		# Lift clear of the folded bed before turning. Pass down the
		# centre line before letting the pack rest on its supports.
		var waiting=pitch<.115 and vertical>.12 and absf(yaw)<.009
		if absf(yaw)>.009: vertical=maxf(.155,vertical)
		var turn=_approach(yaw,.0 if waiting else horizontal,speed,part,1.412,3.442)
		var up=_approach(pitch,vertical,lift,part,.536,1.293)
		yaw=turn.x
		speed=turn.y
		pitch=clampf(up.x,.0,.503)
		lift=up.y
		if pending and not waiting and absf(angle_difference(yaw,horizontal))<.012 and absf(vertical-pitch)<.007:
			apply_pose()
			_fire()
	if ports_used.w>.0:
		ports_used.w=1.-smoothstep(.03,.947,elapsed)
		_publish_ports()
	apply_pose()
