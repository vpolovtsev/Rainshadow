extends RefCounted
# [FICTIONAL] A detached canopy strip. Use the static cloth's own rest
# lengths and UV layout. Simulate 75 contact points in world space, then
# lift the original 29 by 9 grid onto the folds. The reverse side shares
# every position. No solver time passes while the field is held.
const NX=15
const NY=5
const W=29
const H=9
const HZ=60.
const DURATION=1.65
const DT=1./HZ
var node:MeshInstance3D
var mesh=ArrayMesh.new()
var field
var indices:PackedInt32Array
var lookup=PackedInt32Array()
var knots=PackedVector3Array()
var before=PackedVector3Array()
var edges=PackedVector4Array()
var support=PackedFloat32Array()
var patch=PackedVector3Array()
var verts=PackedVector3Array()
var local:Transform3D
var born=.0
var step=0
var done=false

func _add(a:int,b:int,strength:float):
	edges.append(Vector4(a,b,knots[a].distance_to(knots[b]),strength))

func begin(owner,body,near:Vector2,r:float):
	node=body
	field=owner._terrain
	born=owner.clock
	local=node.transform.affine_inverse()
	var source=node.mesh.get_meta(&"fabric")
	var tex:PackedVector2Array=source[Mesh.ARRAY_TEX_UV]
	# The rest mesh is shared by every canopy of this cut. Only deform
	# the detached instance, including when seeking to the end in one step.
	verts=source[Mesh.ARRAY_VERTEX].duplicate()
	indices=source[Mesh.ARRAY_INDEX]
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,source,[],{},Mesh.ARRAY_FLAG_USE_DYNAMIC_UPDATE)
	node.mesh=mesh
	mesh.custom_aabb=mesh.get_aabb().grow(5.5)
	knots.resize(NX*NY)
	support.resize(NX*NY)
	lookup.resize(tex.size())
	patch.resize(W*H)
	for i in tex.size():
		var x=roundi(tex[i].x*(W-1))
		var y=roundi(tex[i].y*(H-1))
		lookup[i]=y*W+x
		patch[lookup[i]]=verts[i]
		if (x%2==0 and y%2==0): knots[(y/2)*NX+x/2]=node.transform*verts[i]
	before=knots.duplicate()
	for j in NY:
		for i in NX:
			var k=j*NX+i
			var pos=knots[k]
			var d=Vector2(pos.x,pos.z)-near
			var kick=clampf(r*.943-d.length()*.849,.359,3.737)
			var lift=1.064+.594*sin(pos.x*3.+pos.z*5.681)+.324*cos(i*1.353+j*.456)
			var dir=d.normalized()
			var start=Vector3(dir.x*1.322,lift,dir.y*1.322)*kick
			before[k]-=start*DT
			if i: _add(k,k-1,.921)
			if j: _add(k,k-NX,.969)
			if i and j:
				_add(k,k-NX-1,.623)
				_add(k-1,k-NX,.623)
			if i>=2: _add(k,k-2,.138)
			if j>=2: _add(k,k-NX*2,.068)
	# Preserve the finer creases between simulation knots at release.
	for i in patch.size(): patch[i]-=local*_interpolate(i)

func _interpolate(i:int) -> Vector3:
	var x=i%W
	var y=i/W
	var a=(y/2)*NX+x/2
	var b=a+x%2
	var c=(y%2)*NX
	return (knots[a]+knots[b]+knots[a+c]+knots[b+c])*.25

func _tick(tick:int):
	var phase=tick*DT
	for i in knots.size():
		var p=knots[i]
		var v=(p-before[i])*(.986 if p.y>support[i]+.045 or tick==1 else .518)
		before[i]=p
		var wind=sin(p.z*2.983+p.x*1.264+phase*8.)*.73
		var flutter=Vector3(.937+.48*wind,1.584*wind,.629*cos(p.x*2.11+phase*4.3))
		p+=v+(Vector3.DOWN*9.41+flutter)*DT*DT
		knots[i]=p
		support[i]=field.height(Vector2(p.x,p.z))+.029
	for n in 3:
		for edge in edges:
			var a=int(edge.x)
			var b=int(edge.y)
			var d=knots[a]-knots[b]
			var correction=d*(.5*edge.w*(1.-edge.z/maxf(d.length(),.0001)))
			knots[a]-=correction
			knots[b]+=correction
		for i in knots.size():
			var p=knots[i]
			p.y=maxf(p.y,support[i])
			knots[i]=p

func _publish(settled:bool):
	var points=PackedVector3Array()
	points.resize(patch.size())
	for i in points.size(): points[i]=local*_interpolate(i)+patch[i]
	for i in verts.size(): verts[i]=points[lookup[i]]
	mesh.surface_update_vertex_region(0,0,verts.to_byte_array())
	if settled:
		mesh.set_meta(&"street_surface",[verts,indices])
		done=true

func pose(clock:float):
	var goal=ceili(DURATION*HZ) if clock==INF else clampi(floori((clock-born)*HZ+.00001),0,ceili(DURATION*HZ))
	if step>=goal: return
	while step<goal:
		step+=1
		_tick(step)
	_publish(step==ceili(DURATION*HZ))

func drape():
	if not done: return
	for i in knots.size():
		var p=knots[i]
		var h=field.height(Vector2(p.x,p.z))+.029
		p.y=maxf(p.y+h-support[i],h)
		knots[i]=p
		support[i]=h
	_publish(true)
	node.get_parent().boundary_changed.emit(mesh,null)
