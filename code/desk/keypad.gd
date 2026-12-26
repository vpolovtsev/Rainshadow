extends Control
# [FICTIONAL] Control hints describe available game actions.

# The instrument shells swallow stray releases. Only a matching key
# on press and release can submit. The map has its own drag capture.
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
var _modifiers:int
var _focus:bool
var _shields:Array[Rect2]=[]
var scroll_area=Rect2()
var hovered:Hit
var _pointer=Vector2.INF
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
	_shields.clear()
	scroll_area=Rect2()
	hovered=null


# A cursor change asks the OS for its last position. Keep forwarded
# viewport events local and never invalidate hover halfway through a draw.
func finish():
	if not _pointer.is_finite() or _pointer.distance_squared_to(get_local_mouse_position())>1.: return
	var shape=CURSOR_ARROW
	if hovered: shape=CURSOR_POINTING_HAND if hovered.enabled else CURSOR_FORBIDDEN
	if mouse_default_cursor_shape!=shape: mouse_default_cursor_shape=shape


func shield(bounds:Rect2):
	_shields.append(bounds)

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
	hovered=key
	hint = help
	anchor = area
	return true

func pushing(command:String, value:Variant) -> bool:
	return command == _down and value == _argument

func reset() -> void:
	_pointer=Vector2.INF
	_down = ""
	hovered=null
	_shields.clear()
	_count = 0
	_over = -1

func _at(p:Vector2) -> int:
	for i in _count:
		if _keys[i].area.has_point(p):
			return i
	return -1

func _has_point(p:Vector2) -> bool:
	if _at(p)>=0: return true
	for box in _shields:
		if box.has_point(p): return true
	return false

func _exit_key() -> void:
	_pointer=Vector2.INF
	_over = -1
	get_parent().queue_redraw()

func _gui_input(event:InputEvent) -> void:
	if event is InputEventMouse: _pointer=event.position
	if event is InputEventMouseMotion:
		if _over != _at(event.position):
			get_parent().queue_redraw()
	elif event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		if event.pressed and scroll_area.has_point(event.position):
			action.emit("page",-1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1)
		accept_event()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var at = _at(event.position)
		var key = _keys[at] if at >= 0 else null
		if event.pressed:
			_down=""
			_modifiers=event.get_modifiers_mask()
			_focus=event.double_click
			if key and key.enabled:
				_down = key.command
				_argument = key.value
		else:
			var submit = key and key.enabled and pushing(key.command,key.value)
			_down = ""
			if submit:
				if key.command=="roster":
					action.emit("roster",{id=key.value,add=(_modifiers&KEY_MASK_SHIFT)!=0,
						like=(_modifiers&KEY_MASK_CTRL)!=0,focus=_focus})
				else:
					action.emit(key.command,key.value)
		accept_event()
		get_parent().queue_redraw()
