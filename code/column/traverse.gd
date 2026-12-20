extends RefCounted
# [FICTIONAL] Pivots sampled on these game meshes. These are presentation
# controls. No angle, time or offset here is consulted by combat or AI.
const HULL=0
const UPPER=1
const TUBE=2
# Turntable centre Z, gun hinge (height,Z), mouth in the rest shape.
const POINTS={
	20:[-.243,Vector2(1.907,-2.054),Vector3(-.003,2.257,-6.292)],
	21:[-.017,Vector2(1.831,-1.616),Vector3(.0,2.12,-6.279)],
	22:[.200,Vector2(1.622,-1.16),Vector3(.0,1.622,-5.576)],
	23:[.037,Vector2(1.774,-1.741),Vector3(.0,1.966,-6.301)],
}
const UNIFORMS=[&"patina",&"arches",&"pickup",&"loss",&"fire_seed",
	&"strike0",&"strike1",&"strike2",&"strike3"]

# [FICTIONAL] Store each set of imported index buffers once per design.
# Split on the original material boundaries including the smaller LODs.
# The same body coordinates drive sand, weathering, glass and dents. A
# renderer-visible rigid transform provides the depth and velocity passes.
class Design:
	var anchors:Array
	var sources:Array
	var groups=[[],[],[]]
	var slot=PackedInt32Array()
	var dense:Array
	var remains:Array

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

	func build(key:int,mesh:ArrayMesh,salvage:ArrayMesh):
		anchors=POINTS[key]
		for j in mesh.get_surface_count():
			var label=String(mesh.surface_get_material(j).resource_name)
			var index=UPPER if label.ends_with("Upper") else (TUBE if label.ends_with("Tube") else HULL)
			groups[index].append(j)
			slot.append(index)
		assert(groups[TUBE].size()==1 and not groups[UPPER].is_empty())
		sources=surfaces(mesh,groups)
		var shadow=mesh.shadow_mesh
		if shadow and shadow.get_surface_count()==mesh.get_surface_count():
			var simple=surfaces(shadow,groups)
			for i in 3: sources[i].shadow_mesh=simple[i]
		# Keep the frame's old streams for the ray scene, split only where
		# something remains attached to the moving part after the breakup.
		var map=salvage.get_meta(&"slots")
		var installed=[[],[],[]]
		for i in map.size(): installed[slot[map[i]]].append(i)
		var result=surfaces(salvage,installed)
		for i in 3:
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

func bind(value:Design,body:MeshInstance3D):
	design=value
	frame=body
	var a=design.anchors
	ring=Vector3(0.,0.,a[0])
	hinge=Vector3(0.,a[1].x,a[1].y)
	end=a[2]
	axis=(end-hinge).normalized()
	# The original mesh owns the slot table used by the common close skin
	# loader and breakup code. Only the three child instances draw or cast.
	frame.layers=0
	frame.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	frame.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	for i in 3:
		var node=MeshInstance3D.new()
		node.name=["Lower","Upper","Sleeve"][i]
		node.mesh=design.sources[i]
		parts.append(node)
		if i==TUBE: parts[UPPER].add_child(node)
		else: frame.add_child(node)
	upper=parts[UPPER]
	tube=parts[TUBE]
	sync_materials()
	sync_paint()

func sync_materials():
	for i in 3:
		var slots=design.groups[i]
		for j in slots.size():
			parts[i].set_surface_override_material(j,frame.get_active_material(slots[j]))

func pressure(mesh:ArrayMesh):
	var dense=design.close_mesh(mesh)
	for i in 3:
		parts[i].set_meta(&"rest_mesh",design.sources[i])
		parts[i].mesh=dense[i]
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
	if section==TUBE: return upper.transform*tube.transform
	return parts[section].transform

func mouth() -> Vector3:
	return tube.to_global(end)

func _about(point:Vector3,orientation:Basis) -> Transform3D:
	return Transform3D(orientation,point-orientation*point)

func apply_pose():
	upper.transform=_about(ring,Basis(Vector3.UP,yaw))
	tube.transform=_about(hinge,Basis(Vector3.RIGHT,pitch)).translated_local(-axis*recoil)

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
		if demo:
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
		elif actor.get("order","")=="ground" and actor.get("owner",0)==0 and actor.has("dest"):
			var to:Vector2=actor.dest-actor.pos
			if to.length_squared()>4.:
				horizontal=angle_difference(actor.yaw,atan2(-to.x,-to.y))
		elif not demo:
			target=Vector3.INF
			vertical+=.227*smoothstep(.0,2.63,actor.get("haul",.0))
			horizontal=actor.get("clearance",.0)
		vertical=clampf(vertical,-.016,.235)
		var turn=_approach(yaw,horizontal,speed,part,2.37 if demo else 3.07,7.51)
		var up=_approach(pitch,vertical,lift,part,.641,2.233)
		yaw=turn.x
		speed=turn.y
		pitch=up.x
		lift=up.y
		if pending and absf(angle_difference(yaw,horizontal))<.025 and absf(vertical-pitch)<.015:
			apply_pose()
			_fire()
		recoil=.0
		if elapsed<.521:
			recoil=.254*(1.-pow(1.-minf(elapsed/.064,1.),2.))*(1.-smoothstep(.064,.521,elapsed))
	apply_pose()
