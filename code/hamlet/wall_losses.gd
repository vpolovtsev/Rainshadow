extends RefCounted
# [FICTIONAL] Recessed edges in the scenery. Only the observer's existing
# terrain and damage notifications can change these surfaces. The visible
# losses never change cover, sight, income, pathing or the damage ledger.
signal released(pose:Transform3D,kind:int,start:float,hits:PackedVector4Array)
const Surface=preload("res://code/hamlet/chipped.gdshader")
const Fragment=preload("res://code/hamlet/mortar.gdshader")
const Glass=preload("res://code/hamlet/glass.gd")
const DIR="res://assets/structures/chips/"
const ONSET=[.121,.326,.501]
const CHANNELS=[&"loss0",&"loss1",&"loss2"]
const MAX_ACTIVE=12
const DURATION=6.56
var plans={}
var pivots=[]
var rims=[]
var falling=[]
var original:ShaderMaterial
var exposed:ShaderMaterial
var chips:ShaderMaterial
var times:Image
var uploaded:ImageTexture
var changed=false
var active=[]
var cuts=0
var raised=0

func prepare(material:ShaderMaterial):
	if not plans.is_empty(): return
	original=material
	exposed=ShaderMaterial.new()
	exposed.shader=Surface
	chips=ShaderMaterial.new()
	chips.shader=Fragment
	for slot in [&"district_id",&"district_faces",&"district_detail",&"fractures",&"pigments",&"relief",&"courtyard",&"finishes",&"exposure_maps",&"window_marks",&"frost",&"dusk"]:
		var value=original.get_shader_parameter(slot)
		if value==null: continue
		exposed.set_shader_parameter(slot,value)
		if slot==&"pigments" or slot==&"relief": chips.set_shader_parameter(slot,value)
	var f=FileAccess.open(DIR+"spots.bin",FileAccess.READ)
	plans=f.get_var()
	f.close()
	f=FileAccess.open(DIR+"pivots.bin",FileAccess.READ)
	pivots=f.get_var()
	f.close()
	var atlas=Image.create_from_data(1280,1280,false,Image.FORMAT_RGBA8,FileAccess.get_file_as_bytes(DIR+"cuts.bin"))
	exposed.set_shader_parameter(&"cut_mask",ImageTexture.create_from_image(atlas))
	chips.set_shader_parameter(&"mortar",preload("res://assets/structures/chips/mortar.dds"))
	chips.set_shader_parameter(&"grit",preload("res://assets/structures/chips/grit.dds"))
	times=Image.create(128,2*MAX_ACTIVE,false,Image.FORMAT_RGBAF)
	uploaded=ImageTexture.create_from_image(times)
	chips.set_shader_parameter(&"landings",uploaded)
	for i in 15:
		rims.append(load(DIR+"rim%02d.res"%i))
		falling.append(load(DIR+"fall%02d.res"%i))

static func _key(node):
	return node.mesh.resource_path.get_file().get_basename()

static func marks(node):
	return node.get_meta(&"wall_losses",[])

static func _address(spot,art:int):
	var p=spot.at.origin
	return Vector4(p.x,p.y,p.z,1.+4.*art+spot.side+spot.r)

func _display(node,rows:Array):
	if rows.is_empty():
		node.remove_meta(&"wall_losses")
		node.material_override=original
	else:
		node.set_meta(&"wall_losses",rows)
		node.material_override=exposed
	for i in CHANNELS.size():
		node.set_instance_shader_parameter(CHANNELS[i],rows[i].address if i<rows.size() else Vector4.ZERO)

func clear(node,front_only=false):
	if not node.has_meta(&"wall_losses"): return
	var keep=[]
	for mark in marks(node):
		if front_only and mark.spot.back:
			keep.append(mark)
		else:
			mark.node.hide()
			mark.node.queue_free()
	_display(node,keep)

# Select only baked patches that are clear of windows and trim on both
# versions of this building. Neighbouring ground marks follow the near
# elevation. A facility instead works down its three art thresholds.
func choose(node,band:int,point=null,extent=.0,preview=false):
	var key=_key(node)
	if not plans.has(key): return null
	var best=null
	var score=-INF
	var seed=Glass.address(node.global_position)
	var occupied=marks(node)
	for i in plans[key].size():
		var spot=plans[key][i]
		if point==null and not preview and spot.back!=(band==1): continue
		var center=spot.at.origin
		var ok=true
		for old in occupied:
			if old.band==band or center.distance_to(old.spot.at.origin)<.978*(spot.r+old.spot.r):
				ok=false
				break
		if not ok: continue
		var value=spot.r-.084*absf(center.y-1.813)
		if point!=null:
			var delta=point-center
			if delta.dot(spot.at.basis.z)<-.027: continue
			var gap=Vector2(delta.x,delta.z).length()-extent
			if gap>2.72 or center.y>2.87+extent*.29: continue
			value-=.45*gap
		if preview:
			if spot.kind==4 and key=="station1" and not spot.back: value+=.33
			if key=="station3" and spot.kind==2: value+=.41
			if key=="station2" and spot.kind==3: value+=.43
		else: value+=.244*float((seed*19+i*43+band*31)&127)/127.
		if value>score:
			best=spot
			score=value
	return best

func _release(parent,source,spot,art:int,clock:float,opened:bool):
	if not source.is_inside_tree() or not source.is_visible_in_tree(): return
	var local=spot.at
	var world=source.global_transform*local
	var camera=source.get_viewport().get_camera_3d()
	if camera and camera.global_position.distance_squared_to(world.origin)>86.*86.: return
	var terrain=parent._terrain
	if not terrain: return
	var frame=world.basis
	var size_m=frame.y.length()
	var side=frame.x.normalized()
	var outward=frame.z.normalized()
	var inverse=frame.inverse()
	var support=Glass.Fragments.new()
	var key=_key(source)
	var library=parent.glazing
	library.prepare()
	if library.tops.has(key):
		var data=library.tops[key][int(opened)]
		if not data.has("pixels"):
			data.pixels=data.shelf.decompress(256*256,FileAccess.COMPRESSION_ZSTD)
		support.bind(source,data)
	# One trajectory per rigid part, shared by every vertex on every face.
	# Solve against the ground and the existing shelf map before drawing.
	var row=_row(clock)
	var early=0
	var hits=PackedVector4Array()
	var weight=PackedFloat32Array([.0,.0,.0])
	hits.resize(weight.size())
	var sample=pivots[art]
	for i in sample.size():
		var q:Vector4=sample[i]
		var origin=world*Vector3(q.x,q.y,.0)
		var j=fposmod(q.z*17.443,1.)
		var v=outward*(.723+1.673*q.z)+side*(q.x*1.172+.847*(j-.5))
		v.y=.27+.877*fposmod(q.z*9.337,1.)+.382*q.y
		var flight=.584
		for k in 3:
			var end=origin+v*flight
			var gap=maxf(.019,origin.y-terrain.height(Vector2(end.x,end.z))-size_m*q.w)
			flight=(v.y+sqrt(v.y*v.y+21.2*gap))/10.6
		var shelf=support.landing(origin,v,flight)
		var target=.0
		var distance=(.142+.117*q.z)*.215
		var slope_x=.0
		var slope_z=.0
		if shelf<flight:
			# A short ledge may end at this point. Settle here without
			# carrying the shard past its horizontal support.
			early+=1
			distance=.0
			target=origin.y+shelf*(v.y-5.3*shelf)+size_m*q.w
			flight=maxf(.0,(v.y+sqrt(maxf(.0,v.y*v.y+21.2*(origin.y-target))))/10.6)
		else:
			# Sample again at the end of the skip. The second surface can
			# be at a different height and slope inside a terrain cut.
			var xz=Vector2(origin.x,origin.z)+Vector2(v.x,v.z)*(flight+distance)
			var ground=terrain.height(xz)
			var dx=Vector2(side.x,side.z)*.0625
			var dz=Vector2(outward.x,outward.z)*.0625
			slope_x=clampf((terrain.height(xz+dx)-ground)*16.,-1.6,1.6)
			slope_z=clampf((terrain.height(xz+dz)-ground)*16.,-1.6,1.6)
			target=ground+size_m*q.w*sqrt(1.+slope_x*slope_x+slope_z*slope_z)
		flight=minf(1.941,flight)
		var speed=inverse*v
		var rise=(target-(origin.y+flight*(v.y-5.3*flight)))/size_m
		times.set_pixel(i,row,Color(speed.x,speed.y,speed.z,flight))
		times.set_pixel(i,row+MAX_ACTIVE,Color(distance,rise,slope_x,slope_z))
		# Three of the larger pieces carry their real contact time into
		# the shared cloud batch. Reuse the same launch offset as the GPU.
		var slot=clampi(int(1.5+q.x*2.531),0,2)
		if q.w>weight[slot]:
			var hit=origin+v*flight-Vector3.UP*5.3*flight*flight
			weight[slot]=q.w
			hits[slot]=Vector4(hit.x,hit.y,hit.z,flight+.064*q.z+.043*Vector2(q.x,q.y).length())
	changed=true
	var item=MeshInstance3D.new()
	item.name="LooseFinish"
	item.set_meta(&"shader_debris",true)
	item.mesh=falling[art]
	item.material_override=chips
	item.transform=local
	item.extra_cull_margin=14.
	item.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	item.visibility_range_end=94.
	item.set_instance_shader_parameter(&"released",clock)
	item.set_instance_shader_parameter(&"scale_y",size_m)
	var chart:Vector4=spot.uv
	chart.x+=fposmod(source.global_position.x*.3177,1.)
	item.set_instance_shader_parameter(&"face_uv",chart)
	item.set_instance_shader_parameter(&"face_tone",spot.tint)
	item.set_instance_shader_parameter(&"flight_row",row)
	source.add_child(item)
	active.append({node=item,row=row,until=clock+DURATION,parts=sample.size(),shelves=early})
	raised+=early
	released.emit(world,spot.kind,clock,hits)

func _row(clock:float):
	_retire(clock)
	if active.size()>=MAX_ACTIVE:
		var item=active.pop_front()
		item.node.hide()
		item.node.queue_free()
	var used=0
	for a in active: used|=1<<a.row
	for j in MAX_ACTIVE:
		if (used&(1<<j))==0: return j
	return 0

func apply(parent,node,spot,band:int,quiet:bool,clock:float,opened=false,choice=-1):
	if not spot: return
	var rows=marks(node)
	if rows.size()>=3: return
	var variant=posmod(Glass.address(node.global_position)+band+spot.side,3) if choice<0 else choice
	var art=spot.kind*3+variant
	var layer=MeshInstance3D.new()
	layer.name="ExposedFinish"
	layer.set_meta(&"local_street",true)
	layer.mesh=rims[art]
	layer.transform=spot.at
	layer.material_override=chips
	layer.visibility_range_end=126.
	layer.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	layer.set_instance_shader_parameter(&"grimed",.226 if opened else .0)
	node.add_child(layer)
	rows.append({node=layer,spot=spot,band=band,art=art,address=_address(spot,art)})
	_display(node,rows)
	if not quiet: _release(parent,node,spot,art,clock,opened)
	cuts+=1

func nearby(parent,node,p:Vector2,extent:float,quiet:bool):
	if extent<.15 or not node.is_inside_tree(): return
	prepare(parent._material)
	var band=marks(node).size()
	if band>=3: return
	var local=node.to_local(Vector3(p.x,node.global_position.y,p.y))
	var best=choose(node,band,local,extent)
	if best: apply(parent,node,best,band,quiet,parent.clock)

func facility(parent,node,damage:float,previous:float,quiet:bool,clock:float):
	var opened=damage>=.65
	if damage<ONSET[0] and not node.has_meta(&"wall_losses"): return
	prepare(parent._material)
	var removed=false
	var keep=[]
	for row in marks(node):
		if damage>=ONSET[row.band] and (not opened or row.spot.back):
			row.node.set_instance_shader_parameter(&"grimed",damage*.67)
			keep.append(row)
			continue
		row.node.hide()
		row.node.queue_free()
		removed=true
	if removed: _display(node,keep)
	for i in ONSET.size():
		if damage<ONSET[i] or (opened and i!=1): continue
		if damage>=previous and previous>=ONSET[i]: continue
		var renewed=damage<previous
		# Repairs can restore a previously lost front wall. Replace its
		# residual wear quietly, without replaying any falling pieces.
		var spot=choose(node,i)
		if spot: apply(parent,node,spot,i,quiet or renewed,clock,opened)

func _retire(clock:float):
	for i in range(active.size()-1,-1,-1):
		var a=active[i]
		if not is_instance_valid(a.node):
			active.remove_at(i)
		elif clock>=a.until:
			a.node.hide()
			a.node.queue_free()
			active.remove_at(i)

func update(clock:float):
	_retire(clock)
	if changed:
		uploaded.update(times)
		changed=false
