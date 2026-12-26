extends RefCounted
# [FICTIONAL] Suspended outlets feed short volumes and an independent
# pool of slowly rolling plumes. No persistent reference to a game unit.
const Vents=preload("res://code/column/vents.gd")
const Gas=preload("res://code/atmos/fumes.gdshader")
const Flow=preload("res://code/atmos/plume.gd")
const Billows=preload("res://code/atmos/billows.gd")
const CAP=224
const ACTIVE=64

var material:ShaderMaterial
var mesh:MultiMesh
var fog:MultiMesh
var released:Array[Billows.Cloud]=[]
var ordered:Array[Billows.Cloud]=[]
var count=0
var serial=0
var stamp=0
var state={}
var quality=1
var rng=RandomNumberGenerator.new()


func bind(parent):
	if not Flow.open(): return
	material=ShaderMaterial.new()
	material.shader=Gas
	material.set_shader_parameter(&"turbulence",Flow.breeze)
	material.render_priority=-5
	mesh=MultiMesh.new()
	mesh.transform_format=MultiMesh.TRANSFORM_3D
	mesh.use_custom_data=true
	mesh.mesh=BoxMesh.new()
	mesh.instance_count=ACTIVE
	mesh.visible_instance_count=0
	mesh.custom_aabb=AABB(Vector3(-760.,-65.,-760.),Vector3(1520.,210.,1520.))
	var layer=MultiMeshInstance3D.new()
	layer.name="Hot air"
	layer.material_override=material
	layer.multimesh=mesh
	layer.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layer.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(layer)
	fog=Billows.sheet(parent,"Exhaust",1,CAP)
	rng.seed=parent.sim.cfg.seed+3967
	level(parent.quality)


func level(tier):
	quality=tier
	if material: material.set_shader_parameter(&"quality",float(tier))


func clear():
	state.clear()
	released.clear()
	ordered.clear()
	if mesh: mesh.visible_instance_count=0
	if fog: fog.visible_instance_count=0
	serial=0
	count=0


func begin():
	count=0
	stamp+=1


# Local +Y along current. Both base and length are in art space.
func jet(point:Vector3,current:Vector3,base:float,phase:float,density:float,pale:float,heat:float):
	if not mesh or count>=ACTIVE or density+heat<.003: return
	var n=current.normalized()
	var u=n.cross(Vector3.UP if absf(n.y)<.83 else Vector3.RIGHT).normalized()
	var axis=Basis(u*base,current,u.cross(n)*base)
	mesh.set_instance_transform(count,Transform3D(axis,point))
	mesh.set_instance_custom_data(count,Color(phase,density,pale,heat))
	count+=1


func puff(at:Vector3,now:float,span:float,size:float,alpha:float,pale:float,velocity:Vector3):
	if alpha<.011: return
	var c=Billows.Cloud.new()
	c.origin=at
	c.start=now
	c.span=span
	c.width=size
	c.flow=velocity
	c.alpha=alpha
	c.color=(6.+clampf(pale,.0,1.))*(-1. if serial%2 else 1.)
	c.key=serial
	c.bank=0 if serial%3 else 1
	c.turn=rng.randf_range(-.629,.64)
	c.shape=rng.randf_range(.87,1.16)
	serial+=1
	if released.size()>=CAP: released.pop_front()
	released.append(c)


# A close stream reaches all the way to the cap, even between pulses.
# Move the feed with the last bounces and stop it before dispersal.
func valve(prop,now:float):
	var item=prop.item
	var age=item.age
	var supply=smoothstep(.0,.075,age)*(1.-smoothstep(.46,.67,age/item.life))
	if supply<.004: return
	var node=prop.charge
	var spout=node.global_basis.y
	var at=node.global_position+spout*.089
	var v=Vector3(.093+.054*cos(age*6.),.756,.116+.047*sin(age*7.23))+spout*.154
	jet(at,v,.041,age*1.37+float(item.seed%77),1.386*supply,.977,.0)
	if age<=prop.next: return
	prop.next=age+(.079 if quality else .184)
	puff(at,now,.875,1.232,.832*supply,.948,v*1.547)


static func _turn(now:float,rad:float):
	return .914+.073*sin(21.619*now+rad)+.046*cos(39.14*now-.81*rad)


# Load reacts to a change of pace and fades over the next few beats.
# Seeing a vehicle already under way never replays the start-up cough.
func drive(e,pose,now:float,cold:bool,range_m:float):
	var key=e.design*10+e.faction
	var ports=Vents.for_body(key)
	if ports.is_empty(): return
	var speed=e.vel.length()
	var motor=state.get(e.id)
	if not motor or motor.key!=key:
		motor={next=now,last=now,key=key,pace=speed,load=.0}
		state[e.id]=motor
	motor.touch=stamp
	var dt=now-motor.last
	var distance_fade=1.-smoothstep(57. if quality else 29.,122. if quality else 76.,range_m)
	if dt>.0:
		motor.load=clampf(motor.load*exp(-dt*1.553)+.692*maxf(.0,speed-motor.pace),.0,1.)
		motor.last=now
		motor.pace=speed
	var phase=float(e.id%41)*.835
	var pulse=_turn(now,phase)
	var pace=smoothstep(.08,5.75,speed)
	var surge=motor.load
	var turbine=key==20
	var heavy=key<40 or key>=140
	# Hot turbine wash mostly bends the air. Diesels give a darker
	# transient under load. Cold vapour brightens the older folds.
	var heat=(.73 if turbine else .29)*distance_fade*(.55+.39*pace+.24*surge)
	var pale=(.761 if turbine else .407)-(.207 if turbine else .286)*surge
	var opacity=.076+.155*pace+.541*surge
	# On the open ice, rear-view shots show the two track contacts
	# clearly through the hot wash. Preserve the refracting air.
	if turbine: opacity*=.203
	if cold:
		pale=lerpf(pale,.933,.61-.223*surge)
		opacity+=(.056+.031*pace) if turbine else (.13+.087*pace)
	var influence=distance_fade*pulse*(1. if heavy else .775)
	var alpha=opacity*influence
	var loose=dt>.0 and now>=motor.next and alpha>.034
	if loose:
		var interval=.107 if heavy else .149
		if range_m>39.: interval*=1.77
		if not quality: interval*=1.82
		motor.next=now+interval*(1.54-.507*pace-.319*surge)
	var body=pose.body
	var slip=Vector3(e.vel.x,.0,e.vel.y)
	for i in ports.size():
		var port=ports[i]
		var point=body.to_global(port[0])
		var axis=(body.global_basis*port[1]).normalized()
		var reach=(1.462 if heavy else .871)+.49*surge+.281*pace
		if turbine: reach=2.069+.857*pace+.728*surge
		var v=axis*(reach*pulse)+Vector3.UP*(.269 if not turbine else .12)
		v-=slip*.046
		if v.length_squared()<.0625: v=axis*.251
		if range_m<62. and (quality or alpha>=.041):
			jet(point,v,port[2],now*(1.203 if not turbine else 1.75)+phase+3.*i,alpha,pale,heat)
		if loose:
			var kick=v*rng.randf_range(.66,1.124)+Vector3(rng.randf_range(-.131,.189),
				rng.randf_range(.247,.58),rng.randf_range(-.137,.13))
			var scale=rng.randf_range(.828,1.18)*(1.18+port[2]*3.16+surge*1.255+.42*pace)
			var life=rng.randf_range(.994,1.613)+.443*pace+.54*surge
			puff(point+v*.157,now,life,scale,alpha*(.934 if turbine else 1.197),pale+.041,kick)


func draw(weather,roots,camera):
	if not mesh: return
	var sim=weather.sim
	var eye=camera.global_position
	var now=weather.now
	var limit=122. if quality else 76.
	var cold=weather.climate==3 or sim.cfg.region==4
	for id in roots:
		var e=sim.entities.get(id)
		if not e or e.building or e.kind not in [2,3,9] or not e.visible or e.hp<=.0: continue
		var node=roots[id]
		if not node.is_visible_in_tree(): continue
		var d2=eye.distance_squared_to(node.global_position)
		if d2<limit*limit: drive(e,node,now,cold,sqrt(d2))
	for id in state.keys():
		if state[id].touch!=stamp: state.erase(id)
	if mesh.visible_instance_count!=count: mesh.visible_instance_count=count
	if released.is_empty() and ordered.is_empty(): return
	var axis=-camera.global_basis.z
	ordered.clear()
	for i in range(released.size()-1,-1,-1):
		var c=released[i]
		var t=now-c.start
		if t>=c.span:
			released.remove_at(i)
		elif t>.0:
			Billows._place(c,t)
			c.distance=axis.dot(c.position-eye)
			if c.distance>.071 and c.packet.g>.002: ordered.append(c)
	ordered.sort_custom(Billows._order)
	Billows.submit(fog,ordered)
