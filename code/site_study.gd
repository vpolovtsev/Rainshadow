extends Node3D
# [FICTIONAL] Isolated F4 display. Work, damage stages and shortened preview
# timing have no connection to the wallet, ground ledger or live lots.
const Book=preload("res://code/book.gd")
const Passage=preload("res://code/hamlet/passage.gd")
const Rooms=preload("res://code/sim/quarters.gd")
const Joinery=preload("res://code/people/joinery.gd")
const Hoist=preload("res://code/hamlet/hoist.gd")
const Bags=preload("res://code/hamlet/quarters.gd")
const WIDE=[34.,29.,32.,35.,21.,18.,7.,14.,11.]
const HEIGHT=[3.65,2.21,2.72,2.86,1.5,.48,.34,.59,.61]
const BENCH=9
const CARRY=10
const STEPS=["Build","Ready","Fortify","Damage","Entry"]
const PURPOSE=["Command and income","Infantry production","Ground vehicle production","Air production",
	"Field control","Earthwork","Field obstacle","Wire obstacle","Heavy obstacle"]
var piece
var subject
var order=0
var phase=0
var porter=0
var dressing
var room
var rubble
var snow_floor
var structure
var bay=-.216
var fallen=false
var released=0
var detail_camera=false
var glass_point=Vector3.ZERO
var status=""
var span:Vector2
var construction_time=0.
var bags_time=0.
var return_clock=.0
var party
var people
var passage
var passage_tick=-1
var party_unit
var inside
const BEAT=60
const DEPART=BEAT*6
const PERIOD=BEAT*12
# The last wall falls at 5 s. Give the late dust a clear frame before
# the next cycle restores the room and its contact shadow.
const DAMAGE_CYCLE=13.5

# [FICTIONAL] K follows a complete wall, N visits the street models.
# Reuse the exact atlas, shelf survey and moving pieces from live play.
const Civic=preload("res://code/hamlet/scenery.gd")
const CIVIC=Civic.CIVIC
const STREET_NAMES=Civic.HOUSES
const FINISHES=["Brick","Plaster","Concrete","Sheet metal","Wood"]
var wall_key=""
var wall_title=""
var wall_spot
var wall_index=0
var wall_angle=.0
var wall_frame=24.

func _wall(game,origin:Vector2,heading:float):
	var hamlet=game.hamlet
	hamlet.chips.prepare(hamlet._material)
	wall_key="station%d"%order if wall_index==0 else CIVIC[wall_index-1]
	wall_title=subject.spec.name if wall_index==0 else STREET_NAMES[wall_index-1]
	piece=MeshInstance3D.new()
	piece.mesh=hamlet._model(wall_key)
	piece.material_override=hamlet._material
	hamlet.winter.place(piece,wall_key)
	if wall_index==0:
		var ratio=span/piece.mesh.get_meta("plot")
		piece.scale=Vector3(ratio.x,1.,ratio.y)
		piece.set_instance_shader_parameter(&"cloth",hamlet.COLORS[subject.faction])
	else: span=piece.mesh.get_meta("plot")
	piece.position=Vector3(origin.x,game.terrain.height(origin),origin.y)
	piece.rotation.y=heading
	add_child(piece)
	wall_spot=hamlet.chips.choose(piece,0,null,.0,true)
	var n=wall_spot.at.basis.z
	wall_angle=atan2(n.x,n.z)
	var box=piece.mesh.get_aabb()
	wall_frame=maxf(19.,maxf(1.842*span.length(),2.99*box.size.y))

func _wall_motion(game,t:float,clock:float):
	var store=game.hamlet.chips
	var part=floori(t/7.84)
	var beat=fposmod(t,7.84)
	if released!=part:
		released=part
		store.clear(piece)
	if beat>=.79 and not piece.has_meta(&"wall_losses"):
		store.apply(game.hamlet,piece,wall_spot,0,false,clock-beat+.79,false,part%3)
	var state="INTACT" if beat<.79 else ("FALLING" if beat<1.98 else "EXPOSED")
	status=FINISHES[wall_spot.kind].to_upper()+"    /    "+state+"    /    %d OF 3"%(1+part%3)

func setup(game,index:int,step:int,faction:int,base:Vector2,heading:float):
	order=index
	phase=step
	var spec=Book.BUILDINGS[index]
	span=spec.size
	subject={id=-300-index,building=true,air=false,kind=index,design=index,owner=0,team=0,
		pos=base,yaw=heading,faction=faction,hp=float(spec.hp),max_hp=float(spec.hp),spec=spec,
		progress=.02 if phase in [0,7,BENCH,CARRY] else 1.,queue=[],produced=0.,travel=0.,vel=Vector2.ZERO}
	if phase==8:
		_wall(game,base,heading)
		return
	piece=game.hamlet.spawn(subject,true)
	piece.position=Vector3(base.x,game.terrain.height(base),base.y)
	piece.rotation.y=heading
	add_child(piece)
	construction_time=clampf(spec.get("time",6.),3.,12.)
	# [FICTIONAL] The inspection pass slows down the build so individual
	# steps on the ladder and the two moving grips remain visible.
	if phase==7: construction_time=16.
	bags_time=clampf(Book.rules.fortification_time,2.,9.)
	if phase==1 and order in [1,2,3]: subject.queue=[0]
	if phase==2:
		room={id=subject.id,box=Rect2(base-span*.5,span),span=span,yaw=heading,facility=order,progress=0.}
		Rooms.frontage(room)
		dressing=Bags.new()
		add_child(dressing)
		dressing.contact.connect(game.atmos.mix.construction)
		dressing.steps.connect(game.atmos.crew_steps)
	if phase==5:
		# [FICTIONAL] Pick a ground-floor light above a ledge, or a
		# workshop side bay. The focus point comes from the actual surface.
		game.hamlet.glazing.prepare()
		var goal=[Vector3(5.5,1.8,-4.3),Vector3(-2.,1.8,-2.5),
			Vector3(-5.8,3.6,.0),Vector3(-7.,4.,-.6)][order]
		var gap=INF
		for bay in game.hamlet.glazing.frames["station%d"%order]:
			var point=bay.pose*Vector3(.5,.585,.0)
			if point.distance_squared_to(goal)<gap:
				gap=point.distance_squared_to(goal)
				glass_point=point
	if phase==3:
		if order<6:
			snow_floor=preload("res://code/hamlet/rubble.gd").new()
			snow_floor.field=game.terrain
			snow_floor.soft=game.hamlet.footing.soft
			snow_floor.snow=game.hamlet.footing.snow
		else:
			rubble=game.hamlet.footing.place(self,span,false,"station%d"%index,-10.,true)
			rubble.transform=Transform3D(Basis(Vector3.UP,heading).scaled_local(rubble.scale),piece.position)
			rubble.visible=false

	if phase in [4,6]:
		room={id=subject.id,box=Rect2(base-span*.5,span),span=span,yaw=heading,facility=order}
		Rooms.frontage(room)
		people=game._artists[0]
		var start=room.threshold+room.front*5.16
		var role=11 if phase==4 else 10
		party_unit={id=47,faction=faction,design=role,kind=0,spec=Book.unit(role,faction),yaw=heading+PI,
			door=start,pos=start,vel=Vector2.ZERO}
		party_unit.count=party_unit.spec.count
		party=people.spawn(party_unit)
		add_child(party)
		party.position=Vector3(start.x,game.terrain.height(start),start.y)
		party.rotation.y=heading+PI
		if phase==6:
			for person in party.members: person.hide()
			var reader=party.members[0]
			reader.sync_performance(fposmod(4.696-game._elapsed,6.4))
			inside=game.company.inhabited.open(game.hamlet,piece,reader)
			assert(inside)
			glass_point=inside.layout.center

func _pass(game,t:float,clock:float):
	var target=floori(t*BEAT+.00001)
	while passage_tick<target:
		passage_tick+=1
		var at=clock-t+float(passage_tick)/BEAT
		var beat=passage_tick%PERIOD
		if beat==0 or beat==DEPART:
			if inside:
				inside.close()
				inside=null
			if passage: passage.stop()
			for member in party.members:
				member.waiting=true
				member.visible=beat==0
			party.alignment=room.yaw+(PI if beat==0 else .0)
			passage=Passage.new()
			passage.begin(room,party,party_unit,piece,game.terrain,beat==0)
		var dt=1./BEAT if beat!=0 and beat!=DEPART else 0.
		if not passage.finished:
			passage.advance(dt,at,7.)
		elif beat<DEPART and order<4:
			if not inside: inside=game.company.inhabited.open(game.hamlet,piece,party.members[0])
			inside.pose(game.hamlet,dt,at,7.)
		elif beat>=DEPART:
			party.rotation.y=room.yaw
			party_unit.yaw=room.yaw
			people.pose(party,party_unit,game.terrain,dt,at,7.)
	var going_in=passage.traveling_in
	var total=party_unit.count
	if passage.finished: status="GARRISONED" if going_in else "OUTSIDE"
	else: status="%s    /    %d OF %d"%["ENTERING" if going_in else "LEAVING",passage.passed,total]

func can_focus():
	return phase in [0,2,4,5,6,7,8,BENCH,CARRY] or (phase==3 and order<4)

func _rise():
	var p=subject.progress
	return smoothstep(.129,.388,p)*(1.-smoothstep(.704,.903,p))

# [FICTIONAL] Ease past the front of the rail as the load comes in.
# Keep any manual orbit or zoom as an offset from this moving viewpoint.
func handoff_view():
	if not detail_camera or phase!=7: return .0
	var p=subject.progress
	return smoothstep(.398,.574,p)*(1.-smoothstep(.676,.796,p))

func frame_range():
	if phase==8: return maxf(1.911,wall_spot.r*4.864) if detail_camera else wall_frame
	if not detail_camera: return WIDE[order]
	if phase==2: return 4.68
	if phase==BENCH: return 2.97
	if phase==CARRY: return 3.76
	if phase==7: return lerpf(7.83,5.64,_rise())-1.98*handoff_view()
	if phase==6: return [3.36,3.17,3.71,4.09][order]
	if phase==5: return [4.78,4.45,5.36,6.06][order]
	if phase==4: return 7.3 if order in [0,1] else 9.25
	if phase==3: return [12.4,10.9,13.8,15.1][order]
	return 8.3 if order<5 else 5.8

# [FICTIONAL] In the closest crew view the lens rides with the working
# hand. The load mesh can be hidden after release, so the hand itself is
# the persistent point to follow. The bench tool remains visible.
func _course():
	return dressing.signs.get(room.id) if dressing and phase==2 else null

func wall_turn(distance_m:float):
	var decor=_course()
	if not decor or not detail_camera: return .0
	var face=decor.parts[porter*2].rotation.y
	# Orbit from the outer corner. Following a worker from the centre
	# would put the returning partner between this lens and the seam.
	var angle=1.414 if order in [2,3] else 1.682
	var arrival=smoothstep(-.408,-.221,room.progress-Bags.Props.HANDOFF[porter])
	angle-=.53*(1.-arrival)
	var close=1.-smoothstep(1.66,3.61,distance_m)
	angle+=close*(.53+.09*arrival)
	if order==3: angle+=close*(.095+.183*arrival)
	var yaw=face-subject.yaw-2.64+(-angle if porter==0 else angle)
	var reverse=PI-2.64+(.247 if porter==0 else -.247)
	return lerp_angle(yaw,reverse,(1.-close)*smoothstep(.0,1.53,return_clock))

# The carrier departs before the viewer resets. Settle the close camera
# on the course itself so that removing a worker never sweeps the lens.
func _load(distance_m:float) -> Vector3:
	var decor=_course()
	if not decor: return piece.position
	var block=decor.parts[porter*2]
	var at=block.global_transform*Bags.Props.seats[porter]
	var away=Vector3.FORWARD.rotated(Vector3.UP,block.rotation.y)
	var near=1.-smoothstep(1.65,3.91,distance_m)
	var finish=Bags.Props.HANDOFF[porter]
	var ahead=room.progress-finish
	var edge=block.global_basis.x.normalized()*(.183 if porter==1 else -.183)
	var end=at+away*.19*(1.-near)+Vector3.UP*.158*(1.-near)
	if return_clock>.0:
		# Hold the close view on the finished weave. At normal distance
		# pick up the same worker again and let the doorway come to rest.
		var door=Vector3(room.threshold.x,piece.global_position.y+1.232,room.threshold.y)
		var target=door
		if decor.returning:
			var who=decor.returning.crew.members[porter]
			var line=who.global_position+Vector3.UP*.921
			var gap=who.location.distance_to(room.threshold)
			if who.visible: target=door.lerp(line,smoothstep(.58,2.132,gap))
		return end.lerp(target,(1.-near)*smoothstep(.0,.684,return_clock))
	if not decor.delivery or ahead>.213: return end
	var who=decor.delivery.crew.members[porter]
	var follow=who.global_position-away*.164+Vector3.UP*(.919-.152*smoothstep(-.162,.04,ahead))
	var chest=who.rig.global_transform*who.rig.get_bone_global_pose(who.bones[2])
	var grip=(chest*who.gear.model.transform).origin
	# Hold the seam for a moment after contact, even when the worker
	# retracts both hands and the moving copy has already been hidden.
	grip=grip.lerp(at,smoothstep(.0,.042,ahead))
	grip+=(edge+away*.067-Vector3.UP*.058)*(1.-smoothstep(.034,.126,ahead))
	var target=follow.lerp(grip,near)
	return target.lerp(end,smoothstep(.021,.185,ahead))

func close_crew() -> bool:
	if phase==2: return detail_camera
	return detail_camera and phase in [BENCH,CARRY] and piece.worksite!=null

func hands_at(distance_m:float) -> Vector3:
	if phase==2 and detail_camera: return _load(distance_m)
	var base=mark()
	if not close_crew() or distance_m>=2.54: return base
	var who=piece.worksite.crew.members[1 if phase==BENCH else 0]
	var anchor=who.rig.global_transform*who.rig.get_bone_global_pose(who.bones[11])
	if phase==BENCH:
		var chest=who.rig.global_transform*who.rig.get_bone_global_pose(who.bones[2])
		anchor=chest*who.gear.model.transform
		var centre=anchor*Vector3(.0,.065,-.012)
		return base.lerp(centre,1.-smoothstep(1.38,2.54,distance_m))
	var patch=Joinery.FRAMES[1].inverse()*(Joinery.PATCH[1]-Joinery.PALMS[1])
	var centre=anchor*(patch*.83)
	return base.lerp(centre,1.-smoothstep(1.43,2.54,distance_m))

func carry_turn(distance_m:float) -> float:
	if phase!=CARRY or not close_crew() or distance_m>=2.54: return .0
	# From the rack the side camera sees only the elbow. Cross the
	# shoulder at a fixed offset from the chest as the carrier turns.
	# Keep the angle unwrapped during zoom, including the empty return.
	var who=piece.worksite.crew.members[0]
	var turn=angle_difference(subject.yaw+PI,who.heading)
	return (turn-2.724)*(1.-smoothstep(1.43,2.54,distance_m))

# [FICTIONAL] The close orbit can dip below normal head height. Raise it
# only if the line to the hands goes through one of the trestle tops.
func hand_clearance(aim:Vector3,eye:Vector3) -> Vector2:
	var near=1.-smoothstep(1.43,2.54,aim.distance_to(eye))
	var lift=.0
	if phase==2: return Vector2(.38,.0)
	if near>.0:
		var work=piece.worksite
		for desk in [work.stock,work.fitted]:
			var basis=desk.global_transform.affine_inverse()
			var a=basis*aim
			var b=basis*eye
			# Include the lens near plane, the spare stock and bench
			# fittings. Taper the clearance over the last hand width.
			for k in range(3,19):
				var t=k/18.
				var p=a.lerp(b,t)
				var edge=maxf(absf(p.x)-.774,absf(p.z-.114)-.292)
				var over=(1.-smoothstep(.0,.145,edge))*smoothstep(.11,.37,t)
				var top=.084 if desk.visible else .021
				lift=maxf(lift,(top-p.y)*over/t)
	return Vector2(lerpf(1.26,.31,near),minf(.719,lift)*near)

func mark():
	var point=piece.position
	if phase==8: return piece.transform*(wall_spot.at.origin if detail_camera else piece.mesh.get_aabb().get_center())
	if detail_camera:
		if phase in [BENCH,CARRY] and piece.worksite:
			var work=piece.worksite
			if phase==BENCH: return work.bench.global_transform*Vector3(.176,1.218,.172)
			# Follow the worker's stance instead of the bobbing head.
			var carrier=work.crew.members[0]
			return carrier.global_position+Vector3(.027,1.068,.144).rotated(Vector3.UP,subject.yaw)
		if phase in [5,6]: return piece.transform*glass_point
		if phase==7:
			var rise=_rise()
			var x=Hoist.X-1.285+1.285*rise
			var anchor=Vector3(x,1.174+1.756*rise+.232*handoff_view(),-span.y*.5-Hoist.FRONT+.392-.261*rise)
			return point+anchor.rotated(Vector3.UP,subject.yaw)
		# [FICTIONAL] Keep a fixed point just behind the opening while the
		# room opens, the edge becomes visible and the rest settles.
		if phase==4:
			var aim=room.threshold+room.front*1.53
			return Vector3(aim.x,point.y+1.14,aim.y)
		if phase==3:
			var edge=Vector3(bay*span.x,[2.26,1.93,2.68,2.97][order],-span.y*.30)
			return point+edge.rotated(Vector3.UP,subject.yaw)
		var offset=Vector3(-.66 if order<5 else 0.,1.03,-span.y*.5-1.32)
		if phase==2: return _load(frame_range())
		return point+offset.rotated(Vector3.UP,subject.yaw)
	return point+Vector3.UP*HEIGHT[order]

# [FICTIONAL] The F4 floor and its live pieces belong to this viewer alone.
# Never change a match plot, a hidden contact or a path while inspecting art.
func _restore(game):
	var town=game.hamlet
	town.chips.clear(piece)
	game.atmos.effects.billows.drift.clear()
	if is_instance_valid(rubble):
		rubble.hide()
		rubble.queue_free()
		rubble=null
	for key in [&"pieces_pile",&"held_panels",&"last_rupture"]:
		if piece.has_meta(key): piece.remove_meta(key)
	var edge=piece.get_node_or_null("TornCourses")
	if edge: edge.hide()
	piece.mesh=town._model("station%d"%order)
	piece.material_override=town._material
	piece.show()
	if piece.contact:
		piece.contact.texture_albedo=town._footprint
		piece.contact.show()
	town.winter.repair(piece)
	structure=null
	released=0

func _contact(model:String,cycle:int):
	var box=piece.mesh.get_meta("plot")
	# Vary the point of contact each time the viewer loops. Aim through
	# the real façade so projecting lintels and deep openings participate.
	var aim=Vector3(box.x*bay,[1.41,2.32,1.04,3.23][cycle%4],-box.y*.475)
	var graph=preload("res://code/sim/contacts.gd").fetch(model)
	var wall=graph.aim(aim+Vector3.FORWARD*4.,aim+Vector3.BACK*box.y,PackedByteArray())
	return wall if wall!=null else aim

func _damage(game,t:float,dt:float,clock:float):
	var beat=fposmod(t,DAMAGE_CYCLE)
	var cycle=floori(t/DAMAGE_CYCLE)
	var town=game.hamlet
	var breached=order<4 and beat>=2.1
	fallen=beat>=5.
	var step=2 if fallen else (1 if breached else 0)
	if step<released: _restore(game)
	var drift=game.atmos.effects.billows.drift
	drift.preview=snow_floor
	snow_floor.update(clock)
	var wear=1. if fallen else (.78 if breached else .53*smoothstep(.45,1.89,beat))
	subject.hp=subject.max_hp*(1.-wear)
	bay=[-.216,.328,-.381,.092][cycle%4]
	if not step:
		town.pose(piece,subject,dt)
	elif step!=released:
		var name_key="station%d"%order
		var start=clock-beat+(5. if fallen else 2.1)
		if not structure:
			structure=preload("res://code/sim/structure.gd").new(
				name_key,Vector3.ZERO,.0,piece.mesh.get_meta("plot"),hash([order,cycle]))
		var at=_contact(name_key,cycle) if not fallen else Vector3(0.,.91,.0)
		var cut=structure.cut(at,8. if fallen else 4.,fallen,step)
		if cut.is_empty(): return
		town.chips.clear(piece)
		if order<4: town.glazing.burst(self,piece,game.terrain,start,piece.damage,wear)
		piece.damage=wear
		piece.set_instance_shader_parameter(&"distress",wear)
		rubble=town.panels.scatter(self,piece,cut,start,snow_floor,false,1.,-1.,wear,town.COLORS[subject.faction])
		town._trace(piece.contact,cut,span)
		if cut.whole:
			piece.hide()
		else:
			piece.set_meta(&"last_rupture",start)
			town.panels.standing(piece,cut,town._material)
			town.winter.pin(piece,cut)
		drift.resettle(subject.pos,span.length()*.5,clock)
		released=step
	var settled=5.+(town.Pieces.Solver.COLUMNS-1)*town.Pieces.Solver.INTERVAL
	status="RUBBLE" if beat>=settled else ("COLLAPSE" if fallen else ("BREACH" if breached else "DAMAGE"))

func pose(game,t:float,dt:float,clock:float):
	if phase==3 and order<6:
		_damage(game,t,dt,clock)
		return
	if phase==8:
		_wall_motion(game,t,clock)
		return
	var e=subject
	match phase:
		BENCH,CARRY:
			# Hold just the building at a fixed stage while the two workers
			# repeat the same gestures, contacts and sounds as a live site.
			e.progress=.426
			var hand=fposmod(t,Joinery.CYCLE)
			if phase==BENCH: status="WORKBENCH    /    FOUR FASTENERS"
			else:
				var task="LIFT" if hand<1.39 else ("CARRY" if hand<3.975 else ("SET DOWN" if hand<5.642 else "RETURN"))
				status="TIMBER    /    "+task
		0,7:
			var fraction=fposmod(t,construction_time+2.4)/construction_time
			e.progress=clampf(fraction,.018,1.)
			status="CONSTRUCTION    %d%%"%floori(e.progress*100.) if fraction<1. else "SITE COMPLETE"
			if phase==7 and fraction<1.:
				var stage="ASSEMBLY"
				if fraction>=.106: stage="CLIMB"
				if fraction>=.36: stage="LIFT"
				if fraction>=.495: stage="GUIDING"
				if fraction>=.635: stage="SET DOWN"
				if fraction>=.684: stage="DESCENT"
				if fraction>=.91: stage="CLEARING"
				status="SCAFFOLD    /    "+stage
		1:
			e.produced=fposmod(t*.135,1.)
			status="READY    /    "+("SHELTER" if order<5 else "FIELDWORK")
		2:
			var cycle=fposmod(t,bags_time+10.1)
			return_clock=maxf(.0,cycle-bags_time)
			room.progress=minf(1.,cycle/bags_time)
			dressing.show_work(room,game.terrain,game.terrain.earth_revision)
			dressing.supply(room,game._artists[0],game.terrain,e.faction,2,dt,clock,game.camera.global_position,piece)
			status="FORTIFYING    %d%%"%floori(100.*room.progress) if room.progress<1. else "FORTIFIED"
			if detail_camera:
				var ahead=room.progress-Bags.Props.HANDOFF[porter]
				var action="CARRY" if ahead<-.18 else ("SET DOWN" if ahead<.03 else "CLEAR")
				if room.progress>=1.: action="RETURN" if _course().returning else "FORTIFIED"
				status="CREW %d   /   "%(porter+1)+action
		5:
			var beat=fposmod(t,6.8)
			var wear=.64*smoothstep(.62,3.81,beat)
			e.hp=e.max_hp*(1.-wear)
			status="WINDOWS    /    %d%% SITE DAMAGE"%roundi(wear*100.)
		6:
			inside.pose(game.hamlet,dt,clock,4.)
			status="OCCUPIED    /    "+("CROSSING" if inside.moving else ("READING" if inside.member.gear.focus>.52 else "AT REST"))
		4: _pass(game,t,clock)
		3:
			# The wire, obstacle and trap are small field props, with no
			# rooms, structural graph or detachable roof.
			var beat=fposmod(t,DAMAGE_CYCLE)
			fallen=beat>=5.
			e.hp=e.max_hp*(1.-.53*smoothstep(.45,1.89,beat))
			if fallen and not released:
				game.hamlet.footing.release(rubble,clock-beat+5.)
				piece.set_instance_shader_parameter("fall_time",clock-beat+5.)
			released=int(fallen)
			piece.set_instance_shader_parameter("demolish",fallen)
			piece.visible=beat<6.56
			rubble.visible=beat>5.15
			status="RUBBLE" if beat>=6.56 else ("COLLAPSE" if fallen else "DAMAGE")
	game.company.pose_site(piece,e,dt,t,game.camera.global_position)
