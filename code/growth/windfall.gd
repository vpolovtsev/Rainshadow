extends Node3D
# [FICTIONAL] Break and settle a planted scan without changing the match.
# Absolute field time means a pause, a late discovery and a slow inspection
# use the same final pose. An off-screen tree can sleep without a timer.
const Litter=preload("res://code/growth/litter.gd")
const Wood=preload("res://assets/vegetation/heartwood.res")
const Shade=preload("res://code/growth/broken.gdshader")
const Scans=preload("res://code/growth/scans.gd")
const Grove=preload("res://code/growth/stands.gd")
const NAMES=["Hedge","Fir","Spruce","Lime","Stone","Alder","Oak"]
# Local centres and radii of the actual tear. Keep in sync with crosscut.py.
const JOINTS=[
	Vector4(.0,.17,.0,.19),Vector4(.010,.473,.001,.037),Vector4(.007,.369,.001,.037),
	Vector4(-.089,.528,-.273,.233),Vector4(.0,.231,.0,.31),
	Vector4(.029,.415,-.032,.076),Vector4(.022,.198,-.009,.201)]
const STAGES=[.71,1.,1.25]

class Piece:
	var kind:int
	var trim=-1
	var tree:bool
	var shape:Vector4
	var local_joint:Vector3
	var paint:Color
	var planted:Transform3D
	var foot:Transform3D
	var start:Transform3D
	var crown:Transform3D
	var resting:Transform3D
	var tilt:Vector3
	var travel:Vector3
	var pitch:float
	var spin:float
	var bank:float=.0
	var beam=PackedVector3Array()
	var slide:float
	var pivot:Vector3
	var settle:Vector3
	var strike:Vector3
	var length:float
	var height:float
	var radius:float
	var lift:float
	var kick:float
	var born:float
	var duration:float
	var delay:float
	var started=false
	var driven=false
	var grounded=false
	var finished=false
	var curve:Vector4
	var slope:Vector4
	var bed:Vector4
	var time:float=.0
	var common:Vector4
	var recoil:float=.0
	var roll:float=.0
	var shell:MeshInstance3D
	var stump:MeshInstance3D
	var cap:MeshInstance3D
	var groundfall:MultiMeshInstance3D
	var scatter_changed=true
	var group:Node3D
	var lod=-1
	var dirty=true
	var bounds:Rect2

	func anchor()->Vector3: return foot*local_joint
	func cut_end()->Vector3: return crown*local_joint
	func top()->Vector3: return crown*(local_joint+Vector3.UP*length)
	func location()->Vector2: return Vector2(planted.origin.x,planted.origin.z)

var models
var land
var level=1
var pieces:Array[Piece]=[]
var obstacles:Array[Rect2]=[]
var surfaces={}
var host
var last_eye=Vector3.INF
var last_quality=-1
var powder
var close_review=false
var first=true

func arrange(field,planting,detail:int,dust=null,inspect=false):
	land=field
	host=planting
	models=planting.stands.models
	level=detail
	powder=dust
	close_review=inspect
	# [FICTIONAL] Prepare the two split-tree materials and the litter
	# mesh during field loading, before the first real-time fall.
	if not inspect:
		_surface(Grove.HEDGE)
		Litter.shape()

func _surface(kind:int)->ShaderMaterial:
	if not surfaces.has(kind):
		var mat=ShaderMaterial.new()
		mat.shader=Shade
		Scans.bind(mat,true)
		for param in ["cloudlets","snow"]:
			mat.set_shader_parameter(param,host.common.get_shader_parameter(param))
		# F4 borrows the field's textures, including its live patch table.
		var source=host.land if host.land else land
		source.bind_relief(mat)
		mat.set_shader_parameter("rs_region",host.stands.region)
		mat.set_shader_parameter("species",kind+8)
		surfaces[kind]=mat
	return surfaces[kind]

static func _flat(p:Vector3)->Vector2: return Vector2(p.x,p.z)
static func _point(p:Vector2,y:float)->Vector3: return Vector3(p.x,y,p.y)
static func _perp(p:Vector2)->Vector3: return Vector3(p.y,.0,-p.x)

# Find the nearest clear sector beside a large footprint. A narrow gap can
# still let the fine twigs brush a wall. Never move the original planting.
func _path(origin:Vector2,want:Vector2,length:float,radius:float)->Vector2:
	var local=[]
	var reach=Rect2(origin,Vector2.ZERO).grow(length+radius)
	for area in obstacles:
		if area.intersects(reach): local.append(area.grow(minf(.42,radius)))
	if local.is_empty(): return want
	var best=-1.
	var choice=want
	for angle in [.0,.36,-.36,.74,-.74,1.27,-1.27,1.76,-1.76,2.31,-2.31,PI]:
		var dir=want.rotated(angle)
		var clear=length
		for rect in local:
			var lo=rect.position-origin
			var hi=rect.end-origin
			var a=.0
			var b=length
			for side in 2:
				if absf(dir[side])<.00001:
					if lo[side]>.0 or hi[side]<.0: b=-1.
				else:
					var u=lo[side]/dir[side]
					var v=hi[side]/dir[side]
					a=maxf(a,minf(u,v))
					b=minf(b,maxf(u,v))
			if b>=a: clear=minf(clear,a)
		if clear>=length: return dir
		if clear>best:
			best=clear
			choice=dir
	return choice

func plant(kind:int,origin:Transform3D,dye:Color)->Piece:
	var p=Piece.new()
	p.kind=kind
	p.tree=kind!=Grove.STONE and kind!=Grove.HEDGE
	p.planted=origin
	p.crown=origin
	p.start=origin
	p.foot=origin
	p.shape=JOINTS[kind]
	p.local_joint=Vector3(p.shape.x,p.shape.y,p.shape.z)
	p.height=Grove.HEIGHTS[kind]*origin.basis.y.length()
	p.length=Grove.HEIGHTS[kind]-p.shape.y
	p.radius=p.shape.w*sqrt(origin.basis.x.length()*origin.basis.z.length())
	p.common=Vector4(origin.origin.x,origin.origin.y,origin.origin.z,p.height)
	p.paint=dye
	p.pivot=p.anchor()
	p.settle=p.pivot
	p.strike=p.pivot
	p.resting=origin
	p.bounds=Rect2(p.location(),Vector2.ZERO).grow(p.radius)
	pieces.append(p)
	first=true
	return p

func break_at(p:Piece,blast:Vector2,span:float,stamp:float,quiet=false,push=Vector2.ZERO,speed=.0):
	if p.started: return
	p.started=true
	var vector=p.location()-blast
	var energy=1.-clampf(vector.length()/maxf(.01,span),0.,1.)
	var dir=vector.normalized() if vector.length_squared()>.0001 else Vector2.from_angle(TAU*p.paint.b)
	var driven=push.length_squared()>.01
	if driven:
		dir=push
		p.driven=true
		energy=clampf(speed*.084,.073,1.)
	dir=dir.rotated((p.paint.g-.5)*.357)
	var len_m=p.length*p.planted.basis.y.length()
	var grit=(.76+.56*p.paint.b)*(.54+energy*.61)
	p.slide=(p.radius*(2.7+.89*p.paint.r)+.094+grit*.17) if p.tree else (1.03+.44*span)*grit
	if driven:
		p.slide=1.82+1.31*energy+.19*p.paint.b if p.tree else p.slide*(.49+.29*energy)
	dir=_path(_flat(p.pivot),dir,p.slide+(len_m if p.tree else .31),p.radius)
	p.travel=_point(dir,.0)
	p.tilt=_perp(dir)
	p.duration=clampf(.49+.379*sqrt(p.height)-.17*energy,.61,2.47) if p.tree else .57+.265*grit
	p.delay=.018+.092*p.paint.b
	p.kick=(.47+p.paint.g*.4)*grit
	p.lift=(.25+.21*grit) if p.tree else (.36+.55*grit)
	p.spin=(.17+.24*p.paint.b)*(1. if p.paint.r>.5 else -1.)
	if driven:
		p.kick*=.19
		p.lift*=.31
		p.delay*=.163
		p.duration*=.754-.37*energy
	p.born=stamp
	_seat(p)
	if quiet:
		p.born-=p.delay+p.duration+3.
		p.grounded=true
		p.finished=true
		p.time=p.duration+3.
		p.crown=p.resting
		p.roll=1.
		p.foot=p.start
	p.dirty=true
	first=true

func _height(v:Vector3)->float: return land.height(Vector2(v.x,v.z))

# [FICTIONAL] Interpolate the earth under the spread of distant branches.
# At ground level the shader also reads the relief of the active field.
func _profile(p:Piece,at:Vector3,end:Vector3):
	var axis=_flat(end-at)
	if axis.length_squared()<.01: axis=_flat(p.travel)*.36
	var right=_perp(axis.normalized())
	var breadth=clampf(p.height*.107,.24,1.62)
	p.bed=Vector4(at.x,at.z,axis.x/axis.length_squared(),axis.y/axis.length_squared())
	for j in 4:
		var a=at.lerp(end,float(j)/3.)
		p.curve[j]=_height(a)
		p.slope[j]=clampf((_height(a+right*breadth)-_height(a-right*breadth))/(2.*breadth),-.43,.43)

# [FICTIONAL] The imported trees bend and fork. Keep local points from
# the exposed wood, including the habitual lean used by the plant shader.
func _beam(p:Piece):
	var joints=Wood.get_meta(Grove.KINDS[p.kind])
	var shift=Vector2(p.paint.g-.5,p.paint.b-.5)
	var needle=p.kind in [Grove.FIR,Grove.SPRUCE]
	for q:Vector3 in joints:
		var h=clampf(q.y/Grove.HEIGHTS[p.kind],.0,1.)
		var skirt=(1.-smoothstep(.09,.51,h))*p.paint.a
		var branch=smoothstep(.025,.29,q.x*q.x+q.z*q.z)
		var weight=1.-.61*skirt*branch if needle else 1.+.11*(1.-p.paint.a)*h
		q.x*=weight
		q.z*=weight
		q.y+=Vector2(q.x,q.z).dot(shift)*.31*h
		q.x+=shift.x*q.y*.09*h
		q.z+=shift.y*q.y*.09*h
		p.beam.append(q-p.local_joint)

func _turn(p:Piece,angle:float,bank:float)->Basis:
	var twist=Basis(p.planted.basis.y.normalized(),bank)
	return Basis(p.tilt,angle)*twist*p.planted.basis

# Find the nearest side of the fork which can lie against the earth.
# Limit the axial turn so a one-sided crown can still prop up the trunk.
func _bank(p:Piece,flat:float):
	var score=INF
	for step in [.0,.19,-.19,.4,-.4,.63,-.63]:
		var axis=_turn(p,flat,step)
		var low=.0
		var sum=.0
		for joint in p.beam:
			var depth=maxf(.0,-(axis*joint).y)
			sum+=depth
			low=maxf(low,depth)
		var burden=low+.45*sum/p.beam.size()+absf(step)*p.radius*.37
		if burden<score:
			score=burden
			p.bank=step

# The supporting segment crosses the centre of mass on the upper hull
# of (distance, required height). Two high points can bridge a depression.
static func _support(points:PackedVector2Array)->Vector2:
	var best=-INF
	var result=Vector2.ZERO
	for a in points:
		if a.x>=.394: continue
		for b in points:
			if b.x<.394: continue
			var gradient=(b.y-a.y)/(b.x-a.x)
			var lift=a.y+(.394-a.x)*gradient
			if lift>best:
				best=lift
				result=Vector2(a.y-a.x*gradient,a.y+(1.-a.x)*gradient)
	return result

func _fit(p:Piece,base:float):
	var axis=p.planted.basis.y*p.length
	var length=axis.length()
	if p.beam.is_empty():
		_beam(p)
		_bank(p,base)
	p.pitch=base
	for k in 4:
		var turn=_turn(p,p.pitch,p.bank)
		var tip=turn.y*p.length
		var d=_flat(tip)
		var forward=d/maxf(.001,d.length_squared())
		_profile(p,p.settle,p.settle+tip)
		var points=PackedVector2Array()
		for j in 4:
			var w=float(j)/3.
			var pad=p.radius*(1.-w*.64)
			if j==0: pad=.935*p.radius
			if j==3: pad=maxf(p.radius*.56,p.height*.032)
			points.append(Vector2(w,p.curve[j]+pad))
		for joint in p.beam:
			var offset=turn*joint
			var w=_flat(offset).dot(forward)
			var lift=_height(p.settle+offset)-offset.y+tip.y*w
			points.append(Vector2(w,lift+.003))
		var axis_heights=_support(points)
		p.settle.y=axis_heights.x
		var next=base-asin(clampf((axis_heights.y-axis_heights.x)/maxf(.08,length),-.8,.8))
		if absf(next-p.pitch)*length<.001:
			p.pitch=next
			break
		p.pitch=next
	var pose=_turn(p,p.pitch,p.bank)
	p.resting=Transform3D(pose,p.settle-pose*p.local_joint)

func _seat(p:Piece):
	p.scatter_changed=true
	p.start=p.planted
	var height=_height(p.planted.origin)
	p.start.origin.y=height-(.12 if p.kind==Grove.STONE else .072)*p.planted.basis.y.length()
	p.pivot=p.start*p.local_joint
	p.settle=p.pivot+p.travel*p.slide
	var u=p.planted.basis.y.normalized()
	var built_in=atan2(u.dot(p.travel),u.y)
	if p.tree:
		_fit(p,PI*.5-built_in)
	else:
		p.pitch=(1.31+.31*p.paint.b) if p.kind==Grove.HEDGE else (2.54+p.paint.g*2.92)
		var turn=Basis(p.travel,p.spin)*Basis(p.tilt,p.pitch)*p.planted.basis
		if p.kind==Grove.STONE:
			# [FICTIONAL] Rotate the scanned convex shell onto the bank as
			# a rigid body. Only the lower half can touch the ground here.
			p.settle.y=_height(p.settle)
			for pt:Vector3 in Wood.get_meta(&"stone"):
				var offset=turn*(pt-p.local_joint)
				if offset.y>p.radius*.17: continue
				p.settle.y=maxf(p.settle.y,_height(p.settle+offset)-offset.y+.003)
		else:
			p.settle.y=_height(p.settle)+p.radius*.62
		p.resting=Transform3D(turn,p.settle-turn*p.local_joint)
		_profile(p,p.settle,p.settle+p.travel*maxf(p.height,.53))
	p.strike=p.resting*(p.local_joint+Vector3.UP*(.72*p.length)) if p.tree else p.settle
	p.strike.y=_height(p.strike)
	p.bounds=Rect2(p.location(),Vector2.ZERO).expand(_flat(p.settle))
	p.bounds=p.bounds.expand(_flat(p.resting*(p.local_joint+Vector3.UP*p.length))).grow(maxf(p.radius,.15*p.height))
	p.dirty=true

# [FICTIONAL] Early flex at the base, then a quick fall under the weight
# of the crown. The first landing sends the tip back up. Later bounces
# are faster and smaller. Evaluate in field time, never in frame counts.
func _move(p:Piece,stamp:float):
	var t=maxf(.0,stamp-p.born-p.delay)
	if t==p.time and not p.dirty: return
	p.time=t
	var part=clampf(t/p.duration,.0,1.)
	var post=maxf(.0,t-p.duration)
	var a=part*(.17+part*(.34+.49*part))
	if p.driven: a=part*(.962+.038*part)
	p.foot=p.planted
	p.foot.origin=p.planted.origin.lerp(p.start.origin,smoothstep(.0,.36,t))
	var tip=p.pitch*a
	var heel=p.anchor()
	var twist=.0
	if p.tree:
		var swing=sin(minf(a,1.)*PI)
		var hinge=p.radius*.96
		heel+=p.travel*(hinge*(1.-cos(tip))+.075*swing*p.kick)
		heel.y+=hinge*sin(tip)+.065*p.lift*swing
		heel=heel.lerp(p.settle,smoothstep(-.013,.98,a) if p.driven else smoothstep(.22,1.,a))
		twist=p.bank*smoothstep(.08,1.,a)+p.spin*.22*swing
		p.recoil=-.054*swing
	else:
		a=part
		tip=p.pitch*part
		twist=p.spin*part
		heel=heel.lerp(p.settle,part)
		heel.y+=p.lift*4.*part*(1.-part)
	if part>=1.:
		if not p.grounded:
			p.grounded=true
			if powder and p.tree and post<.44:
				powder.touchdown(land,_flat(p.strike),p.height,stamp,p.travel,p.paint.g)
		var beat=(10.91+2.79*p.paint.r)*post
		var stop=1.-smoothstep(.91,1.37,post)
		var hop=absf(sin(beat))*exp(-4.4*post)*stop
		if p.tree:
			tip-=.117*hop
			heel.y+=p.radius*.46*hop
			twist=p.bank+p.spin*.195*hop
			p.recoil=.143*sin(beat*1.46)*exp(-2.59*post)*stop
		else:
			heel.y+=.357*p.lift*hop
			tip+=.21*hop
		if post>=1.37:
			p.finished=true
			p.recoil=.0
	p.roll=a
	var turn=_turn(p,tip,twist) if p.tree else Basis(p.travel,twist)*Basis(p.tilt,tip)*p.planted.basis
	p.crown=p.resting if p.finished else Transform3D(turn,heel-turn*p.local_joint)
	p.dirty=true

func _leaf(p:Piece,model:Mesh,no:int)->MeshInstance3D:
	var obj=MeshInstance3D.new()
	obj.mesh=model
	obj.material_override=_surface(p.kind)
	obj.extra_cull_margin=1.96 if p.tree else .63
	p.group.add_child(obj)
	obj.set_instance_shader_parameter("split_at",p.shape)
	obj.set_instance_shader_parameter("old_root",p.common)
	obj.set_instance_shader_parameter("foliage_tone",Vector4(p.paint.r,p.paint.g,p.paint.b,p.paint.a))
	obj.set_instance_shader_parameter("collapse",Vector4(no,.0,.0,.0))
	return obj

func _retire(p:Piece):
	if p.group:
		p.group.hide()
		p.group.queue_free()
	p.group=null
	p.shell=null
	p.groundfall=null
	p.stump=null
	p.cap=null
	p.lod=-1

func _draw(p:Piece,tier:int):
	if tier==3:
		if p.group: _retire(p)
		p.lod=3
		return
	if not p.group:
		p.group=Node3D.new()
		add_child(p.group)
		p.shell=_leaf(p,models[p.kind][tier],0)
		p.dirty=true
	if p.lod!=tier:
		p.lod=tier
		p.shell.mesh=models[p.kind][tier]
		p.dirty=true
	if not p.dirty: return
	p.dirty=false
	p.shell.transform=p.crown
	var break_open=p.started and p.time>.0
	if break_open and p.tree and tier<2:
		if not p.stump or p.trim!=tier:
			var key=Grove.KINDS[p.kind]
			var suffix="" if tier==0 else "_mid"
			var lower=Wood.get_item_mesh(Wood.find_item_by_name(key+"_heel"+suffix))
			var upper=Wood.get_item_mesh(Wood.find_item_by_name(key+"_cap"+suffix))
			if p.stump:
				p.stump.mesh=lower
				p.cap.mesh=upper
			else:
				p.stump=_leaf(p,lower,1)
				p.cap=_leaf(p,upper,2)
			p.trim=tier
		p.stump.transform=p.foot
		p.cap.transform=p.crown
		p.stump.show()
		p.cap.show()
	elif p.stump:
		p.stump.hide()
		p.cap.hide()
	if break_open and p.tree and tier==0:
		if not p.groundfall:
			p.groundfall=Litter.bind(p,land)
		elif p.scatter_changed:
			p.groundfall.multimesh=Litter.packet(p,land)
		p.scatter_changed=false
		p.groundfall.show()
	elif p.groundfall: p.groundfall.hide()
	var tag=2. if p.tree else (4. if p.kind==Grove.STONE else 3.)
	for part in [p.shell,p.cap]:
		if not part or not part.visible: continue
		part.set_instance_shader_parameter("collapse",Vector4(tag if break_open else .0,p.roll,p.recoil,p.time))
		part.set_instance_shader_parameter("bed_axis",p.bed)
		part.set_instance_shader_parameter("bed_curve",p.curve)
		part.set_instance_shader_parameter("bed_slope",p.slope)

func _detail(p:Piece,eye:Vector3)->int:
	if close_review: return 0
	var center=p.cut_end()
	var tip=p.top()
	var bone=tip-center
	var t=clampf((eye-center).dot(bone)/maxf(.001,bone.length_squared()),.0,1.)
	var dist=eye.distance_to(center+t*bone)
	var scale=STAGES[level]
	if dist<21.*scale: return 0
	if dist<83.*scale and p.kind!=Grove.STONE: return 1
	if dist<358.*scale: return 2
	return 3

func update_at(stamp:float,eye:Vector3):
	if pieces.is_empty(): return
	var refresh=first or level!=last_quality or eye.distance_squared_to(last_eye)>4.
	for part in pieces:
		if part.started and not part.finished: _move(part,stamp)
		if refresh or part.dirty: _draw(part,_detail(part,eye))
	if refresh:
		last_eye=eye
		last_quality=level
		first=false

# Build sites retire the whole specimen. A later ground change only
# recomputes the support of existing wood, without replaying the fall.
func clear_plot(area:Rect2):
	for j in range(pieces.size()-1,-1,-1):
		var p=pieces[j]
		if not area.intersects(p.bounds): continue
		if area.has_point(p.location()):
			_retire(p)
			pieces.remove_at(j)
			continue
		for k in 8:
			if area.has_point(_flat(p.cut_end().lerp(p.top(),float(k)/7.))):
				_retire(p)
				pieces.remove_at(j)
				break

func accept(felled:Array,center:Vector2,radius:float,stamp:float,quiet=false):
	var area=Rect2(center,Vector2.ZERO).grow(radius*1.54)
	for p in pieces:
		if area.intersects(p.bounds) and p.started:
			_seat(p)
			if p.finished:
				p.foot=p.start
				p.crown=p.resting
			else:
				_move(p,stamp)
	for actor in felled:
		var piece=plant(actor[0],actor[1],actor[2])
		break_at(piece,center,radius,stamp,quiet)

func _exit_tree():
	host=null
	powder=null
	land=null
