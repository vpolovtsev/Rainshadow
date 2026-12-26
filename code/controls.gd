extends Node
# [FICTIONAL] Selection, group timing and contextual orders follow the game rules.

var app
var cam
var chart
var dragging = false
var multiple = false
var add_selection = false
var groups = {}
var member = -1
var _last_recall = 0
var _last_group = -1

func setup(game):
	app = game
	cam = app.camera
	chart = app.reticle
	groups.clear()
	_last_recall=0
	_last_group=-1
	member = -1
	release()

func release():
	dragging = false
	chart.picking = false

func _unhandled_input(event):
	if not app or app.busy or app.mode=="study": return
	if event is InputEventKey and event.pressed and not event.echo:
		if _key(event): get_viewport().set_input_as_handled()
		return
	if app.mode!="play": return
	if event is InputEventMouseMotion and dragging:
		cam.drag(event.relative,event.ctrl_pressed)
	elif event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_MIDDLE: dragging = event.pressed
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed:
					var scale_by = maxf(.01,event.factor) if event.factor!=0. else 1.
					cam.wheel(scale_by if event.button_index==MOUSE_BUTTON_WHEEL_UP else -scale_by,event.position)
			MOUSE_BUTTON_LEFT:
				if event.pressed:
					if app.tool in ["place","fire"] and app.sim.sandbox:
						app.sandbox_click(event.position,event.shift_pressed,event.ctrl_pressed)
					elif app.tool == "build":
						var pos = cam.ground_at(event.position)
						if not pos.is_finite(): return
						var error = app.sim.build(app.blueprint,pos,chart.preview_yaw)
						if app.accept(error,"Construction authorized") and not event.shift_pressed: app.reset_tool()
					elif app.tool == "garrison":
						_enter_building(event.position,true)
					elif app.tool != "select":
						_issue(app.tool,cam.ground_at(event.position))
					else:
						chart.picking = true
						chart.origin = event.position
						multiple = event.double_click
						add_selection = event.shift_pressed
				elif chart.picking:
					_complete(event.position)
			MOUSE_BUTTON_RIGHT:
				if not event.pressed: return
				if app.tool != "select": app.reset_tool()
				elif not app.ids.is_empty():
					var hit = app.sim.entities.get(chart.pick(event.position))
					if app.sim.entities[app.ids[0]].building: _issue("rally",cam.ground_at(event.position))
					elif hit and hit.team!=0: _issue("engage",hit.pos,hit.id)
					elif _enter_building(event.position,false): pass
					elif _cover(event.position): pass
					else: _issue("move",cam.ground_at(event.position))
	get_viewport().set_input_as_handled()

func _cover(screen):
	var found=chart.cover_at(screen)
	if not found: return false
	var reason=app.sim.seek_cover(app.ids[0],found.item,found.at)
	if app.accept(reason,"Moving to cover"): chart.show_order(found.at)
	return true


func _enter_building(screen,explicit):
	if app.ids.is_empty() or (not explicit and app.ids.size()>1): return false
	var unit = app.sim.entities.get(app.ids[0])
	if not unit or unit.building or unit.kind>=2: return false
	var p = cam.ground_at(screen)
	var room = chart.room_at(screen,p)
	if not room and not explicit: return false
	var reason = app.sim.shelter(unit.id,"enter",room)
	if app.accept(reason,"Section moving to garrison"):
		chart.show_order(unit.dest)
		app.reset_tool()
	return true

func _input(event):
	# A release over a panel can end a world drag without clicking through it.
	if not app or app.busy or not event is InputEventMouseButton or event.pressed: return
	if event.button_index==MOUSE_BUTTON_MIDDLE: dragging = false
	if event.button_index==MOUSE_BUTTON_LEFT and chart.picking:
		if get_viewport().gui_get_hovered_control() != null: chart.picking = false

func _issue(cmd:String,pos:Vector2,target:int=0):
	if not pos.is_finite(): return
	var result = app.sim.order(app.ids,cmd,pos,target)
	if app.accept(result,cmd.capitalize()+"  /  "+str(app.ids.size())):
		if cmd!="stop": chart.show_order(pos)
		app.reset_tool()

func chart_order(point:Vector2):
	if not point.is_finite() or app.mode!="play" or app.sim.sandbox: return
	if app.tool not in ["select","advance","ground"]:
		app.reset_tool()
		return
	if app.ids.is_empty():
		app.accept("Select a formation or production site","")
		return
	var e=app.sim.entities.get(app.ids[0])
	if not e or e.owner!=0: return
	# The map gives point orders only. Never probe a hidden position for
	# targets, shelter or structures. Production sites set a rally point.
	_issue(app.tool if app.tool!="select" else ("rally" if e.building else "move"),point)


func roster(value:Dictionary):
	if app.mode!="play" or app.sim.sandbox: return
	var e=app.sim.entities.get(value.id)
	if not e or e.owner!=0 or e.hp<=.0: return
	release()
	app.reset_tool()
	app.orbit=false
	var ids=[e.id]
	var add=value.add and not e.building
	if value.like and not e.building:
		for unit in app.sim.entities.values():
			if unit.id==e.id or unit.owner!=0 or unit.building or unit.hp<=.0: continue
			if unit.design==e.design: ids.append(unit.id)
	if add and ids.all(func(id): return id in app.ids):
		var kept=app.ids.filter(func(id): return not id in ids and app.sim.entities.has(id))
		_select(kept,false)
	else:
		_select(ids,add)
	if value.focus: cam.jump(e.pos)


func _select(ids:Array, additive:bool):
	cam.follows = false
	member = -1
	var buildings = not ids.is_empty() and app.sim.entities[ids[0]].building
	var prior=null if app.ids.is_empty() else app.sim.entities.get(app.ids[0])
	if not additive or buildings or not prior or prior.building: app.ids.clear()
	for id in ids:
		if not app.ids.has(id): app.ids.push_back(id)
	if not app.ids.is_empty(): app.cue("ui")
	app.refresh_due = 0.

func _complete(pos:Vector2):
	chart.picking = false
	if pos.distance_to(chart.origin)>5.*chart.scale_px:
		_select(chart.box(chart.origin,pos),add_selection)
		return
	var id = chart.pick(pos)
	var e = app.sim.entities.get(id)
	if not e or e.owner!=0:
		_select([],add_selection)
	elif multiple and not e.building:
		_select(chart.visible_kind(e.design),add_selection)
	else:
		_select([id],add_selection)
		if not e.building and e.kind < 2 and (not e.room or e.dug_in) and id==app.ids[0]:
			var closest = INF
			for child in app.nodes[id].get_children():
				if child is Node3D and child.has_meta("member") and child.visible:
					var p = cam.unproject_position(child.global_position+Vector3.UP*1.02)
					if pos.distance_squared_to(p) < closest:
						closest = pos.distance_squared_to(p)
						member = child.carriage

func follow(zoom:bool):
	if app.ids.is_empty() or not app.nodes.has(app.ids[0]):
		cam.follows = false
		return
	var subject = app.company.subject(app.ids[0],member)
	var p = Vector2(subject.x,subject.z)
	var h = subject.y-app.terrain.height(p)
	cam.frame_at(p,h,zoom)
	var e = app.sim.entities[app.ids[0]]
	# The diagonal bounds all headings; include the raised storeys as
	# the lens can also turn overhead.
	cam.follow_min = 2.+e.box.size.length()*.71 if e.building else (18. if e.room and not e.dug_in else 1.66)
	cam.range_m = maxf(cam.range_m,cam.follow_min)
	if zoom:
		cam.bearing = e.yaw+2.39
		cam.range_m = 34. if e.building or (e.room and not e.dug_in) else [8.7,8.7,18.,20.,4.2,6.4,2.65,37.,36.,16.][e.kind]
		cam.elevation = .297 if e.dug_in else (.128 if not e.building else .42)
	cam.follows = true

func _key(event:InputEventKey) -> bool:
	var code = event.keycode
	if event.alt_pressed: return false
	var editing = get_viewport().gui_get_focus_owner()
	if editing is LineEdit and code not in [KEY_ESCAPE,KEY_F5,KEY_F1]: return false
	if app.daybar.handle(event): return true
	match code:
		KEY_F1: app.action("close" if app.mode=="manual" else "manual")
		KEY_F4:
			if app.mode=="brief": app.action("studies")
		KEY_F5: app.action("close" if app.mode=="options" else "options")
		KEY_F8:
			if app.mode=="brief": app.action("sandbox")
			elif app.mode=="play" and app.sim.sandbox: app.action("lab_fold")
		KEY_F7: app.action("gfx",{night_vision=not app.gfx.night_vision})
		KEY_F6: app.action("gfx",{vsync=not app.gfx.vsync})
		KEY_F11: app.action("gfx",{fullscreen=not app.gfx.fullscreen})
		KEY_F2: app.action("gfx",{bank=1-app.gfx.bank})
		KEY_F3:
			if app.mode=="play": app.hidden = not app.hidden
		KEY_P:
			if app.mode=="pause": app.action("resume")
			elif app.mode=="play": app.action("pause")
		KEY_ESCAPE:
			if app.mode!="play": app.action("close")
			elif app.hidden: app.hidden = false
			elif app.orbit: app.orbit = false
			elif app.tool!="select": app.reset_tool()
			elif not app.ids.is_empty(): _select([],false)
			else: app.action("pause")
		_:
			if app.mode!="play": return false
			if code==KEY_O:
				app.action("cycle_optics")
				return true
			if app.sim.sandbox:
				match code:
					KEY_Y: app.action("lab_port",event.shift_pressed); return true
					KEY_I: app.action("lab_lane"); return true
					KEY_C: app.action("lab_lens"); return true
					KEY_K: app.action("lab_freeze"); return true
					KEY_PERIOD,KEY_KP_PERIOD: app.action("lab_frame"); return true
					KEY_J: app.action("lab_rate",app.speed-1); return true
					KEY_L: app.action("lab_rate",app.speed+1); return true
					KEY_V: app.action("lab_select"); return true
					KEY_F: app.action("lab_fire"); return true
					KEY_T,KEY_B,KEY_A: return true
			match code:
				KEY_V: app.action("labels")
				KEY_Z: app.action("smoke",event.shift_pressed)
				KEY_H: app.action("hq")
				KEY_T: app.action("build",5)
				KEY_B: app.action("build",4)
				KEY_R:
					if app.tool in ["build","place"]: chart.preview_yaw = wrapf(chart.preview_yaw+PI*.5,-PI,PI)
				KEY_U: app.action("fortify")
				KEY_G: app.action("garrison",null)
				KEY_A: app.action("order","advance")
				KEY_F: app.action("order","ground")
				KEY_X: app.action("order","stop")
				KEY_L: app.action("orbit")
				KEY_SPACE:
					if cam.follows: cam.follows = false
					else: follow(true)
				_:
					if code<KEY_1 or code>KEY_9: return false
					var key = code-KEY_0
					if event.ctrl_pressed:
						groups[key] = app.ids.duplicate()
						app.accept("","Group %d   /   %d selected"%[key,app.ids.size()])
					elif groups.has(key):
						var roster = groups[key].filter(func(id): return app.sim.entities.has(id))
						_select(roster,event.shift_pressed)
						var now = Time.get_ticks_msec()
						if _last_group==key and now-_last_recall < 420: follow(false)
						_last_group = key
						_last_recall = now
	app.refresh_due = 0.
	return true
