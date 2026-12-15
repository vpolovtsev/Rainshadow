extends Node3D
# [FICTIONAL] A temporary field for the F4 terrain catalogue. Geometry and
# settling use the game paths. No orders, exploration, effects log or income.
const Plate=preload("res://code/menu/plate.gd")
const Field=preload("res://code/terrain.gd")
const Chips=preload("res://code/atmos/fragments.gd")
const Wear=preload("res://code/aftermath.gd")
const RADII=[2.,4.,6.]
const Cover=preload("res://code/hamlet/cover_study.gd")
const Drive=preload("res://code/terrain/driving.gd")
const Steps=preload("res://code/terrain/strides.gd")
const Woods=preload("res://code/growth/tree_study.gd")
const MODES=["Intact","Single","Overlap","Patrol","Cover","Tracks","Boots","Pools","Trees"]
const POOLS=["Filling","Overlap","Wading","Wheels","Tracks"]
const LENSES=["Orbit","Rim","Plan","Soil"]
const TILT=[.36,.157,1.47,.286]
const HEALTH=["READY","SCUFFED","DAMAGED","HEAVY WEAR","WRECK"]
static var _icons:Texture2D
var desk
var field
var chips
var model
var rows
var wood
var species=0
var wood_phase=""
var edging=0
var gear=0
var gait=0
var pool_case=0
var water_reading=-1
var drive
var tracks
var subject
var source
var shapes=[]
var sizes=[]
var modes=[]
var lenses=[]
var again
var next
var widgets=[]
var profile=-1
var size_id=1
var mode=1
var lens=0
var condition=0
var center=Vector2.ZERO
var centers=PackedVector2Array()
var bearing=0.
var rim=Vector2.ZERO
var soil_target=Vector2.ZERO
var soil_index=-1
var soil_bearing=.0
var roots=false
var clock=0.
var second=false
var depth=0.
var high=0.
var count=0
var cuts:Array[Vector3]=[]

func controls(study):
	desk=study
	var panel=study.panel
	var start=panel.get_child_count()
	panel.heading(261,"Ground shape","LEFT  /  RIGHT")
	if not _icons:
		var art=Image.create_from_data(384,384,false,Image.FORMAT_RGB8,FileAccess.get_file_as_bytes("res://assets/terrain/forms-guide.bin"))
		art.generate_mipmaps()
		_icons=ImageTexture.create_from_image(art)
	for k in 16:
		var rect=Rect2(18+(k%8)*42,284+(k/8)*42,38,38)
		var button=panel.key(rect,"",select.bind(k),Plate.CHOICE)
		var relief=AtlasTexture.new()
		relief.atlas=_icons
		relief.region=Rect2((k%4)*96,(k/4)*96,96,96)
		relief.filter_clip=true
		button.relief_icon=relief
		button.tooltip_text="Ground shape %02d"%(k+1)
		button.accessibility_name=button.tooltip_text
		shapes.append(button)
	var first_row=panel.strip(Rect2(18,369,332,29),MODES.slice(0,3)+[MODES[7]],_relief)
	modes=first_row.slice(0,3)
	modes.append_array(panel.strip(Rect2(18,402,332,29),MODES.slice(3,7)+[MODES[8]],_detail))
	modes.insert(7,first_row[3])
	sizes=panel.strip(Rect2(18,435,332,30),["2 m radius","4 m radius","6 m radius"],radius)
	lenses=panel.strip(Rect2(18,469,332,30),LENSES,angle)
	again=panel.key(Rect2(18,503,164,32),"Replay",replay,Plate.BUTTON,"R")
	next=panel.key(Rect2(186,503,164,32),"Next",advance,Plate.BUTTON,"D")
	widgets=panel.get_children().slice(start)
	display(false)

func _relief(k): choose(7 if k==3 else k)
func _detail(k): choose(8 if k==4 else 3+k)
func _walking(): return mode==6 or (mode==7 and pool_case==2)
func _ford(): return mode==7 and pool_case>=3
func _running_gear(): return pool_case-3 if _ford() else gear
func _double(): return mode==2 or (mode==7 and pool_case==1)

func display(active):
	for widget in widgets: widget.visible=active

func _choices():
	for i in shapes.size(): shapes[i].set_choice(i==profile)
	for i in modes.size(): modes[i].set_choice(i==mode)
	for i in sizes.size(): sizes[i].set_choice(i==size_id)
	for i in lenses.size():
		lenses[i].caption=Woods.CAMERAS[i] if mode==8 else LENSES[i]
		if mode==8 and species>=5:
			if i==1: lenses[i].caption="Near"
			if i==3: lenses[i].caption="Follow"
		lenses[i].set_choice(i==lens,i==3 and not fourth_view())
	next.caption=("Reset" if condition==4 else "Damage") if mode==3 else "Next"
	if mode==4: next.caption=Cover.TYPES[(edging+1)%3]
	if mode==5: next.caption=Drive.LABELS[1-gear]
	if mode==6: next.caption=Steps.LABELS[1-gait]
	if mode==7: next.caption=POOLS[(pool_case+1)%POOLS.size()]
	if mode==8: next.caption=Woods.NAMES[Woods.ORDER[(species+1)%Woods.ORDER.size()]]
	for button in widgets: button.focus_mode=Control.FOCUS_NONE

# Use the normal signed coordinate hash. Select the closest instance of each
# surface to the same point used by the soil inspection sequence.
func locate(at:Vector2):
	var ranks=PackedFloat32Array()
	ranks.resize(16)
	ranks.fill(INF)
	centers.resize(16)
	for z in range(-12,13):
		for x in range(-12,13):
			var point=at+Vector2(x,z)*.125
			var tag=Field._variant(Vector4(point.x,point.y,0.,0.))&15
			var distance=x*x+z*z
			if distance<ranks[tag]:
				ranks[tag]=distance
				centers[tag]=point
	if profile<0: profile=Field._variant(Vector4(at.x,at.y,0.,0.))&15

func start():
	var g=desk.game
	source=g.terrain
	if source._work_dirty: source._publish_stamps()
	var front=-desk.stage.starts[0].normalized()
	locate(desk.stage.starts[0]+front*37.+front.orthogonal()*13.)
	bearing=desk.stage.home_yaw+2.51
	g.atmos.present(desk.stage,{})
	_rebuild()
	angle(lens)
	g.cue("ui")

func _clear():
	if drive:
		if drive is Steps and drive.sound: drive.sound.stop_steps()
		tracks.clear()
		if is_instance_valid(field): field.ruts=null
		if is_instance_valid(source): source.ruts.activate()
		drive=null
	for node in [wood,rows,model,chips,field]:
		if is_instance_valid(node):
			node.hide()
			node.queue_free()
	field=null
	wood=null
	wood_phase=""
	rows=null
	subject=null
	model=null
	chips=null

func release():
	if not source: return
	_clear()
	if is_instance_valid(source):
		source._publish_stamps()
	source=null

func _exit_tree():
	release()

func select(k):
	profile=k
	_rebuild()

func choose(k):
	mode=k
	condition=0
	_rebuild()

func radius(k):
	size_id=k
	_rebuild()

func has_bank(): return mode in [1,2]
func fourth_view(): return has_bank() or mode==8

func angle(k):
	if k==3 and not fourth_view(): return
	lens=k
	desk.zoom=1.
	desk.theta=0.
	desk._reframe=true
	desk.game.camera.elevation=TILT[k]
	_choices()
	if field and fourth_view(): _readout()

func replay():
	_rebuild()

func advance():
	if mode==8:
		species=(species+1)%Woods.ORDER.size()
		_rebuild()
		return
	if mode==7:
		pool_case=(pool_case+1)%POOLS.size()
		_rebuild()
		return
	if mode==6:
		gait=1-gait
		_rebuild()
		return
	if mode==5:
		gear=1-gear
		_rebuild()
		return
	if mode==4:
		edging=(edging+1)%Cover.TYPES.size()
		_rebuild()
		return
	if mode<3:
		choose(mode+1)
		return
	if condition==4:
		choose(3)
		return
	condition+=1
	_damage()
	_readout()
	_choices()
	desk._reframe=true

func _damage():
	subject.strikes=condition
	subject.hp=subject.max_hp*Wear.PREVIEW_HEALTH[condition]
	if condition==4:
		desk.game.company.damage.wreck(model,subject)
		model.rest_on(field)
		if desk.playback==0: model.fall(10.)
		desk.game.atmos.wreck_preview(model,desk.playback!=0)
	else:
		desk.game.company.damage.apply(model,subject)

func _patrol():
	var scene=desk.stage
	scene.players[0].faction=desk.faction
	var origin=center+Vector2(4.12,3.14)*(RADII[size_id]/4.)
	var entry=scene.create(scene.players[0],13,false,origin,-.66)
	scene.entities.erase(entry.id)
	subject=entry.duplicate()
	subject.id=27
	model=desk.game._artists[subject.kind].spawn(subject)
	add_child(model)
	model.position=Vector3(origin.x,field.height(origin),origin.y)
	model.rotation.y=subject.yaw
	model.place(subject,field,0.,4.)
	_damage()

func _drive():
	var scene=desk.stage
	scene.players[0].faction=desk.faction
	var role=Steps.ROLE if _walking() else Drive.ROLES[_running_gear()]
	var entry=scene.create(scene.players[0],role,false,center,0.)
	scene.entities.erase(entry.id)
	subject=entry.duplicate()
	subject.id=27
	model=desk.game._artists[subject.kind].spawn(subject)
	add_child(model)
	if not tracks: tracks=Field.Ruts.new()
	field.ruts=tracks
	tracks.companions=source.ruts.companions
	tracks.bind(field._surface)
	chips.crumbs.instant=desk.playback==0
	if _walking():
		drive=Steps.new()
		drive.chips=chips
		drive.arrange(field,subject,model,desk.game._artists[subject.kind],center,-scene.starts[0],
				RADII[size_id],2 if mode==7 else desk.Book.weather(scene.cfg),0 if mode==7 else gait,
				desk.game._elapsed,desk.playback!=0 and desk.game.gfx.quality>0,mode==7)
		if desk.playback==0: drive.settle()
		else: drive.sound=desk.game.atmos.mix
		return
	drive=Drive.new()
	drive.chips=chips
	drive.origin_time=desk.game._elapsed
	if desk.game.gfx.quality>0 and desk.playback!=0:
		drive.spray=preload("res://code/atmos/spray.gd").new()
		field.add_child(drive.spray)
	drive.arrange(field,subject,model,center,-scene.starts[0],RADII[size_id],
			2 if _ford() else desk.Book.weather(scene.cfg),_ford())
	if desk.playback==0: drive.advance(Drive.DURATION+1.,true,true)

func rain_settings():
	if not field or not field.rain: return
	var settings=desk.game.gfx
	var tier=maxi(1,settings.quality) if mode==7 else settings.quality
	field.rain.quality(tier,settings.quality>0 and settings.reflections>0)

func _rebuild():
	_clear()
	desk.game.atmos.effects.billows.clear()
	center=centers[profile]
	field=Field.new()
	add_child(field)
	field.study_from(source)
	water_reading=-1
	if mode==7:
		# Standalone review of a soaked bed, even in a dry deployment.
		# Only this small sample gets water when Fast is selected.
		field.collect_rain()
		rain_settings()
	chips=Chips.new()
	add_child(chips)
	chips.setup(field)
	chips.billows=desk.game.atmos.effects.billows
	clock=0.
	second=false
	cuts.clear()
	depth=0.
	high=0.
	count=0
	soil_index=-1
	soil_target=center
	roots=false
	if lens==3 and not fourth_view():
		lens=1
		desk.zoom=1.
		desk.theta=.0
	rim=center
	if mode==8:
		wood=Woods.new()
		add_child(wood)
		wood.prepare(desk.game,field,center,RADII[size_id],bearing,species)
		if desk.playback==0: _break_tree(desk.game._elapsed)
	elif mode==4:
		rows=Cover.new()
		add_child(rows)
		rows.arrange(field,desk.game.hamlet._material,center,RADII[size_id],bearing-.32,edging)
		if desk.playback==0: _break_line(desk.game._elapsed)
	elif mode>0: _cut(center,RADII[size_id],desk.game._elapsed)
	if _double() and desk.playback==0: _overlap(desk.game._elapsed)
	field._publish_stamps()
	if field.rain:
		field.rain.resolve(_water_eye(),desk.playback==0 or mode in [3,5,6] or _walking() or _ford())
	if mode==3: _patrol()
	if mode==5 or _walking() or _ford(): _drive()
	desk.game.camera.setup(field,desk.stage,false)
	desk.game.camera.follows=true
	desk.game.camera.elevation=TILT[lens]
	desk._reframe=true
	_choices()
	_readout()

func _cut(p:Vector2,r:float,when:float):
	field.stamp(p,r,minf(1.21,r*.228))
	if count: chips.resettle(p,r)
	chips.scatter(p,r,"earth",when,desk.game.gfx.quality,desk.playback==0 or mode in [3,5,6,7])
	if desk.playback!=0 and mode in [1,2,4,8]:
		desk.game.atmos.effects.billows.loft(field,p,r,when)
	count+=chips.patches.back().offsets.size()
	# Overlap can erase the previous high point. Always aim the rim
	# camera at surviving relief and report the combined ground.
	cuts.append(Vector3(p.x,p.y,r))
	depth=0.
	high=0.
	rim=center
	for cut in cuts:
		_measure(Vector2(cut.x,cut.y),cut.z)
	if has_bank() and cuts.size()==1: _find_soil(chips.patches.front(),r)

# [FICTIONAL] Use a real piece from the first landing. Keep its bearing
# through an overlapping cut and replay. Prefer the intact shoulder away
# from the second opening so the camera doesn't jump or look through dirt.
func _find_soil(batch,radius_m:float):
	var best=-INF
	soil_target=rim
	for i in batch.offsets.size():
		var offset:Vector3=batch.offsets[i]
		var delta=Vector2(offset.x,offset.z)
		var range_fraction=delta.length()/radius_m
		if range_fraction<.78 or range_fraction>1.43: continue
		var size=batch.bases[i].y.length()
		var planted=batch.has("turf") and batch.turf.slots.has(i)
		if size<.064 and not planted: continue
		var p=batch.center+delta
		var rise=field.height(p)-source.height(p)
		var position_bias=delta.normalized().dot(Vector2(.855,-.518))
		# A thicker root ball remains readable against the bright lip.
		var rank=rise*1.05+size*3.64+position_bias*.176-absf(1.-range_fraction)
		if mode==2 and position_bias<.06: rank-=1.64
		if planted: rank+=1.31
		if rank>best:
			best=rank
			soil_target=p
			soil_index=i
			roots=planted
	var direction=soil_target-center
	soil_bearing=atan2(direction.x,direction.y)

func _measure(p:Vector2,r:float):
	depth=maxf(depth,source.height(p)-field.height(p))
	for j in 72:
		var heading=Vector2.from_angle(TAU*j/72.)
		for step in [.9,.99,1.08]:
			var q=p+heading*r*step
			var height=field.height(q)-source.height(q)
			if height>high:
				high=height
				rim=q

func _break_tree(when:float):
	_cut(center,RADII[size_id],when)
	wood.start(when,desk.playback==0)

func _break_line(when:float):
	var radius=RADII[size_id]
	_cut(center,radius,when)
	rows.break_line(center,radius,clock,desk.playback==0)
	count+=rows.toppled.pieces.size()
	for pile in rows.rubble:
		chips.scatter_deposit(pile,when,desk.game.gfx.quality,desk.playback==0)
		count+=chips.patches.back().offsets.size()
	rows.rubble.clear()

func _overlap(when:float):
	second=true
	_cut(center+Vector2(-.81,.49)*RADII[size_id],RADII[size_id]*.87,when)

func _water_eye():
	return Vector3(center.x,field.height(center)+2.,center.y)

func _water_label():
	var reading=roundi(field.rain.depth_at(center)*100.)
	if reading==water_reading: return
	water_reading=reading
	desk.panel.fit_line(desk.stats,"CENTER %d cm    /    RADIUS %d m"%[reading,RADII[size_id]])

func _readout():
	var card=desk.panel
	card.fit_line(desk.nameplate,desk.Book.title(13,desk.faction) if mode==3 else "Ground shape %02d"%(profile+1))
	card.fit_line(desk.stats,"CUT %.2f m   /   RIM +%.2f m"%[depth,high])
	card.fit_line(desk.ratings,"%s  /  %d LOOSE PIECES"%[MODES[mode].to_upper(),count])
	card.fit_line(desk.pace_line,"SHAPE %02d  /  %s"%[profile+1,HEALTH[condition]] if mode==3 else "RADIUS %d m   /   C  CAMERA"%RADII[size_id])
	if lens==3:
		card.fit_line(desk.pace_line,"GRASS AND ROOTS   /   R  REPLAY" if roots else "EXPOSED SOIL   /   R  REPLAY")
	if wood:
		wood_phase=wood.current()
		card.fit_line(desk.nameplate,"Trees   /   "+Woods.NAMES[wood.tree.kind])
		card.fit_line(desk.ratings,"%s    /    HEIGHT %.2f m"%[wood_phase,wood.tree.height])
		card.fit_line(desk.pace_line,"D  NEXT TYPE    /    R  REPLAY")
	if rows:
		card.fit_line(desk.nameplate,Cover.TYPES[edging])
		var spans=rows.line.seen
		card.fit_line(desk.ratings,"%d / %d STANDING   /   %d LOOSE PIECES"%[spans.count(1),spans.size(),count])
		card.fit_line(desk.pace_line,"D  NEXT TYPE    /    R  REPLAY")
	if mode==7:
		card.fit_line(desk.nameplate,"Rainwater  /  "+POOLS[pool_case])
		water_reading=-1
		_water_label()
		if _ford():
			card.fit_line(desk.ratings,desk.Book.title(Drive.ROLES[_running_gear()],desk.faction))
		else:
			card.fit_line(desk.ratings,"FOOTPRINTS    /    %d"%drive.touched if drive else "CUTS    /    %d"%cuts.size())
		card.fit_line(desk.pace_line,"D   %s    /    R   REPLAY"%POOLS[(pool_case+1)%POOLS.size()].to_upper())
	elif drive and mode==6:
		card.fit_line(desk.nameplate,desk.Book.title(Steps.ROLE,desk.faction))
		card.fit_line(desk.stats,"LEFT %d    /    RIGHT %d"%[drive.left,drive.right])
		card.fit_line(desk.ratings,"%s    /    %d FOOTPRINTS"%[Steps.LABELS[gait].to_upper(),drive.touched])
		card.fit_line(desk.pace_line,"D  CHANGE PACE    /    R  REPLAY")
	elif drive:
		card.fit_line(desk.nameplate,desk.Book.title(Drive.ROLES[gear],desk.faction))
		card.fit_line(desk.stats,"LEFT %.1f m   /   RIGHT %.1f m"%[drive.left,drive.right])
		card.fit_line(desk.ratings,"PRINT WIDTH %.2f m   /   %s"%[model.imprint_width,Drive.LABELS[gear].to_upper()])
		card.fit_line(desk.pace_line,"D  CHANGE VEHICLE    /    R  REPLAY")
	card.fit_line(desk.help,"DRAG Orbit  WHEEL Zoom  C View  F3 Clean")

func frame_range():
	if wood: return wood.distance(lens)
	if lens==3: return 1.92
	if drive and _walking(): return [7.3,2.42,16.+(0. if mode==7 else 6.*gait)][lens]
	if drive:
		return [16.4 if _running_gear()==0 else 20.5,5.4,31.+RADII[size_id]*1.52][lens]
	if lens==1: return 7.6 if mode in [3,4] else 4.9
	var wide=RADII[size_id]*[3.52,1.,5.14][lens]
	if rows: return maxf(14.,wide+4.3)
	return maxf(10.,wide+(6.7 if mode==3 else (4. if mode==2 else 0.)))

func view(dt:float,real_dt:float):
	clock+=dt
	if mode==3 and condition==4: model.fall(dt)
	var app=desk.game
	var cam=app.camera
	if field.rain:
		field.rain.advance(_water_eye(),dt)
		if mode==7: _water_label()
	if drive and not drive.finished:
		var n=drive.touched
		drive.advance(dt)
		if n!=drive.touched: _readout()
	if wood:
		if not wood.tree.started and clock>=Woods.WAIT:
			_break_tree(app._elapsed+dt)
			field._publish_stamps()
		wood.update_at(app._elapsed+dt,cam.global_position)
		if wood.current()!=wood_phase: _readout()
	if rows:
		if not rows.broken and clock>=1.12:
			_break_line(app._elapsed+dt)
			field._publish_stamps()
			_readout()
		rows.toppled.update(clock)
	if _double() and not second and clock>=(5.4 if mode==7 else 1.32):
		_overlap(app._elapsed+dt)
		if field.rain: field.rain.resolve(_water_eye())
		field._publish_stamps()
		_readout()
	var moving=app.gfx.motion and desk.playback>0
	cam.range_m=frame_range()*desk.zoom
	cam.bearing=bearing+desk.theta
	var target=center
	var lift=.54
	if _double(): target+=Vector2(-.32,.19)*RADII[size_id]
	if rows: target=center.lerp(rows.origin,.52)
	if mode==3:
		target=target.lerp(subject.pos,.55)
		lift=.98
	if lens==1:
		target=rim if mode!=3 else subject.pos
		lift=.085 if mode!=3 else 1.11
		if mode==3: cam.bearing=subject.yaw+1.94+desk.theta
		if rows:
			target=rows.focus
			lift=.65+source.height(target)-field.height(target)
	if lens==3:
		target=soil_target
		lift=.065
		cam.bearing=soil_bearing+desk.theta
	if mode==7 and lens==1:
		target=center
		lift=.21+field.rain.depth_at(target)
	if drive and _walking():
		if lens==1:
			target=drive.behind()
			cam.bearing=atan2(-drive.axis.x,-drive.axis.y)+.82+desk.theta
			lift=.156+(field.rain.depth_at(target) if mode==7 else .0)
		elif lens==2:
			target=drive.point(0.)
			cam.bearing=atan2(drive.axis.y,-drive.axis.x)+desk.theta
			lift=.27
		else:
			target=drive.walker.location
			cam.bearing=atan2(drive.axis.x,drive.axis.y)+.91+desk.theta
			lift=.97
	elif drive:
		if lens==1:
			target=drive.behind()
			cam.bearing=atan2(-drive.axis.x,-drive.axis.y)+.47+desk.theta
			lift=.12
			if _ford():
				var lead=drive.point(clampf((subject.pos-center).dot(drive.axis)-model.back_station,-drive.reach,drive.reach))
				target=target.lerp(lead,.74)
				cam.bearing+=.49
				lift+=field.rain.depth_at(target)+.148
		elif lens==2:
			target=drive.point(0.)
			lift=.42
		else:
			target=drive.behind().lerp(subject.pos,.69)
			lift=.81
	if wood:
		var spot=wood.aim(lens)
		target=Vector2(spot.x,spot.z)
		lift=spot.y-(field.height(target) if lens in [1,3] else source.height(target))
		cam.bearing=bearing+desk.theta+(.34 if lens==1 else .0)
	var offset=0. if desk.clean else cam.next_range(real_dt,moving)*.105
	var aim=target-Vector2(cos(cam.bearing),-sin(cam.bearing))*offset
	var altitude=field.height(target) if lens in [1,3] else source.height(target)
	cam.frame_at(aim,altitude+lift-field.height(aim),false)
	cam.view(real_dt,false,moving,false,app.gfx.quality)
