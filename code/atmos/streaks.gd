extends RefCounted
# [FICTIONAL] Visible travel during a small number of exposures. The
# muzzle and world mark are frozen when the actual rig releases. No
# hit tests, timers or orders run here. Only display time advances it.
const Styles=preload("res://code/atmos/signatures.gd")
const LIMIT=48
var active=[]
var waiting=[]
var sheet=QuadMesh.new()
var material=ShaderMaterial.new()
var serial=0
var arrivals=[]
# The active presentation may be stopped or culled. Forget superseded
# shots from a turning rig, and never keep an unbounded list of cues.
const MAX_ARRIVALS=96
const TIMEOUT=3.06


func reserve(id:int,ev):
	if not ev: return null
	for i in range(arrivals.size()-1,-1,-1):
		var a=arrivals[i]
		if a.id==id and not a.ray: arrivals.remove_at(i)
	if arrivals.size()>=MAX_ARRIVALS: arrivals.pop_front()
	var ticket={id=id,ray=null,event=ev,age=.0}
	arrivals.append(ticket)
	return ticket


func _impact(dt:float):
	var ready=[]
	for i in range(arrivals.size()-1,-1,-1):
		var ticket=arrivals[i]
		ticket.age+=dt
		var tr=ticket.ray
		if tr and (tr.retired or tr.head.is_equal_approx(tr.finish)):
			if ticket.event.get("type","") in ["hit","blast"]:
				var axis=tr.start.direction_to(tr.finish)
				ticket.event.grit=Vector3(axis.x,tr.style,axis.z)
			ready.append(ticket.event)
		elif ticket.age<TIMEOUT: continue
		# If the rig never got to show this shot, there is no delayed
		# burst at the old position. Only the match's edit remains.
		arrivals.remove_at(i)
	return ready


func _init():
	material.shader=preload("res://code/atmos/streak.gdshader")
	material.render_priority=2


func _node(parent:Node):
	if not waiting.is_empty(): return waiting.pop_back()
	var node=MeshInstance3D.new()
	node.name="Streak"
	node.mesh=sheet
	node.material_override=material
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	node.custom_aabb=AABB(Vector3(-1.,-1.,-1.),Vector3(2.,2.,11.))
	parent.add_child(node)
	return node


func _release(i:int):
	active[i].retired=true
	var node=active[i].node
	node.hide()
	waiting.append(node)
	active.remove_at(i)


func clear():
	arrivals.clear()
	while not active.is_empty(): _release(active.size()-1)


func launch(parent:Node,start:Vector3,axis:Vector3,end:Vector3,style:int,ticket=null):
	if not start.is_finite() or not end.is_finite() or not axis.is_finite(): return
	var chord=end-start
	var distance=chord.length()
	if distance<1.5 or axis.dot(chord)<.0 or axis.length_squared()<.0001: return
	if active.size()>=LIMIT: _release(0)
	var values=Styles.TRACK[style]
	var color=values[3]
	var node=_node(parent)
	serial+=1
	var flicker=.5+.5*sin(serial*4.675+end.x*1.673+start.z)
	var reach=minf(distance*.319,values[1]*(.853+.237*flicker))
	var span=values[2]*lerpf(.624,1.48,smoothstep(3.,123.,distance))
	# A high-angle display cue leaves on the photographed barrel axis,
	# then bends toward the mark. Direct shots need almost no bend.
	var tr={node=node,style=style,start=start,finish=end,bend=axis.normalized()*distance-chord,
		age=.0,span=span,width=values[0]*(.879+.23*flicker),interval=reach/distance,
		head=start,tail=start,fresh=true,retired=false,distance=distance}
	if style==Styles.EXHAUST:
		tr.bend=Styles.arc(axis,chord)
		tr.span=Styles.release(distance)+values[2]
	if ticket: ticket.ray=tr
	node.set_instance_shader_parameter(&"pigment",Vector4(color.x,color.y,color.z,values[4]*(.826+.28*flicker)))
	active.append(tr)
	_expose(tr)


func _place(item,f:float):
	# The final interpolation can lose the last bit on a short shot
	# across the origin. Keep the exact sampled point on contact.
	if f>=1.: return item.finish
	return item.start.lerp(item.finish,f)+item.bend*(f*(1.-f))


func _expose(item):
	var time=item.age/item.span
	var k=item.interval
	# Let the tip touch the mark before the tail fades, including short
	# streaks on a long shot. A low frame rate may skip this exposure.
	var stop=minf(1.-k*.71,.851)
	var phase=lerpf(k*.74,1.,minf(time/stop,1.))+k*maxf(.0,time-stop)/(1.-stop)
	var fade=1.-smoothstep(.813,1.,time)
	var behind=maxf(.0,phase-k)
	if item.style==Styles.EXHAUST:
		phase=Styles.advance(item.age)/item.distance
		behind=clampf(phase-k,.0,1.)
		fade=1.-smoothstep(1.,1.+k,phase)
	var head=_place(item,minf(1.,phase))
	var tail=_place(item,behind)
	var delta=head-tail
	if delta.length_squared()<.000001:
		item.node.hide()
		return
	item.node.show()
	item.node.global_transform=Transform3D(Styles.frame(delta.normalized()),head)
	item.head=head
	item.tail=tail
	item.node.set_instance_shader_parameter(&"exposure",Vector4(item.width,delta.length(),fade,.0))


func draw(dt:float):
	if dt<=.0: return []
	for i in range(active.size()-1,-1,-1):
		var item=active[i]
		item.age+=(minf(dt*.68,.027) if item.style==Styles.EXHAUST else .0) if item.fresh else dt
		item.fresh=false
		if item.age>=item.span:
			item.head=item.finish
			item.tail=item.finish
			_release(i)
		else: _expose(item)
	return [] if arrivals.is_empty() else _impact(dt)
