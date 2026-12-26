extends RefCounted
# [FICTIONAL] Pivots sampled on these game meshes. These are presentation
# controls. No angle, time or offset here is consulted by combat or AI.
const HULL=0
const UPPER=1
const TUBE=2
const CARRIER=3
const REST=4
# The wheeled lifts use their own last two groups in the same slot table.
const JACK=3
const ROD=4
# Turntable centre Z, gun hinge (height,Z), mouth in the rest shape.
const POINTS={
	20:[-.243,Vector2(1.907,-2.054),Vector3(-.003,2.257,-6.292)],
	21:[-.017,Vector2(1.831,-1.616),Vector3(.0,2.12,-6.279)],
	22:[.200,Vector2(1.622,-1.16),Vector3(.0,1.622,-5.576)],
	23:[.037,Vector2(1.774,-1.741),Vector3(.0,1.966,-6.301)],
	# [FICTIONAL] Roof stations in patrols.py. The gimbals and muzzle
	# markers belong to the posed art, separate from the combat rules.
	130:[.079,Vector2(3.012,-.193),Vector3(.0,3.012,-1.3444)],
	131:[-.148,Vector2(2.357,-.222),Vector3(.0,2.357,-1.2031)],
	132:[.284,Vector2(2.791,-.063),Vector3(.0,2.791,-1.2192)],
	133:[-.071,Vector2(3.027,-.413),Vector3(.0,3.027,-1.4476)],
	# Extra entries on the guns are the folding rest pivot and recoil in the film.
	30:[1.08,Vector2(2.298,-.682),Vector3(.0,2.43784,-6.27425),Vector3(.0,1.426,-2.733),.411],
	31:[.991,Vector2(2.184,-.793),Vector3(.0,2.4235,-8.04805),Vector3(.0,1.419,-2.854),.386],
	32:[.526,Vector2(2.106,-1.149),Vector3(.0,2.20704,-7.88424),Vector3(.0,1.228,-2.842),.465],
	33:[1.308,Vector2(2.189,-.592),Vector3(.0,2.34865,-6.09568),Vector3(.0,1.409,-2.834),.426],
}
const UNIFORMS=[&"patina",&"arches",&"pickup",&"loss",&"fire_seed",&"cab_axis",
	&"strike0",&"strike1",&"strike2",&"strike3"]

# [FICTIONAL] Store each set of imported index buffers once per design.
# Split on the original material boundaries including the smaller LODs.
# The same body coordinates drive sand, weathering, glass and dents. A
# renderer-visible rigid transform provides the depth and velocity passes.
class Design:
	var subject:int
	var anchors:Array
	var hydraulic=false
	var sources:Array
	var groups=[[],[],[]]
	var slot=PackedInt32Array()
	var dense:Array
	var remains:Array
	var roof=PackedVector2Array()

	static func section(label:String) -> int:
		if label.ends_with("Upper"): return UPPER
		if label.ends_with("Tube"): return TUBE
		if label.ends_with("Jack"): return JACK
		if label.ends_with("Rod"): return ROD
		if label.ends_with("Carrier"): return CARRIER
		if label.ends_with("Rest"): return REST
		return HULL

	static func surfaces(mesh:ArrayMesh,indices:Array):
		var data=mesh.get("_surfaces")
		var out=[]
		for set_ids in indices:
			var surfaces=[]
			for i in set_ids: surfaces.append(data[i])
			var view=ArrayMesh.new()
			if not surfaces.is_empty(): view.set("_surfaces",surfaces)
			out.append(view)
		return out

	func build(key:int,mesh:ArrayMesh,salvage:ArrayMesh,custom:Array=[]):
		subject=key
		if key/10==13:
			roof=salvage.get_meta(&"roof")
			assert(roof.size()>=90)
		hydraulic=not custom.is_empty()
		anchors=custom if hydraulic else POINTS[key]
		if hydraulic or anchors.size()>3: groups.append_array([[],[]])
		for j in mesh.get_surface_count():
			var label=String(mesh.surface_get_material(j).resource_name)
			var index=section(label)
			groups[index].append(j)
			slot.append(index)
		assert((hydraulic or groups[TUBE].size()==1) and groups.all(func(g): return not g.is_empty()))
		sources=surfaces(mesh,groups)
		var shadow=mesh.shadow_mesh
		if shadow and shadow.get_surface_count()==mesh.get_surface_count():
			var simple=surfaces(shadow,groups)
			for i in groups.size(): sources[i].shadow_mesh=simple[i]
		# Keep the frame's old streams for the ray scene, split only where
		# something remains attached to the moving part after the breakup.
		var map=salvage.get_meta(&"slots")
		var installed=[]
		for i in groups.size(): installed.append([])
		for i in map.size(): installed[slot[map[i]]].append(i)
		var result=surfaces(salvage,installed)
		for i in installed.size():
			if installed[i].is_empty(): continue
			var rays=[]
			var ids=PackedInt32Array()
			for j in installed[i]:
				rays.append(salvage.get_meta(&"ray_surfaces")[j])
				ids.append(map[j])
			result[i].set_meta(&"slots",ids)
			result[i].set_meta(&"ray_surfaces",rays)
			remains.append([i,result[i],ids])

	func close_mesh(mesh):
		if dense.is_empty(): dense=surfaces(mesh,groups)
		return dense

static func layout(key:int,shell:ArrayMesh,salvage:ArrayMesh):
	if not POINTS.has(key): return null
	var spec=Design.new()
	spec.build(key,shell,salvage)
	return spec

var design:Design
var frame:MeshInstance3D
var parts:Array[MeshInstance3D]=[]
var upper:MeshInstance3D
var tube:MeshInstance3D
var long_gun=false
var patrol=false
var foot:Vector3
var stow=.0
var throw_length=.254
var ring:Vector3
var hinge:Vector3
var end:Vector3
var axis:Vector3
var yaw=.0
var pitch=.0
var speed=.0
var lift=.0
var recoil=.0
var elapsed=9.
var released=0
var target=Vector3.INF
var remaining=.0
var pending=false
var demo=false
var phase=.0
var flash:Callable
var last=Vector3.INF
var cue=0
const EXERCISE=12.
const FIRST=2.24
const SECOND=6.95

func bind(value:Design,body:MeshInstance3D):
	design=value
	frame=body
	var a=design.anchors
	ring=Vector3(0.,0.,a[0])
	hinge=Vector3(0.,a[1].x,a[1].y)
	end=a[2]
	axis=(end-hinge).normalized()
	long_gun=a.size()>3
	patrol=design.subject/10==13
	if patrol: throw_length=[.052,.034,.042,.057][design.subject%10]
	if long_gun:
		foot=a[3]
		throw_length=a[4]
	# The original mesh owns the slot table used by the common close skin
	# loader and breakup code. Only the child instances draw or cast.
	frame.layers=0
	frame.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	frame.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	for i in design.groups.size():
		var node=MeshInstance3D.new()
		node.name=["Lower","Bed","Rack","Sleeve","Ram"][i] if design.hydraulic else ["Lower","Upper","Sleeve","Carrier","TravelRest"][i]
		node.mesh=design.sources[i]
		parts.append(node)
		if i in [TUBE,CARRIER] or (design.hydraulic and i==ROD): parts[UPPER].add_child(node)
		else: frame.add_child(node)
	upper=parts[UPPER]
	tube=parts[TUBE]
	sync_materials()
	sync_paint()

func sync_materials():
	for i in parts.size():
		var slots=design.groups[i]
		for j in slots.size():
			parts[i].set_surface_override_material(j,frame.get_active_material(slots[j]))

func pressure(mesh:ArrayMesh):
	var dense=design.close_mesh(mesh)
	for i in parts.size():
		parts[i].set_meta(&"rest_mesh",design.sources[i])
		parts[i].mesh=dense[i]
	sync_materials()

func release_skin():
	for i in parts.size():
		if not parts[i].has_meta(&"rest_mesh"): continue
		parts[i].mesh=design.sources[i]
		parts[i].remove_meta(&"rest_mesh")
	sync_materials()

func sync_paint(groups=PackedInt32Array()):
	for key in UNIFORMS:
		var value=frame.get_instance_shader_parameter(key)
		if value!=null:
			for node in parts: node.set_instance_shader_parameter(key,value)
	for i in groups.size():
		if groups[i]<0: continue
		for part in parts.size():
			if part!=groups[i]: parts[part].set_instance_shader_parameter("strike%d"%i,Vector4.ZERO)

func pickup(value:Vector4):
	for node in parts: node.set_instance_shader_parameter(&"pickup",value)

func local_pose(section:int) -> Transform3D:
	if parts[section].get_parent()==upper: return upper.transform*parts[section].transform
	return parts[section].transform

# [FICTIONAL] Baked deck and equipment limits under the moving tip.
# Luggage changes the second value until its straps release on loss.
func clearance(bearing:float) -> Vector2:
	var sweep=design.roof
	var station=fposmod(bearing,TAU)*sweep.size()/TAU
	var i=floori(station)
	return sweep[i%sweep.size()].lerp(sweep[(i+1)%sweep.size()],station-i)

func mouth() -> Vector3:
	return tube.to_global(end)

func _about(point:Vector3,orientation:Basis) -> Transform3D:
	return Transform3D(orientation,point-orientation*point)

func apply_pose():
	upper.transform=_about(ring,Basis(Vector3.UP,yaw))
	var rise=_about(hinge,Basis(Vector3.RIGHT,pitch))
	tube.transform=rise.translated_local(-axis*recoil)
	if long_gun:
		parts[CARRIER].transform=rise
		parts[REST].transform=_about(foot,Basis(Vector3.RIGHT,-1.176*smoothstep(0.,1.,stow)))

# [FICTIONAL] A restrained, accelerating turn. Use small fixed upper bounds
# on substeps when a distant unit returns after skipping poses.
func cue_shot(point:Vector3,callback:Callable):
	target=point
	pending=true
	remaining=2.7
	flash=callback

func preview(point:Vector3):
	if pending or elapsed<.36: return
	target=point
	remaining=.31

func clear():
	pending=false
	demo=false
	speed=.0
	lift=.0
	recoil=.0
	stow=.0
	elapsed=9.
	target=Vector3.INF
	remaining=.0
	flash=Callable()

func _fire():
	last=mouth()
	var bearing=(tube.global_basis*axis).normalized()
	released+=1
	elapsed=.0
	pending=false
	remaining=1.55
	recoil=0.
	if flash.is_valid(): flash.call(last,bearing)
	if not demo: flash=Callable()

func _approach(current:float,goal:float,velocity:float,dt:float,peak:float,rate:float):
	var delta=angle_difference(current,goal)
	var final=signf(delta)*minf(peak,sqrt(absf(delta)*rate*1.63))
	var v=move_toward(velocity,final,dt*rate)
	if absf(delta)<.0001 or (absf(delta)<=absf(v*dt) and v*delta>0.):
		return Vector2(wrapf(goal,-PI,PI),.0)
	return Vector2(wrapf(current+dt*v,-PI,PI),v)

func activate(callback:Callable):
	demo=true
	phase=.0
	cue=0
	flash=callback

func simulate(dt:float,actor):
	if dt<=0.: return
	var step=minf(dt,.32)
	var ticks=ceili(step*90.)
	var part=step/ticks
	var heading=frame.global_basis
	var inverse=heading.transposed()
	for i in ticks:
		remaining=maxf(remaining-part,.0)
		elapsed+=part
		var horizontal=.0
		# Counter a little sprung pitch on the move. Retain a safe margin
		# above the deck while passing the higher overhangs on either side.
		var vertical=clampf(heading.z.y*.76,-.016,.135)
		if demo and long_gun:
			phase+=part
			var stage=fposmod(phase,EXERCISE)
			horizontal=.671 if stage<4.321 else -.993
			vertical=.481 if stage<4.321 else .713
			if stage>=8.713:
				horizontal=.0
				vertical=.0
			if stage<1.35: cue=0
			elif (stage>=FIRST and cue==0) or (stage>=SECOND and cue==1):
				cue+=1
				pending=true
		elif demo and patrol:
			phase+=part
			var stage=fposmod(phase,8.)
			var sign_side=-1. if design.subject%2 else 1.
			horizontal=(.813 if stage<3.73 else -1.231)*sign_side
			vertical=.028 if stage<3.73 else .127
			if stage>=6.814:
				horizontal=.0
				vertical=.0
			if stage<.85: cue=0
			elif cue<6 and stage>=[1.486,1.607,1.739,5.381,5.532,5.658][cue]:
				cue+=1
				pending=true
		elif demo:
			phase+=part
			var track=fposmod(phase,9.)
			var around=1 if track<4.3 else 2
			horizontal=.986 if around==1 else -1.335
			vertical=.055 if around==1 else .124
			if track>=7.64:
				horizontal=.0
				vertical=.0
			if track<1.35: cue=0
			elif (track>=1.65 and cue==0) or (track>=5.97 and cue==1):
				cue+=1
				pending=true
		elif target.is_finite() and (remaining>0. or pending):
			var offset=inverse*(target-frame.global_position)
			horizontal=atan2(-offset.x,-offset.z+ring.z)
			var projected=Basis(Vector3.UP,-horizontal)*(offset-ring)+ring-hinge
			vertical=atan2(projected.y,maxf(-projected.z,.41))-asin(axis.y)
			if long_gun:
				# [FICTIONAL] A changing pose for the code's flat command
				# surface. This angle has no influence on actual attacks.
				var distance=sqrt(offset.x*offset.x+offset.z*offset.z)
				vertical=clampf(vertical*.44,-.135,.272)+.383+.251*smoothstep(19.,91.,distance)
		elif actor.get("order","")=="ground" and actor.get("owner",0)==0 and actor.has("dest"):
			var to:Vector2=actor.dest-actor.pos
			if to.length_squared()>4.:
				horizontal=angle_difference(actor.yaw,atan2(-to.x,-to.y))
				if long_gun: vertical=.383+.251*smoothstep(19.,91.,to.length())
		elif actor.get("backing",false) and actor.get("order","")=="move" and actor.has("cast_yaw"):
			# [FICTIONAL] Preserve the bearing at release as the hull swings
			# underneath. No target identity or hidden movement is consulted.
			target=Vector3.INF
			horizontal=angle_difference(actor.yaw,actor.cast_yaw)
		elif not demo:
			target=Vector3.INF
			vertical+=.227*smoothstep(.0,2.63,actor.get("haul",.0))
			horizontal=actor.get("clearance",.0)
		if long_gun:
			# Raise clear of the saddle before rotating. Let it fold back
			# under the barrel only after both axes have settled over it.
			vertical=clampf(vertical,.0,.839)
			var engaging=absf(horizontal)>.012 or vertical>.096 or pending
			var raised=engaging or absf(yaw)>.009 or pitch>.094 or elapsed<.92
			if raised:
				if pitch>.038 or stow>.1: stow=move_toward(stow,1.,part*1.813)
			else:
				stow=move_toward(stow,.0,part*1.543)
			if stow<.92:
				horizontal=.0
				if raised: vertical=maxf(vertical,.116)
			if stow>.0: vertical=maxf(vertical,.057)
			if absf(yaw)>.077: vertical=maxf(vertical,.126)
		elif patrol:
			vertical=clampf(vertical,maxf(-.126,clearance(yaw).y),.317)
		else:
			vertical=clampf(vertical,-.016,.235)
		var turn=_approach(yaw,horizontal,speed,part,1.93 if long_gun else (2.37 if demo else 3.07),5.29 if long_gun else 7.51)
		var up=_approach(pitch,vertical,lift,part,.875 if long_gun else .641,2.233)
		if patrol:
			turn=_approach(yaw,horizontal,speed,part,3.576,11.234)
			up=_approach(pitch,vertical,lift,part,1.048,4.632)
		yaw=turn.x
		speed=turn.y
		pitch=up.x
		lift=up.y
		if patrol: pitch=maxf(pitch,clearance(yaw).y)
		if pending and (not long_gun or stow>=.999) and absf(angle_difference(yaw,horizontal))<.025 and absf(vertical-pitch)<.015:
			apply_pose()
			_fire()
		recoil=.0
		var length=.836 if long_gun else .521
		if patrol: length=.116
		if elapsed<length:
			var snap=.023 if patrol else (.087 if long_gun else .064)
			recoil=throw_length*(1.-pow(1.-minf(elapsed/snap,1.),2.))*(1.-smoothstep(snap,length,elapsed))
	apply_pose()
