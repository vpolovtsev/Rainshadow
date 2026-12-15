extends SceneTree
# [FICTIONAL] A placement and animation audit of occupied rooms. The same
# member must leave with the section after a sprint, pause or sight change.
const Hamlet=preload("res://code/hamlet.gd")
const Rooms=preload("res://code/hamlet/inhabited.gd")
const People=preload("res://code/people.gd")
const Book=preload("res://code/book.gd")
var failures=0
var people=People.new()
var hamlet=Hamlet.new()
var rooms=Rooms.new()
var largest_gap=.0
var diagrams={}
var plates={}
var scenes=0

func _initialize(): call_deferred("exercise")

func expect(ok,text):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",text)

func _opening(source,layout):
	var data=source.mesh.surface_get_arrays(0)
	var tags=data[Mesh.ARRAY_CUSTOM1]
	var position=data[Mesh.ARRAY_VERTEX]
	var index=data[Mesh.ARRAY_INDEX]
	var points=layout.space.affine_inverse()*position
	var frame=layout.face.surface_get_arrays(0)
	var corners=frame[Mesh.ARRAY_VERTEX]
	var span=corners[0]-corners[2]
	var area=absf(span.x*span.y)
	var sheet_area=0.
	# The volume used by the actor, books and desk is clear even on
	# the narrow timber facade. The wall and high trusses surround it.
	var interior=AABB(Vector3(-1.09,.075,.123),Vector3(2.18,1.893,1.966))
	for i in range(0,index.size(),3):
		var j=index[i]
		var a=points[j]
		var b=points[index[i+1]]
		var c=points[index[i+2]]
		if tags[j*4]==int(layout.tag.x):
			var diff=(b-a).cross(c-a)
			for x in [a,b,c]:
				var gap=absf(x.z)
				largest_gap=maxf(largest_gap,gap)
				if gap>.00025 or x.x<corners[2].x-.0002 or x.x>corners[0].x+.0002 or x.y<corners[2].y-.0002 or x.y>corners[0].y+.0002:
					print("opening mismatch ",x," / ",corners)
					return false
			if diff.z>0.: sheet_area+=diff.length()*.5
		elif AABB(a,Vector3.ZERO).expand(b).expand(c).intersects(interior):
			print("occupied by ",a," ",b," ",c)
			return false
	if absf(sheet_area-area)>.001:
		print("pane area ",sheet_area," vs ",area)
		return false
	return corners[0].x>.46 and corners[2].x<-.46 and corners[0].y>1.92 and corners[2].y<1.23

func _lighting(view):
	var mesh=view.furniture.mesh
	if diagrams.has(mesh): return diagrams[mesh]
	var image=mesh.get_meta(&"lighting").duplicate()
	var info=(mesh.get_meta(&"notice","").begins_with("[FICTIONAL]") and image.is_compressed()
		and image.get_mipmap_count()==10 and image.decompress()==OK)
	if not info: return false
	var streams=mesh.surface_get_arrays(0)
	var uv=streams[Mesh.ARRAY_TEX_UV2]
	var tris=streams[Mesh.ARRAY_INDEX]
	var groups={}
	var sky=.0
	var lamp=.0
	var dark=1.
	for t in range(0,tris.size(),3):
		var first=uv[tris[t]].floor()
		for i in 3:
			var corner=uv[tris[t+i]]
			if corner.floor()!=first: return false
			var texture=Vector2i((corner-first)*1024.)
			var light=image.get_pixelv(texture)
			if light.a<.93: return false
			sky=maxf(sky,light.g)
			lamp=maxf(lamp,light.b)
			dark=minf(dark,light.r)
		groups[int(first.y)]=true
	var valid=groups.has(8) and groups.has(4) and groups.has(0) and sky>.47 and lamp>.51 and dark<.41
	diagrams[mesh]=valid
	if not valid: print("channels ",sky," ",lamp," ",dark," ",groups)
	return valid

func _observe(site,e,civil:bool):
	var section=people.spawn(e)
	root.add_child(section)
	var member=section.members[0]
	var before=member.body.layers
	var view=rooms.open(hamlet,site,member)
	if not view:
		section.free()
		return false
	var id=int(view.layout.tag.x)
	var light=view.lamp
	var frame_id=site.get_instance_shader_parameter(&"viewed_frame")
	var recorded=member.body.layers==(before|Rooms.CHANNEL) and light.light_cull_mask==Rooms.CHANNEL
	var active=frame_id==id and view.sheet.get_instance_shader_parameter(&"frame_tag")==view.layout.tag
	var key=site.mesh.resource_path.get_file().get_basename()
	if not plates.has(key):
		plates[key]=_opening(site,view.layout)
	if not plates[key]: print("failed opening ",key)
	hamlet._dark=.0
	view.pose(hamlet,0.,0.,6.)
	var power=view.lamp.light_energy
	hamlet._dark=.94
	if civil:
		hamlet.windows.image.set_pixel(id-1,0,Color(.41,0.,0.))
		site.set_instance_shader_parameter(&"window_row",0)
	else:
		site.set_instance_shader_parameter(&"distress",.39)
	var first=member.location
	var distance=.0
	var grounded=true
	var angle=member.heading
	var turn=.0
	for i in 114:
		view.pose(hamlet,1./15.,(i+1)/15.,7.)
		var local=view.furniture.to_local(member.global_position)
		grounded=grounded and absf(local.y)<.001 and absf(local.x)<.438 and local.z>.815 and local.z<.981
		distance=maxf(distance,first.distance_to(member.location))
		turn=maxf(turn,absf(angle_difference(angle,member.heading)))
	var state=view.sheet.get_instance_shader_parameter(&"room_time")
	var refreshed=(view.lamp.light_energy>power and state==view.furniture.get_instance_shader_parameter(&"room_time")
		and absf(state.x-.94)<.005 and absf(state.y-(.41 if civil else .39))<.005)
	var pose=[view.elapsed,member.location,member.rig.get_bone_global_pose(member.bones[4]),member.gear.model.transform]
	view.pose(hamlet,.0,11.,7.)
	var frozen=pose==[view.elapsed,member.location,member.rig.get_bone_global_pose(member.bones[4]),member.gear.model.transform]
	var detail=_lighting(view)
	view.close()
	view.close()
	var restored=(member.waiting and not member.visible and member.body.layers==before and
		not site.has_meta(&"sash_owner") and site.get_instance_shader_parameter(&"viewed_frame")==0 and
		not view.furniture.visible and view.furniture.is_queued_for_deletion())
	section.free()
	scenes+=1
	var all_ok=recorded and active and plates[key] and refreshed and grounded and frozen and detail and restored and distance>.67 and turn>.79
	if not all_ok: print("scene ",key," ",[recorded,active,plates[key],refreshed,grounded,frozen,detail,restored,distance,turn])
	return all_ok

# [FICTIONAL] Optional fixtures for tests/rooms.cjs. Use the same packed
# charts and surface layers the game uploads. The dummy device has no
# texture readback, so decode the source BC7 mip levels directly.
func _swatches():
	var path="res://.work/occupied/"
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path))!=OK: return false
	for i in 5:
		var tex
		if i==4:
			tex=load("res://assets/structures/rooms/stationery.res").duplicate()
		else:
			tex=load(Rooms.ROOT%i).get_meta(&"lighting").duplicate()
		if tex.is_compressed() and tex.decompress()!=OK: return false
		tex.clear_mipmaps()
		tex.convert(Image.FORMAT_RGBA8)
		var blob=FileAccess.open(path+"paper%d.rgba"%i,FileAccess.WRITE)
		if not blob or tex.get_width()!=1024 or tex.get_height()!=1024: return false
		blob.store_buffer(tex.get_data())
		blob.close()
	for key in ["stone","relief","fractures","courtyard","finishes"]:
		var file=FileAccess.open(path+key+".rgba",FileAccess.WRITE)
		var src=FileAccess.get_file_as_bytes("res://assets/structures/%s.dds"%key)
		if not file or src.size()<=148 or src.decode_u32(128)!=98: return false
		var count=src.decode_u32(140)
		var size=src.decode_u32(12)
		var stride=(src.size()-148)/count
		var edge=256 if key=="fractures" else 128
		var start=148
		while size>edge:
			start+=size*size
			size>>=1
		for layer in count:
			var pos=layer*stride+start
			var mip=Image.create_from_data(edge,edge,false,Image.FORMAT_BPTC_RGBA,src.slice(pos,pos+edge*edge))
			if mip.decompress()!=OK: return false
			mip.convert(Image.FORMAT_RGBA8)
			file.store_buffer(mip.get_data())
		file.close()
	var windows=[]
	for key in rooms.layouts:
		var tag=rooms.layouts[key].tag
		windows.append([key,tag.x,tag.y,tag.z,tag.w])
	var out=FileAccess.open(path+"layouts.json",FileAccess.WRITE)
	if not out: return false
	out.store_string(JSON.stringify(windows))
	out.close()
	return windows.size()==21

func exercise():
	Book.configure()
	hamlet._material.shader=Hamlet.Masonry
	hamlet.glazing.prepare()
	hamlet.windows.prepare(hamlet._material,1)
	root.add_child(hamlet)
	var keys=hamlet.glazing.frames.keys()
	var count=0
	var roles=[0,1,10,11,12]
	for i in keys.size()+20:
		var key=keys[i%keys.size()] if i<keys.size() else "station%d"%(i%4)
		var source=hamlet.furnish(key,Vector2(i*15.+.147,33.-i*.991),.143+i*.674,.73+i*.221)
		var role=roles[i%roles.size()]
		var side=i%4
		var fields=Book.unit(role,side)
		var e={id=618+i,faction=side,kind=Book.CHASSIS[role],design=role,yaw=.12,count=fields.count,spec=fields}
		if _observe(source,e,not key.begins_with("station")): count+=1
		source.free()
	expect(count==scenes and scenes>=41,"%d occupied room placements, motion and layer restoration"%count)
	expect(plates.size()==21 and not plates.values().has(false),"21 exact openings, worst surface gap %.7f"%largest_gap)
	expect(diagrams.size()==4 and not diagrams.values().has(false),"four compressed room sheets, shaded desk, pane, emitted light and paper")
	var notes=load("res://assets/structures/rooms/stationery.res")
	expect(notes and notes.get_meta("notice","").begins_with("[FICTIONAL]") and notes.get_mipmap_count()==10,"stationery artwork and developer tag")
	if "--swatches" in OS.get_cmdline_user_args(): expect(_swatches(),"room fixtures for software shading")
	hamlet.free()
	print("END failures=",failures)
	quit(1 if failures else 0)
