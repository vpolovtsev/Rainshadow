extends RefCounted
# [FICTIONAL] Register an individual shoe with the scrolling renderer.
# Keep the full-float profile on the CPU. A click or a severed section
# reads two adjacent texels without touching the device or the render loop.
const TEXELS=1024
var profile:Image
var span=Vector3.ONE
var phase=Vector2.ZERO
var count=0
var half=.0
var shoe:Mesh
var sections:Array[Transform3D]=[]

# Keep an index on each affected instance. The hub and shoe material
# each have six object-space scars. Unmarked instances use alpha 1,
# a hidden belt link uses 0. Restore an old mark before reusing a slot.
var target=Vector2i.ZERO
var chips={}
var offsets={}

func data(i:int):
	return Color(float(i%count)/count,1. if i>=count else .0,fposmod(i*.297,1.),offsets.get(i,1.))

func _stamp(unit,kind:int,i:int,value:float):
	var payload:Color
	if kind==2:
		offsets[i]=value
		unit.belts.multimesh.set_instance_custom_data(i,data(i))
	else:
		var lane=unit.stations[i]
		payload=Color(.0,1. if unit.hubs[i].x>.0 else .0,unit.wheel_tint(i),value)
		lane[0].set_instance_custom_data(lane[1],payload)

func mark(unit,selected:Vector2i,p:Vector3,weight:int):
	target=selected
	var kind=selected.x
	var idx=selected.y
	var batch=unit.belts
	if kind==1:
		batch=unit.wheels
		for end in unit.terminals:
			if end.multimesh==unit.stations[idx][0]: batch=end
	var table=chips.get(batch,[])
	if idx not in table:
		if table.size()<6: table.append(idx)
		else:
			var where=posmod(unit.unit_id+idx,6)
			_stamp(unit,kind,table[where],1.)
			table[where]=idx
	chips[batch]=table
	var slot=table.find(idx)
	var size=(.082 if kind==2 else .179)*(1. if weight==0 else 1.73)
	batch.set_instance_shader_parameter("chip%d"%slot,Vector4(p.x,p.y,p.z,size))
	_stamp(unit,kind,idx,(slot+1)*.1)

func bind(description):
	profile=description.loop_image
	count=description.count
	span=Vector3(description.spec[1],1.,description.perimeter/count)
	half=description.spec[0]
	shoe=description.shoe

func sample(unit,side:int,index:float) -> Transform3D:
	var u=fposmod(index/count+phase[side],1.)*TEXELS-.5
	var k=floori(u)
	var a=profile.get_pixel(posmod(k,TEXELS),0)
	var b=profile.get_pixel((k+1)%TEXELS,0)
	var c=a.lerp(b,u-k)
	var t=Vector3(.0,c.a,c.b).normalized()
	var y=c.g+unit._height_at(c.r,side==0)*(1.-smoothstep(.42,1.05,c.g))
	var p=Vector3(-half if side==0 else half,y,c.r)
	return Transform3D(Basis(Vector3.RIGHT,t.cross(Vector3.RIGHT),t),p)

func _tree(mesh:ArrayMesh):
	if not mesh.has_meta(&"shoe_query"):
		mesh.set_meta(&"shoe_query",mesh.generate_triangle_mesh())
	return mesh.get_meta(&"shoe_query")

# The catalogue can follow a specific wheel on a moving tank. Pick
# an outward face of that casting even when the drive has open spokes.
func preview(unit,index:int,level:int):
	var mesh=unit.stations[index][0].mesh
	var box=mesh.get_aabb()
	var point=Vector3(box.end.x,.0,.0)
	for radius in [.177,.079,.0,.543,.719]:
		var a=Vector3(box.end.x+.08,radius*.8,radius*.6)
		var hit=_tree(mesh).intersect_segment(a,Vector3(box.position.x-.08,a.y,a.z))
		if not hit.is_empty():
			point=hit.position
			break
	mark(unit,Vector2i(1,index),point,0 if level<2 else 1)
	return unit.body.to_local(unit.carriage.to_global(unit._hub_transform(unit.hubs[index])*point))

func _strike(out:Dictionary,unit,kind:int,index:int,at:Vector3):
	out.nearest=out.eye.distance_squared_to(at)
	out.contact=at
	out.skin=unit.body.to_local(at)
	out.pos=Vector2(at.x,at.z)
	out.id=unit.unit_id
	out.lot=0
	out.group=0
	out.wheel_root=unit.unit_id
	out.running=Vector2i(kind,index)

# The contact query is restricted to the selected piece in the test field.
# First reject the entire moving hull, then each wheel or link by its
# current bounding volume. A gap between two links stays open.
func pick(out:Dictionary,unit) -> bool:
	var origin=unit.global_position-out.eye
	var along=origin.dot(out.dir)
	if along< -5. or along>sqrt(out.nearest)+5. or (origin-out.dir*along).length_squared()>25.: return false
	var frame=unit.carriage.global_transform
	var inverse=frame.affine_inverse()
	var eye=inverse*out.eye
	var ray=inverse.basis*out.dir
	var found=false
	for i in unit.hubs.size():
		var wheel=unit._hub_transform(unit.hubs[i])
		var d=wheel.origin-eye
		if (d-ray*d.dot(ray)).length_squared()>.51: continue
		var inv=wheel.affine_inverse()
		var p=inv*eye
		var mesh=unit.stations[i][0].mesh
		var hit=_tree(mesh).intersect_segment(p,p+inv.basis*ray*sqrt(out.nearest))
		if hit.is_empty(): continue
		var contact=frame*(wheel*hit.position)
		if out.eye.distance_squared_to(contact)>=out.nearest: continue
		_strike(out,unit,1,i,contact)
		out.iron=hit.position
		found=true
	for side in 2:
		var box=AABB(Vector3((half if side else -half)-span.x*.59,-.67,-3.92),
			Vector3(span.x*1.18,2.65,7.84))
		if box.intersects_ray(eye,ray)==null: continue
		for i in count:
			var pose=sample(unit,side,i)
			var d=pose.origin-eye
			if (d-ray*d.dot(ray)).length_squared()>.241: continue
			var inv=pose.affine_inverse()
			var p=(inv*eye)/span
			var chord=inv.basis*ray/span
			if shoe.get_aabb().intersects_ray(p,chord)==null: continue
			var hit=_tree(shoe).intersect_segment(p,p+chord*sqrt(out.nearest))
			if hit.is_empty(): continue
			var contact=frame*(pose*(hit.position*span))
			if out.eye.distance_squared_to(contact)>=out.nearest: continue
			_strike(out,unit,2,side*count+i,contact)
			out.iron=hit.position*span
			found=true
	return found

func section(unit,side:int,direction:int,slack:float):
	# Traverse from road to return around the chosen end of the running
	# gear. Keep the first pin beneath the last supporting road wheel.
	var rear=direction>0
	var station=unit.back_station if rear else unit.front_station
	var first=0
	var nearest=INF
	for i in count:
		var point=sample(unit,side,i).origin
		var d=absf(point.z-station)+absf(point.y-unit._height_at(point.z,side==0))
		if d<nearest:
			nearest=d
			first=i
	var slots=PackedInt32Array()
	var pins=PackedVector3Array()
	var start=first-direction
	var raised=false
	for j in count/2:
		var index=posmod(start+j*direction,count)
		var p=sample(unit,side,index-.5*direction)
		pins.append(p.origin)
		var tangent=p.basis.z
		if tangent.z<-.79: raised=true
		if raised and direction*(p.origin.z-station)<slack and slots.size()>=10: break
		slots.append(index+count*side)
	return [slots,pins]

# [FICTIONAL] Reflections need the curved silhouette of the running
# gear. Approximate long spans with a single chord and subdivide where
# the contour turns or leaves the ground. The cache is carriage-local.
func _arc(unit,side:int,begin:float,stop:float,a:Vector3,b:Vector3):
	var mid=(begin+stop)*.5
	if absf(stop-begin)>1.06:
		var p=sample(unit,side,mid).origin
		if p.distance_squared_to((a+b)*.5)>.000576 or absf(stop-begin)>8.:
			_arc(unit,side,begin,mid,a,p)
			_arc(unit,side,mid,stop,p,b)
			return
	var travel=b-a
	var up=travel.cross(Vector3.RIGHT).normalized()
	sections.append(Transform3D(Basis(Vector3.RIGHT*span.x,up*.086,travel*1.012),(a+b)*.5))

func chords(unit):
	if sections.is_empty():
		for side in 2:
			# A full revolution has the same envelope at every phase.
			var start=-phase[side]*count
			var run=count
			var broken=unit.broken
			if broken and broken.visible and broken.side==side:
				start=broken.slot[0]%count-.5*broken.direction
				run=-broken.direction*(count-broken.slot.size())
			_arc(unit,side,start,start+run,sample(unit,side,start).origin,sample(unit,side,start+run).origin)
	return sections
