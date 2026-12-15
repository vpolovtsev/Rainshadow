extends RefCounted
# [FICTIONAL] A rubber ring in the wreck's local horizontal frame. Its
# axis is local X, free to lean and precess. Momentum is integrated on
# fixed steps so a camera hold and a late reveal have identical endpoints.
const HZ=120
const STEP=1./HZ
const LAST=504
const N=24
var bed
var radius:float
var half:float
var inv_axial:float
var inv_cross:float
var centre:Vector3
var basis:Basis
var velocity:Vector3
var momentum:Vector3
var tick=0
var side=1.
var clearance=.0
var level=.0
var rested=false
var last_tap=-120
var taps=0
var quiet=0
var stations=PackedVector3Array()
var offsets=PackedVector3Array()
var depths=PackedFloat32Array()

func begin(terrain,frame:Transform3D,drift:float,variation:float):
	bed=terrain
	centre=frame.origin
	basis=frame.basis.orthonormalized()
	side=signf(centre.x)
	clearance=absf(centre.x)
	radius=frame.basis.y.length()*.99
	half=frame.basis.x.length()*.457
	inv_axial=1./(.794*radius*radius)
	inv_cross=1./(.416*radius*radius+.344*half*half)
	var advance=clampf(drift*.361,-3.24,3.24)+1.55+variation*.763
	velocity=Vector3((2.67+.534*variation)*side,2.11+.62*variation,advance)
	momentum=Vector3(advance*1.123/(inv_axial*radius),(.29+variation*.45)/inv_cross,-side*(.91+.52*variation)/inv_cross)
	stations.clear()
	for j in N:
		var a=TAU*j/N
		var p=Vector3(0.,cos(a),sin(a))*radius
		stations.append(p-Vector3.RIGHT*half)
		stations.append(p+Vector3.RIGHT*half)
	offsets.resize(N*2)
	depths.resize(N*2)

func _inverse(v:Vector3) -> Vector3:
	return v*inv_cross+basis.x*((inv_axial-inv_cross)*v.dot(basis.x))

func _resolve(arm:Vector3,normal:Vector3,restitution:float):
	var speed=velocity+_inverse(momentum).cross(arm)
	var rate=speed.dot(normal)
	if rate>=0.: return
	var torque=arm.cross(normal)
	var response=-(1.+restitution)*rate/(1.+torque.dot(_inverse(torque)))
	velocity+=normal*response
	momentum+=torque*response
	var slide=velocity+_inverse(momentum).cross(arm)
	var drift=slide-normal*slide.dot(normal)
	var spin=arm.cross(drift.normalized())
	var grip=1./(1.+spin.dot(_inverse(spin)))
	var drag=(-drift*grip).limit_length(.766*response)
	velocity+=drag
	momentum+=arm.cross(drag)
	if rate<-.87 and tick-last_tap>9:
		last_tap=tick
		taps+=1

func _contacts() -> float:
	# Visit both shoulders. Near the side-on rest pose several samples
	# can be down at once, especially across a curved crater rim.
	var peak=-INF
	for i in stations.size():
		var arm=basis*stations[i]
		offsets[i]=arm
		var pos=centre+arm
		var gap=bed.floor_at(pos)-pos.y
		depths[i]=gap
		peak=maxf(peak,gap)
	return peak

func _step():
	tick+=1
	velocity.y-=11.56*STEP
	velocity*=.997
	momentum*=.998
	centre+=velocity*STEP
	var omega=_inverse(momentum)
	if omega.length_squared()>.000001:
		basis=(Basis(omega.normalized(),omega.length()*STEP)*basis).orthonormalized()
	if centre.x*side<clearance:
		centre.x=side*clearance
		velocity.x=side*absf(velocity.x)*.26
	var gap=_contacts()
	if gap<-.0006: return
	var count=0
	for j in stations.size():
		var i=j if (tick&1)==1 else stations.size()-1-j
		if depths[i]<gap-.0067: continue
		var arm=offsets[i]
		var p=centre+arm
		var u=bed.normal_at(p)
		var speed=velocity+_inverse(momentum).cross(arm)
		_resolve(arm,u,.236 if speed.dot(u)<-1.18 else .0)
		count+=1
		if count==4: break
	centre.y+=maxf(.0,gap)*.972
	var settle_in=smoothstep(1.62,3.98,tick*STEP)
	momentum*=(.97 if count>1 else .987)*(1.-.204*settle_in)
	velocity*=(.972 if count>1 else .992)*(1.-.221*settle_in)
	var calm=velocity.length_squared()<.027 and _inverse(momentum).length_squared()<.148
	var lean=absf(basis.x.dot(bed.normal_at(centre))) if calm else .5
	quiet=quiet+1 if calm and (lean<.204 or lean>.962) else 0

func advance(time:float):
	var steps=LAST if time>=float(LAST)/HZ else clampi(floori(time*HZ+.0001),0,LAST)
	if rested or steps<=tick: return
	while tick<steps:
		_step()
		if quiet>=11 or tick==LAST:
			rested=true
			settle()
			return

func settle():
	if not rested: return
	centre.y+=_contacts()-.006
	level=centre.y
