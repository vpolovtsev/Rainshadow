extends SceneTree
# [FICTIONAL] Fit the live preview, handbook and editable rating text.
const Book = preload("res://code/book.gd")
const Game = preload("res://code/rainshadow.gd")
const Study = preload("res://code/studies.gd")
const Menu = preload("res://code/menu.gd")
const Plate = preload("res://code/menu/plate.gd")
const SIZES = [Vector2(1280,720),Vector2(1366,768),Vector2(1600,900),Vector2(1920,1080),Vector2(2560,1440),Vector2(3840,2160)]
var failures=0
var subjects=0
var captions=0

func _initialize(): call_deferred("exercise")
func verify(ok,label):
	if not ok:
		failures+=1
		if failures<24: print("FAIL ",label)

func lines(s):
	for line in [s.nameplate,s.stats,s.ratings,s.pace_line,s.help,s.wall_help]:
		var pt=line.get_theme_font_size("font_size")
		var font=line.get_theme_font("font")
		var dims=font.get_string_size(line.text,HORIZONTAL_ALIGNMENT_LEFT,-1,pt)
		verify(dims.x<=line.size.x and pt>=roundi(s.panel.unit*9),"fit %s   %s vs %s"%[line.text,dims,line.size])
		captions+=1

func face_buttons(s):
	var active=not (s.site_mode or s.earth_mode) and Book.CHASSIS[s.role]<2
	var tracked=not (s.site_mode or s.earth_mode) and s.role in [2,3]
	var glass=not (s.site_mode or s.earth_mode) and Book.CHASSIS[s.role]==9
	var flight=not (s.site_mode or s.earth_mode) and s.role in [7,8]
	var windows=glass or flight
	var wall=s.site_mode and s.site_index<4
	var workers=s.site_mode and s.site_index in [1,2,3,4]
	verify(s.portrait_key.visible==active and s.pack_key.visible==active and s.gear_key.visible==active and s.member_key.visible==active and s.stride_key.visible==active and s.fall_key.visible==active and s.brace_key.visible==active and s.help.visible==(not (active or windows or wall or workers or tracked)),"portrait control visibility")
	verify(s.steps[8].visible==wall and s.next_wall.visible==(wall and s.phase==8) and s.wall_help.visible==(wall and not workers and s.phase!=8),"finish control visibility")
	var earlier=s.steps[8]
	for key in [s.steps[9],s.steps[10]]:
		verify(key.visible==(workers and s.phase!=8) and key.disabled!=workers,"worksite detail availability")
		if key.visible:
			var text=Plate.SANS.get_string_size(key.caption,HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(16*key.unit))
			var hint=Plate.MONO.get_string_size(key.hint,HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(12*key.unit))
			verify(text.x+hint.x+12*key.unit<=key.size.x and Rect2(Vector2.ZERO,s.panel.size).encloses(key.get_rect()),"worker view "+key.caption)
			verify(earlier.get_rect().end.x<=key.position.x and key.position.y>=s.modes[0].get_rect().end.y,"worksite controls clear")
			earlier=key
	if wall:
		for k in [s.steps[8],s.next_wall]:
			verify(Rect2(Vector2.ZERO,s.panel.size).encloses(k.get_rect()),"finish control in panel")
			verify(k.position.y>=s.modes[0].get_rect().end.y,"finish clears playback")
			var text=Plate.SANS.get_string_size(k.caption,HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(16*k.unit))
			var hotkey=Plate.MONO.get_string_size(k.hint,HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(12*k.unit))
			verify(text.x+hotkey.x+12*k.unit<=k.size.x,"finish button "+k.caption)
		for other in [s.next_wall,s.wall_help]:
			verify(not s.steps[8].get_rect().intersects(other.get_rect()),"finish clears alternative hint")
	var track_x=0.
	verify(s.tracked_keys.size()==4,"four tracked vehicle controls")
	# Physical order along the strip is Y,H,R,D.
	for n in [0,3,1,2]:
		var button=s.tracked_keys[n]
		verify(button.visible==tracked,"track detail controls")
		if not tracked: continue
		verify(button.position.x>=track_x and button.position.y>=s.modes[0].get_rect().end.y and
			Rect2(Vector2.ZERO,s.panel.size).encloses(button.get_rect()),"track detail placement")
		var hotkey=Plate.MONO.get_string_size(button.hint,HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(12*button.unit))
		for label in [["Tracks","Whole","Links"],["Replay","Next"],["Damage","Reset"],["Gun","Whole","Loss"]][n]:
			var size=Plate.SANS.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(16*button.unit))
			verify(size.x+hotkey.x+12*button.unit<=button.size.x,"track button "+label)
		track_x=button.get_rect().end.x
	verify(s.tyre_key.visible==windows and s.windscreen_key.visible==windows and s.action_key.visible==windows and s.lamp_key.visible==windows,"windscreen control visibility")
	if flight:
		verify([s.windscreen_key.caption,s.lamp_key.caption,s.tyre_key.caption,s.action_key.caption]==["Crew","Inside","Tail" if s.role==7 else "Hubs","Damage"],"four aircraft stations")
		verify([s.windscreen_key.hint,s.lamp_key.hint,s.tyre_key.hint,s.action_key.hint]==["W","L","Y","D"],"aircraft shortcuts")
	if windows:
		for button in [s.windscreen_key,s.lamp_key,s.tyre_key,s.action_key]:
			verify(Rect2(Vector2.ZERO,s.panel.size).encloses(button.get_rect()),"glass control in panel")
			verify(button.position.y>=s.modes[0].get_rect().end.y,"glass clears playback")
			var options=["Lights","Whole","Replay","Next","Rack"] if button==s.lamp_key else ([button.caption,"Whole"] if button!=s.action_key else ["Damage","Pane","Front","Rear","Angle","Inside","Reset"])
			if flight: options=[button.caption,"Whole" if button!=s.action_key else "Next"]
			for title in options:
				var size=Plate.SANS.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(16*button.unit))
				var hint=Plate.MONO.get_string_size(button.hint,HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(12*button.unit))
				verify(size.x+hint.x+12*button.unit<=button.size.x,"glass button "+title)
				captions+=1
		verify(s.windscreen_key.get_rect().end.x<=s.lamp_key.position.x and s.lamp_key.get_rect().end.x<=s.tyre_key.position.x and s.tyre_key.get_rect().end.x<=s.action_key.position.x,"glass and lamp buttons clear")
	var weapon=tracked or (s.role in [13,14] and not (s.site_mode or s.earth_mode))
	verify(s.drill_key.visible==(active or weapon or flight),"movement drill, lift and weapons availability")
	var title_v=("Pass" if s.lifting else "Lift") if flight else ("Fire" if weapon else "Drill")
	if flight and s.role==7: title_v="Orbit" if s.lifting else "Pass"
	verify(s.drill_key.caption==title_v,"context for V")
	verify(s.low_key.visible==active and s.low_key.caption=="Low" and s.low_key.hint=="U","low walk on foot only")
	var controls=s.modes.duplicate()
	if active: controls.append(s.low_key)
	if active or weapon or flight: controls.append(s.drill_key)
	var right_edge=0.
	for key in controls:
		var width=Plate.SANS.get_string_size(key.caption,HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(16*key.unit)).x
		if key.hint!="": width+=Plate.MONO.get_string_size(key.hint,HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(12*key.unit)).x
		verify(key.position.x>=right_edge and key.get_rect().end.x<=s.panel.size.x and
			width+8.*key.unit<=key.size.x,"playback fit %s %.2f in %.2f at %.2f"%[key.caption,width+8.*key.unit,key.size.x,key.unit])
		right_edge=key.get_rect().end.x
	if not active: return
	var box=Rect2(Vector2.ZERO,s.panel.size)
	var last
	verify(box.encloses(s.fall_key.get_rect()) and s.fall_key.get_rect().end.y<=s.modes[0].position.y,"fall control clears playback")
	verify(box.encloses(s.brace_key.get_rect()) and s.brace_key.get_rect().end.y<=s.modes[0].position.y and s.fall_key.get_rect().end.x<=s.brace_key.position.x,"balance control fits")
	var choices=[["Face","Group","Out"],["Pack","Group","Out"],["Kit","Group","Out"],["Next","5/5","Play"],["Auto","Walk","Run","Rest","Pace","Exit"]]
	var index=0
	for k in [s.portrait_key,s.pack_key,s.gear_key,s.member_key,s.stride_key]:
		if last: verify(last.get_rect().end.x<=k.position.x,"Adjacent group controls are clear")
		last=k
		verify(box.encloses(k.get_rect()),"portrait control in panel")
		verify(k.position.y>=s.modes[0].get_rect().end.y,"portrait clears playback")
		var unit=k.unit
		var point=roundi(16*unit)
		var hotkey=Plate.MONO.get_string_size(k.hint,HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(12*unit))
		for title in choices[index]+[k.caption]:
			var size=Plate.SANS.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,point)
			verify(size.x+hotkey.x+12*unit<=k.size.x and size.y<=k.size.y,"portrait button "+title)
			captions+=1
		index+=1

func buttons(s):
	var cells=[]
	for i in s.roles.size():
		var key=s.roles[i]
		verify(key.visible==(not s.site_mode or i<9),"visibility %d"%i)
		if not key.visible: continue
		verify(key.art_force==s.faction and key.art_site==s.site_mode and key.art_index==i,"portrait binding %d"%i)
		var text=Plate.SANS.get_string_size(key.caption,HORIZONTAL_ALIGNMENT_LEFT,-1,key.card_size())
		verify(text.x+roundf(51*key.unit)+roundf(4*key.unit)<=key.size.x,"caption %s at %f"%[key.caption,key.unit])
		verify(key.chosen==(i==(s.site_index if s.site_mode else s.role)),"selected %d"%i)
		var area=key.get_rect()
		verify(Rect2(Vector2.ZERO,s.panel.size).encloses(area),"button in panel")
		for other in cells: verify(not area.intersects(other),"portrait collision")
		if s.site_mode:
			for step in s.steps: verify(not area.intersects(step.get_rect()),"site phase collision")
		else: verify(area.end.y<=s.modes[0].position.y-27.*s.panel.unit,"playback controls clear")
		cells.append(area)
	subjects+=cells.size()

func exercise():
	Book.configure()
	# Supply a real settings model without opening a world for caption tests.
	var settings=Game.new()
	var s=Study.new()
	s.game=settings
	root.add_child(s)
	s._controls()
	var guide=Menu.new()
	root.add_child(guide)
	var extreme=Book.unit(0,0).duplicate()
	for param in Book.LIMITS:
		if extreme.has(param): extreme[param]=Book.LIMITS[param][1]
	for screen in SIZES:
		s.panel.reflow(screen)
		for profile in Game.Optics.NAMES.size():
			for quality in 3:
				settings.gfx.optics=profile
				settings.gfx.quality=quality
				s._lens_caption()
				var key=s.lens_key
				var name=Game.Optics.NAMES[0 if quality==0 else profile]
				verify(key.caption=="Lens  "+name and key.disabled==(quality==0) and settings.gfx.optics==profile,"lens choice and Fast bypass")
				var label=Plate.SANS.get_string_size(key.caption,HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(16*key.unit))
				var hint=Plate.MONO.get_string_size(key.hint,HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(12*key.unit))
				verify(label.x+hint.x+12*key.unit<=key.size.x and Rect2(Vector2.ZERO,s.panel.size).encloses(key.get_rect()),"lens button "+name)
				captions+=1
		for f in 4:
			s.site_mode=false
			s.faction=f
			for i in Book.UNITS.size():
				s.role=i
				s._choices()
				s._unit_title(Book.unit(i,f))
				face_buttons(s)
				lines(s)
			buttons(s)
		s._unit_title(extreme)
		lines(s)
		for field in ["armor_side","armor_back","armor_front","damage","penetration"]: extreme[field]=9999.98
		s._unit_title(extreme)
		lines(s)
		s.site_mode=true
		for i in Book.BUILDINGS.size():
			s.site_index=i
			for mode in [8,9,10]:
				s.phase=mode
				s._choices()
				face_buttons(s)
			s.phase=0
			s._choices()
			s._site_title(Book.BUILDINGS[i])
			face_buttons(s)
			lines(s)
		buttons(s)
		s.site_mode=false
		s.earth_mode=true
		s._choices()
		face_buttons(s)
		var boxes=[]
		for widget in s.earth.widgets:
			verify(widget.visible and Rect2(Vector2.ZERO,s.panel.size).encloses(widget.get_rect()),"terrain key area")
			if widget is Plate.DeckButton:
				var text=Plate.SANS.get_string_size(widget.caption,HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(16*widget.unit))
				verify(text.x+4*widget.unit<widget.size.x,"terrain button "+widget.caption)
			for box in boxes: verify(not box.intersects(widget.get_rect()),"overlapping terrain buttons")
			boxes.append(widget.get_rect())
		for k in s.earth.shapes:
			verify(k.relief_icon and k.relief_icon.get_width()==96 and k.accessibility_name,"numbered terrain relief")
		s.earth_mode=false
		for chapter in Menu.Handbook.PAGES.size():
			guide.chapter=chapter
			guide._manual()
			var p=guide.plate
			guide.add_child(p)
			p.reflow(screen)
			await process_frame
			for item in p.get_children():
				var bounds:Rect2=item.get_meta("bounds")
				var room=(bounds.end*p.unit).round()-(bounds.position*p.unit).round()
				if item is Label:
					verify(item.size.x<=room.x and item.size.y<=room.y and item.get_visible_line_count()>=item.get_line_count(),"manual %d %s at %s"%[chapter,item.text,screen])
				elif item is Plate.DeckButton and bounds.position.y==98:
					var text=Plate.SANS.get_string_size(item.caption,HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(16*p.unit))
					verify(text.x+4*p.unit<=item.size.x,"chapter "+item.caption)
			guide.plate=null
			p.free()
		if not failures: print("PASS catalogue and manual at ",screen)
	s.free()
	settings.free()
	guide.free()
	print("Catalogue portraits %d, fitted lines %d, guide pages %d. Failures %d"%[subjects,captions,Menu.Handbook.PAGES.size()*SIZES.size(),failures])
	quit(int(failures>0))
