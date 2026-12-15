extends Control
# [FICTIONAL] Control hints describe available game actions.

# One hit surface shared by the illuminated keys. A dial, label or gap never
# captures a field click. The chart has its own independent drag capture.
signal action(key:String, value:Variant)

class Hit:
	var area:Rect2
	var command:String
	var value:Variant
	var enabled:bool

var _keys:Array[Hit] = []
var _count = 0
var _over = -1
var _down = ""
var _argument:Variant
var _pointer:Vector2
var hint:String
var anchor:Rect2

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	focus_mode = FOCUS_NONE
	mouse_force_pass_scroll_events = false
	mouse_exited.connect(_exit_key)

func begin() -> void:
	_count = 0
	_over = -1
	hint = ""
	_pointer = get_local_mouse_position()

func offer(area:Rect2, command:String, value:Variant, enabled:bool, help:String) -> bool:
	if _count == _keys.size():
		_keys.append(Hit.new())
	var key = _keys[_count]
	key.area = area
	key.command = command
	key.value = value
	key.enabled = enabled
	_count += 1
	if not area.has_point(_pointer):
		return false
	_over = _count-1
	mouse_default_cursor_shape = CURSOR_POINTING_HAND if enabled else CURSOR_FORBIDDEN
	hint = help
	anchor = area
	return true

func pushing(command:String, value:Variant) -> bool:
	return command == _down and value == _argument

func reset() -> void:
	_down = ""
	_count = 0
	_over = -1

func _at(p:Vector2) -> int:
	for i in _count:
		if _keys[i].area.has_point(p):
			return i
	return -1

func _has_point(p:Vector2) -> bool:
	return _at(p) >= 0

func _exit_key() -> void:
	_over = -1
	get_parent().queue_redraw()

func _gui_input(event:InputEvent) -> void:
	if event is InputEventMouseMotion:
		if _over != _at(event.position):
			get_parent().queue_redraw()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var at = _at(event.position)
		var key = _keys[at] if at >= 0 else null
		if event.pressed:
			if key and key.enabled:
				_down = key.command
				_argument = key.value
		else:
			var submit = key and key.enabled and pushing(key.command,key.value)
			_down = ""
			if submit:
				action.emit(key.command,key.value)
		accept_event()
		get_parent().queue_redraw()
