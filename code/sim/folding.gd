extends RefCounted
# [FICTIONAL] The empty street model has a yielding sheet in its own
# horizontal frame. Each cell carries residual height, load, and two
# components of permanent shear. The same sheet supports passing wheels.
const W=13
const D=29
const COUNT=W*D
const REST=Vector4(1.,.0,.0,.0)
var center:Vector2
var yaw:float
var half:Vector2
var original=PackedFloat32Array()
var floor_y=PackedFloat32Array()
var strain=PackedVector4Array()
var bed=PackedFloat32Array()
var passes=PackedByteArray()
var touched=PackedInt32Array()
var peak=.0
var weight=.0
var shift=Vector2.ZERO
var twist=.0
var version=0
var stamp=-1
var queued=false
var active=false
var at=Vector2.ZERO
var last_impulse=.0
var dirty=false

func setup(p:Vector2,angle:float,span:Vector2,model:String):
	center=p
	yaw=angle
	half=span
	original.resize(COUNT)
	floor_y.resize(COUNT)
	strain.resize(COUNT)
	strain.fill(REST)
	bed.resize(COUNT)
	passes.resize(COUNT)
	touched.resize(COUNT)
	touched.fill(-32768)
	var van=model=="van"
	var long_roof=van or model=="wagon"
	# Profile of the car art. A low bonnet, tall middle, and separate
	# sill retain different volumes after the weight has gone past.
	for j in D:
		var z=2.*j/(D-1)-1.
		var hood=smoothstep(-.996,-.689,z)
		var cabin=smoothstep(-.79 if van else -.62,-.31 if van else -.17,z)
		cabin*=1.-smoothstep(.867 if long_roof else .34,1.06 if long_roof else .765,z)
		var deck=.757+.17*hood-.093*smoothstep(.74,1.,z)
		var crown=2.16 if van else (1.547 if long_roof else 1.453)
		for i in W:
			var edge=absf(2.*i/(W-1)-1.)
			var roof=lerpf(deck,crown,cabin)-smoothstep(.61,1.,edge)*(.057+.297*cabin)
			var index=j*W+i
			original[index]=roof
			strain[index]=Vector4(roof,.0,.0,.0)
			bed[index]=roof
			floor_y[index]=.132+.084*exp(-sq((absf(z)-.606)*7.))+.024*edge

static func sq(f:float)->float:
	return f*f

# [FICTIONAL] Limit the gradient between neighbours. A load near one
# corner folds adjacent sheet instead of cutting out a rectangular hole.
func _limit():
	for j in D:
		var k=j*W
		for i in range(k+1,k+W): bed[i]=minf(bed[i],bed[i-1]+maxf(.167,original[i]-original[i-1]+.065))
		for i in range(k+W-2,k-1,-1): bed[i]=minf(bed[i],bed[i+1]+maxf(.167,original[i]-original[i+1]+.065))
	for i in range(W,COUNT): bed[i]=minf(bed[i],bed[i-W]+maxf(.143,original[i]-original[i-W]+.065))
	for i in range(COUNT-W-1,-1,-1): bed[i]=minf(bed[i],bed[i+W]+maxf(.143,original[i]-original[i+W]+.065))

# p is the centre between the idlers. The rising edge precedes the flat
# part of each belt. The higher belly leaves a valley on either side of
# a centre ridge. A subsequent crossing can fold that ridge down.
func press(p:Vector2,forward:Vector2,axle:float,girth:float,length:float,
		speed:float,travel:float,tick:int) -> float:
	var tangent=Vector2(-forward.y,forward.x)
	var a=Vector2(cos(yaw+twist),-sin(yaw+twist))
	var b=Vector2(-a.y,a.x)
	var delta=center+shift-p
	var start=Vector2(delta.dot(tangent),-delta.dot(forward))
	var dx=Vector2(a.dot(tangent),-a.dot(forward))*(2.*half.x/(W-1))
	var dz=Vector2(b.dot(tangent),-b.dot(forward))*(2.*half.y/(D-1))
	start-=dx*((W-1)*.5)+dz*((D-1)*.5)
	var shove=Vector2(forward.dot(a),forward.dot(b))
	var skew=Vector2(tangent.dot(a),tangent.dot(b))
	var load=.0
	var moment=.0
	var bearing=Vector2.ZERO
	var impulse=clampf(.82+.044*speed,.84,1.25)
	for j in D:
		var q=start+dz*j
		for i in W:
			var x=q.x
			var z=q.y
			q+=dx
			if z<-.443 or z>length+.36 or absf(x)>axle+girth*.54+.18: continue
			var k=j*W+i
			var gap=absf(absf(x)-axle)
			var belt=1.-smoothstep(girth*.371,girth*.56+.218,gap)
			var reach=1.-smoothstep(axle+girth*.43,axle+girth*.54+.18,absf(x))
			# Shove the tall edge ahead of the shoe. Near the shoulders
			# the undertray yields less than the round of the wheel.
			var nose=1.-smoothstep(-.441,.12,z)
			var rise=1.-smoothstep(-.091,.897,z)
			var tail=smoothstep(length-.679,length+.333,z)
			var arc=maxf(rise,tail)
			var ceiling=lerpf(.498,.234,belt)+arc*lerpf(.147,.471,belt)+nose*1.64
			if ceiling>original[k] or reach<.002: continue
			if tick-touched[k]>9: passes[k]=mini(8,passes[k]+1)
			touched[k]=tick
			var fatigue=1.-exp(-.802*(passes[k]-1))
			var rest=maxf(floor_y[k],ceiling-.261*fatigue)
			var goal=lerpf(original[k],rest,reach)
			var before=bed[k]
			var crush=maxf(.0,before-goal)
			if crush<=.00001: continue
			bed[k]=goal
			load+=crush
			moment+=crush*x
			var tangent_push=(.36+.22*belt)*signf(x)*smoothstep(.31,1.32,absf(x))
			var drag=(shove*(.132+.061*arc)+skew*(.183*tangent_push))*impulse
			var state=strain[k]
			state.z=clampf(state.z+drag.x*crush,-.43,.43)
			state.w=clampf(state.w+drag.y*crush,-.49,.49)
			strain[k]=state
			bearing+=Vector2(i,j)*crush
	stamp=tick
	if load<.00001: return .0
	_limit()
	var sum=.0
	for k in COUNT:
		var m=strain[k]
		var deflection=clampf(1.-bed[k]/original[k],.0,.937)
		var fresh=maxf(.0,deflection-m.y)
		m.x=bed[k]
		m.y=deflection
		# Shear travels through the folds just outside either track too.
		if fresh>.0 and touched[k]!=tick:
			m.z+=shove.x*.097*fresh
			m.w+=shove.y*.097*fresh
		peak=maxf(peak,deflection)
		sum+=deflection
		strain[k]=m
	weight=sum/COUNT
	at=(bearing/load/Vector2(W-1,D-1)*2.-Vector2.ONE)*half
	var drag=clampf(travel*.211,.003,.086)*impulse
	shift=(shift+forward*minf(drag,load*.00354)).limit_length(.395)
	twist=clampf(twist+moment*.00094,-.204,.204)
	version+=1
	last_impulse=load/COUNT
	active=true
	dirty=true
	return last_impulse

# A low ridge at each edge lets the suspension climb out of an imprint
# without snapping up to an untouched roof across a single cell.
func height(p:Vector2)->float:
	var d=(p-center-shift).rotated(yaw+twist)
	var outside=d.abs()-half
	var fade=1.-smoothstep(-.091,.337,maxf(outside.x,outside.y))
	if fade<=0.: return .0
	var coord=(d/half*.5+Vector2(.5,.5))*Vector2(W-1,D-1)
	coord=coord.clamp(Vector2.ZERO,Vector2(W-1.001,D-1.001))
	var i=int(coord.x)+int(coord.y)*W
	var u=coord.x-int(coord.x)
	var v=coord.y-int(coord.y)
	var h=lerpf(lerpf(bed[i],bed[i+1],u),lerpf(bed[i+W],bed[i+W+1],u),v)
	return fade*minf(.637,h*.92)

func sample(p:Vector2)->Vector4:
	var coord=(p/half*.5+Vector2(.5,.5))*Vector2(W-1,D-1)
	coord=coord.clamp(Vector2.ZERO,Vector2(W-1.001,D-1.001))
	var i=int(coord.x)+int(coord.y)*W
	var u=coord.x-int(coord.x)
	var v=coord.y-int(coord.y)
	return strain[i].lerp(strain[i+1],u).lerp(strain[i+W].lerp(strain[i+W+1],u),v)

# [FICTIONAL] A small closed inner envelope for secondary rays. A
# single scaled intact roof floats above the troughs after the crossing.
static var envelope=PackedInt32Array()
func cover():
	var v=PackedVector3Array()
	v.resize(COUNT*2)
	var build=envelope.is_empty()
	for j in D:
		for i in W:
			var k=j*W+i
			var t=Vector2(float(i)/(W-1),float(j)/(D-1))*2.-Vector2.ONE
			var q=t*half*Vector2(.894,.892)
			var m=strain[k]
			var crown=(1.-.13*t.x*t.x)*(.794+.068*m.y)
			var top=q+Vector2(m.z,m.w)
			v[k]=Vector3(top.x,maxf(.079,m.x*crown),top.y)
			var base=q+Vector2(m.z,m.w)*.41
			v[COUNT+k]=Vector3(base.x,.041,base.y)
			if not build: continue
			var f=k+COUNT
			if j>0 and i>0:
				envelope.append_array(PackedInt32Array([k,k-W,k-1,k-1,k-W,k-1-W,
					f,f-1,f-W,f-1,f-1-W,f-W]))
			if (i==0 or i==W-1) and j>0:
				envelope.append_array(PackedInt32Array([k,f,k-W,k-W,f,f-W]))
			if (j==0 or j==D-1) and i>0:
				envelope.append_array(PackedInt32Array([k,k-1,f,f,k-1,f-1]))
	return [v,envelope]

func image()->Image:
	return Image.create_from_data(W,D,false,Image.FORMAT_RGBAF,strain.to_byte_array())
