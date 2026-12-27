extends RefCounted
# [FICTIONAL] Suspended outlets feed short volumes and an independent
# pool of slowly rolling plumes. No persistent reference to a game unit.
const Vents=preload("res://code/column/vents.gd")
const Gas=preload("res://code/atmos/fumes.gdshader")
const Flow=preload("res://code/atmos/plume.gd")
const Billows=preload("res://code/atmos/billows.gd")
const Swirls=preload("res://code/atmos/exhaust_rolls.gd")
const Damage=preload("res://code/aftermath.gd")
const CAP=224
const ACTIVE=64
const LIGHTS=[0,3,5]

var material:ShaderMaterial
var mesh:MultiMesh
var fog:MultiMesh
var rolls=Swirls.new()
var released:Array[Billows.Cloud]=[]
var ordered:Array[Billows.Cloud]=[]
var count=0
var serial=0
var stamp=0
var state={}
var cursor=0
var traffic=[]
var quality=1
var sparks=[]
var lamps:Array[OmniLight3D]=[]
var shining=0
var illuminate=true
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
	mesh.use_colors=true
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
	rolls.bind(parent,CAP)
	for i in LIGHTS[-1]:
		var lamp=OmniLight3D.new()
		lamp.name="Fire on paint %d"%i
		lamp.light_color=Color("ff923b")
		lamp.light_size=.243
		lamp.omni_attenuation=1.27
		lamp.light_specular=.53
		lamp.shadow_enabled=false
		lamp.hide()
		parent.add_child(lamp)
		lamps.append(lamp)
	rng.seed=parent.sim.cfg.seed+3967
	level(parent.quality)


func level(tier):
	quality=tier
	if shining>LIGHTS[tier]: _extinguish()
	rolls.level(tier)
	if material: material.set_shader_parameter(&"quality",float(tier))


func clear():
	_extinguish()
	state.clear()
	traffic.clear()
	cursor=0
	rolls.clear()
	released.clear()
	ordered.clear()
	if mesh: mesh.visible_instance_count=0
	if fog: fog.visible_instance_count=0
	serial=0
	count=0


func _extinguish():
	for i in shining: lamps[i].hide()
	shining=0
	sparks.clear()


func begin():
	sparks.clear()
	count=0
	stamp+=1


# Local +Y along current. Both base and length are in art space.
func jet(point:Vector3,current:Vector3,base:float,phase:float,density:float,pale:float,heat:float,vapor=.0,fire=.0,wide=.0):
	if not mesh or count>=ACTIVE or density+heat<.003: return
	var n=current.normalized()
	var u=n.cross(Vector3.UP if absf(n.y)<.83 else Vector3.RIGHT).normalized()
	var axis=Basis(u*base,current,u.cross(n)*base)
	mesh.set_instance_transform(count,Transform3D(axis,point))
	mesh.set_instance_custom_data(count,Color(phase,density,pale,heat))
	mesh.set_instance_color(count,Color(vapor,fire,wide,1.))
	count+=1


# Compare a rotating sample of tails when crowded. New light breaths
# should not erase the last dense roll from a fire or a white canister.
# Always use the presentation clock rather than last frame's draw list.
func _make_room(now:float,alpha:float):
	var pick=-1
	var weight=alpha
	for j in 12:
		cursor=(cursor+37)%CAP
		var old=released[cursor]
		var age=(now-old.start)/old.span
		var remaining=old.alpha*(1.-smoothstep(.011,1.,age))
		if remaining<=weight:
			pick=cursor
			weight=remaining
			if weight<=.002: break
	if pick<0: return false
	released.remove_at(pick)
	return true


func puff(at:Vector3,now:float,span:float,size:float,alpha:float,pale:float,velocity:Vector3,
		radius=.072,vapor=.0,fire=.0,wide=1.):
	if alpha<.011 or (released.size()>=CAP and not _make_room(now,alpha)): return
	var c=Swirls.Roll.new()
	c.seed=fposmod(float(serial)*.61803398875+.127,.998)
	c.vapor=vapor
	c.fire=fire
	c.throat=radius
	c.lobe=wide
	var direction=velocity.normalized()
	if direction.is_zero_approx(): direction=Vector3.UP
	c.axis=Basis.looking_at(direction,Vector3.UP if absf(direction.y)<.921 else Vector3.RIGHT)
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


# [FICTIONAL] A mark on a stationary lower panel can color one nearby
# outlet. Marks on the moving upper, sleeve and launcher stay separate.
static func stress(marks,port:Vector3,radius:float,loss:float):
	if not marks or loss<.01: return .0
	var grade=.0
	var range_m=.872+radius*2.63
	for j in marks.marks.size():
		var dot_mark=marks.marks[j]
		if marks.groups[j]>0 or dot_mark==null or dot_mark.w<=.0: continue
		var center=Vector3(dot_mark.x,dot_mark.y,dot_mark.z)
		var weight=1.-smoothstep(.121,range_m+dot_mark.w*.222,center.distance_to(port))
		grade=maxf(grade,weight)
	return grade*smoothstep(.018,.693,loss)


# [FICTIONAL] Only a small pool of warm local lights reaches the
# armor, wheels and road. Never allocate a light per incident. Retire
# lights in the same draw as a repair, a wreck or a visibility change.
func _light(now:float):
	if not illuminate or sparks.is_empty():
		if shining: _extinguish()
		return
	var n=mini(sparks.size(),LIGHTS[quality])
	if sparks.size()>n: sparks.sort_custom(_priority)
	for i in n:
		var source=sparks[i]
		var lamp=lamps[i]
		var t=source[1]+now
		var k=.707+.161*sin(18.46*t)+.082*sin(39.39*t)+.076*cos(52.1*t)
		lamp.global_position=source[2]+Vector3(.056*cos(19.17*t),.042+.183*k,.043*sin(13.3*t))
		lamp.light_energy=source[3]*(1.493+.948*k)*k
		lamp.omni_range=1.837+1.249*k
		lamp.show()
	for i in range(n,shining): lamps[i].hide()
	shining=n


# A hot patch on a surviving vehicle keeps its own clock. When a
# different panel is hit, the next pulse starts there with no bridge.
func _spill(pose,motor,marks,loss:float,phase:float,now:float,dt:float,range_m:float,slip:Vector3):
	motor.owns=false
	if not quality or not marks or loss<=.5 or range_m>=64. or count>=ACTIVE:
		motor.leak=null
		return
	var hit=Damage.contact(pose)
	var outward=hit-pose.body.global_position
	outward.y=0.
	outward=outward.normalized()
	var point=hit+outward*.037+Vector3.UP*.021
	var gain=smoothstep(.502,.985,loss)
	var intensity=smoothstep(.5,.573,loss)*(1.-smoothstep(45.,64.,range_m))
	if intensity<.007: return
	var fire=smoothstep(.739,.976,loss)
	var v=outward*(.137+.315*gain)+Vector3.UP*(.79+gain*1.036)
	v=(v+Vector3(.11,.034,.054)-slip*.033)*_turn(now*1.3,phase)
	var power=(.391+gain*1.089)*intensity
	var tint=.229-.181*gain
	motor.owns=true
	jet(point,v,.078+.147*gain,now*1.83+phase,power,tint,.23+.48*gain,.0,fire)
	if fire*intensity>.016:
		sparks.append([range_m/(.356+.641*fire),phase,point+outward*.341,fire*intensity])
	var leak=motor.leak
	if not leak or leak.local!=marks.local or leak.group!=marks.group or point.distance_squared_to(leak.last)>6.25:
		motor.leak={last=point,next=now,local=marks.local,group=marks.group}
		leak=motor.leak
	if dt<=.0: return
	var step=.174-.064*gain
	leak.next=maxf(now-minf(.36,dt),leak.next)
	if range_m>36.: step*=1.64
	while leak.next<=now:
		var fraction=clampf(1.+(leak.next-now)/dt,.0,1.)
		var origin=leak.last.lerp(point,fraction)
		var kick=v*rng.randf_range(.33,.77)+Vector3(rng.randf_range(-.22,.37),.071,rng.randf_range(-.21,.27))
		puff(origin+v*.072,leak.next,rng.randf_range(1.94,3.441)+.877*gain,
			rng.randf_range(1.103,2.107)+1.271*gain,power*rng.randf_range(.31,.683),tint,kick,.079+.161*gain,.0,fire)
		leak.next+=step
	leak.last=point


# The general distant damage layer keeps ownership unless there is a
# replacement jet on the same visible model in this frame.
func owns_damage(id:int):
	var m=state.get(id)
	return m and m.touch==stamp and m.owns


# [FICTIONAL] Schedule all ports from the same elapsed time, then
# interpolate the moving position independently for each mouth. Limit
# the catch-up interval. A reappearing vehicle has no history to replay.
func _births(motor,now:float,dt:float,interval:float,enabled:bool):
	var times=[]
	if dt<=.0: return times
	if not enabled:
		motor.next=now
		return times
	motor.next=maxf(motor.next,now-minf(.361,dt))
	while motor.next<=now:
		times.append(motor.next)
		motor.next+=interval
	return times


# A load change produces a brief darker pulse. A steady engine settles
# even while moving. Cold starts leave a lighter downstream vapor layer.
func drive(e,pose,now:float,cold:bool,range_m:float):
	var key=e.design*10+e.faction
	var ports=Vents.for_body(key)
	if ports.is_empty(): return
	var speed=e.vel.length()
	var motor=state.get(e.id)
	if not motor or motor.key!=key:
		motor={next=now,last=now,key=key,pace=speed,load=.0,ports=[],leak=null,owns=false}
		state[e.id]=motor
	motor.touch=stamp
	var dt=now-motor.last
	var body=pose.body
	var fade=1.-smoothstep(57. if quality else 29.,122. if quality else 76.,range_m)
	if dt<.0 or dt>.49 or (motor.ports and body.to_global(ports[0][0]).distance_to(motor.ports[0].point)>
			maxf(2.46,1.7*speed*dt+1.)):
		dt=.0
		motor.last=now
		motor.next=now
		motor.load=.0
		motor.pace=speed
		motor.ports.clear()
		motor.leak=null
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
	var nominal=(.073+.12*pace+.519*surge)*(1. if heavy else .77)
	var pale=.498-.269*surge
	var heat=.196+.086*pace+.169*surge
	var vapor=.0
	if turbine:
		nominal*=.076
		pale=.796-.157*surge
		heat=.887+.083*pace+.086*surge
	if cold:
		vapor=1.-.331*surge
		pale=lerpf(pale,.906,vapor*.622)
		if not turbine: nominal*=.813-.239*surge
		nominal+=.101+.052*pace if turbine else .168+.057*pace
	var max_hp=e.get("max_hp",.0)
	var loss=clampf(1.-e.hp/max_hp,.0,1.) if max_hp>.0 else .0
	var marks=pose.get_meta(&"surface_wear",{}) if loss>0. else {}
	var slip=Vector3(e.vel.x,.0,e.vel.y)
	var next=[]
	var bright=.0
	var distance=1.-smoothstep(47.,69.,range_m)
	for i in ports.size():
		var port=ports[i]
		var point=body.to_global(port[0])
		var axis=(body.global_basis*port[1]).normalized()
		var stress_level=stress(marks,port[0],port[2],loss)
		var alpha=(nominal+.608*stress_level)*fade*pulse
		var tint=lerpf(pale,.084,stress_level)
		var reach=(1.132 if heavy else .823)+.613*surge+.311*pace+.321*stress_level
		if turbine: reach=3.941+.817*pace+.712*surge
		var current=axis*reach
		var bias=Vector3.UP*(.287 if not turbine else .33)-slip*.046
		var v=current*pulse+bias
		if v.length_squared()<.0625: v=axis*.251
		var jet_heat=(heat+.336*stress_level)*distance
		var white=vapor*(1.-stress_level)
		if distance>.0 and (quality or alpha>=.041):
			jet(point,v,port[2],now*(1.203 if not turbine else 1.75)+phase+3.*i,
				alpha*distance,tint,jet_heat,white,.0,1. if turbine else .0)
		next.append({point=point,current=current,bias=bias,tint=tint,alpha=alpha/pulse,white=white,stress=stress_level})
		bright=maxf(bright,alpha/pulse)
	var interval=(.111 if heavy else .147)*(1.52-.479*pace-.331*surge)
	if range_m>39.: interval*=1.77
	if not quality: interval*=1.82
	var times=_births(motor,now,dt,interval,bright>.029)
	for t in times:
		var u=clampf(1.+(t-now)/dt,.0,1.)
		for i in ports.size():
			var b=next[i]
			var a=motor.ports[i] if motor.ports.size()>i else b
			var turn=_turn(t,phase)
			var density=b.alpha*turn
			if density<.029: continue
			var point=a.point.lerp(b.point,u)
			var v=a.current.lerp(b.current,u)*turn+a.bias.lerp(b.bias,u)
			var gas=v*rng.randf_range(.61,1.117)+Vector3(rng.randf_range(-.133,.183),
				rng.randf_range(.187,.469),rng.randf_range(-.12,.106))
			var size=rng.randf_range(.887,1.12)*(1.04+ports[i][2]*2.781+surge*1.19+.38*pace+.529*b.stress)
			var span=rng.randf_range(1.112,1.539)+.537*pace+.451*surge+.644*b.stress
			var weight=(.641 if turbine else (.602 if cold else .824))*density*(1.-.426*b.stress)
			puff(point+v*.117,t,span,size,weight,b.tint+.029,gas,ports[i][2],b.white,.0,1.34 if turbine else 1.)
	motor.ports=next
	_spill(pose,motor,marks,loss,phase,now,dt,range_m,slip)


# Resolve the active nozzle cap with the damaged or nearest visible
# vehicles first. Ties stay stable when the camera is held.
static func _priority(a:Array,b:Array):
	return a[0]<b[0] if a[0]!=b[0] else a[1]<b[1]


func draw(weather,roots,camera):
	if not mesh: return
	var sim=weather.sim
	var eye=camera.global_position
	var now=weather.now
	var limit=122. if quality else 76.
	var cold=weather.climate==3 or sim.cfg.region==4
	traffic.clear()
	var supply=count
	for id in roots:
		var e=sim.entities.get(id)
		if not e or e.building or e.kind not in [2,3,9] or not e.visible or e.hp<=.0: continue
		var node=roots[id]
		if not node.is_visible_in_tree(): continue
		var d2=eye.distance_squared_to(node.global_position)
		if d2>=limit*limit: continue
		var burned=e.hp<e.get("max_hp",.0)*.5
		var twin=e.design==2 and e.faction==1
		var near=d2<69.*69.
		if near: supply+=1+int(twin)+int(burned)
		traffic.append([d2*(.618 if burned and near else 1.),id,d2])
	if supply>ACTIVE: traffic.sort_custom(_priority)
	for entry in traffic:
		var id=entry[1]
		drive(sim.entities[id],roots[id],now,cold,sqrt(entry[2]))
	for id in state.keys():
		if state[id].touch!=stamp: state.erase(id)
	_light(now)
	if mesh.visible_instance_count!=count: mesh.visible_instance_count=count
	if released.is_empty() and ordered.is_empty(): return
	var axis=-camera.global_basis.z
	var volumetric=quality>0 and rolls.enabled
	rolls.near.clear()
	if volumetric:
		rolls.view.update(camera)
		fog.visible_instance_count=0
	else: rolls.clear()
	ordered.clear()
	for i in range(released.size()-1,-1,-1):
		var c=released[i]
		var t=now-c.start
		if t>=c.span:
			released.remove_at(i)
		elif t>.0 and volumetric: rolls.project(c,t,ordered)
		elif t>.0:
			Billows._place(c,t)
			c.distance=axis.dot(c.position-eye)
			if c.distance>.071 and c.packet.g>.002: ordered.append(c)
	if volumetric:
		rolls.draw(ordered)
		return
	Billows.depth_sort(ordered)
	Billows.submit(fog,ordered)
