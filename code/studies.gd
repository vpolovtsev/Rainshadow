extends Node3D
# [FICTIONAL] Poses, appearance, damage and motion use authored game behavior.

# The field catalogue has its own roster. Posing any number of subjects here
# cannot place one in the player's match or change production or scouting.
const Book = preload("res://code/book.gd")
const Plate = preload("res://code/menu/plate.gd")
const EarthStudy=preload("res://code/earth_study.gd")
const SiteStudy=preload("res://code/site_study.gd")
const RANGES = [8.3,8.3,18.7,22.,2.45,4.3,1.69,35.,36.,15.5]
const TURNS = [8.6,8.6,8.6,8.6,31.,67.,8.6,142.,59.,8.6]
const AIR_PACE = [0.,0.,0.,0.,8.5,19.5,8.2,57.,19.,0.]
var game
var model
var stage
var actor
var lens_key
var panel = Plate.new("FIELD  /  MODEL STUDIES",688)
var forces = []
var roles = []
var modes = []
var categories=[]
var steps=[]
var focus_key
var replay_key
var help
# [FICTIONAL] Pace changes the private acting circuit only.
const FOOT_MODES=["Auto","Walk","Run","Rest"]
var fall_study
var shot_key
var brace_key
var brace_index=0
var playback_note
var fall_key
var stride_key
var stride_mode=0
var drill_key
var drill=false
var low_key
var low_walk=false
var firing=false
var gun_view=false
var rack_view=-1
var transit_lead=.0
var foot_speed=-1.
var gear_key
var gear_mode=false
var pack_key
var pack_mode=false
var portrait_key
var member_key
var member_index=-1
# [FICTIONAL] Camera plane offset relative to the same moving person.
var crop=Vector2.ZERO
var shifting=false
var shift_travel=.0
var tyre_key
var tyre_view=-1
var tracked_keys=[]
var windscreen_key
var lamp_key
var lamp_view=0
var lamp_side=0
var lamp_clock=.0
var action_key
var windscreen=false
const Tandem=preload("res://code/flight/lenses.gd")
var aviation=0
var lifting=false
var driver_view=0
var seat_turn=Vector2.ZERO
var seat_zoom=1.
var pane_pose:Vector3
var glass_hint
var side=1.
var squad_hint
var site_mode=false
var earth_mode=false
var earth
var site_index=2
var next_wall
var next_crew
var hand_key
var wall_help
var wall_index=0
var porter=0
var phase=0
var site
var preview_wear=0
var descent
var wrecked=false
var cabin=false
var panel_index=-1
var exterior:Vector3
var nameplate
var stats
var ratings
var pace_line
var shell = 0
var faction = 0
var role = 0
var playback = 2
var stream = 0.
var theta = 0.
var zoom = 1.
var rotating = false
var clean = false
var did_pose = false
var provider
var _start = Vector2.ZERO
var _forward = Vector2.ZERO
var _right = Vector2.ZERO
var _reframe = true

func setup(app):
	game = app
	_controls()
	faction = app.cfg.faction
	stage = game._libraries["match"].new()
	stage.setup(app.sim.cfg)
	game.company.visible = false
	_change()

func _controls():
	var layer = CanvasLayer.new()
	layer.layer = 7
	add_child(layer)
	layer.add_child(panel)
	categories=panel.strip(Rect2(18,88,332,29),["Units","Structures","Terrain"],_section)
	forces = panel.strip(Rect2(18,122,332,36),Book.FACTIONS,_force)
	nameplate = panel.label(Rect2(18,164,332,35),"",25,Plate.PAPER)
	stats = panel.label(Rect2(18,196,332,20),"",12,Plate.MINT,true)
	ratings = panel.label(Rect2(18,215,332,20),"",12,Plate.SECONDARY,true)
	pace_line = panel.label(Rect2(18,234,332,18),"",12,Plate.SECONDARY,true)
	panel.rules.append(255)
	for i in Book.UNITS.size():
		var spec = Book.UNITS[i]
		var cell = Rect2(18+(i%2)*168,265+floori(i/2.)*34,164,32)
		var key = panel.key(cell,spec.name,_role.bind(i),Plate.CHOICE)
		key.focus_mode = Control.FOCUS_NONE
		if Book.CHASSIS[i] in [7,8]: key.mouse_entered.connect(_prepare_card.bind(i))
		roles.push_back(key)
	steps=panel.strip(Rect2(18,445,332,35),SiteStudy.STEPS,_phase)
	steps.append(panel.key(Rect2(186,401,66,32),"Windows",_phase.bind(5),Plate.CHOICE))
	steps.append(panel.key(Rect2(254,401,52,32),"Room",_phase.bind(6),Plate.CHOICE))
	steps.append(panel.key(Rect2(308,401,42,32),"Lift",_phase.bind(7),Plate.CHOICE))
	steps.append(panel.key(Rect2(18,601,134,26),"Wall finish",_phase.bind(8),Plate.CHOICE,"K"))
	steps.append(panel.key(Rect2(158,601,94,26),"Bench",_phase.bind(SiteStudy.BENCH),Plate.CHOICE,"J"))
	steps.append(panel.key(Rect2(256,601,94,26),"Carry",_phase.bind(SiteStudy.CARRY),Plate.CHOICE,"B"))
	steps[SiteStudy.BENCH].tooltip_text="Repeat the workbench animation in close-up."
	steps[SiteStudy.CARRY].tooltip_text="Follow the timber from rack to bench."
	wall_help=panel.label(Rect2(158,601,192,26),"",12,Plate.SECONDARY,true)
	next_wall=panel.key(Rect2(158,601,192,26),"Next wall",_wall_cycle,Plate.BUTTON,"N")
	replay_key=panel.key(Rect2(18,488,164,36),"Replay",_restart,Plate.BUTTON,"R")
	focus_key=panel.key(Rect2(186,488,164,36),"Detail",_focus,Plate.BUTTON,"C")
	next_crew=panel.key(Rect2(186,488,80,36),"Next",_wall_cycle,Plate.BUTTON,"N")
	hand_key=panel.key(Rect2(270,488,80,36),"Hands",_hands,Plate.BUTTON,"H")
	next_crew.accessibility_name="Next worker"
	next_crew.tooltip_text="Follow the other worker at the same moment."
	hand_key.accessibility_name="Follow the sandbag"
	hand_key.tooltip_text="Move in to the hands or back to the returning worker."
	steps[2].tooltip_text="Watch the crew fortify this building. Press P to follow a worker."
	earth=EarthStudy.new()
	add_child(earth)
	earth.controls(self)
	playback_note=panel.heading(545,"Playback","F9 DAYLIGHT   SPACE")
	shot_key=panel.key(Rect2(261,539,89,25),"Fire",_fire_rifle,Plate.BUTTON,"K")
	shot_key.accessibility_name="Rifle fire"
	shot_key.tooltip_text="Stop, shoulder the rifle and fire once. Space releases a held shot. M resumes the walk."
	brace_key=panel.key(Rect2(175,539,82,25),"Brace",_brace,Plate.BUTTON,"B")
	brace_key.accessibility_name="Show balance recovery"
	brace_key.tooltip_text="Watch the selected member regain balance. B cycles recorded takes. Try it standing or walking."
	fall_key=panel.key(Rect2(99,539,72,25),"Fall",_wear,Plate.BUTTON,"D")
	fall_key.accessibility_name="Fall study"
	fall_key.tooltip_text="Follow a member falling. D cycles eight landings. R replays. M returns."
	modes = panel.strip(Rect2(18,567,332,31),["Freeze","Half speed","Live"],_rate)
	low_key=panel.key(Rect2(222,567,54,31),"Low",_crouch,Plate.BUTTON,"U")
	low_key.accessibility_name="Crouched walk"
	low_key.tooltip_text="Lower into cover, walk, pause and rise. Press U again to leave."
	drill_key=panel.key(Rect2(278,567,72,31),"Drill",_drill,Plate.BUTTON,"V")
	help=panel.label(Rect2(18,600,332,26),"",12,Plate.SECONDARY,true)
	portrait_key=panel.key(Rect2(18,601,66,26),"Face",_focus,Plate.BUTTON,"C")
	pack_key=panel.key(Rect2(87,601,66,26),"Pack",_pack,Plate.BUTTON,"G")
	gear_key=panel.key(Rect2(156,601,66,26),"Kit",_hands,Plate.BUTTON,"H")
	member_key=panel.key(Rect2(225,601,58,26),"Next",_restart,Plate.BUTTON,"R")
	stride_key=panel.key(Rect2(286,601,64,26),"Auto",_stride,Plate.BUTTON,"M")
	stride_key.tooltip_text="Cycle automatic pace, walk, run and rest. Space freezes playback."
	windscreen_key=panel.key(Rect2(18,601,74,26),"Glass",_front_action,Plate.BUTTON,"W")
	lamp_key=panel.key(Rect2(96,601,80,26),"Lights",_lamp_action,Plate.BUTTON,"L")
	tyre_key=panel.key(Rect2(180,601,74,26),"Tyres",_wheel_view,Plate.BUTTON,"Y")
	tyre_key.tooltip_text="Follow a wheel. Press R for the next one or D to see damage."
	action_key=panel.key(Rect2(258,601,92,26),"Damage",_glass_action,Plate.BUTTON,"D")
	tracked_keys=[
		panel.key(Rect2(18,601,82,26),"Tracks",_wheel_view,Plate.BUTTON,"Y"),
		panel.key(Rect2(180,601,79,26),"Replay",_restart,Plate.BUTTON,"R"),
		panel.key(Rect2(262,601,88,26),"Damage",_wear,Plate.BUTTON,"D"),
		panel.key(Rect2(103,601,74,26),"Gun",_gun_view,Plate.BUTTON,"H")]
	panel.rules.append(629)
	lens_key=panel.key(Rect2(18,639,150,36),"Lens",_lens,Plate.BUTTON,"O")
	_lens_caption()
	panel.key(Rect2(174,639,176,36),"Deployment",_back,Plate.PRIMARY,"F4")
	for k in panel.get_children(): k.focus_mode = Control.FOCUS_NONE
	get_viewport().size_changed.connect(_resize)
	_resize()

func _lens_caption():
	var fast=game.gfx.quality==0
	lens_key.caption="Lens  "+("Clear" if fast else game.Optics.NAMES[game.gfx.optics])
	lens_key.disabled=fast
	lens_key.tooltip_text="Fast keeps the lens clear." if fast else "Cycle Clear, Field and Cinema. Also available in F5 options."

func _lens():
	game.action("cycle_optics")
	_lens_caption()

func _tracked():
	return not (site_mode or earth_mode) and role in [2,3]

func _choices():
	earth.display(earth_mode)
	for i in categories.size(): categories[i].set_choice(i==(2 if earth_mode else int(site_mode)))
	for i in forces.size(): forces[i].set_choice(i==faction)
	for i in roles.size():
		roles[i].visible=not earth_mode and (not site_mode or i<Book.BUILDINGS.size())
		if roles[i].visible:
			var title=Book.BUILDINGS[i].name if site_mode else Book.UNITS[i].name
			roles[i].caption="Anti-armor" if i==1 and not site_mode else title
			roles[i].set_card(i,faction,site_mode)
			roles[i].accessibility_name=title if site_mode else Book.title(i,faction)
			roles[i].set_choice(i==(site_index if site_mode else role))
	var joiners=site_mode and site_index in [1,2,3,4]
	for i in steps.size():
		if i in [SiteStudy.BENCH,SiteStudy.CARRY]:
			steps[i].visible=joiners and phase!=8
			steps[i].set_choice(i==phase,not joiners)
			continue
		steps[i].visible=site_mode and (i!=8 or site_index<4)
		steps[i].set_choice(i==phase,(i==0 and site_index==0) or (i in [2,4] and site_index>4) or (i in [5,6,8] and site_index>3) or (i==7 and site_index not in [1,2,3]))
	var crew=site_mode and phase==2
	next_crew.visible=crew
	hand_key.visible=crew
	for k in 2:
		var widget=[replay_key,focus_key][k]
		var rect=Rect2(18.+(84. if crew else 168.)*k,488.,80. if crew else 164.,36.)
		widget.set_meta(&"bounds",rect)
		widget.position=(rect.position*panel.unit).round()
		widget.size=(rect.end*panel.unit).round()-widget.position
	focus_key.visible=site_mode
	replay_key.visible=site_mode
	var faces=not (site_mode or earth_mode) and Book.CHASSIS[role]<2
	portrait_key.visible=faces
	pack_key.visible=faces
	gear_key.visible=faces
	member_key.visible=faces
	shot_key.visible=faces and role!=12
	shot_key.disabled=false
	playback_note.text="" if shot_key.visible else ("F9   SPACE" if faces else "F9 DAYLIGHT   SPACE")
	brace_key.visible=faces
	brace_key.disabled=false
	fall_key.visible=faces
	fall_key.caption="Fall"
	fall_key.set_choice(false)
	stride_key.tooltip_text="Cycle automatic pace, walk, run and rest. Space freezes playback."
	stride_key.visible=faces
	var can_fire=_tracked() or (role in [13,14] and not (site_mode or earth_mode))
	drill_key.visible=faces or can_fire or _airframe() or descent!=null
	if not _airframe() and not descent: lifting=false
	low_key.visible=faces
	if not faces:
		drill=false
		low_walk=false
	low_key.set_choice(low_walk)
	if not can_fire: firing=false
	drill_key.caption="Fire" if can_fire else "Drill"
	drill_key.accessibility_name="Traverse and fire" if can_fire else "Movement drill"
	drill_key.tooltip_text="Traverse, fire, recover and repeat. Press V again to leave." if can_fire else "Rehearse a sprint, two turns, a stop and a walking start. Press V again to leave."
	if _airframe():
		drill_key.caption="Pass" if lifting else "Lift"
		drill_key.accessibility_name="Fly past" if lifting else "Start, lift and land"
		drill_key.tooltip_text="Start cold, lift off, circle and land. V switches back to the flying pass."
		if role==7:
			drill_key.caption="Orbit" if lifting else "Pass"
			drill_key.accessibility_name="Circle" if lifting else "Low pass"
			drill_key.tooltip_text="Cross the field at two heights. V returns to the orbit."
	drill_key.set_choice(drill or firing or lifting)
	stride_key.caption="Pace" if drill or low_walk else FOOT_MODES[stride_mode]
	stride_key.set_choice(not drill and not low_walk and stride_mode!=0)
	# Change only the playback row. Keep the caller's scale and
	# allocated viewport, including when rendering an offscreen preview.
	var edges=[18.,98.,200.,276.] if drill_key.visible else [18.,129.3333,240.6667,352.]
	if faces: edges=[18.,80.,172.,222.]
	for i in modes.size():
		var cell=Rect2(edges[i],567,edges[i+1]-edges[i]-2.,31)
		modes[i].set_meta(&"bounds",cell)
		modes[i].position=(cell.position*panel.unit).round()
		modes[i].size=(cell.end*panel.unit).round()-modes[i].position
	_glass_controls()
	var walls=site_mode and site_index<4
	next_wall.visible=walls and phase==8
	next_wall.disabled=phase!=8
	wall_help.visible=walls and not joiners and phase!=8
	if walls or joiners:
		help.visible=false
		panel.fit_line(wall_help,"V Glass  U Room  D Damage" if site_index==0 else "V Glass  U Room  L Lift")
	_rate(playback)
	for widget in panel.get_children(): widget.focus_mode=Control.FOCUS_NONE

func _site_title(entry):
	panel.fit_line(nameplate, entry.name)
	panel.fit_line(stats, ("%d CR  /  %d s  /  "%[entry.cost,entry.time] if site_index>0 else "STARTING SITE  /  ")+"%d HP"%entry.hp)
	panel.fit_line(ratings, SiteStudy.PURPOSE[site_index].to_upper())
	panel.fit_line(pace_line, "")
	var keys="V Windows   U Room   D Damage   F3 Clean" if site_index<4 else "DRAG Orbit  WHEEL Zoom  TAB Terrain  F3 Clean"
	if site_index in [1,2,3]: keys="V Windows   U Room   L Lift   D Damage   F3 Clean"
	panel.fit_line(help,keys)

func _unit_title(entry):
	panel.fit_line(help, "DRAG Orbit  WHEEL Zoom  D Damage  F3 Clean" if Book.CHASSIS[role]>=2 else "DRAG Orbit  WHEEL Zoom  1–4 Force  F3 Clean")
	panel.fit_line(nameplate, Book.title(role,faction))
	panel.fit_line(ratings, Book.ratings(entry))
	panel.fit_line(stats, "%d CR  /  %d s  /  %d HP  /  %s VIEW"%[entry.cost,entry.time,entry.hp,Book.points(entry.sight)])
	panel.fit_line(pace_line, "ID +%d  MOVE %s  RANGE %s  CD %d"%[entry.contact,Book.points(entry.speed),Book.points(entry.reach),entry.cooldown])

func _resize():
	panel.reflow(get_viewport().get_visible_rect().size)
	_reframe = true
func _force(value):
	faction = value
	_change()
func _prepare_card(index:int):
	if not site_mode and not earth_mode:
		preload("res://code/flight/hangar.gd").prepare(Book.CHASSIS[index],faction)

func _role(value):
	if site_mode:
		site_index=value
		wall_index=0
		if phase in [2,4] and site_index>4: phase=1
		if phase in [5,6,8] and site_index>3: phase=1
		if phase==0 and site_index==0: phase=1
		if phase==7 and site_index not in [1,2,3]: phase=1
		if phase in [SiteStudy.BENCH,SiteStudy.CARRY] and site_index not in [1,2,3,4]: phase=1
	else:
		if role!=value: lifting=false
		role=value
	_change()

func _section(index):
	if (2 if earth_mode else int(site_mode))==index: return
	earth_mode=index==2
	site_mode=index==1
	_change()

func _wall_cycle():
	if site_mode and phase==2:
		porter=1-porter
		site.porter=porter
		if not site.detail_camera: _focus()
		game.camera.cut()
		_reframe=true
		return
	if not site_mode or phase!=8 or site_index>3: return
	wall_index=(wall_index+1)%(SiteStudy.CIVIC.size()+1)
	_change()

func _phase(value):
	if not site_mode or steps[value].disabled: return
	phase=value
	wall_index=0
	_change()

func _airframe():
	return not (site_mode or earth_mode) and role in [7,8] and not wrecked

func _restart():
	if fall_study:
		fall_study.replay(self)
		return
	if descent:
		descent.again(self)
		return
	if aviation: Tandem.select(self,aviation,true)
	elif earth_mode: earth.replay()
	elif not site_mode and shell<2:
		_member((member_index+1)%model.members.size(),pack_mode,gear_mode)
	elif not site_mode and rack_view>=0:
		_rack_station((rack_view+1)%3)
	elif (_tracked() or (role in [13,14] and firing and not (windscreen or lamp_view))) and not wrecked and panel_index<0 and tyre_view<0:
		_restage()
	elif tyre_view>=0 and not wrecked:
		if _tracked():
			# The two end hubs are stored after the road wheels on each side.
			var row=model.hubs.size()/2
			var side=tyre_view/row
			var i=tyre_view%row
			if i==row-2: tyre_view=side*row
			elif i==row-1: tyre_view=(1-side)*row+row-2
			elif i==row-3: tyre_view+=2
			else: tyre_view+=1
		else:
			tyre_view=(tyre_view+1)%model.hubs.size()
		game.camera.cut()
		_wheel_text()
		_reframe=true
	elif lamp_view:
		lamp_view=3-lamp_view
		lamp_side=0
		game.camera.cut()
		_lamp_text()
		_glass_controls()
		_reframe=true
	elif driver_view:
		driver_view=driver_view%3+1
		if role==13: game.camera.elevation=([-.076,.057,-.083,.012][faction] if driver_view==2 else .017)
		seat_turn=Vector2.ZERO
		seat_zoom=1.
		game.camera.cut()
		_glass_controls()
		_glass_text()
		_reframe=true
	elif windscreen:
		side=-side
		game.camera.cut()
		_reframe=true
	elif panel_index>=0:
		_panel_view((panel_index+1)%preview_wear)
	elif site_mode:
		# Keep this framing on replay, including user orbit and magnification.
		var detail=site.detail_camera
		var pose=Vector3(theta,zoom,game.camera.elevation)
		_change()
		site.detail_camera=detail
		focus_key.caption=_focus_name(detail)
		theta=pose.x
		zoom=pose.y
		game.camera.elevation=pose.z
	elif wrecked:
		model.replay(game.terrain)
		game.atmos.wreck_preview(model,true)
		_reframe=true

# [FICTIONAL] All three lenses follow a member of the live section. Keep
# everyone's animation running and save the orbit only on entry, so
# switching between people and lenses preserves the group camera.
func _pack():
	if fall_study:
		fall_study.angle(self,2)
		return
	if earth_mode or site_mode or shell>=2: return
	_member(-1 if pack_mode else maxi(member_index,0),not pack_mode)

func _member(value:int,back=false,props=false):
	var close_gear=props and value>=0
	var cam=game.camera
	var focus_back=back and value>=0
	shifting=false
	if value<0 or member_index<0 or focus_back!=pack_mode or gear_mode!=close_gear: crop=Vector2.ZERO
	cam.cut()
	if value<0:
		theta=exterior.x
		zoom=exterior.y
		cam.elevation=exterior.z
		cam.follow_min=1.66
		member_key.caption="Next"
		panel.fit_line(ratings,squad_hint)
	else:
		if member_index<0:
			exterior=Vector3(theta,zoom,cam.elevation)
			squad_hint=ratings.text
		if member_index<0 or pack_mode!=focus_back or gear_mode!=close_gear:
			theta=.448-PI if focus_back else .448
			zoom=1.
			cam.elevation=.135 if focus_back else .037
			cam.follow_min=.648 if focus_back else .323
			if close_gear:
				theta=.568
				cam.elevation=.123
				cam.follow_min=.49
		member_key.caption="%d/%d"%[value+1,model.members.size()]
		panel.fit_line(ratings,"DRAG Orbit   RIGHT Pan   WHEEL Zoom   F3 Clean")
	member_index=value
	pack_mode=focus_back
	gear_mode=close_gear
	gear_key.caption="Group" if gear_mode else "Kit"
	gear_key.tooltip_text="Return to the whole section." if gear_mode else "Follow the equipment in this person’s hands."
	portrait_key.caption="Group" if value>=0 and not pack_mode and not gear_mode else "Face"
	pack_key.caption="Group" if pack_mode else "Pack"
	pack_key.tooltip_text="Return to the whole section." if pack_mode else "Follow this person’s pack from behind."
	portrait_key.tooltip_text="Return to the whole section." if value>=0 and not pack_mode and not gear_mode else "Follow this person’s face."
	model.isolate(value)
	_reframe=true

# [FICTIONAL] Each lens follows the cab on its moving carriage, including
# when freeze is selected. Swapping panes never changes the unit or time.
func _glass_controls():
	if descent:
		descent.controls(self)
		return
	windscreen_key.tooltip_text=""
	tyre_key.tooltip_text="Follow a wheel. Press R for the next one or D to see damage."
	action_key.tooltip_text=""
	var front=not (site_mode or earth_mode) and Book.CHASSIS[role]==9
	windscreen_key.visible=front
	lamp_key.visible=front
	action_key.visible=front
	tyre_key.visible=front
	tyre_key.caption="Whole" if tyre_view>=0 else "Tyres"
	windscreen_key.caption=("Out" if cabin else "Cab") if wrecked else ("Whole" if windscreen else "Glass")
	windscreen_key.hint="C" if wrecked else "W"
	lamp_key.caption="Replay" if wrecked else ("Next" if tyre_view>=0 else ("Whole" if lamp_view else "Lights"))
	lamp_key.hint="R" if wrecked or tyre_view>=0 else "L"
	if front and role in [13,14] and firing and not wrecked and tyre_view<0:
		lamp_key.caption="Whole" if gun_view else ("Roof" if role==13 else "Rack")
		lamp_key.hint="H"
		lamp_key.tooltip_text=("Follow the roof station. R repeats the turn." if role==13 else "Follow the lift. R cycles through the ends.")
	else:
		lamp_key.tooltip_text=""
	action_key.caption=["Pane" if windscreen else "Damage","Rear","Front"][lamp_view]
	if wrecked: action_key.caption="Reset"
	if driver_view: action_key.caption=["Angle","Inside","Front"][driver_view-1]
	action_key.hint="R" if (windscreen or lamp_view) else "D"
	for button in [windscreen_key,lamp_key,tyre_key,action_key]:
		button.accessibility_name=button.caption
	_track_controls()
	help.visible=not (front or portrait_key.visible or _tracked())
	if _airframe(): Tandem.controls(self)

func _track_controls():
	var tracked=_tracked()
	for button in tracked_keys: button.visible=tracked
	if not tracked: return
	tracked_keys[0].caption="Whole" if tyre_view>=0 else ("Links" if wrecked else "Tracks")
	tracked_keys[0].tooltip_text=("Inspect the hit end. U changes the break and R repeats the loss." if wrecked
		else "Follow the running gear. Press R to move along the track.")
	tracked_keys[1].caption="Next" if not wrecked and (tyre_view>=0 or panel_index>=0) else "Replay"
	tracked_keys[2].caption="Reset" if wrecked else "Damage"
	tracked_keys[3].caption="Loss" if wrecked else ("Whole" if gun_view else "Gun")
	tracked_keys[3].tooltip_text=("Switch between seated, caught and free. C brings the ring closer." if wrecked
		else "Follow the turret at the hinge. V starts a firing pass.")
	for button in tracked_keys: button.accessibility_name=button.caption

func _glass_action():
	if aviation or windscreen or lamp_view: _restart()
	else: _wear()

# [FICTIONAL] A travelling camera with a per-wheel detail view. The
# exterior pose survives switching stations, freezing and replaying.
func _gun_view():
	var rack=not (site_mode or earth_mode or wrecked) and role in [13,14] and firing
	if not (_tracked() or rack) or not model.mount: return
	if rack and windscreen: _windscreen()
	if panel_index>=0: _panel_view(-1)
	if tyre_view>=0: _wheel_view()
	var cam=game.camera
	if wrecked:
		var loss=model.separation
		loss.mode=(loss.mode+1)%3
		model.replay(game.terrain)
		if playback==0: model.fall(10.)
		game.atmos.wreck_preview(model,playback!=0)
		_wreck_keys()
		_reframe=true
		cam.cut()
		return
	gun_view=not gun_view
	if gun_view:
		exterior=Vector3(theta,zoom,cam.elevation)
		theta=.328
		zoom=1.
		cam.elevation=.113
	else:
		theta=exterior.x
		zoom=exterior.y
		cam.elevation=exterior.z
	if rack and role==13:
		_glass_controls()
	elif rack:
		if gun_view:
			glass_hint=pace_line.text
			_rack_station(0)
		else:
			rack_view=-1
			if preview_wear>0: _condition_line()
			else: panel.fit_line(pace_line,glass_hint)
		_glass_controls()
	else: _track_controls()
	_reframe=true
	cam.cut()

# [FICTIONAL] The three lenses travel with the pinned end of the lift,
# the centre of the rack face or the rear row. R preserves playback.
func _rack_station(value:int):
	rack_view=value
	theta=[-.241,.563,-.457][value]
	zoom=1.
	game.camera.elevation=[.067,.39,.128][value]
	panel.fit_line(pace_line,["LIFT","FRONT","REAR"][value]+"    R  NEXT    H  WHOLE    F3  CLEAN")
	game.camera.cut()
	_reframe=true

# [FICTIONAL] Hold the turret outcome and the original wheel phase
# constant. Change only how far the shoes are allowed to separate.
func _links():
	if tyre_view<0: _wheel_view()
	var links=model.broken
	links.mode=(links.mode+1)%3
	model.replay(game.terrain)
	if playback==0: model.fall(10.)
	game.atmos.wreck_preview(model,playback!=0)
	_wheel_text()
	game.camera.cut()
	_reframe=true

func _wheel_view():
	if descent:
		descent.next(self)
		return
	if _airframe():
		Tandem.select(self,7)
		return
	if gun_view: _gun_view()
	if site_mode or earth_mode or (shell!=9 and not _tracked()): return
	if panel_index>=0: _panel_view(-1)
	if windscreen: _windscreen()
	if lamp_view: _lamp_view()
	if cabin: _focus()
	var cam=game.camera
	if tyre_view<0:
		exterior=Vector3(theta,zoom,cam.elevation)
		glass_hint=pace_line.text
		tyre_view=model.hubs.size()/2-2 if _tracked() else (model.tyres.wheel if wrecked else 0)
		theta=0.
		zoom=1.
		cam.elevation=.108 if _tracked() else .169
		if wrecked and _tracked():
			tyre_view=model.broken.anchor_index
			cam.elevation=.163
		cam.follow_min=.833
		_wheel_text()
	else:
		tyre_view=-1
		theta=exterior.x
		zoom=exterior.y
		cam.elevation=exterior.z
		cam.follow_min=1.66
		if wrecked: _wreck_keys()
		elif preview_wear>0: _condition_line()
		else: panel.fit_line(pace_line,glass_hint)
	cam.cut()
	_glass_controls()
	_reframe=true

func _wheel_text():
	var row=model.hubs.size()/2
	var nameplate_text="RIGHT" if tyre_view>=row else "LEFT"
	var hint="R  REPLAY    D  RESET" if wrecked else "R  NEXT    D  DAMAGE"
	if _tracked():
		if wrecked:
			var state=["CLOSED","SPLIT","SHED"][model.broken.mode]
			panel.fit_line(pace_line,"%s   %s    U  LINKS    R  REPLAY"%[nameplate_text,state])
			return
		var i=tyre_view%row
		var wheel="ROAD %d"%(i+1)
		if i>=row-2:
			wheel="DRIVE" if model.stations[tyre_view][0]==model.terminals[1].multimesh else "GUIDE"
		panel.fit_line(pace_line,"%s   %s    %s"%[nameplate_text,wheel,hint])
		return
	panel.fit_line(pace_line,"%s   %d/%d    %s"%[nameplate_text,tyre_view%row+1,row,hint])

func _tyre_mark() -> Vector3:
	if wrecked:
		if _tracked(): return model.broken.focus()
		return model.tyres.to_global(model.tyres.hoop.centre)
	var hub=model.hubs[tyre_view]
	var frame=model.carriage.global_transform*model._hub_transform(hub)
	return frame*Vector3(.28,.0,.0)

func _wheel_wear():
	var hub=model.hubs[tyre_view]
	if _tracked():
		var point=model.band.preview(model,tyre_view,preview_wear)
		game.company.damage.apply(model,actor,false,Vector4(point.x,point.y,point.z,.238))
		return
	var frame=model.carriage.global_transform*model._hub_transform(hub)
	var phi=.446+.39*preview_wear
	var mark=frame*Vector3(.469,.806*cos(phi),.806*sin(phi))
	var p=model.body.to_local(mark)
	game.company.damage.apply(model,actor,false,Vector4(p.x,p.y,p.z,.256))
	model.scuff_tyre(tyre_view,phi/TAU,.46)

func _front_action():
	if wrecked: _focus()
	else: _windscreen()

func _lamp_action():
	if wrecked or tyre_view>=0: _restart()
	elif role in [13,14] and firing: _gun_view()
	else: _lamp_view()

# [FICTIONAL] A separate circuit for light inspection. Both ends use
# the sprung body, including when the user changes magnification on pause.
func _lamp_view():
	if _airframe():
		Tandem.select(self,3)
		return
	if role in [13,14] and firing: return
	if tyre_view>=0 and not wrecked: _wheel_view()
	if site_mode or earth_mode or wrecked or shell!=9: return
	if panel_index>=0: _panel_view(-1)
	if windscreen: _windscreen()
	var cam=game.camera
	if lamp_view==0:
		exterior=Vector3(theta,zoom,cam.elevation)
		glass_hint=pace_line.text
		lamp_view=1
		lamp_side=0
		lamp_clock=.0
		theta=.0
		zoom=1.
		cam.elevation=.139
		cam.follow_min=.741
		_lamp_text()
	else:
		lamp_view=0
		theta=exterior.x
		zoom=exterior.y
		cam.elevation=exterior.z
		cam.follow_min=1.66
		if preview_wear>0: _condition_line()
		else: panel.fit_line(pace_line,glass_hint)
	cam.cut()
	_glass_controls()
	_reframe=true

func _lamp_text():
	var end="HEADLIGHTS" if lamp_view==1 else "REAR LIGHTS"
	var hint="D  Damage" if preview_wear==0 else "D  %d/4"%preview_wear
	panel.fit_line(pace_line,end+"    WHEEL  Zoom    "+hint+"    F3 Clean")

func _lamp_mark():
	var pair=model.lamps.front if lamp_view==1 else model.lamps.rear
	var center:Vector3=(pair[0]+pair[1])*.5
	# A single aperture occupies the close view. Keeping the anchor on
	# the wheel side of the optical axis avoids zooming into a blank grille.
	center=center.lerp(pair[lamp_side],1.-smoothstep(.26,.88,zoom))
	return model.body.to_global(center)

func _lamp_strike():
	var glass=model.lamps
	var k=0 if lamp_view==1 else 2
	# Show the other corner on a second press at the same end.
	if glass.intact[k+lamp_side]<.1 and glass.intact[k+1-lamp_side]>.15:
		lamp_side=1-lamp_side
		game.camera.cut()
	var pair=glass.front if lamp_view==1 else glass.rear
	var p:Vector3=pair[lamp_side]
	return Vector4(p.x,p.y,p.z,.427)

static func _lamp_pace(t:float,speed:float) -> float:
	var phase_s=fposmod(t,7.24)
	var roll=1.-smoothstep(1.73,2.92,phase_s)+smoothstep(5.84,7.24,phase_s)
	var reverse=smoothstep(3.64,4.14,phase_s)*(1.-smoothstep(4.95,5.5,phase_s))
	return speed*roll-minf(2.31,speed*.53)*reverse

func _windscreen():
	if _airframe():
		Tandem.select(self,1)
		return
	if rack_view>=0 or (gun_view and role==13): _gun_view()
	if tyre_view>=0 and not wrecked: _wheel_view()
	if site_mode or earth_mode or wrecked or shell!=9: return
	if panel_index>=0: _panel_view(-1)
	if lamp_view: _lamp_view()
	var cam=game.camera
	windscreen=not windscreen
	driver_view=0
	if windscreen:
		exterior=Vector3(theta,zoom,cam.elevation)
		glass_hint=pace_line.text
		side=-1.
		theta=.0
		zoom=1.
		cam.elevation=.174
		cam.follow_min=.701
		_glass_text()
	else:
		theta=exterior.x
		zoom=exterior.y
		cam.elevation=exterior.z
		cam.follow_min=1.66
		if preview_wear>0: _condition_line()
		else: panel.fit_line(pace_line,glass_hint)
	cam.cut()
	_glass_controls()
	_reframe=true

func _driver_lens():
	if not windscreen or not model.driver: return
	var cam=game.camera
	if driver_view:
		driver_view=0
		theta=pane_pose.x
		zoom=pane_pose.y
		cam.elevation=pane_pose.z
		cam.follow_min=.701
	else:
		pane_pose=Vector3(theta,zoom,cam.elevation)
		driver_view=1
		theta=.0
		zoom=1.
		cam.elevation=.017 if role==13 else .041
		cam.follow_min=1.231
	_glass_text()
	_glass_controls()
	cam.cut()
	_reframe=true

# [FICTIONAL] Limit this orbit to the space between the two seats.
# One vehicle has a centre divider, so its eye stays on the left.
func _inside_view(cam):
	var lens=model.driver.passenger(seat_turn,seat_zoom,clean)
	# A shorter view through the dark cab interior costs about a stop.
	var gain=[1.56,1.99,2.12,1.81][faction] if role==13 else 1.
	cam.mounted(model.body.global_transform,lens.eye,lens.at,lens.width,gain)

func _driver_angle():
	if driver_view==1: return PI+.149
	if role==13: return -PI*.5+[.536,.127,.405,.589][faction]
	# The narrow side cladding of the second body blocks a full profile.
	if model.seat.donor==91: return PI+.418
	if model.seat.cab==140: return -PI*.5+.274
	return -PI*.5-.038

func _glass_text():
	if driver_view:
		var label=["DRIVER    R  Angle","DRIVER    R  Inside","CAB    R  Front"][driver_view-1]
		panel.fit_line(pace_line,label+"    C  Glass    F3  Clean")
		return
	var climate=Book.weather(game.sim.cfg)
	var day=Book.WEATHER[climate].to_upper()
	if climate==2 and model.wipers:
		day+="   /   PARKED" if actor.hp<=.22*actor.max_hp else "   /   WIPERS"
	panel.fit_line(pace_line,day+("   C  Driver" if not preview_wear else "   C  Mark")+"   D  Damage   F3 Clean")

func _glass_mark():
	if driver_view and model.driver:
		return model.body.to_global(model.driver.eye_point()-Vector3.UP*.041)
	var p=model.front_glass
	return model.body.to_global(Vector3(p.x*side,p.y,p.z))

func _focus_name(detail:bool):
	if phase==2: return "Site" if detail else "Crew"
	return "Whole site" if detail else "Detail"

func _focus():
	if fall_study:
		fall_study.angle(self,1)
		return
	if descent:
		descent.camera(self)
		return
	if _airframe():
		Tandem.select(self,9)
		return
	if earth_mode:
		earth.angle((earth.lens+1)%(4 if earth.fourth_view() else 3))
		return
	if not site_mode and shell<2:
		_member(member_index if pack_mode or gear_mode else (0 if member_index<0 else -1))
		return
	if gun_view: _gun_view()
	if tyre_view>=0: _wheel_view()
	if windscreen and (driver_view or preview_wear==0):
		_driver_lens()
		return
	if not site_mode and not wrecked and preview_wear>0 and not actor.air:
		if windscreen: _windscreen()
		if lamp_view: _lamp_view()
		_panel_view(preview_wear-1 if panel_index<0 else -1)
		return
	if wrecked and (_tracked() or model.salvage.has_meta(&"interior")):
		cabin=not cabin
		if cabin:
			exterior=Vector3(theta,zoom,game.camera.elevation)
			theta=0.
			zoom=1.
			game.camera.elevation=1.023 if _tracked() else .114
		else:
			theta=exterior.x
			zoom=exterior.y
			game.camera.elevation=exterior.z
		_wreck_keys()
		_glass_controls()
		_reframe=true
		return
	if not site or not site.can_focus(): return
	site.detail_camera=not site.detail_camera
	focus_key.caption=_focus_name(site.detail_camera)
	if site.detail_camera:
		exterior=Vector3(theta,zoom,game.camera.elevation)
		zoom=1.
		theta=.30 if site.phase==3 else 0.
		game.camera.elevation=.097 if site.phase==3 else .18
		if site.phase==SiteStudy.BENCH:
			theta=-.238
			game.camera.elevation=.213
		if site.phase==SiteStudy.CARRY:
			theta=-.756
			game.camera.elevation=.215
		if site.phase==7:
			theta=.806
			game.camera.elevation=.176
		if site.phase==6:
			theta=.414 if site_index<2 else 1.958
			game.camera.elevation=.047
		if site.phase==8:
			theta=.317
			game.camera.elevation=.076
		if site.phase==5:
			theta=.275 if site_index<2 else 1.77
			game.camera.elevation=.088
	else:
		theta=exterior.x
		zoom=exterior.y
		game.camera.elevation=exterior.z
	_reframe=true

# [FICTIONAL] Anchor the lens at a persistent visual mark, not at a fixed
# offset from the vehicle origin. Suspension, cornering and yaw all carry it.
func _panel_view(index:int):
	if panel_index<0 and index>=0:
		exterior=Vector3(theta,zoom,game.camera.elevation)
	if index<0:
		theta=exterior.x
		zoom=exterior.y
		game.camera.elevation=exterior.z
	elif panel_index<0:
		theta=0.
		zoom=1.
		game.camera.elevation=.102
	panel_index=index
	_track_controls()
	game.camera.cut()
	_condition_line()
	_reframe=true

func _condition_line():
	if panel_index>=0:
		var cycle="    R  CYCLE" if preview_wear>1 else ""
		panel.fit_line(pace_line,"MARK  %d/%d    C  OUT%s    D  NEXT"%[panel_index+1,preview_wear,cycle])
		return
	if role in [7,8] and preview_wear==3:
		panel.fit_line(pace_line,"D  LOSE AIRCRAFT    SPACE  HOLD")
		return
	var close="    C  CLOSE" if not actor.air else ""
	panel.fit_line(pace_line,"DAMAGE  %d%%%s    D  NEXT"%[roundi(100.-actor.hp/actor.max_hp*100.),close])

func _wreck_keys():
	if _tracked():
		var state=["SEATED","CAUGHT","FREE"][model.separation.mode]
		panel.fit_line(pace_line,state+"   H  LOSS   C  "+("OUT" if cabin else "RING")+"   R  REPLAY")
		return
	var hint="WRECK   /   R  REPLAY"
	if model.salvage.has_meta(&"interior"): hint+="   C  OUT" if cabin else "   C  CAB"
	panel.fit_line(pace_line,hint+"   D  RESET")

# [FICTIONAL] One release with the field pose, recoil, lighting and
# smoke. K never creates a simulation target or changes a real order.
func _fire_rifle():
	if not shot_key.visible or fall_study: return
	if drill or low_walk:
		drill=false
		low_walk=false
		_change()
	if not did_pose: update_view(.0)
	var chosen=-1
	for j in model.members.size():
		var i=posmod(maxi(0,member_index)+j,model.members.size())
		if model.members[i].posture.carry:
			chosen=i
			break
	if chosen<0: return
	stride_mode=3
	stride_key.caption=FOOT_MODES[stride_mode]
	stride_key.set_choice(true)
	if member_index!=chosen or not gear_mode:
		_member(chosen,false,true)
		theta=-.698
		zoom=1.668
		game.camera.elevation=.093
	var mark=actor.pos-Vector2(sin(actor.yaw),cos(actor.yaw))*39.
	var end=Vector3(mark.x,model.global_position.y+1.23,mark.y)
	model.observation.next=chosen
	model.observation.cue(end,game.atmos.rifle_report.bind(faction))
	panel.fit_line(pace_line,"K  FIRE    M  WALK    SPACE  HOLD    F3  CLEAN")
	_reframe=true


func _brace():
	if not brace_key.visible or fall_study: return
	if not did_pose: update_view(.0)
	var person=model.members[maxi(0,member_index)]
	if person.startle: person.clear_startle()
	var take=posmod(12+brace_index*7,30)
	var react=preload("res://code/people/recover.gd").react(person,game._elapsed,Vector3.ZERO,
		[.43,.724,1.][take%15/5],actor.id*187+take*41,take)
	if not react: return
	brace_index=brace_index%30+1
	panel.fit_line(pace_line,"BRACE   %02d / 30   B  NEXT   SPACE  HOLD"%brace_index)
	_reframe=true


func _wear():
	if earth_mode:
		earth.advance()
		return
	if site_mode:
		_phase(3)
		return
	if shell<2:
		if fall_study: fall_study.step(self)
		else: fall_study=preload("res://code/people/fall_study.gd").new().open(self)
		return
	if descent:
		var framing=Vector3(theta,descent.saved_zoom,game.camera.elevation)
		lifting=descent.lift_mode
		_change()
		theta=framing.x
		zoom=framing.y
		game.camera.elevation=framing.z
		return
	var fixed_air=aviation>=9
	if aviation and preview_wear==3: Tandem.select(self,Tandem.GROUP[aviation])
	if windscreen and preview_wear==3: _windscreen()
	if lamp_view and preview_wear==3: _lamp_view()
	preview_wear+=1
	if preview_wear>(3 if actor.air and shell<7 else 4):
		var station=tyre_view
		var angle=exterior.x if cabin else theta
		var scale_before=exterior.y if cabin else zoom
		_change()
		if station>=0:
			_wheel_view()
			tyre_view=station
			_wheel_text()
		theta=angle
		zoom=scale_before
		return
	if gun_view and preview_wear==4: _gun_view()
	actor.strikes=preview_wear
	actor.hp=actor.max_hp*game.company.damage.PREVIEW_HEALTH[preview_wear]
	wrecked=preview_wear==4
	if wrecked and actor.air and shell in [7,8]:
		descent=preload("res://code/flight/drop_study.gd").new()
		descent.tripod=fixed_air
		descent.record(self)
		return
	if wrecked:
		if panel_index>=0: _panel_view(-1)
		if tyre_view>=0:
			if _tracked(): model.band.preview(model,tyre_view,preview_wear)
			else: model.last_tyre=tyre_view
		game.company.damage.wreck(model,actor)
		model.rest_on(game.terrain)
		if tyre_view>=0 and _tracked():
			tyre_view=model.broken.anchor_index
			game.camera.cut()
		if playback==0: model.fall(10.)
		game.atmos.wreck_preview(model,playback!=0)
		actor.vel=Vector2.ZERO
	elif tyre_view>=0: _wheel_wear()
	elif lamp_view: game.company.damage.apply(model,actor,false,_lamp_strike())
	else: game.company.damage.apply(model,actor)
	if wrecked:
		_glass_controls()
		if tyre_view>=0: _wheel_text()
		else: _wreck_keys()
	elif tyre_view>=0: _wheel_text()
	elif windscreen: _glass_text()
	elif lamp_view: _lamp_text()
	elif panel_index>=0: _panel_view(preview_wear-1)
	else: _condition_line()
	_reframe=true
func _restage():
	var close_gun=gun_view
	var station=tyre_view
	var outside=exterior
	var pose=Vector3(theta,zoom,game.camera.elevation)
	_change()
	if close_gun:
		_gun_view()
		exterior=outside
	elif station>=0:
		_wheel_view()
		exterior=outside
		tyre_view=station
		_wheel_text()
	theta=pose.x
	zoom=pose.y
	game.camera.elevation=pose.z
	game.camera.cut()

func _drill():
	if descent:
		descent.again(self,true)
		return
	if site_mode or earth_mode: return
	if _airframe():
		var point=aviation
		var orbit=Vector3(theta,zoom,game.camera.elevation)
		var saved=exterior
		lifting=not lifting
		_change()
		if point:
			Tandem.select(self,point)
			exterior=saved
		theta=orbit.x
		zoom=orbit.y
		game.camera.elevation=orbit.z
		game.camera.cut()
	elif _tracked() or role in [13,14]:
		if rack_view>=0 or (role==13 and gun_view): _gun_view()
		firing=not firing
		if role in [13,14] and (windscreen or lamp_view or cabin or driver_view): _change()
		else: _restage()
	elif shell<2:
		low_walk=false
		drill=not drill
		_change()

func _crouch():
	if not low_key.visible or shell>=2: return
	drill=false
	low_walk=not low_walk
	_change()

# [FICTIONAL] The F4 study drives the same presentation fields used on
# the street. Move into cover, pause to look up and straighten in place.
func _low_pace(t:float):
	var age=fposmod(t,11.58)
	actor.cover=.58 if age>=.66 and age<8.83 else 1.
	actor.hold=age>=6.24 and age<8.47
	return 1.113*(smoothstep(1.88,2.55,age)-smoothstep(5.26,6.14,age))

func _stride():
	if fall_study:
		_change()
		return
	if site_mode or earth_mode or shell>=2: return
	if drill: _drill()
	if low_walk: _crouch()
	if model.observation.pointing or model.observation.pending.is_valid():
		model.observation.clear()
		_unit_title(actor.spec)
	stride_mode=(stride_mode+1)%FOOT_MODES.size()
	stride_key.caption=FOOT_MODES[stride_mode]
	stride_key.accessibility_name="Walking pace "+FOOT_MODES[stride_mode]
	stride_key.set_choice(stride_mode!=0)

func _rate(value):
	playback = value
	for i in modes.size(): modes[i].set_choice(i==value)
func _back(): game.action("close")

func _change():
	fall_study=null
	brace_index=0
	earth.release()
	if site:
		site.hide()
		site.queue_free()
		site=null
	elif model:
		model.hide()
		model.queue_free()
		stage.entities.erase(actor.id)
	model=null
	actor=null
	preview_wear=0
	descent=null
	member_index=-1
	crop=Vector2.ZERO
	shifting=false
	pack_mode=false
	gear_mode=false
	gear_key.caption="Kit"
	gear_key.tooltip_text="Follow the equipment in this person’s hands."
	pack_key.caption="Pack"
	pack_key.tooltip_text="Follow this person’s pack from behind."
	portrait_key.caption="Face"
	portrait_key.tooltip_text="Follow this person’s face."
	member_key.caption="Next"
	wrecked=false
	gun_view=false
	rack_view=-1
	tyre_view=-1
	windscreen=false
	aviation=0
	driver_view=0
	lamp_view=0
	lamp_clock=.0
	cabin=false
	panel_index=-1
	stream = 0.
	foot_speed = -1.
	theta = 0.
	zoom = 1.
	did_pose = false
	_reframe=true
	_choices()
	if earth_mode:
		earth.start()
		return
	if site_mode:
		_site_setup()
		return
	var facing = stage.home_yaw
	var front = -stage.starts[0].normalized()
	var right = Vector2(-front.y,front.x)
	_forward = front
	_right = right
	_start = stage.starts[0]+front*25.-right*1.68
	if role == 7:
		_start += front*98. - right*72.
	elif role == 8 or role == 5:
		_start += front*41. - right*24.
	stage.players[0].faction = faction
	actor = stage.create(stage.players[0],role,false,_start,facing)
	if actor.air:
		# The catalogue shows a physical fly-past, not the map's compressed
		# travel scale. Only the private study actor uses this presentation pace.
		actor.pace = AIR_PACE[role]
	shell = actor.kind
	transit_lead=(.96 if faction in [1,2] else .29) if role==3 else .0
	provider = game._artists[shell]
	model = provider.spawn(actor)
	if lifting and role==7:
		model.jet.course=preload("res://code/flight/flyby.gd").new().place(game.terrain,front,right)
	elif lifting:
		model.rehearsal=provider.Lift.new()
		var pad=stage.starts[0]+front*19.2-right*22.7
		model.rehearsal.park(faction,pad,model.phase)
	add_child(model)
	if role==10: model.members[0].sync_performance(fposmod(4.31-game._elapsed,6.4))
	game.atmos.present(stage,{actor.id:model})
	if firing:
		if role==14: model.mount.activate(game.atmos.liftoff)
		elif role==13: model.mount.activate(game.atmos.patrol_report)
		else: model.mount.activate(game.atmos.discharge.bind(role==3))
	_unit_title(actor.spec)
	if _airframe(): panel.fit_line(pace_line,"C  GROUND     V  LIFT / PASS     F3  CLEAN")
	if role==7: panel.fit_line(pace_line,"C  GROUND     V  LOW PASS     D × 4  LOSS")
	var cam = game.camera
	cam.setup(game.terrain,stage,false)
	cam.bearing = facing+2.43
	cam.elevation = [.096,.096,.113,.123,.119,.166,.139,.156,.069,.134][shell]
	cam.follows = true
	cam.range_m = _framing_range()
	game.cue("ui")

func _site_setup():
	site=SiteStudy.new()
	site.wall_index=wall_index
	site.porter=porter
	add_child(site)
	site.setup(game,site_index,phase,faction,stage.starts[0],stage.home_yaw)
	model=site.piece
	actor=site.subject
	shell=actor.kind
	game.atmos.present(stage,{})
	focus_key.caption=_focus_name(false)
	focus_key.set_choice(false,not site.can_focus())
	focus_key.focus_mode=Control.FOCUS_NONE
	_site_title(actor.spec)
	if phase==2:
		panel.fit_line(ratings,"P  Follow    WHEEL  Zoom    F3  Clean")
	if phase in [SiteStudy.BENCH,SiteStudy.CARRY]:
		panel.fit_line(ratings,"H  Hands   WHEEL  Zoom   O  Lens   F3  Clean")
	if phase==8:
		panel.fit_line(nameplate,site.wall_title)
		panel.fit_line(stats,"WALL FINISH    /    %02d OF 18"%(wall_index+1))
		panel.fit_line(ratings,"K  Start    N  Next wall    R  Replay    F3  Clean")
	var cam=game.camera
	cam.setup(game.terrain,stage,false)
	cam.bearing=actor.yaw+2.64
	cam.elevation=.39 if site_index<5 else .53
	cam.follows=true
	if phase in [5,6,7,8,SiteStudy.BENCH,SiteStudy.CARRY]: _focus()
	cam.range_m=site.frame_range()
	game.cue("ui")

func _hands():
	if fall_study:
		fall_study.angle(self,3)
		return
	if _tracked() or (role in [13,14] and firing):
		_gun_view()
		return
	if not site_mode and not earth_mode and shell<2:
		_member(-1 if gear_mode else maxi(member_index,0),false,not gear_mode)
		return
	if not site_mode or not site or phase not in [2,SiteStudy.BENCH,SiteStudy.CARRY]: return
	if not site.detail_camera: _focus()
	var range_m=site.frame_range()
	zoom=(1.06 if phase==SiteStudy.BENCH else 1.31)/range_m if zoom*range_m>1.62 else 1.
	game.camera.cut()
	_reframe=true

func _site_view(dt,real_dt):
	var cam=game.camera
	var motion=game.gfx.motion and playback>0
	site.pose(game,stream,dt,game._elapsed+dt)
	var range_m=site.frame_range()*zoom
	did_pose=true
	if pace_line.text!=site.status: panel.fit_line(pace_line, site.status)
	cam.range_m=range_m
	cam.follow_min=.752 if site.close_crew() else 1.66
	var distance_m=cam.next_range(real_dt,motion)
	var mark=site.hands_at(distance_m)
	cam.bearing=actor.yaw+2.64+theta+.821*site.handoff_view()+site.carry_turn(distance_m)
	if phase==2: cam.bearing+=site.wall_turn(distance_m)
	if phase==8: cam.bearing=actor.yaw+site.wall_angle+theta+(.0 if site.detail_camera else .47)
	var offset=0. if clean else distance_m*.105
	var aim=Vector2(mark.x,mark.z)-Vector2(cos(cam.bearing),-sin(cam.bearing))*offset
	cam.frame_at(aim,mark.y-game.terrain.height(aim),false)
	# Allow a low view of the fingertips beneath the timber. Restore
	# normal head height with the wider lens, including a wheel zoom.
	var guide=site.hand_clearance if site.close_crew() else Callable()
	cam.view(real_dt,false,motion,false,game.gfx.quality,false,guide)

func _framing_range():
	if fall_study: return fall_study.RANGES[fall_study.lens]
	if aviation>=9: return 29.
	if aviation: return 3.41
	if rack_view>=0: return [5.1,5.27,5.72][rack_view]*(1.28 if faction==1 else 1.)
	if gun_view: return 3.281 if role==13 else 5.42
	if tyre_view>=0:
		if _tracked() and wrecked: return 6.21 if model.broken.mode==2 else 4.63
		return 3.12 if _tracked() else 3.74
	if driver_view: return 2.263
	if windscreen: return 2.043
	if lamp_view: return 5.02
	if pack_mode: return 1.88
	if gear_mode: return 1.829
	if member_index>=0: return .942
	if panel_index>=0: return 3.48
	if cabin: return 4.7 if _tracked() else 5.6
	if shell==3 and firing: return 25.8
	if role==14:
		var distance=[16.74,22.35,16.98,18.56][faction]
		return distance*(1.31 if firing else 1.)
	if role==13: return [11.77,11.91,12.408,12.921][faction]*(1.096 if firing else 1.)
	return RANGES[shell]*1.26 if role==15 else RANGES[shell]

# A stretch of road and two headland turns. The group can travel straight
# without driving sideways, reversing abruptly or resetting on a loop.
func _circuit(distance_m:float,pace:float):
	if drill:
		_drill_route(distance_m,pace)
		return
	var radius = TURNS[shell]
	var run = 0. if actor.air and role != 6 else 15.4
	var leg = run + PI*radius
	var arc = fposmod(distance_m,2.*leg)
	var away = arc < leg
	var t = arc if away else arc - leg
	var bend = maxf(0.,(t-run)/radius)
	var along = minf(t,run)+radius*sin(bend)
	var cross = radius*(1.-cos(bend))
	if not away:
		along = run-along
		cross = 2.*radius-cross
		bend += PI
	actor.pos = _start + _forward*along + _right*cross
	actor.vel = (_forward*cos(bend)+_right*sin(bend))*pace
	actor.yaw = stage.home_yaw - bend
	actor.travel = distance_m

# [FICTIONAL] Two opposing bends, an approach and a hairpin. Reflect
# the first half through its midpoint for a continuous circuit.
func _drill_route(distance_m:float,pace:float):
	const LEAD=3.35
	const R=2.07
	const ANGLE=1.14
	const LINE=2.43
	var arc=R*ANGLE
	var half=LEAD+2.*arc+LINE+PI*R
	var t=fposmod(distance_m,2.*half)
	var home=t>=half
	if home: t-=half
	var a=clampf((t-LEAD)/R,.0,ANGLE)
	var b=clampf((t-LEAD-arc)/R,.0,ANGLE)
	var c=clampf((t-LEAD-2.*arc-LINE)/R,.0,PI)
	var bend=a-b+c
	var along=minf(t,LEAD)+R*(sin(a)+sin(ANGLE)-sin(ANGLE-b)+sin(c))
	along+=clampf(t-LEAD-2.*arc,.0,LINE)
	var cross=R*(1.-cos(a)+cos(ANGLE-b)-cos(ANGLE)+1.-cos(c))
	if home:
		along=LEAD+2.*R*sin(ANGLE)+LINE-along
		cross=2.*R*(2.-cos(ANGLE))-cross
		bend+=PI
	actor.pos=_start+_forward*along+_right*cross
	actor.vel=(_forward*cos(bend)+_right*sin(bend))*pace
	actor.yaw=stage.home_yaw-bend
	actor.travel=distance_m

func _drill_pace(t:float):
	t=fposmod(t,10.6)
	var sprint=smoothstep(.48,1.04,t)-smoothstep(3.22,4.01,t)
	var walk=smoothstep(5.24,5.85,t)-smoothstep(7.19,7.87,t)
	var finish=smoothstep(8.27,8.84,t)-smoothstep(9.71,10.43,t)
	return 3.36*sprint+1.24*walk+3.12*finish

func update_view(real_dt:float):
	var dt = real_dt * [0.,.5,1.][playback]
	if playback == 0 and did_pose and not _reframe: return
	_reframe = false
	stream += dt
	if fall_study:
		fall_study.frame(self,dt,real_dt)
		return
	if earth_mode:
		earth.view(dt,real_dt)
		did_pose=true
		return
	if site_mode:
		_site_view(dt,real_dt)
		return
	if descent:
		model.descent.advance(dt)
		descent.view(self)
		return
	var pace=provider.study_pace(stream,actor.pace) if role==10 else actor.pace
	if firing:
		# [FICTIONAL] Bring the hull to rest for one pass. Drive through
		# the next turn, with a separate run-out and brake before repeat.
		if role in [3,14]:
			pace=.0
		elif role==13:
			var time=fposmod(stream,8.)
			pace*=.733*smoothstep(2.15,4.23,time)*(1.-smoothstep(5.72,7.74,time))
		else:
			var phase_t=fposmod(stream,9.)
			pace*=.63*smoothstep(2.61,4.82,phase_t)*(1.-smoothstep(6.53,8.86,phase_t))
	if shell<2:
		# Ease a change of gait without restarting the motion or moving the
		# isolated viewer off this member. Rest still lets the actor breathe.
		if low_walk: pace=_low_pace(stream)
		elif drill: pace=_drill_pace(stream)
		elif stride_mode>0: pace=[0.,1.26,3.26,0.][stride_mode]
		if foot_speed<0.: foot_speed=pace
		foot_speed=pace if drill or low_walk else move_toward(foot_speed,pace,dt*3.85)
		pace=foot_speed
	if lamp_view:
		lamp_clock+=dt
		pace=_lamp_pace(lamp_clock,pace)
	var lift = game.company.ALTITUDE[shell]
	if lifting and role==7:
		lift=model.jet.course.sample(stream,actor,model.jet)
	elif lifting:
		lift=model.rehearsal.sample(stream,actor,stage.home_yaw)
	elif not wrecked and (dt>0. or not did_pose): _circuit(actor.travel+pace*dt,pace)
	elif wrecked: model.fall(dt)
	model.position = Vector3(actor.pos.x,game.terrain.height(actor.pos)+lift,actor.pos.y)
	model.rotation.y = actor.yaw
	var cam = game.camera
	var requested=maxf(cam.follow_min,zoom*_framing_range())
	if member_index>=0 and not pack_mode and not gear_mode:
		# [FICTIONAL] Let the front lens approach the eye line. Pull
		# back through a side orbit to clear the ear cups and the pack.
		var aside=absf(angle_difference(theta,PI-2.43))
		requested=maxf(requested,lerpf(.323,.591,smoothstep(1.22,2.71,aside)))
	# Pull out from the kit to a stable full-figure view. A fast
	# shoulder and the loose end of the load should move in frame.
	var full=smoothstep(1.28,2.36,zoom) if gear_mode and (drill or low_walk or brace_index>0) else .0
	cam.range_m=requested+1.38*full
	var motion = game.gfx.motion and playback>0
	var range_m = cam.next_range(real_dt,motion)
	if (dt>0. or not did_pose) and not wrecked:
		# The route restarts on a new subject; the shared wind, expression
		# and breathing clock keeps its phase and freezes with playback.
		var clock = game._elapsed+dt if shell<2 else stream
		var support=game.company.footing if shell<2 else game.terrain
		provider.pose(model,actor,support,dt,clock,range_m)
		did_pose = true
	if aviation:
		if aviation<9 and model.pilots.is_empty(): provider.pose(model,actor,game.terrain,.0,stream,3.)
		Tandem.lens(self,cam)
		return
	if driver_view==3 and model.driver:
		_inside_view(cam)
		return
	var mark = model.position + Vector3.UP*game.company.INSPECT[shell]
	if transit_lead>0. and not firing and not wrecked and panel_index<0 and tyre_view<0:
		# The long stowed tube leads the chassis through the turn.
		mark+=model.body.global_basis*Vector3.FORWARD*transit_lead
	if firing and not wrecked and panel_index<0 and tyre_view<0:
		# Leave space ahead of the muzzle. Keep the lens on the pivot rather
		# than following the brief recoil displacement into the breech.
		var mount=model.mount
		var tip=mount.front if role==14 else mount.end
		var head=mount.upper.to_global(mount.hinge+Basis(Vector3.RIGHT,mount.pitch)*(tip-mount.hinge))
		mark=mark.lerp(head,.401 if shell==3 else .307)
	if actor.air:
		# Track the sprung body rather than the route beneath it. A few
		# centimetres of heave are prominent at macro viewing distances.
		mark = model.get_child(0).global_position
		if role == 8: mark.y += .48
	if member_index>=0:
		var member=model.members[member_index]
		if gear_mode:
			var pose=member.rig.get_bone_global_pose(member.bones[2])*member.gear.model.transform
			mark=member.rig.global_transform*pose*member.gear.model.mesh.get_aabb().get_center()
			if full>.0: mark=mark.lerp(member.global_position+Vector3.UP*(.917*member.height_scale),full)
		elif pack_mode: mark=member.pack_focus()
		else: mark=member.eye_line()-Vector3.UP*.019*smoothstep(.367,.62,range_m)
	elif shell < 2:
		for person in model.get_children():
			if person.has_meta("member"):
				# Keep the neckline in frame as the lens moves from the whole
				# group to a portrait. Don't lock the camera to each head bob.
				var close = 1.-smoothstep(2.1,5.6,range_m)
				mark = person.global_position+Vector3.UP*lerpf(1.08,1.57*person.height_scale,close)
				break
	cam.bearing = actor.yaw + (2.05 if role == 8 else 2.43) + theta
	if member_index>=0:
		cam.bearing=model.members[member_index].heading+2.43+theta
		if crop!=Vector2.ZERO:
			var horizontal=Vector3(cos(cam.bearing),0.,-sin(cam.bearing))
			var back=Vector3(sin(cam.bearing),0.,cos(cam.bearing))
			var vertical=Vector3.UP*cos(cam.elevation)-back*sin(cam.elevation)
			mark+=horizontal*crop.x+vertical*crop.y
	elif rack_view>=0:
		var bed=model.mount
		cam.bearing=actor.yaw+bed.yaw+[PI*.5,PI,.0][rack_view]+theta
		if rack_view==0:
			mark=bed.upper.to_global(bed.base_eye).lerp(bed.tube.to_global(bed.tip_eye),.5)
		else:
			var point=bed.front
			if rack_view==2: point.z=bed.BACKS[faction]
			mark=bed.tube.to_global(point)
	elif gun_view:
		# [FICTIONAL] Ride the hinge without following the sliding tube.
		# The stable frame makes both recoil and return visible at 1/2 speed.
		var gun=model.mount
		var along=Basis(Vector3.RIGHT,gun.pitch)*gun.axis
		mark=gun.upper.to_global(gun.hinge+along*(.178 if role==13 else (1.04 if gun.long_gun else .744)))
		if role==13 and faction!=1: mark.y+=.077
		cam.bearing=actor.yaw+gun.yaw+PI*.5+theta
	elif panel_index>=0:
		var wear=model.get_meta(&"surface_wear")
		var v:Vector4=wear.marks[panel_index]
		var piece=wear.groups[panel_index]
		var support=model.mount.parts[piece] if piece>=0 else model.body
		mark=support.to_global(Vector3(v.x,v.y,v.z))
		var panel_side=1. if v.x>=0. else -1.
		cam.bearing=actor.yaw+panel_side*(PI*.5-.19*clampf(v.z,-1.5,1.5))+theta
		if piece in [1,2,3] or (piece==4 and role==14): cam.bearing+=model.mount.yaw
	elif tyre_view>=0:
		mark=_tyre_mark()
		var hub=model.hubs[tyre_view]
		cam.bearing=actor.yaw+signf(hub.x)*(PI*.5-.154*hub.z)+theta
	elif lamp_view:
		mark=_lamp_mark()
		var bias=.217 if lamp_side==0 else -.217
		cam.bearing=actor.yaw+(PI+bias if lamp_view==1 else -bias)+theta
	elif windscreen:
		mark=_glass_mark()
		cam.bearing=actor.yaw+(_driver_angle() if driver_view else PI-.244*side)+theta
	elif wrecked and _tracked():
		var loss=model.separation
		if cabin:
			mark=model.body.to_global(loss.anchor)
			cam.bearing=actor.yaw+theta+(1.34 if loss.left_edge<.0 else -1.34)
		elif loss.mode==loss.Free:
			# Share the frame between the carriage and the released mass.
			mark=mark.lerp(model.mount.upper.to_global(loss.centre),.407)
	elif cabin:
		mark=model.body.to_global(model.salvage.get_meta(&"interior").get_meta(&"focus"))
		cam.bearing=actor.yaw+1.93+theta
	var framing = 0. if clean else range_m * .105
	var aim = Vector2(mark.x,mark.z)-Vector2(cos(cam.bearing),-sin(cam.bearing))*framing
	cam.frame_at(aim,mark.y-game.terrain.height(aim),false)
	cam.view(real_dt,false,motion,false,game.gfx.quality)

func _pan(relative:Vector2):
	var camera=game.camera
	var height=get_viewport().get_visible_rect().size.y
	if height<=0.: return
	var width=2.*camera.range_m*tan(deg_to_rad(.5*camera.fov))/height
	var reach=Vector2(.356,.361) if pack_mode else Vector2(.184,.165)
	if gear_mode: reach=Vector2(.58,.37)
	crop=(crop+relative*Vector2(-width,width)).clamp(-reach,reach)
	_reframe=true

func _unhandled_input(event):
	if game.mode!="study": return
	if event is InputEventKey and event.pressed and not event.echo:
		if game.daybar.handle(event):
			get_viewport().set_input_as_handled()
			return
		match event.keycode:
			KEY_F4,KEY_ESCAPE: _back()
			KEY_O: _lens()
			KEY_F7: game.action("gfx",{night_vision=not game.gfx.night_vision})
			KEY_F3:
				clean = not clean
				panel.visible = not clean
				_reframe = true
			KEY_SPACE: _rate(2 if playback==0 else 0)
			KEY_TAB: _section(0 if earth_mode else (2 if site_mode else 1))
			KEY_T: _section(2)
			KEY_L:
				if site_mode: _phase(7)
				elif not earth_mode: _lamp_view()
			KEY_V,KEY_U:
				if site_mode: _phase(5 if event.keycode==KEY_V else 6)
				elif event.keycode==KEY_U and low_key.visible: _crouch()
				elif event.keycode==KEY_U and _tracked() and wrecked: _links()
				elif event.keycode==KEY_V and drill_key.visible: _drill()
				else: return
			KEY_P:
				if not site_mode or steps[2].disabled: return
				_phase(2)
				_focus()
			KEY_K:
				if site_mode: _phase(8)
				elif shot_key.visible: _fire_rifle()
			KEY_H: _hands()
			KEY_J: _phase(SiteStudy.BENCH)
			KEY_B:
				if site_mode: _phase(SiteStudy.CARRY)
				elif brace_key.visible: _brace()
			KEY_N: _wall_cycle()
			KEY_W: _windscreen()
			KEY_Y: _wheel_view()
			KEY_M: _stride()
			KEY_D: _wear()
			KEY_R: _restart()
			KEY_C: _focus()
			KEY_G: _pack()
			KEY_LEFT,KEY_RIGHT:
				if earth_mode:
					earth.select(posmod(earth.profile+(-1 if event.keycode==KEY_LEFT else 1),16))
					get_viewport().set_input_as_handled()
					return
				var count=Book.BUILDINGS.size() if site_mode else Book.UNITS.size()
				var current=site_index if site_mode else role
				_role(posmod(current+(-1 if event.keycode==KEY_LEFT else 1),count))
			KEY_1,KEY_2,KEY_3,KEY_4: _force(event.keycode-KEY_1)
			_: return
	elif event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_LEFT: rotating = event.pressed
		elif event.button_index==MOUSE_BUTTON_RIGHT and member_index>=0:
			if event.pressed:
				shift_travel=.0
			elif shifting and shift_travel<3.:
				crop=Vector2.ZERO
				_reframe=true
			shifting=event.pressed
		elif event.pressed:
			_reframe = true
			if driver_view==3 or Tandem.GROUP[aviation]==3:
				if event.button_index==MOUSE_BUTTON_WHEEL_UP: seat_zoom=maxf(.704,seat_zoom*.86)
				if event.button_index==MOUSE_BUTTON_WHEEL_DOWN: seat_zoom=minf(1.38,seat_zoom/.86)
				get_viewport().set_input_as_handled()
				return
			if event.button_index==MOUSE_BUTTON_WHEEL_UP:
				if earth_mode:
					zoom=maxf((1.66 if earth.lens==3 else 2.1)/earth.frame_range(),zoom*.86)
				elif site_mode:
					var minimum=(.752 if site.close_crew() else 1.66) if site.detail_camera else maxf(1.66,site.span.length()*.51)
					zoom=maxf(minimum/site.frame_range(),zoom*.86)
				else:
					var minimum=.134 if lamp_view else (.20 if shell<2 else .30)
					zoom = maxf(maxf(minimum,game.camera.follow_min/_framing_range()),zoom*.86)
			if event.button_index==MOUSE_BUTTON_WHEEL_DOWN: zoom = minf(2.4,zoom/.86)
	elif event is InputEventMouseMotion and shifting:
		shifting=member_index>=0 and event.button_mask & MOUSE_BUTTON_MASK_RIGHT != 0
		if shifting:
			shift_travel+=event.relative.length()
			_pan(event.relative)
	elif event is InputEventMouseMotion and rotating:
		rotating = event.button_mask & MOUSE_BUTTON_MASK_LEFT != 0
		if rotating:
			_reframe = true
			if driver_view==3 or Tandem.GROUP[aviation]==3:
				var lim=Vector2(.182,.187) if aviation else Vector2(.071,.069)
				seat_turn=(seat_turn+event.relative*Vector2(-.004,.004)).clamp(-lim,lim)
				get_viewport().set_input_as_handled()
				return
			theta -= event.relative.x*.007
			var floor_angle = -.28 if (actor and actor.air) or member_index>=0 or (site_mode and site.close_crew()) else .03
			game.camera.elevation = clampf(game.camera.elevation+event.relative.y*.004,floor_angle,1.48)
	else: return
	get_viewport().set_input_as_handled()
