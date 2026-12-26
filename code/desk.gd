extends CanvasLayer
# [FICTIONAL] The command panel projects game state into the HUD.

signal action(key:String, value:Variant)

const DisplayPanel = preload("res://code/desk/panel.gd")
var _panel = DisplayPanel.new()
var lab_tools

func _ready() -> void:
	visible = false
	add_child(_panel)
	_panel.action.connect(action.emit)

func refresh(state:Dictionary) -> void:
	var playing = state.mode == "play" and not state.hidden
	if not playing:
		if visible:
			_panel.dismiss()
		visible = false
		if state.mode == "brief" or state.mode == "end":
			_panel.clear_field()
			if lab_tools: lab_tools.playback.game=null
		return
	visible = true
	var testing = state.sim.get("sandbox")!=null
	if testing and not lab_tools:
		lab_tools=preload("res://code/desk/sandbox.gd").new()
		add_child(lab_tools)
		lab_tools.action.connect(action.emit)
	if lab_tools: lab_tools.visible=testing
	_panel.visible=not testing
	if testing: lab_tools.refresh(state)
	else: _panel.refresh(state)

func _input(event:InputEvent) -> void:
	# Before a blueprint is chosen the list is purely a desk operation.
	if not visible or not event is InputEventKey or not event.pressed or event.echo: return
	if lab_tools and lab_tools.visible: return
	if event.keycode==KEY_TAB and not event.alt_pressed and not event.ctrl_pressed:
		_panel.toggle_chart()
		get_viewport().set_input_as_handled()
	elif event.keycode==KEY_I and not event.ctrl_pressed and not event.alt_pressed:
		_panel.toggle_income()
		get_viewport().set_input_as_handled()
	elif _panel.expanded and event.keycode==KEY_ESCAPE:
		_panel.toggle_chart()
		get_viewport().set_input_as_handled()
	elif _panel.palette and event.keycode==KEY_ESCAPE:
		_panel.close_palette()
		get_viewport().set_input_as_handled()
	elif _panel.ledger.visible and event.keycode==KEY_ESCAPE:
		_panel.close_income()
		get_viewport().set_input_as_handled()
