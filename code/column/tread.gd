extends RefCounted
# [FICTIONAL] Flexible open tyre. Left and right shoulders are separate
# Verlet chains. The cross links keep the tread from shearing into a line.
# A single split can uncoil or turn underneath the rest of the band.
const N=16
const HZ=60
const STEP=1./HZ
const LAST=129
const RIDGE=.91
var bed
var tick=0
var radius:float
var width:float
var centres=PackedVector3Array()
var before=PackedVector3Array()
var ground=PackedFloat32Array()
var floor_y=PackedFloat32Array()
var links=PackedVector4Array()
var layers=PackedVector3Array()
var folds=PackedVector4Array()
var rested=false
var taps=0
var last_tap=-60
var sign_x=1.
var limit=.0

func _tie(a:int,b:int,k:float):
	links.append(Vector4(a,b,centres[a].distance_to(centres[b]),k))

func begin(terrain,frame:Transform3D,drift:float,variation:float):
	bed=terrain
	layers.resize(N+1)
	var hub=frame.origin
	radius=frame.basis.y.length()
	width=frame.basis.x.length()
	sign_x=signf(hub.x)
	limit=absf(hub.x)-width*.59
	for i in N+1:
		var f=float(i)/N
		var arc=f*TAU
		var ridge=Vector3(0.,cos(arc),sin(arc))*RIDGE
		for side in [-1.,1.]:
			var p=frame*(ridge+Vector3.RIGHT*(side*.461))
			var kick=1.68+.93*sin(arc*1.832+variation)+.52*side+.36*variation
			var up=1.886+.63*sin(arc*.79+side*.61)+.67*(1.-f)
			var slide=clampf(.29*drift,-2.21,2.21)+2.87*(f-.5)+1.38*cos(arc*1.26)
			var t=Vector3(sign_x*maxf(.54,kick),up,slide)
			centres.append(p)
			before.append(p-t*STEP)
			ground.append(bed.floor_at(p))
			floor_y.append(ground[-1])
		var j=i*2
		_tie(j,j+1,.97)
		if i:
			_tie(j-2,j,.97)
			_tie(j-1,j+1,.97)
			_tie(j-2,j+1,.686)
			_tie(j-1,j,.686)
		if i>=2:
			_tie(j-4,j,.41)
			_tie(j-3,j+1,.41)
		if i>=4:
			_tie(j-8,j,.047)
			_tie(j-7,j+1,.047)

func _centre(i:int) -> Vector3:
	return (centres[i*2]+centres[i*2+1])*.5

func frame_at(i:int) -> Transform3D:
	var along=(_centre(mini(i+1,N))-_centre(maxi(0,i-1))).normalized()
	var lateral=(centres[i*2+1]-centres[i*2]).normalized()
	var radial=along.cross(lateral).normalized()
	return Transform3D(Basis(lateral,radial,lateral.cross(radial)),_centre(i))

func _support():
	for j in N+1:
		var y=frame_at(j).basis.y.y
		var reach=(maxf(.346*y,-.087*y)+.009)*radius
		for i in range(2*j,2*j+2):
			var h=bed.floor_at(centres[i])
			ground[i]=h
			floor_y[i]=h+reach

# Keep a thickness even where the torn end doubles back on itself.
# Test short segments *across* the strap, inset from the tread surface.
# Store only nearby pairs. The diagonal springs handle direct neighbours.
func _folds():
	folds.clear()
	var reach=width+radius*.513
	for i in N+1:
		var frame=frame_at(i)
		var centre=frame.origin-frame.basis.y*(radius*.137)
		layers[i]=centre
		for j in range(0,i-3):
			if i-j>=N-2 and tick<9: continue
			if centre.distance_squared_to(layers[j])>reach*reach: continue
			var a=j*2
			var b=i*2
			var left=(centres[a+1]-centres[a])*.46
			var right=(centres[b+1]-centres[b])*.46
			var pair=Geometry3D.get_closest_points_between_segments(layers[j]-left,layers[j]+left,centre-right,centre+right)
			var dist=pair[0].distance_to(pair[1])
			var width_at=radius*.409
			if i-j>=N-2: width_at*=smoothstep(8.,24.,tick)
			if dist>=width_at or dist<.00001: continue
			folds.append(Vector4(a,b,(width_at-dist)*.5,.0))
			folds.append(Vector4((pair[1].x-pair[0].x)/dist,(pair[1].y-pair[0].y)/dist,(pair[1].z-pair[0].z)/dist,.0))

func _separate():
	for i in range(0,folds.size(),2):
		var edge=folds[i]
		var a=int(edge.x)
		var b=int(edge.y)
		var axis=folds[i+1]
		var lift=Vector3(axis.x,axis.y,axis.z)*(edge.z*.25)
		for side in 2:
			centres[a+side]-=lift
			centres[b+side]+=lift

func _step():
	tick+=1
	for i in centres.size():
		var p=centres[i]
		var v=p-before[i]
		before[i]=p
		var scrape=p.y<floor_y[i]+.013 and tick>1
		if scrape and v.y<-.014 and tick-last_tap>6:
			last_tap=tick
			taps+=1
		centres[i]=p+v*(.627 if scrape else .987)+Vector3.DOWN*(10.93*STEP*STEP)
	_support()
	_folds()
	for pass_id in 4:
		if not folds.is_empty(): _separate()
		for edge in links:
			var a=int(edge.x)
			var b=int(edge.y)
			var d=centres[a]-centres[b]
			var scale=.5*edge.w*(1.-edge.z/maxf(d.length(),.00001))
			centres[a]-=d*scale
			centres[b]+=d*scale
		for i in centres.size():
			var p=centres[i]
			p.y=maxf(floor_y[i],p.y)
			p.x=sign_x*maxf(limit,sign_x*p.x)
			centres[i]=p

func advance(time:float):
	var steps=LAST if time>=float(LAST)/HZ else clampi(floori(time*HZ+.0001),0,LAST)
	if rested or steps<=tick: return
	while tick<steps: _step()
	if tick>=LAST:
		rested=true
		_support()

func settle():
	if not rested: return
	for i in centres.size():
		var v=centres[i]
		var h=bed.floor_at(v)
		v.y+=h-ground[i]
		centres[i]=v
		ground[i]=h
