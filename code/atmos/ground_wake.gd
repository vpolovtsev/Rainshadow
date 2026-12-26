extends RefCounted
# [FICTIONAL] Short, heavy rolls issue from the moving edge of a shoe or
# tyre. The material released on the far side spreads into a longer veil.
# Helicopters stir discrete patches around a clear central footprint.
# All sizes, velocities, surface responses and timing here are game art.

const Film=preload("res://code/atmos/billows.gd")
const Flow=preload("res://code/atmos/plume.gd")
const CLOUD=preload("res://code/atmos/wake.gdshader")
const SHADE=preload("res://code/atmos/wake_shadow.gdshader")
const LIMIT=268
const DEEP=[0,14,28]
const SHADOW=[0,18,40]
const AIR=Vector2(1.,.32)
const LOAM=["c2ac90","a28d73","afa597","dab68b","c1c7c9"]
const RELEASE=[.71,.478,.578,1.,.722]
enum { SHOE, TRAIL, ROTOR, BOOT }

class Swirl extends Film.Cloud:
	var mode:int
	var cold:bool
	var seed:float
	var crest:float
	var speed:float
	var end:Vector3
	var mid:float
	var axes:Basis
	var model:Transform3D
	var data:Color
	var priority:float
	var rate:float
	var fade:float
	var deep=.0
	var foot=.0

var active:Array[Swirl]=[]
var visible:Array[Swirl]=[]
var near:Array[Swirl]=[]
var rng=RandomNumberGenerator.new()
var ground
var ruts
var quality=1
var climate=1
var region=0
var serial=0
var issued=[0,0,0,0]
var columns:MultiMesh
var shadows:MultiMesh
var veil:MultiMesh
var distant:ShaderMaterial
var volume:ShaderMaterial


func bind(parent):
	if not Flow.open(): return
	ground=parent.terrain
	ruts=ground.get(&"ruts")
	region=parent.sim.cfg.region
	climate=parent.climate
	rng.seed=parent.sim.cfg.seed+1573
	distant=_material(1)
	veil=_boxes(parent,distant,"Trailing dust",LIMIT)
	volume=_material(2)
	columns=_boxes(parent,volume,"Rolling dust",DEEP[-1])
	var ground_mat=ShaderMaterial.new()
	ground_mat.shader=SHADE
	ground_mat.render_priority=-1
	ground_mat.set_shader_parameter(&"turbulence",Flow.breeze)
	shadows=_boxes(parent,ground_mat,"Dust shadows",SHADOW[-1])
	level(parent.quality)


func _material(order:int):
	var mat=ShaderMaterial.new()
	mat.shader=CLOUD
	mat.render_priority=order
	mat.set_shader_parameter(&"turbulence",Flow.breeze)
	mat.set_shader_parameter(&"pigment",Color(LOAM[region]))
	return mat


func _boxes(parent,material,nameplate:String,count:int):
	var m=MultiMesh.new()
	m.transform_format=MultiMesh.TRANSFORM_3D
	m.use_custom_data=true
	m.mesh=BoxMesh.new()
	m.instance_count=count
	m.visible_instance_count=0
	m.custom_aabb=AABB(Vector3(-760.,-65.,-760.),Vector3(1520.,210.,1520.))
	var node=MultiMeshInstance3D.new()
	node.name=nameplate
	node.multimesh=m
	node.material_override=material
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(node)
	return m


func level(tier:int):
	quality=tier
	if distant: distant.set_shader_parameter(&"samples",6. if quality>1 else 4.)
	if volume: volume.set_shader_parameter(&"samples",22. if quality>1 else 13.)
	if not quality: clear()


func clear():
	active.clear()
	visible.clear()
	near.clear()
	serial=0
	issued.fill(0)
	for layer in [veil,columns,shadows]:
		if layer: layer.visible_instance_count=0


# Per-contact yield. A vehicle straddling the edge of a paved road
# leaves two different tracks. Water spray has its own emitter.
func release(at:Vector2):
	if climate==2 or (ground.rain and ground.rain.depth_at(at)>.011): return .0
	var s=ground.soft_ground(at)
	var frost=climate==3 or region==4
	var yield_here=(.041+.683*s) if frost else RELEASE[region]*(.027+.973*s)
	if ruts and not ruts.pages.is_empty():
		# Sample published impressions before this axle writes its pass.
		# Compaction thins the track interior. Material previously pushed
		# onto the lip can be thrown up again during a crossing or turn.
		var dirt=ruts.sample(at)
		var pressed=smoothstep(.07,.838,dirt.a)
		var bank=smoothstep(.05,.67,dirt.g)
		yield_here*=1.-(.916 if frost else .708)*pressed
		yield_here+=bank*(.186 if frost else .145)*s
	return yield_here


# When several formations pass together, reclaim a fading remnant
# instead of dropping the oldest cloud regardless of its lifetime.
func _reclaim(now:float):
	var drop=0
	var best=INF
	for j in 24:
		var i=(serial*17+j*11)%LIMIT
		var c=active[i]
		var life=clampf(1.-(now-c.start)/c.span,.0,1.)
		var weight=c.alpha*life*life*clampf(c.width,.28,1.36)
		if weight<best:
			best=weight
			drop=i
			if weight<.0003: break
	active.remove_at(drop)


func _emit(mode:int,at:Vector2,push:Vector2,now:float,width:float,aspect:float,
		lift:float,height:float,life:float,strength:float,speed:float):
	if strength<.034 or push.length_squared()<.0001: return
	var c=Swirl.new()
	c.key=serial
	serial+=1
	issued[mode]+=1
	c.mode=mode
	c.start=now
	c.width=width
	c.cold=climate==3 or region==4
	c.turn=rng.randf_range(-.198,.198)
	c.shape=height
	c.crest=lift
	c.color=aspect
	c.alpha=strength
	c.span=life
	if c.cold and mode!=ROTOR:
		# Powder falls out close to the drive sprocket. A small loose
		# skirt on compacted ground, with most road wheels still visible.
		c.shape*=.56 if mode==TRAIL else .754
		c.crest*=.457 if mode==TRAIL else .697
		c.span*=.527 if mode==TRAIL else .813
		c.width*=.789 if mode==TRAIL else .968
		if mode==TRAIL: c.alpha*=.466
	c.speed=speed
	c.seed=rng.randf_range(.012,.975)
	c.rate=rng.randf_range(.82,1.179)
	c.flow=Vector3(push.x,0.,push.y)
	var heading=c.flow.normalized()
	c.axes=Basis(Vector3.UP.cross(heading),Vector3.UP,heading)
	c.origin=Vector3(at.x,ground.height(at)+.013,at.y)
	var end=at+push
	c.end=Vector3(end.x,ground.height(end)+.013,end.y)
	c.mid=ground.height(at.lerp(end,.5))+.013
	if active.size()>=LIMIT: _reclaim(now)
	active.append(c)


# Cache the loaded front and rear corners. At 4x a single presentation
# update can cross several emission points or even the edge of the road.
static func _edge(pose,side:int):
	var a=pose.front_contact(side)
	var b=pose.rear_contact(side)
	return Vector4(a.x,a.z,b.x,b.z)


func _shoulder(p:Vector2,direction:Vector2,out:Vector2,now:float,strength:float,slide:float,tracked:bool):
	# A hard turn brings a denser, lower roll out sideways.
	var size=rng.randf_range(.85,1.12)*(.562+.487*strength)
	var amount=release(p)*strength*(1.03+.432*slide)
	var push=(out*(.617+slide*.6)+direction*rng.randf_range(.316,1.041))*size
	var radius=size*(1.066 if tracked else .647)
	_emit(SHOE,p,push,now,radius,.638,.275*size,.647*size,rng.randf_range(1.03,1.62),amount,3.69)


func _tail(p:Vector2,direction:Vector2,out:Vector2,now:float,strength:float):
	var size=rng.randf_range(.85,1.12)*(.562+.487*strength)
	var amount=release(p)*strength
	var low=out*rng.randf_range(.197,.647)+direction*rng.randf_range(.967,1.69)
	_emit(SHOE,p,low*size,now,1.39*size,.841,.515*size,.825*size,
		rng.randf_range(1.61,2.41),amount*.81,2.72)
	var wind=out.rotated(rng.randf_range(-.28,.28))*rng.randf_range(-.58,1.48)
	var arc=(direction*rng.randf_range(1.79,3.292)+wind)*size
	_emit(TRAIL,p,arc,now+.082,rng.randf_range(2.28,3.29)*size,.954,
		rng.randf_range(1.03,2.23)*size,1.496*size,rng.randf_range(4.08,6.74),
		amount*(.536 if region==3 else .417),.741)


func wheel(pose,state,now:float,distance:float):
	if not quality or not columns or climate==2 or distance>123.:
		state.erase("drive")
		return
	var axle=pose.path
	var current=Vector2(pose.global_position.x,pose.global_position.z)
	var drive=state.get("drive")
	if not drive or current.distance_squared_to(drive.p)>3.4*3.4 or now-drive.at>.31:
		state.drive={p=current,advance=axle,at=now,belt=[.0,.0],tail=[.0,.0],edge=[_edge(pose,-1),_edge(pose,1)]}
		return
	var dt=now-drive.at
	if dt<=.0: return
	var path=axle-drive.advance
	drive.p=current
	drive.advance=axle
	drive.at=now
	if path.is_zero_approx(): return
	var tracked=pose.belts!=null
	var factor=1.-smoothstep(78.,123.,distance)
	var step=(.79 if tracked else 1.14)*(1.+1.53*smoothstep(27.,92.,distance))
	var period=step*1.873
	for j in 2:
		var side=-1 if j==0 else 1
		var start:Vector4=drive.edge[j]
		var stop=_edge(pose,side)
		drive.edge[j]=stop
		var travel=absf(path[j])
		var speed=travel/dt
		if speed<.44 or travel>3.67: continue
		var belt=step-fmod(drive.belt[j],step)
		var tail=period-fmod(drive.tail[j],period)
		drive.belt[j]=fmod(drive.belt[j]+travel,step) if distance<68. else .0
		drive.tail[j]=fmod(drive.tail[j]+travel,period)
		if distance>=68.: belt=INF
		if minf(belt,tail)>travel: continue
		var strength=smoothstep(.37,6.71 if tracked else 8.84,speed)
		strength=sqrt(strength)*factor*(1. if tracked else .72)
		var slide=clampf(absf(path.x-path.y)/maxf(travel,.01),.0,1.)
		while minf(belt,tail)<=travel:
			var u=minf(belt,tail)/travel
			var stamp=now-dt*(1.-u)
			var ends=start.lerp(stop,u)
			var a=Vector2(ends.x,ends.y)
			var b=Vector2(ends.z,ends.w)
			var direction=a.direction_to(b)
			var out=direction.orthogonal()*side
			if path[j]<.0:
				direction=-direction
				var swap=b
				b=a
				a=swap
			if belt<=tail:
				_shoulder(a+out*pose.imprint_width*.27,direction,out,stamp,strength,slide,tracked)
				belt+=step
			else:
				_tail(b+out*pose.imprint_width*.15,direction,out,stamp,strength)
				tail+=period


func rotor(hub:Vector3,tip:float,power:float,lift:float,over:float,state,now:float,distance:float):
	if not quality or not columns or climate==2 or distance>150.: return
	var spread=1.-smoothstep(.66*tip,3.46*tip,over)
	var flux=power*(.244+.868*clampf(lift,.0,1.))*spread
	if flux<.051: return
	var center=Vector2(hub.x,hub.z)
	var wash=state.get("wash")
	if not wash or center.distance_squared_to(wash.p)>81. or now-wash.stamp>.31:
		wash={p=center,stamp=now,next=now,angle=rng.randf_range(.0,TAU),parity=0}
		state.wash=wash
	var motion=(center-wash.p)/maxf(.001,now-wash.stamp)
	wash.stamp=now
	wash.p=center
	var step=lerpf(.218,.064,flux)*(1. if quality>1 else 1.35)
	var count=0
	# Sweep through non-adjacent sectors so a landing never prints a
	# uniform ring. Forward movement leaves the oldest columns behind.
	while wash.next<=now and count<4:
		wash.angle=fposmod(wash.angle+2.399963+rng.randf_range(-.22,.22),TAU)
		var radial=Vector2.from_angle(wash.angle)
		var spot=center+radial*tip*rng.randf_range(.572,1.109)
		spot+=motion*(wash.next-now)
		var strength=flux*release(spot)*(1.-smoothstep(79.,150.,distance))
		var radius=tip*rng.randf_range(.353,.596)
		var swirl=radial.rotated(rng.randf_range(-.087,.496))
		var sweep=swirl*tip*(.442+1.146*flux)
		var lift_y=radius*rng.randf_range(.352,1.42)*flux
		_emit(ROTOR,spot,sweep,wash.next,radius,.883,lift_y,
			radius*(.624+flux*.534),rng.randf_range(3.52,6.25),strength,.816)
		if wash.parity%2==0:
			_emit(SHOE,spot,sweep*.723,wash.next,radius*.83,.649,.415,.971,1.74,
				strength*.746,2.34)
		wash.parity+=1
		wash.next+=step
		count+=1
	wash.next=maxf(now,wash.next)


func tread(at:Vector2,now:float,distance:float,size:float):
	if quality<1 or not columns or climate==2 or distance>24. or active.size()>LIMIT-38: return
	var amount=release(at)*(1.-smoothstep(13.,24.,distance))
	if amount<.15: return
	var radius=size*rng.randf_range(.144,.232)
	var slip=Vector2.from_angle(rng.randf_range(.0,TAU))*radius*.71
	_emit(BOOT,at,slip,now,radius,.693,radius*.41,radius*.737,rng.randf_range(.391,.783),amount*.234,5.15)


func _place(c:Swirl,t:float):
	var u=t/c.span
	var push=1.-exp(-t*c.speed)
	var loose=c.mode in [ROTOR,TRAIL]
	var growth=.234+.691*sqrt(push)+(.888 if loose else .396)*u
	var base=c.origin.lerp(c.end,push)
	base.y=lerpf(lerpf(c.origin.y,c.mid,clampf(push*2.,.0,1.)),c.end.y,maxf(.0,push*2.-1.))
	var wind=AIR*t*(.173+.469*push)*c.rate*(1. if loose else .416)
	var height=c.shape*(.171+.757*push+.449*u)
	var width=c.width*growth
	var altitude=c.crest*(.51*push+.949*u*u)
	c.position=base+Vector3(wind.x,altitude,wind.y)
	var gust=1.
	if c.pulse:
		c.position+=c.pulse.offset(c.start+t)
		gust=c.pulse.expansion(c.start+t)
		width*=gust
		height*=gust
	c.model=Transform3D(c.axes.scaled_local(Vector3(width,height,width*c.color)),c.position)
	var rise=smoothstep(.0,.046 if not loose else .29,t)
	var fade=(1.-smoothstep(.123 if loose else .31,.997,u))
	var power=c.alpha*rise*fade/(gust*gust)
	c.size=Vector2(width,height)
	var rotation=c.turn+push*1.42+u*(5.037 if loose else 2.864)
	c.data=Color(rotation*c.rate,u,power,c.seed+(1. if c.cold else .0))


static func _rank(a:Swirl,b:Swirl):
	return a.priority>b.priority if a.priority!=b.priority else a.key<b.key


func draw(now:float,camera):
	if not columns or not quality or (active.is_empty() and visible.is_empty()): return
	var eye=camera.global_position
	var axis=camera.global_basis.transposed()
	var half_angle=tan(deg_to_rad(camera.fov)*.5)
	var ratio=camera.get_viewport().get_visible_rect().size.aspect()
	var aperture=Vector2(half_angle*ratio,half_angle)
	if camera.keep_aspect==Camera3D.KEEP_WIDTH: aperture/=ratio
	var pad=Vector2(sqrt(1.+aperture.x*aperture.x),sqrt(1.+aperture.y*aperture.y))
	visible.clear()
	near.clear()
	for i in range(active.size()-1,-1,-1):
		var c=active[i]
		var t=now-c.start
		if t>=c.span:
			active.remove_at(i)
			continue
		if t<=.0: continue
		_place(c,t)
		var point=axis*(c.position-eye)
		c.distance=-point.z
		# The shader fades by radius 1.294 and height 1.393 in box
		# space. Bound that cylinder, including an eye inside it.
		var r=maxf(c.size.x,c.size.y)*1.915
		if c.distance< -r or c.data.b<.004: continue
		# Keep a side margin for shadows on the ground.
		var margin=(aperture*c.distance-Vector2(point.x,point.y).abs())/pad
		var edge=minf(margin.x,margin.y)
		if edge< -1.82*r: continue
		var d=point.length()
		c.deep=.0
		c.foot=.0
		var cut=clampf(c.width*22.38,11.,58.)*(1. if quality>1 else .731)
		var rim=smoothstep(-1.81*r,-.894*r,edge)
		c.fade=rim*(1.-smoothstep(cut*.641,cut,d))
		c.foot=rim*(1.-smoothstep(cut,1.698*cut,d))*smoothstep(.018,.216,c.data.b)
		if c.foot>.002 or c.fade>.002:
			c.priority=maxf(c.fade,.5*c.foot)*sqrt(c.data.b)*minf(1.,6.*c.width/(1.+d))
			near.append(c)
		visible.append(c)
	near.sort_custom(_rank)
	var n=mini(near.size(),DEEP[quality])
	var m=mini(near.size(),SHADOW[quality])
	var cutoff=near[n].priority if near.size()>n else .0
	var base=near[m].priority if near.size()>m else .0
	var count=0
	for i in m:
		var c=near[i]
		if i<n: c.deep=c.fade*smoothstep(.0,.059,c.priority-cutoff)
		c.foot*=smoothstep(.0,.042,c.priority-base)
		if c.foot*c.data.b<.006: continue
		shadows.set_instance_transform(count,c.model)
		shadows.set_instance_custom_data(count,Color(c.data.r,c.data.g,c.data.b*c.foot,c.data.a))
		count+=1
	shadows.visible_instance_count=count
	visible.sort_custom(Film._order)
	# Both lists integrate the same world-space field. Split optical
	# depth, keeping the total extinction stable over a change of view.
	n=0
	m=0
	for c in visible:
		var close=c.deep*c.data.b
		var rest=c.data.b-close
		if close>.002:
			columns.set_instance_transform(n,c.model)
			columns.set_instance_custom_data(n,Color(c.data.r,c.data.g,close,c.data.a))
			n+=1
		if rest>.002:
			veil.set_instance_transform(m,c.model)
			veil.set_instance_custom_data(m,Color(c.data.r,c.data.g,rest,c.data.a))
			m+=1
	columns.visible_instance_count=n
	veil.visible_instance_count=m
