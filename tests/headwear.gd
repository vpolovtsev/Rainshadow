extends SceneTree
# [FICTIONAL] Fit of the field headsets and the short flex at the foam tip.
const People=preload("res://code/people.gd")
const Book=preload("res://code/book.gd")
var failures=0

func _initialize(): call_deferred("exercise")
func height(p): return p.x*.016+.046*sin(2.*p.y)
func expect(ok,label):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",label)

func _cut(actor,house):
	var ar=actor.body.mesh.surface_get_arrays(0)
	var pos:PackedVector3Array=ar[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array=ar[Mesh.ARRAY_NORMAL]
	var uv:PackedVector2Array=ar[Mesh.ARRAY_TEX_UV]
	var uv2:PackedVector2Array=ar[Mesh.ARRAY_TEX_UV2]
	var weights:PackedFloat32Array=ar[Mesh.ARRAY_WEIGHTS]
	var indices:PackedInt32Array=ar[Mesh.ARRAY_BONES]
	var data:PackedFloat32Array=ar[Mesh.ARRAY_CUSTOM0]
	var tris:PackedInt32Array=ar[Mesh.ARRAY_INDEX]
	var slots=indices.size()/pos.size()
	var joints=[]
	for j in actor.body.skin.get_bind_count():
		var id=actor.body.skin.get_bind_bone(j)
		if id<0: id=actor.rig.find_bone(actor.body.skin.get_bind_name(j))
		joints.append(id)
	var linked=true
	var ok=true
	var bounds={}
	var kinds={}
	var top=0.
	var exit=0.
	var count=0
	var both=Vector2i.ZERO
	for i in pos.size():
		var k=roundi(data[4*i+3])
		if k<16: continue
		var p=pos[i]
		linked=linked and is_equal_approx(weights[slots*i],1.) and joints[indices[slots*i]]==actor.bones[4]
		var bind=Vector3(data[4*i],data[4*i+1],data[4*i+2])
		ok=ok and p.distance_to(bind)<.00021 and p.is_finite() and normals[i].is_normalized()
		ok=ok and uv[i].is_finite() and uv2[i].x<.04 and k<=29
		if not bounds.has(k): bounds[k]=AABB(p,Vector3.ZERO)
		bounds[k]=bounds[k].expand(p)
		if k==16:
			top=maxf(top,p.y)
			ok=ok and uv[i].x<.5 and uv[i].y<.5 and uv[i].x>.0 and uv[i].y>.0
		if k==21: both[int(p.x>.0)]+=1
		if k==26: exit=maxf(exit,actor.PICKUP.distance_to(p))
	var complete=true
	var least=INF
	for i in range(0,tris.size(),3):
		var a=tris[i]
		var b=tris[i+1]
		var c=tris[i+2]
		var k=roundi(data[a*4+3])
		if k<16: continue
		count+=1
		complete=complete and k==roundi(data[b*4+3]) and k==roundi(data[c*4+3])
		kinds[k]=kinds.get(k,0)+1
		least=minf(least,(pos[b]-pos[a]).cross(pos[c]-pos[a]).length()*1.e6)
	expect(linked,"Head attachment carries all fittings on %d"%house)
	expect(ok,"Bind chart and UVs %d"%house)
	expect(complete and kinds.size()==14 and count>24000 and least>.001,
		"%d material groups across %d triangles, minimum double area %.5f"%[kinds.size(),count,least])
	expect(top>1.841 and top<1.87 and both.x>=248 and both.y>=248 and bounds[21].size.y>.081,
		"%d shell top %.4f m and two full ear seals %s"%[house,top,both])
	expect(bounds[26].size.x>.016 and bounds[26].size.y>.014 and exit<.024 and bounds[27].size.x>.071,
		"%d flexible stem ends inside the foam, radius %.4f m"%[house,exit])

func _turn(actor,hz):
	var point=Vector2.ZERO
	var dt=1./hz
	var peak=.0
	var work=.0
	var held=true
	var samples=0
	for i in int(hz*4):
		var t=i*dt
		var speed=3.21 if t<2.2 else .0
		var yaw=smoothstep(.71,1.83,t)*1.07
		point+=Vector2.UP.rotated(-yaw)*speed*dt
		actor.advance(point,yaw,speed,self,dt,t+5.82,6.)
		peak=maxf(peak,actor.flex.length())
		if t>.63 and t<2.5:
			work+=actor.flex.length()
			samples+=1
		if i%9==0:
			var origin=[actor.eye_line(),actor.flex,actor.flex_rate]
			actor.advance(point,yaw,speed,self,.0,t+5.82,6.)
			held=held and origin==[actor.eye_line(),actor.flex,actor.flex_rate] and actor.body.get_instance_shader_parameter(&"boom_follow")==actor.flex
	work/=samples
	expect(held and peak<=.003901 and work>.000026,
		"At %d Hz the tip holds on pause, peak %.4f mm and mean %.4f mm"%[hz,peak*1000.,work*1000.])
	actor.waiting=true
	actor.advance(point+Vector2(420.,85.),1.3,.0,self,dt,10.,4.)
	expect(actor.flex==Vector2.ZERO and actor.flex_rate==Vector2.ZERO,"A new placement discards the previous movement")

func _hairline(people):
	var field=people.cloth(0,0).get_shader_parameter(&"hairline")
	expect(field.get_size()==Vector2(2048,3584),"Wraparound hair chart resolution")
	var data=FileAccess.get_file_as_bytes(People.DIRECTORY+"nape.bin")
	expect(data.size()==2048*3584,"Four complete fields")
	if data.size()!=2048*3584: return
	var grooms={}
	for k in 4:
		var begin=2048*896*k
		grooms[hash(data.slice(begin,begin+2048*896))]=true
		var upper=0
		var lower=0
		for x in range(939,1125):
			upper+=data[begin+2048*224+x]
			lower+=data[begin+2048*856+x]
		expect(upper>16800 and lower<1350,"Taper reaches bare neck on cut %d"%k)
	expect(grooms.size()==4,"Four distinct tapers")
	var mixed=true
	for id in 20:
		var styles={}
		for i in 5:
			var dye=people.identity(id,i)
			var fabric=people.cloth(id%4,dye)
			styles[fabric.get_shader_parameter(&"taper")]=true
			mixed=mixed and field==fabric.get_shader_parameter(&"hairline")
		mixed=mixed and styles.size()==4
	expect(mixed,"Each group of five shares one chart and shows four hairlines")

func exercise():
	Book.configure()
	var people=People.new()
	_hairline(people)
	for h in 4:
		var unit={id=289+h*71,design=0,kind=0,spec=Book.unit(0,h),count=5,yaw=0.,faction=h}
		var section=people.spawn(unit)
		root.add_child(section)
		_cut(section.members[0],h)
		for j in 3: _turn(section.members[j],[30,60,120][j])
		section.free()
	print("END failures=",failures)
	quit(int(failures!=0))
