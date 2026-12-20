extends SceneTree
# [FICTIONAL] Swing a moving rig outside its authored bounds, mark the
# exposed tube, stream a finer skin, turn back, and free the loose baggage.
const Fleet=preload("res://code/column.gd")
const Wear=preload("res://code/aftermath.gd")
const Pick=preload("res://code/sandbox_pick.gd")
const Mount=preload("res://code/column/traverse.gd")
var failures=0
var wear=Wear.new()
var fleet=Fleet.new()
var flashes=PackedVector3Array()
var peak=.0
var delta=.0

func _initialize(): call_deferred("exercise")

func height(pt:Vector2): return .041*pt.x-.073*pt.y

func check(ok,message):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",message)

func _flash(at:Vector3,_end:Vector3): flashes.append(at)

func _pick(unit,start:Vector3,finish:Vector3):
	var ray={eye=start,dir=start.direction_to(finish),nearest=1024.,skin=Vector3.INF,id=0,lot=0}
	Pick._painted(ray,unit,unit.unit_id,wear)
	return ray

func _reflections(rays,unit):
	rays.instances.clear()
	rays.additions.clear()
	rays._rigid(unit)
	var found=0
	for part in rays._mobile[unit.get_instance_id()]:
		if part.node==unit.body: return false
		if not (part.node is MeshInstance3D) or part.node not in unit.mount.parts: continue
		for row in rays.instances:
			if row.key==part.key and row.pose==part.node.global_transform:
				found+=1
				break
	# Transparent guard glass stays clear in the opaque ray scene.
	# Every other surface remains part of its moving instance.
	var transparent=0
	for i in unit.body.mesh.get_surface_count():
		if unit.body.get_active_material(i).shader==Fleet.CabGlass:
			if unit.mount.design.slot[i]!=Mount.UPPER: return false
			transparent+=1
	return found+transparent==unit.body.mesh.get_surface_count() and transparent==(1 if unit.unit_id in [130,133] else 0)

func _cycle(key:int,rig,e):
	rig.clear()
	rig.yaw=.0
	rig.pitch=.0
	rig.apply_pose()
	var count=rig.released
	var points=[]
	var pivot=rig.frame.to_global(rig.foot)
	var ok=true
	var furthest=.0
	var spread=.0
	rig.activate(func(point:Vector3,axis:Vector3): points.append([point,axis,rig.phase]))
	for i in 358:
		rig.simulate(1./30.,e)
		var carriage=rig.parts[Mount.CARRIER]
		var rest=rig.parts[Mount.REST]
		var separation=carriage.to_global(rig.end)-rig.mouth()
		ok=ok and rest.to_global(rig.foot).distance_to(pivot)<.0001
		ok=ok and (absf(rig.yaw)<.01 or rig.stow>.9)
		ok=ok and absf(separation.length()-rig.recoil)<.0001
		ok=ok and separation.cross(rig.tube.global_basis*rig.axis).length()<.0001
		furthest=maxf(furthest,separation.length())
		spread=maxf(spread,rest.transform.basis.get_rotation_quaternion().get_angle())
	check(ok and spread>1.13 and absf(furthest-rig.throw_length)<.006,
		"%d saddle clears, hinge stays pinned and only tube slides %.4f"%[key,furthest])
	var both=rig.released-count==2 and points.size()==2
	if both:
		both=points[0][0].distance_to(points[1][0])>6. and points[0][1].y<points[1][1].y
		both=both and absf(points[0][2]-rig.FIRST)<.013 and absf(points[1][2]-rig.SECOND)<.013
	check(both and rig.stow==.0 and rig.recoil==.0 and absf(rig.yaw)+absf(rig.pitch)<.001,
		"%d two raised releases followed by a complete stow"%key)
	# Wreck on the next turn with the saddle open, away from bind pose.
	for i in 54: rig.simulate(1./30.,e)

func _port_art(rig):
	# [FICTIONAL] Check the imported labels on both ends of every
	# opening, including the pair spanning the twenty-bit bank boundary.
	var ids={}
	for i in rig.ports.size():
		ids[rig.ports[i]]={front=false,back=false,cover=false,xy=Vector2(rig.apertures[i].x,rig.apertures[i].y)}
	var valid=ids.size()==rig.ports.size()
	var found=0
	var mesh=rig.design.sources[Mount.TUBE]
	for j in mesh.get_surface_count():
		if mesh.surface_get_material(j).resource_name!="paintTube": continue
		var data=mesh.surface_get_arrays(j)
		var verts=data[Mesh.ARRAY_VERTEX]
		var uv=data[Mesh.ARRAY_TEX_UV]
		for i in uv.size():
			var style=roundi(uv[i].x)
			if style<8: continue
			var tag=style/8-1
			if not ids.has(tag): return false
			var port=ids[tag]
			var p=verts[i]
			if p.z<.0: port.front=true
			else: port.back=true
			if style%8==7: port.cover=true
			var radius=[.187,.23,.099,.274][rig.row]
			if Vector2(p.x,p.y).distance_squared_to(port.xy)>radius*radius: return false
			found+=1
	for p in ids.values(): valid=valid and p.front and p.back and p.cover==(rig.row<2)
	return valid and found>200

# [FICTIONAL] A street stop, a moving cursor and a full catalogue loop
# exercise the same exposed surfaces. The lighting cue must come from a
# real aperture on the posed art, even when the carrier is on a slope.
func _raise(unit,e,rig,out,rays):
	var key=unit.unit_id
	var events=[]
	var callback=func(at:Vector3,axis:Vector3,tail:Vector3):
		events.append([at,tail,axis,rig.end,rig.phase])
	var mark=wear.contact(unit)
	var cursor=unit.body.to_global(Vector3(20.,2.45,-15.))
	rig.cue_shot(cursor,callback)
	var prior=rig.tube.global_transform
	rig.simulate(.0,e)
	check(prior==rig.tube.global_transform and rig.pending and events.is_empty(),"%d held turn"%key)
	var attached=true
	var most=.0
	for j in 175:
		var before=rig.yaw
		rig.simulate(1./60.,e)
		most=maxf(most,absf(angle_difference(before,rig.yaw)))
		attached=attached and rig.tube.to_global(out.skin).distance_to(wear.contact(unit))<.0001
	print("Lift contact ",key," pinned ",attached," releases ",events.size()," sweep ",mark.distance_to(wear.contact(unit))," step ",most)
	check(attached and events.size()==1 and rig.released==1 and most<.031 and
		mark.distance_to(wear.contact(unit))>3. and rig.recoil==0.,"%d cursor stays pinned during turn"%key)
	check(_reflections(rays,unit) and rays.additions.is_empty(),"%d moving ray instances reuse the upload"%key)
	var body=unit.body
	var lower=rig.parts[Mount.HULL]
	var slots=rig.design.groups[Mount.HULL]
	var clear=true
	for i in slots.size():
		clear=clear and lower.get_active_material(i)==body.get_active_material(slots[i])
	check(clear and lower.get_instance_shader_parameter(&"cab_axis")==body.get_instance_shader_parameter(&"cab_axis"),
		"%d cab materials survive the close shell"%key)
	rig.clear()
	rig.yaw=.0
	rig.pitch=.0
	rig.apply_pose()
	events.clear()
	check(_port_art(rig),"%d paired lip IDs match both ends of every baked opening"%key)
	var count=[6,12,40,4][key-140]
	var unique={}
	for point in rig.apertures: unique[point]=true
	check(unique.size()==count and rig.apertures.size()==count,"%d distinct artist apertures %d"%[key,count])
	var slide=.0
	var error=.0
	var smooth=true
	var span=rig.base_eye.distance_to(rig.tip_eye)
	rig.activate(callback)
	for j in 359:
		rig.simulate(1./30.,e)
		var a=rig.parts[Mount.JACK]
		var b=rig.parts[Mount.ROD]
		var first=a.to_global(rig.base_eye)
		var last=b.to_global(rig.tip_eye)
		slide=maxf(slide,first.distance_to(last)-span)
		error=maxf(error,first.distance_to(rig.upper.to_global(rig.base_eye)))
		error=maxf(error,last.distance_to(rig.tube.to_global(rig.tip_eye)))
		error=maxf(error,first.direction_to(last).cross(a.global_basis*(rig.tip_eye-rig.base_eye)).length())
		smooth=smooth and a.global_basis.is_equal_approx(b.global_basis) and rig.pitch>=.0 and rig.pitch<=.50301
		smooth=smooth and (absf(rig.yaw)<.011 or rig.pitch>.101) and is_equal_approx(rig.recoil,.0)
	check(smooth and slide>.13 and error<.00006 and absf(rig.yaw)<.0001 and rig.pitch<.0001,
		"%d two fixed pivots, extension %.4f and error %.7f"%[key,slide,error])
	var ports={}
	var aimed=events.size()==4
	for j in events.size():
		var event=events[j]
		aimed=aimed and event[1].direction_to(event[0]).distance_to(event[2])<.00001
		aimed=aimed and event[2].y>.19 and absf(event[4]-rig.BEATS[j])<.017
		ports[event[3]]=true
	check(aimed and ports.size()==4,"%d four paired release points and return"%key)
	rig.clear()
	rig.yaw=.83
	rig.pitch=.407
	rig.apply_pose()
	var saved=rig.local_pose(Mount.TUBE)
	var bank=rig.design.sources
	wear.wreck(unit,e)
	var stayed=rig.tube.get_instance_shader_parameter(&"used_ports")
	check(stayed==rig.ports_used and stayed.w==.0 and stayed.z>.0,
		"%d spent apertures retain their marks through skin retirement"%key)
	var stilled=unit.scatter and unit.tyres and not unit.broken and not unit.separation and not rig.pending
	for j in rig.parts.size(): stilled=stilled and rig.parts[j].mesh==bank[j]
	unit.rest_on(self)
	var loss=unit.rack_loss
	var knocks=[]
	unit.scatter.jammed.connect(func(p,w): knocks.append([p,w]))
	unit.fall(.0)
	stilled=stilled and saved.is_equal_approx(rig.local_pose(Mount.TUBE)) and loss.tick==0
	var err=.0
	var lock=true
	var strikes=0
	var bounce=false
	for j in 480:
		var before=rig.pitch
		unit.fall(1./120.)
		var a=rig.parts[Mount.JACK].to_global(rig.base_eye)
		var b=rig.parts[Mount.ROD].to_global(rig.tip_eye)
		err=maxf(err,b.distance_to(rig.tube.to_global(rig.tip_eye)))
		err=maxf(err,a.distance_to(rig.upper.to_global(rig.base_eye)))
		if strikes>0 and rig.pitch>before: bounce=true
		strikes=loss.contact
		lock=lock and rig.pitch>=loss.stop and absf(before-rig.pitch)<.021 and rig.pitch<.5031
		var now=rig.local_pose(Mount.TUBE)
		unit.fall(.0)
		lock=lock and rig.local_pose(Mount.TUBE).is_equal_approx(now)
	print("Wreck ",key," angle ",loss.initial.y," to ",rig.pitch," ticks ",loss.tick," stops ",strikes,
		" bounce ",bounce," error ",err)
	var settled=rig.local_pose(Mount.TUBE)
	check(stilled and unit.sheet and unit.scatter.finished and unit.tyres.settled and
		not rig.demo and not rig.flash.is_valid() and lock and loss.finished and strikes>0 and err<.00001 and
		absf(loss.length_at_stop-loss._span(rig.pitch))<.00001 and rig.pitch<.39 and rig.ports_used==stayed and knocks.size()==1 and bounce,
		"%d hinged fall, trapped collar and pinned rods"%key)
	unit.replay(self)
	var same=saved.is_equal_approx(rig.local_pose(Mount.TUBE)) and loss.tick==0
	for v in [.028,.083,.179,.003,.41,.2,.07,4.]: unit.fall(v)
	same=same and loss.finished and settled.is_equal_approx(rig.local_pose(Mount.TUBE))
	unit.replay(self)
	unit.fall(10.)
	check(same and settled.is_equal_approx(rig.local_pose(Mount.TUBE)) and knocks.size()==2,
		"%d same contact at 120 Hz, uneven steps and silent release"%key)

	_stops(key,unit)

# [FICTIONAL] Exercise the same rack at alternate contact points. The
# arm and its dampers always have the same starting pose in each pair.
func _stops(key:int,unit):
	var rig=unit.mount
	var saved=unit.get_meta(&"surface_wear")
	var varied=0
	var reliable=true
	var latest=0
	for i in 30:
		var w=float(i)/29.
		var rise=.124+.378*w
		var heading=-2.7+5.4*w
		var tilt=Vector3(.09*sin(i),1.,.077*cos(i)).normalized()
		var rest=[]
		for part in [Mount.TUBE,Mount.ROD]:
			rig.pitch=rise
			rig.yaw=heading
			rig.speed=sin(i*.914)*1.38
			rig.lift=.526*cos(i*.891)
			rig.apply_pose()
			var point=rig.parts[part].mesh.get_aabb().get_center()
			point.x+=sin(i*.62)*.27
			unit.set_meta(&"surface_wear",{group=part,local=point})
			var loss=unit.rack_loss
			loss.capture(unit)
			loss.up=tilt
			loss.advance(10.)
			reliable=reliable and loss.contact>0 and loss.finished and loss.tick<loss.LIMIT and rig.pitch<rise
			reliable=reliable and absf(loss._span(rig.pitch)-loss.length_at_stop)<.00001 and absf(angle_difference(heading,rig.yaw))<.31
			if absf(heading)>.31: reliable=reliable and rig.pitch>=.11899
			rest.append(rig.pitch)
			latest=maxi(latest,loss.tick)
		varied+=int(rest[1]>rest[0])
	unit.set_meta(&"surface_wear",saved)
	rig.yaw=.0
	rig.pitch=.0
	rig.lift=.0
	rig.speed=.0
	rig.apply_pose()
	unit.rack_loss.capture(unit)
	unit.rack_loss.advance(.3)
	check(reliable and varied==30 and unit.rack_loss.finished and rig.pitch==.0 and rig.yaw==.0,
		"%d different stops in %d of 30 pairs, longest %d ticks, folded lock and no forced timeout"%[key,varied,latest])

func _probe(key:int):
	var e={id=key,design=key/10,kind=mini(9,key/10),faction=key%10,air=false,hp=84.,max_hp=100.,
		strikes=0,yaw=.31,vel=Vector2.ZERO,pos=Vector2(13.,-14.)}
	var unit=fleet.spawn(e)
	root.add_child(unit)
	unit.position=Vector3(e.pos.x,height(e.pos),e.pos.y)
	unit.rotation.y=e.yaw
	unit.place(e,self,.016,11.)
	var rig=unit.mount
	var shell=unit.body.mesh
	var count=0
	var exact=true
	var raw=shell.get("_surfaces")
	wear.prepare(unit.body.mesh,key)
	var cached=wear.surfaces[shell]
	cached.join()
	for i in rig.parts.size():
		var mesh=rig.parts[i].mesh
		count+=mesh.get_surface_count()
		var tree=wear.section(shell,rig,i)
		exact=exact and tree.get_faces()==mesh.generate_triangle_mesh().get_faces()
		var slices=mesh.get("_surfaces")
		for j in mesh.get_surface_count():
			var slot=rig.design.groups[i][j]
			exact=exact and raw[slot].get("lods",[])==slices[j].get("lods",[])
			exact=exact and rig.parts[i].get_active_material(j)==unit.body.get_active_material(slot)
	check(exact and cached.joints.size()==rig.parts.size() and rig.parts.size()==(5 if (key/10 in [3,14]) else 3) and count==shell.get_surface_count() and unit.body.layers==0,
		"%d split once with matching faces, levels, casts and finishes"%key)
	if rig.long_gun: rig.stow=1.
	rig.yaw=1.55
	rig.pitch=.116
	rig.apply_pose()
	var rays=preload("res://code/rays/scene.gd").new()
	check(_reflections(rays,unit),"%d coherent moving ray instances"%key)
	var sight=rig.tube.to_global(rig.end.lerp(rig.hinge,.172))
	# A central ray can go straight through the gap between the four
	# separate sleeves. Aim at one of the outer faces on each rack.
	if rig.design.hydraulic:
		var button=rig.apertures[0]+Vector3.BACK*.259
		sight=rig.tube.to_global(button)
	var out=_pick(unit,sight+Vector3.UP*4.,sight)
	if out.get("group",-1)!=Mount.TUBE:
		check(false,"Hit the free section of %d"%key)
		unit.free()
		return
	var at=out.contact
	delta=maxf(delta,Vector2(at.x-sight.x,at.z-sight.z).length())
	e.strikes=1
	wear.pin(unit,0,out.skin,1,out.group)
	wear.apply(unit,e)
	var last=Time.get_ticks_msec()+7500
	while not unit.panels.skin and Time.get_ticks_msec()<last: await process_frame
	var contact=wear.contact(unit)
	var mark=rig.tube.get_instance_shader_parameter(&"strike0")
	var hull=rig.parts[Mount.HULL].get_instance_shader_parameter(&"strike0")
	check(unit.panels.skin and mark.w>.0 and hull.w==0. and at.distance_to(contact)<.0001 and
		rig.tube.mesh==rig.design.dense[2],"%d moved pick retained on only the tube across the close swap"%key)
	if rig.design.hydraulic:
		_raise(unit,e,rig,out,rays)
		unit.free()
		return
	var before=rig.tube.global_transform
	var cursor=unit.body.to_global(Vector3(20.,2.45,-15.))
	rig.cue_shot(cursor,_flash)
	rig.simulate(0.,e)
	check(before==rig.tube.global_transform and rig.pending and rig.released==0,"%d held time"%key)
	var pulled=.0
	flashes.clear()
	var max_step=.0
	var after_return=false
	for i in (224 if key>=30 else 160):
		var prior=rig.yaw
		rig.simulate(1./60.,e)
		max_step=maxf(max_step,absf(angle_difference(prior,rig.yaw)))
		pulled=maxf(pulled,rig.recoil)
		if rig.released==1 and rig.elapsed>1. and rig.elapsed<1.35:
			after_return=after_return or (rig.yaw<-.8 and rig.recoil==.0)
		if rig.elapsed<.081:
			peak=maxf(peak,rig.last.distance_to(rig.mouth()))
	print("motion ",key," flashes ",flashes.size()," pull ",pulled," at ",rig.elapsed," residual ",rig.recoil," yaw ",rig.yaw," step ",max_step," attachment ",at.distance_to(wear.contact(unit)))
	var ok=flashes.size()==1 and flashes[0]==rig.last and (pulled>.242 if key/10!=13 else absf(pulled-rig.throw_length)<.004) and rig.recoil==.0 and max_step<.06
	ok=ok and after_return and at.distance_to(wear.contact(unit))>(1.2 if key/10==13 else 4.)
	ok=ok and rig.tube.to_global(out.skin).distance_to(wear.contact(unit))<.0001
	check(ok,"%d single discharge and return with an attached mark"%key)
	check(_reflections(rays,unit) and rays.additions.is_empty(),"%d rigid queries follow without a second upload"%key)
	var automatic=true
	for serial in range(1,6):
		e.strikes+=1
		wear.apply(unit,e)
		var state=unit.get_meta(&"surface_wear")
		automatic=automatic and state.group>=0 and state.group==unit.panels.attachment(state.local)
		automatic=automatic and wear.contact(unit).is_equal_approx(rig.parts[state.group].to_global(state.local))
		var index=state.serials.find(serial)
		for i in rig.parts.size():
			var dot_mark=rig.parts[i].get_instance_shader_parameter("strike%d"%index)
			automatic=automatic and (dot_mark.w>0.)==(state.group==i)
	check(automatic,"%d every wear patch stays on one section"%key)
	if rig.long_gun: _cycle(key,rig,e)
	var previous=unit.body.global_transform
	var released={}
	var coherent=true
	for mesh in unit.salvage.get_meta(&"pieces"):
		var slots=mesh.get_meta(&"slots")
		var group=rig.design.slot[slots[0]]
		for j in slots: coherent=coherent and group==rig.design.slot[j]
		released[mesh]=previous*rig.local_pose(group)*mesh.get_meta(&"pivot")
	wear.wreck(unit,e)
	unit.rest_on(self)
	var err=.0
	coherent=coherent and released.size()==unit.scatter.pieces.size()+unit.scatter.retained.size()
	for piece in unit.scatter.pieces:
		var loose=piece.node
		err=maxf(err,released[loose.mesh].distance_to(loose.global_position))
	for part in unit.scatter.retained:
		var held=unit.body.get_node("Held%d"%part.get_meta(&"bracket"))
		coherent=coherent and held.mesh==unit.scatter.retained[part] and held.transform==Transform3D.IDENTITY
	check(coherent and err<.0001,"%d fixed rails and %d breakaway origins, max shift %.7f"%[key,released.size(),err])
	unit.fall(10.)
	unit.free()

# [FICTIONAL] Lose a turning station at different headings over the roof
# and the luggage. The actual load chooses the clearance. Compare a quiet
# reveal to 120 Hz playback. The two sides must release different fittings.
func _roof(key:int):
	var good=true
	var styles={}
	var timings={}
	var high=.0
	var longest=0
	var rebounds=0
	for j in 24:
		var e={id=319+key,design=13,kind=9,faction=key%10,air=false,hp=1.,max_hp=100.,
			strikes=0,yaw=.713,vel=Vector2.ZERO,pos=Vector2(-33.,24.)}
		var unit=fleet.spawn(e)
		root.add_child(unit)
		unit.position=Vector3(e.pos.x,height(e.pos),e.pos.y)
		unit.rotation.y=e.yaw
		unit.place(e,self,.016,4.)
		var side=1. if j%2 else -1.
		var rig=unit.mount
		rig.yaw=TAU*j/24.
		rig.pitch=maxf(.094+.214*cos(j),rig.clearance(rig.yaw).y)
		rig.recoil=rig.throw_length*.866
		rig.speed=side*2.62
		rig.lift=.128*sin(j)
		rig.apply_pose()
		var pin=Vector3(1.24*side if j<16 else .0,.757,-.658 if j%4<2 else 2.364)
		unit.set_meta(&"surface_wear",{group=0,local=pin})
		var start=rig.local_pose(Mount.TUBE)
		unit.retire()
		unit.rest_on(self)
		var pattern=0
		for piece in unit.scatter.pieces:
			if piece.node.mesh.has_meta(&"bracket"):
				pattern|=1<<piece.node.mesh.get_meta(&"bracket")
		styles[pattern]=true
		var live=unit.rack_loss
		var steps=[]
		var clink=[]
		unit.scatter.jammed.connect(func(at,w): clink.append([at,w]))
		unit.fall(.0)
		good=good and live.tick==0 and start.is_equal_approx(rig.local_pose(Mount.TUBE))
		var saved=.0
		for tick in 480:
			live.advance(1./120.)
			var roof=rig.clearance(rig.yaw)
			good=good and rig.pitch>=roof.x-.0001 and rig.pitch<=.365 and roof.x<=roof.y
			high=maxf(high,roof.y-roof.x)
			if tick==47: saved=rig.pitch
			if live.contact==1 and live.speed>.0: steps.append(rig.pitch-live.stop)
			if live.finished: break
		timings[live.tick]=true
		longest=maxi(longest,live.tick)
		if not steps.is_empty() and steps.max()>.0001: rebounds+=1
		var rest=rig.local_pose(Mount.TUBE)
		good=good and live.finished and live.tick<live.LIMIT and live.contact>0 and rig.recoil==0.
		good=good and clink.size()==1 and absf(live.angle-live.stop)<.0001
		live.reset()
		live.advance(.4)
		good=good and is_equal_approx(saved,rig.pitch)
		good=good and clink.size()==(2 if live.contact else 1)
		var sounded=clink.size()
		live.reset()
		live.advance(10.)
		good=good and clink.size()==sounded and rest.is_equal_approx(rig.local_pose(Mount.TUBE))
		unit.free()
	check(good and longest<480 and styles.size()>=3 and timings.size()>4 and rebounds>=17,
		"%d roof impact across 24 headings, %d fitting patterns, %d rebounds, %d recovery times, longest %d"%[key,styles.size(),rebounds,timings.size(),longest])
	if key in [131,132]: check(high>.061,"%d equipment restricts live travel"%key)

func exercise():
	for key in Mount.POINTS:
		await _probe(key)
		if key/10==13: _roof(key)
	for key in preload("res://code/column/launcher.gd").RACKS:
		await _probe(key)
	wear.close()
	print("Peak cursor offset ",delta," retreat ",peak)
	check(delta<.0001 and peak>.24,"hit tested against the displayed transform")
	print("END failures=",failures)
	quit(failures)
