extends RefCounted
# [FICTIONAL] Soil, road grit, dirty water and snow are presentation
# responses. They never extend the obstruction from a smoke canister.
const Billows=preload("res://code/atmos/billows.gd")
const Volume=preload("res://code/atmos/soil.gdshader")
const Flow=preload("res://code/atmos/plume.gd")
const Shot=preload("res://code/atmos/signatures.gd")
const DEEP=24
const LIMIT=196
const LOAM=["b8a48c","948371","b9afa5","d5b28b","c6cbc9"]
const LOOSE=[.74,.567,.654,1.,.786]
const AIR=Vector3(1.,.0,.32)

class Roll extends Billows.Cloud:
	var mid:float
	var other:float
	var lift:float
	var breadth:float
	var deep:float
	var type:int
	var seed:float
	var speed:float
	var phase:float
	var settle:float
	var transform:Transform3D
	var advance:Basis
	var wake=false

var columns:MultiMesh
var sheets:MultiMesh
var mat:ShaderMaterial
var active:Array[Roll]=[]
var visible:Array[Roll]=[]
var ground
var rng=RandomNumberGenerator.new()
var region=0
var climate=0
var quality=1
var serial=0
var strikes=0
var shoulders=0
var last_deep=0
var wakes=0


func bind(parent):
	if not Flow.open(): return
	ground=parent.terrain
	region=parent.sim.cfg.region
	climate=parent.climate
	rng.seed=parent.sim.cfg.seed+961
	mat=ShaderMaterial.new()
	mat.shader=Volume
	mat.render_priority=2
	mat.set_shader_parameter(&"turbulence",Flow.breeze)
	mat.set_shader_parameter(&"ochre",Color(LOAM[region]))
	sheets=Billows.sheet(parent,"Settling silt",1,LIMIT)
	columns=MultiMesh.new()
	columns.transform_format=MultiMesh.TRANSFORM_3D
	columns.use_custom_data=true
	columns.mesh=BoxMesh.new()
	columns.instance_count=DEEP
	columns.visible_instance_count=0
	columns.custom_aabb=sheets.custom_aabb
	var patches=MultiMeshInstance3D.new()
	patches.name="Scoured earth"
	patches.multimesh=columns
	patches.material_override=mat
	patches.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	patches.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(patches)
	level(parent.quality)


func level(tier):
	quality=tier
	if mat: mat.set_shader_parameter(&"samples",24. if quality>1 else 14.)


func clear():
	if sheets: sheets.visible_instance_count=0
	if columns: columns.visible_instance_count=0
	active.clear()
	visible.clear()
	serial=0
	strikes=0
	shoulders=0
	last_deep=0
	wakes=0


static func finish(surface,at:Vector2,weather:int,landscape:int) -> int:
	if surface.rain and surface.rain.depth_at(at)>.014: return 2
	if weather==3 or landscape==4: return 3
	return 1 if weather==2 else 0


static func yield_at(surface,p:Vector2,type:int,landscape:int):
	var soft=surface.soft_ground(p)
	match type:
		1: return .152*soft+.032
		2: return .494
		3: return .713+.246*soft
	return LOOSE[landscape]*(.133+.867*soft)


func _add(start:float,p:Vector2,v:Vector2,width:float,rise:float,up:float,life:float,
		amount:float,speed:float,kind:int,wake=false) -> Roll:
	if amount<.026: return null
	var c=Roll.new()
	c.key=serial
	serial+=1
	c.start=start
	c.span=life
	c.speed=speed
	c.alpha=amount
	c.bank=rng.randi_range(0,1)
	c.seed=rng.randf_range(.007,.994)
	c.type=kind
	c.wake=wake
	c.width=width
	c.breadth=width*rng.randf_range(.663,1.077)
	c.lift=rise
	c.shape=up
	c.turn=rng.randf_range(-.359,.359)
	var level0=ground.height(p)
	if kind==2: level0+=ground.rain.depth_at(p)
	c.origin=Vector3(p.x,level0+.017,p.y)
	c.flow=Vector3(v.x,.0,v.y)
	# A separate midpoint keeps a rising crater rim from cutting the
	# entire curl off at once. Only sample on release, never on orbit.
	c.mid=ground.height(p+.5*v)-level0
	c.other=ground.height(p+v)-level0
	var forward=c.flow.normalized() if v.length_squared()>.00001 else Vector3.BACK
	c.advance=Basis(Vector3.UP.cross(forward),Vector3.UP,forward)
	if active.size()>=LIMIT:
		if active[0].wake: wakes-=1
		active.pop_front()
	if wake: wakes+=1
	active.append(c)
	return c


# [FICTIONAL] A light scuff where the canister skips. Wet ground
# receives a ring instead. No ground strike, damage or crater.
func touch(pos:Vector2,face:Vector2,now:float,armor:bool):
	if not quality or not ground: return
	var kind=finish(ground,pos,climate,region)
	if kind==2:
		ground.rain.touch(pos,.611)
		return
	var dirt=yield_at(ground,pos,kind,region)
	var power=(.412 if armor else .273)*dirt
	for i in 3:
		var t=pos.x*.917+pos.y*.434
		var v=face.rotated(2.39*(i-1)+.257*sin(t+float(i)))
		var drift=v*(.251+.077*cos(t))+.217*face
		_add(now,pos,drift,.269+.082*i,.146,.191,.681+.144*i,power,6.741,kind)


# The broad low lobe starts underneath the barrel. Sample each sector
# independently so one side can throw grit and the other wet spray.
func report(at:Vector3,axis:Vector3,style:int,now:float,eye:Vector3,grains):
	var gun=style==Shot.HOWITZER
	var heavy=style==Shot.MAIN or gun
	var roof=style==Shot.ROOF
	var near=eye.distance_squared_to(at)
	if near>(164.*164. if heavy else 66.*66.): return
	var origin=Vector2(at.x,at.z)
	var gap=at.y-ground.height(origin)
	var strength=1.
	if heavy: strength=1.-(smoothstep(5.4,10.24,gap) if gun else smoothstep(3.17,5.932,gap))
	else: strength=1.-(smoothstep(2.163,3.631,gap) if roof else smoothstep(1.334,1.993,gap))
	if strength<=.03 or gap<-.27: return
	var front=Vector2(axis.x,axis.z).normalized()
	if front.is_zero_approx(): return
	var side=front.orthogonal()
	var full=quality>0 and near<58.*58.
	var n=(8 if full else 5) if heavy else (2 if roof and full else 1)
	if heavy: shoulders+=1
	for j in n:
		var along=1. if j==0 or j==n-1 else 0.
		var sign_v=1. if j%2==0 else -1.
		var v=side*sign_v
		var push=rng.randf_range(.87,1.14)
		var scatter=rng.randf_range(-.48,.51)
		var delay=.0
		var spot:Vector2
		var travel:Vector2
		if heavy:
			var radial=(v+front*scatter).normalized()
			if j==0: radial=front.rotated(.28*scatter)
			if j==n-1: radial=(v*.427-front*.714).normalized()
			spot=origin+radial*(.69+float(j%3)*.633)+front*scatter*2.784
			delay=(.112 if gun else .018)+.016*j
			travel=radial*push*(6.187 if gun else 5.396)*(1.-.263*along)
		else:
			spot=origin+front*(.983+.529*scatter)+v*.13
			travel=(front+v*scatter)*(.857 if roof else .469)*push
		var type=finish(ground,spot,climate,region)
		var gain=yield_at(ground,spot,type,region)*strength
		if full and (heavy or gain>.58 and near<16.*16.):
			grains.shards(ground,spot,travel.normalized(),type,now+delay,push*(.745 if heavy else .143))
		if heavy:
			var low=.828 if j%3 else 1.239
			_add(now+delay,spot,travel,3.176*push,low*push,.291+push*.517,4.683*push,
				gain*.959,3.986,type)
		elif quality or roof:
			var size=(.897 if roof else .398)*push
			_add(now+.029,spot,travel,size,size*.554,size*.334,.898*push,
				gain*(.274 if roof else .158),5.124,type)


# A hit on a high panel, in a building or on an aircraft has no soil
# source. Low direct strikes share the visible arrival of the tracer.
func strike(ev,point:Vector3,actor,now:float,eye:Vector3,grains):
	var wide=ev.type=="blast"
	if not wide and ev.type!="hit": return false
	if ev.get("quiet",false) or ev.get("airfall",false): return false
	if not wide and actor and (actor.building or actor.air or actor.room and not actor.get("dug_in",false)): return false
	var distance=eye.distance_squared_to(point)
	var origin=Vector2(point.x,point.z)
	if distance>212.*212.: return false
	var height=point.y-ground.height(origin)
	var radius=ev.get("street",ev.get("radius",.0))
	if wide:
		if radius<.24: return false
		if ev.has("contact") and height>maxf(.79,radius*1.06): return false
	elif height>.617 or height<-.34 or distance>109.*109.: return false
	var arrow=ev.get("grit",Vector3.ZERO)
	var kind=int(arrow.y)
	var forward=Vector2(arrow.x,arrow.z)
	if forward.length_squared()<.001: forward=Vector2.from_angle(rng.randf_range(-PI,PI))
	forward=forward.normalized()
	var heavy=kind in [Shot.MAIN,Shot.HOWITZER,Shot.EXHAUST]
	if not wide:
		var clear=actor and not actor.building and actor.kind>=2
		if clear and not ev.has("contact"): return false
	var power=clampf(radius*.54,.546,3.33) if wide else (.923 if heavy else (.477 if kind==Shot.ROOF else .32))
	var n=(8 if wide else (4 if heavy else 2)) if quality and distance<61.*61. else (3 if wide else 1)
	var lead=rng.randf_range(-.317,.317)
	strikes+=1
	for i in n:
		var heading=forward.rotated(lead+rng.randf_range(-.487,.487)+TAU*i/float(n))
		var crest=i==0 or (wide and i==3 and power>=1.32)
		var point0=origin
		if wide: point0+=heading*radius*(.187 if crest else rng.randf_range(.47,.874))
		var type=finish(ground,point0,climate,region)
		var gain=yield_at(ground,point0,type,region)
		var push=rng.randf_range(.772,1.25)
		var delay=.0 if i==0 else rng.randf_range(.008,.063)
		# A short dark splash precedes the lighter rolling ground fog.
		var leap=power*push*(2.51 if crest else 1.115)
		if wide and i==3: leap*=.617
		var size=power*push*(1.171 if crest else 1.522)
		var flow=(heading*(.642 if crest else 1.644)+forward*.224)*power*push
		var life=clampf(.81+.962*power,.96,4.43)*push
		if type==2:
			life*=.52
			leap*=1.18
		if type==1: life*=.764
		if distance<63.*63. and (i==0 or quality):
			grains.shards(ground,point0,heading,type,now+delay,clampf(.088+.413*power,.211,.985)*push)
		_add(now+delay,point0,flow,size,leap*.739,leap*.617,life,
			(1.28 if crest else .838)*gain,7.62 if crest else 3.711,type)
	return true


# At sustained speed, a turbulent trail breaks off the shoulders.
# These rolls have a separate allowance from gunfire.
func running(at:Vector3,roll:Vector3,now:float,speed:float,tracked:bool,range_m:float):
	if speed<.325 or range_m>83. or wakes>=42 or active.size()>LIMIT-30: return
	var p=Vector2(at.x,at.z)
	var type=finish(ground,p,climate,region)
	if type in [1,2]: return
	var amount=yield_at(ground,p,type,region)*smoothstep(.217,.921,speed)
	amount*=1.-smoothstep(48.,83.,range_m)
	if amount<.106: return
	var size=rng.randf_range(.944,1.278)*(1. if tracked else .768)
	var motion=Vector2(roll.x,roll.z).normalized()
	var slide=motion.rotated(rng.randf_range(-.44,.44))*size*.671
	_add(now,p,slide,1.567*size,.771*size,.839,2.482*size,amount*.482,2.97,type,true)


func _place(c:Roll,t:float):
	var u=t/c.span
	var push=1.-exp(-c.speed*t)
	var wind=AIR*t*(.164+.345*push)
	var base=c.origin+c.flow*push+wind
	base.y+=lerpf(lerpf(.0,c.mid,clampf(push*2.,.0,1.)),c.other,maxf(.0,push*2.-1.))
	var growing=clampf(t/(.164+.19*c.width),.0,1.)
	var size=.111+.627*sqrt(growing)+.553*sqrt(u)
	var rise=c.lift*(.186+.72*push+.37*u)
	c.position=base+Vector3.UP*(c.shape*(.6*push+.4*u))
	var gust=1.
	if c.pulse:
		c.position+=c.pulse.offset(c.start+t)
		gust=c.pulse.expansion(c.start+t)
		size*=gust
		rise*=gust
	c.transform=Transform3D(c.advance.scaled_local(Vector3(c.width*size,rise,c.breadth*size)),c.position)
	c.phase=push*1.817+u*3.58
	c.settle=u
	var alpha=c.alpha*smoothstep(.0,.054,t)*(1.-smoothstep(.172,1.,u))
	c.size=Vector2(c.width*size,rise)*2.474
	var layer=float(c.bank*Billows.STEPS)+minf(u*23.,22.99)
	var tone=[2.236,2.019,3.144,3.77][c.type]+c.seed*.296
	c.packet=Color(layer,alpha/(gust*gust),c.turn*(.482+u),tone*(-1. if c.key%2 else 1.))


func draw(now:float,camera):
	if not columns or active.is_empty() and visible.is_empty(): return
	var eye=camera.global_position
	var forward=-camera.global_basis.z
	visible.clear()
	# Allocate the detailed volumes in fixed insertion order. Sorting
	# for compositing may change on orbit without changing any ages.
	var budget=DEEP if quality>1 else (12 if quality else 0)
	var n=0
	for i in range(active.size()-1,-1,-1):
		var c=active[i]
		var age=now-c.start
		if age>=c.span:
			if c.wake: wakes-=1
			active.remove_at(i)
			continue
		if age<=.0: continue
		_place(c,age)
		c.distance=forward.dot(c.position-eye)
		if c.distance< -2.*c.width or c.packet.g<=.004: continue
		var d=c.position.distance_to(eye)
		c.deep=.0
		if budget>0 and (not c.wake or budget>8):
			var near=clampf(c.width*25.,14.,52.)*(1. if quality>1 else .723)
			c.deep=1.-smoothstep(.7*near,near,d)
			if c.deep>.002: budget-=1
		visible.append(c)
	visible.sort_custom(Billows._order)
	for c in visible:
		if c.deep>.002:
			columns.set_instance_transform(n,c.transform)
			columns.set_instance_custom_data(n,Color(c.phase,c.settle,c.packet.g*c.deep,c.type+c.seed))
			n+=1
		# A small residual fringe softens the transfer at lower detail.
		c.packet.g*=1.-.918*c.deep
	columns.visible_instance_count=n
	last_deep=n
	Billows.submit(sheets,visible)
