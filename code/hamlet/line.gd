extends RefCounted
# [FICTIONAL] Hanging lines. The art clock owns both the fall and a fixed
# time step for slack. Static spans cost a single MultiMesh draw each.
const DT=1./72.
const GRID=.236
const MARGIN=2.6

class Run:
	var start:Vector3
	var axis:Vector3
	var width:float
	var section:float
	var radius:float
	var points=PackedVector2Array()
	var last=PackedVector2Array()
	var grade=PackedFloat32Array()

	func setup(a:Vector3,b:Vector3,n:int,wire:int):
		start=a
		axis=b-a
		axis.y=.0
		width=axis.length()
		axis/=width
		radius=[.0165,.0165,.026][wire]
		var sag=clampf(width*[.028,.034,.043][wire],.32,1.64)
		section=0.
		for i in n+1:
			var t=float(i)/n
			var sample=Vector2(t*width,lerpf(a.y,b.y,t)-4.*sag*t*(1.-t))
			if i: section+=sample.distance_to(points[i-1])
			points.append(sample)
		section/=n
		last=points.duplicate()

	func location(v:Vector2) -> Vector3:
		return Vector3(start.x+axis.x*v.x,v.y,start.z+axis.z*v.x)

	func surface(terrain,grid:float,margin:float):
		# All movement stays in the vertical plane of the original span.
		# Uniform samples cost no terrain calls inside the constraint loop.
		grade.resize(ceili((width+margin*2.)/grid)+1)
		for i in grade.size():
			var point=start+axis*(i*grid-margin)
			grade[i]=terrain.height(Vector2(point.x,point.z))+radius+.009

	func ground(x:float,grid:float,margin:float) -> float:
		var cell=clampf((x+margin)/grid,.0,grade.size()-1)
		var idx=mini(int(cell),grade.size()-2)
		return lerpf(grade[idx],grade[idx+1],cell-idx)

	func settle(open:int,grid:float,margin:float):
		# A delayed landscape update can arrive with many broken lines.
		# Trace a resting chain once, without simulating hundreds of hidden
		# animation ticks in the frame where the road becomes visible.
		var n=points.size()-1
		var step=1 if open!=1 else -1
		var first=0 if step>0 else n
		if open==3:
			var x=clampf(.5*(width-n*section),-margin,.0)
			points[0]=Vector2(x,ground(x,grid,margin))
		for j in n:
			var i=first+j*step
			var p=points[i]
			var full=section*step
			var q=p+Vector2(full,.0)
			var height=p.y-ground(p.x,grid,margin)
			if height>.002:
				# The hanging end curves outward near its foot.
				var drift=.096+.62*exp(-.588*height)
				q=p+Vector2(full*drift,-sqrt(1.-drift*drift)*section)
			if height<=.002 or q.y<ground(q.x,grid,margin):
				# Locate a point on the sampled surface one link away.
				var lo=.0
				var hi=1.
				for k in 10:
					var mid=.5*(lo+hi)
					q.x=p.x+full*mid
					q.y=ground(q.x,grid,margin)
					if q.distance_squared_to(p)>section*section: hi=mid
					else: lo=mid
			points[i+step]=q
		last=points.duplicate()

	func step(dt:float,open:int,grid:float,margin:float):
		var n=points.size()-1
		var left=0 if open&1 else 1
		var right=n if open&2 else n-1
		for i in range(left,right+1):
			var p=points[i]
			points[i]=p+(p-last[i])*.988+Vector2(0.,-14.62*dt*dt)
			last[i]=p
		# Sweep each way in turn. Off the ground only the surviving end is fixed.
		for k in 6:
			for j in n:
				var a=j if k%2==0 else n-1-j
				var b=a+1
				var d=points[b]-points[a]
				var shift=d*(1.-section/maxf(.0001,d.length()))
				if a<left: points[b]-=shift
				elif b>right: points[a]+=shift
				else:
					points[a]+=.5*shift
					points[b]-=.5*shift
			for i in range(left,right+1):
				var p=points[i]
				p.x=clampf(p.x,-margin,width+margin)
				var cell=(p.x+margin)/grid
				var idx=mini(int(cell),grade.size()-2)
				var level=lerpf(grade[idx],grade[idx+1],cell-idx)
				if p.y<level:
					# Keep the arc on the new grade after a second edit.
					if k==5:
						var v=p-last[i]
						last[i]=Vector2(p.x-.61*v.x,level+minf(.0,v.y)*.092)
					p.y=level
				points[i]=p

var draw:MultiMeshInstance3D
var strokes:Array[Run]=[]
var ends=PackedInt32Array()
var open=0
var count:int
var _elapsed=0.
var _epoch=INF
var _length=0.
var _ends_y=Vector2.ZERO

static func strand() -> CylinderMesh:
	var mesh=CylinderMesh.new()
	mesh.bottom_radius=1.
	mesh.top_radius=1.
	mesh.height=1.
	mesh.radial_segments=7
	mesh.rings=0
	mesh.cap_top=false
	mesh.cap_bottom=false
	var coat=StandardMaterial3D.new()
	coat.albedo_color=Color("373838")
	coat.roughness=.61
	coat.metallic=.195
	mesh.material=coat
	return mesh

func link(parent:Node3D,shape:Mesh,a:PackedVector3Array,b:PackedVector3Array,left:int,right:int):
	ends=PackedInt32Array([left,right])
	var length=a[0].distance_to(b[0])
	count=clampi(ceili(length/.82),18,48)
	for i in 3:
		var run=Run.new()
		run.setup(a[i],b[i],count,i)
		strokes.append(run)
	draw=MultiMeshInstance3D.new()
	draw.multimesh=MultiMesh.new()
	draw.multimesh.transform_format=MultiMesh.TRANSFORM_3D
	draw.multimesh.mesh=shape
	draw.multimesh.instance_count=3*count
	draw.visibility_range_end=338.
	draw.visibility_range_end_margin=18.
	draw.position=(a[0]+b[0])*.5
	parent.add_child(draw)
	_publish()

func fit(left:float,right:float):
	# Pass the two actual foot heights to each preview arc. A shear of
	# the group misses the low line, whose mount sits behind the others.
	var next=Vector2(left,right)
	if next.is_equal_approx(_ends_y): return
	_ends_y=next
	_publish()

func sample(run:Run,index:int) -> Vector3:
	var result=run.location(run.points[index])
	result.y+=lerpf(_ends_y.x,_ends_y.y,float(index)/count)
	return result

func _publish():
	var j=0
	for run in strokes:
		var z=run.axis.cross(Vector3.UP)*run.radius
		var start=sample(run,0)
		for i in range(1,count+1):
			var end=sample(run,i)
			var dir=end-start
			if dir.length_squared()<1.e-9: dir=Vector3.UP*.0001
			var x=dir.cross(z).normalized()*run.radius
			var axes=Basis(x,dir.normalized()*(dir.length()+run.radius*.32),z)
			draw.multimesh.set_instance_transform(j,Transform3D(axes,(start+end)*.5-draw.position))
			start=end
			j+=1

func near(p:Vector2,radius:float) -> bool:
	var a=strokes[0].start
	var b=a+strokes[0].axis*strokes[0].width
	var nearest=Geometry2D.get_closest_point_to_segment(p,Vector2(a.x,a.z),Vector2(b.x,b.z))
	return p.distance_squared_to(nearest)<(radius+MARGIN+2.)**2

func disturb(frame:float,removed:int,terrain):
	for run in strokes: run.surface(terrain,GRID,MARGIN)
	_length=3.58 if removed else 1.92
	open|=removed
	_epoch=frame
	_elapsed=0.

func settle():
	for run in strokes: run.settle(open,GRID,MARGIN)
	_elapsed=_length
	_publish()

func advance(frame:float) -> bool:
	var goal=minf(_length,frame-_epoch)
	if goal<=_elapsed: return _elapsed<_length
	var changed=false
	while _elapsed+DT<=goal+1.e-6:
		for run in strokes: run.step(DT,open,GRID,MARGIN)
		_elapsed+=DT
		changed=true
	if changed: _publish()
	return _elapsed+DT<=_length
