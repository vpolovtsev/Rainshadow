extends RefCounted
# [FICTIONAL] Group only observed charges. Neither the local cache nor
# its illumination can reveal an unseen field screen to the renderer.
const Field=preload("res://code/atmos/screen_volume.gd")
const Veil=preload("res://code/atmos/screen_volume.gdshader")
const Shade=preload("res://code/atmos/screen_depth.gdshader")
const Project=preload("res://code/atmos/field_view.gd")

var device
var sun:DirectionalLight3D
var pending={}
var groups=[]
var slots=[]
var volume:ShaderMaterial
var shadow:ShaderMaterial
var view=Project.new()
var records=PackedFloat32Array()
var enabled=true
var impulses=[]
var retained={}
var curls:Texture3D


func begin(quality:int,noise):
	pending.clear()
	curls=noise
	if enabled and quality>0 and device: device.prepare(noise)


func collect(prop,center:Vector3,bank:Vector4,feed:Vector4,grade:Vector3):
	if not enabled or not device or not device.ready: return
	var id=prop.item.key/4
	var width=bank.z
	# Include the slope of this parcel's ground in its vertical limits.
	var tilt=1.95*Vector2(grade.x,grade.y).length()
	var rise=Vector3(1.954,1.974+tilt,1.954)
	var bottom=Vector3(1.954,.394+tilt,1.954)
	var area=AABB(center-bottom*width,(rise+bottom)*width)
	var row={prop=prop,center=center,bank=bank,feed=feed,grade=grade}
	if not pending.has(id):
		pending[id]={key=id,items=[row],bounds=area}
	else:
		var parent=pending[id]
		parent.bounds=parent.bounds.merge(area)
		parent.items.append(row)


# [FICTIONAL] Only move air which was already visible at the hit.
# Keep the charge positions and the field's visibility rules intact.
func disturb(playing:Dictionary,at:Vector3,radius:float,gain:float,axis:Vector3,now:float):
	var touched={}
	var origin=Vector2(at.x,at.z)
	for prop in playing.values():
		var item=prop.item
		if item.age<.135 or not item.seen: continue
		if item.center.distance_to(origin)>radius+item.radius*1.28: continue
		touched[item.key/4]=true
	if not touched: return
	if impulses.size()>=16: impulses.pop_front()
	impulses.append({at=at,radius=radius,gain=gain,axis=axis,born=now,touched=touched})


func clear():
	retained.clear()
	impulses.clear()
	pending.clear()
	_reset()


func _reset():
	groups.clear()
	for slot in slots:
		slot.cloud.hide()
		slot.shade.hide()
	records.clear()


static func _rank(a,b):
	return a.score>b.score if a.score!=b.score else a.key<b.key


func _select(camera):
	view.update(camera)
	for group in pending.values():
		var bounds=group.bounds
		var center=bounds.get_center()
		var p=view.local(center)
		var r=bounds.size.length()*.5
		if p.z>r or view.edge(p)< -r: continue
		group.weight=r/(1.+p.length())
		# Resist a change of detail if two projected sizes almost tie.
		group.score=group.weight*retained.get(group.key,1.)
		groups.append(group)
	groups.sort_custom(_rank)
	if groups.size()>Field.CAP: groups.resize(Field.CAP)
	retained.clear()
	for i in groups.size(): retained[groups[i].key]=1.087 if i<Field.LARGE else 1.041


# The buffer is in group space for precision. Storage layout stays
# std430-compatible with the offsets in screen_kernel.gd.
func _write(at:int,v:Vector3,w:float):
	records[at]=v.x
	records[at+1]=v.y
	records[at+2]=v.z
	records[at+3]=w


func _pack(index:int,group,weather):
	var bounds=group.bounds
	var center=bounds.get_center()
	var base=index*Field.STRIDE
	_write(base,center,group.items.size())
	_write(base+4,bounds.size,.0)
	for j in group.items.size():
		var item=group.items[j]
		var at=base+8+16*j
		var b=item.bank
		var f=item.feed
		var g=item.grade
		_write(at,item.center-center,b.z)
		_write(at+4,Vector3(b.x,b.y,b.w),g.z)
		_write(at+8,Vector3(g.x,g.y,f.x/b.z),f.y/b.z)
		records[at+12]=f.z
	var strongest=.0
	var v=Vector3.ZERO
	var power=.0
	for glow in weather.glows:
		var left=1.-(weather.now-glow.at)/.19
		if left<=.0 or left>1.: continue
		var delta=glow.node.global_position-center
		var separation=(delta.abs()-bounds.size*.5).max(Vector3.ZERO)
		if separation.length_squared()>144.: continue
		var energy=left*left*glow.power*5.4
		var score=energy/(1.+delta.length_squared())
		if score<=strongest: continue
		strongest=score
		power=energy
		v=delta
	# The two most recent waves, and the strongest light near the group.
	var n=0
	for j in range(impulses.size()-1,-1,-1):
		var impulse=impulses[j]
		if not impulse.touched.has(group.key): continue
		var elapsed=weather.now-impulse.born
		var delta=impulse.at-center
		if elapsed<.0 or elapsed>2.31: continue
		var axis=impulse.axis
		if not axis.is_zero_approx() and elapsed<.131:
			var energy=impulse.gain*8.37*(1.-smoothstep(.015,.131,elapsed))
			var score=energy/(1.+delta.length_squared())
			if score>strongest:
				strongest=score
				power=energy
				v=delta+axis*.97
		_write(base+60+n*8,delta,impulse.radius)
		_write(base+64+n*8,Vector3(elapsed,impulse.gain,axis.x),axis.z)
		n+=1
		if n>=2: break
	_write(base+56,v,power)


func _activate(artist):
	if volume: return
	volume=ShaderMaterial.new()
	volume.shader=Veil
	volume.render_priority=2
	volume.set_shader_parameter(&"turbulence",curls)
	shadow=ShaderMaterial.new()
	shadow.shader=Shade
	shadow.render_priority=-3
	for mat in [volume,shadow]: mat.set_shader_parameter(&"field_light",device.atlas)
	for j in Field.CAP:
		var box=artist._box(volume,"Smoke overlap",AABB(Vector3(-61.,-46.,-61.),Vector3(122.,92.,122.)))
		var depth=artist._box(shadow,"Smoke contact",AABB(Vector3(-335.,-77.,-335.),Vector3(670.,152.,670.)))
		slots.append({cloud=box,shade=depth})


func _pose(index:int,group,quality:int):
	var level=group.weight
	var samples=lerpf(23.,49.,smoothstep(.123,.618,level))
	if quality>1: samples=lerpf(36.,84.,smoothstep(.139,.603,level))
	var slot=slots[index]
	var mid=group.bounds.get_center()
	var size=group.bounds.size
	var block=Field.brick(index)
	var n=Vector3(Field.GRID)*block.w
	for node in [slot.cloud,slot.shade]:
		node.global_position=mid
		node.set_instance_shader_parameter(&"region",Vector4(size.x,size.y,size.z,1./Field.SLABS))
		node.set_instance_shader_parameter(&"tile",block)
		node.set_instance_shader_parameter(&"lattice",Vector4(n.x,n.y,n.z,samples))
		node.show()
	var first=group.items.front()
	var center=first.center
	var t=first.bank.x
	var scale=1./maxf(2.,first.bank.z)
	var work=(mid-center-Vector3(.734,1.004,.207)*t)*scale
	slot.cloud.set_instance_shader_parameter(&"detail",Vector4(work.x,work.y,work.z,scale))
	for row in group.items:
		row.prop.cloud.hide()
		row.prop.cast.hide()
		row.prop.coalesced=true


func present(artist,weather,camera):
	_reset()
	while impulses and weather.now-impulses.front().born>2.31: impulses.pop_front()
	if not artist.playing:
		impulses.clear()
		retained.clear()
	if not pending or not sun or not camera: return
	_select(camera)
	if not groups: return
	_activate(artist)
	records.resize(groups.size()*Field.STRIDE)
	records.fill(.0)
	for i in groups.size():
		_pack(i,groups[i],weather)
		_pose(i,groups[i],weather.quality)
	device.update(records,sun.global_basis.z.normalized())
