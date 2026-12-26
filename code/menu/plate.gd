extends Control
# [FICTIONAL] Menu metrics and choices display the current game settings.

const SANS = preload("res://ui/sans.ttf")
const MONO = preload("res://ui/mono.ttf")
const CREST = preload("res://ui/desk/crest.svg")
const WORDMARK = preload("res://ui/menu/rainshadow.svg")
const RELIEF = preload("res://ui/menu/relief.svg")
const DETENT = preload("res://ui/menu/detent.svg")
const PAPER = Color("e1e4da")
const SECONDARY = Color("a6b9b7")
const RAIL = Color("536665")
const MINT = Color("86cabe")
const AMBER = Color("efac56")
const INK = Color("0c171b")
const WIDTH = 368
const PAD = 18
const INNER = WIDTH - PAD * 2

enum { CHOICE, BUTTON, PRIMARY, ALERT, NAV, BASE }

# Native focus, release and key repeat behavior; only the faces are painted here.
class DeckButton extends BaseButton:
	const Cards = preload("res://code/desk/cards.gd")
	var relief_icon: Texture2D
	var art_index = -1
	var art_force = 0
	var art_site = false
	var art_scene = false
	var cover_hint=""
	var cover_rating=""
	var marked = false:
		set(value):
			if marked != value:
				marked = value
				queue_redraw()

	func set_scenery(index:int):
		if art_scene and index==art_index: return
		Cards.prepare_scenery()
		art_scene=true
		art_index=index
		queue_redraw()

	func set_card(index: int, force: int, site: bool):
		if not art_scene and index == art_index and force == art_force and site == art_site: return
		art_scene=false
		Cards.prepare()
		art_index = index
		art_force = force
		art_site = site
		queue_redraw()

	func card_size() -> int:
		var point = roundi(15 * unit)
		var room = size.x - roundf(51 * unit) - roundf((15 if marked else 4) * unit)
		while point > roundi(11 * unit) and SANS.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, point).x > room:
			point -= 1
		return point

	var caption: String:
		set(value):
			if caption != value:
				caption = value
				accessibility_name = value
				queue_redraw()
	var hint: String
	var tone: int
	var chosen = false
	var unit = 1.0

	func set_choice(on: bool, inactive: bool = false):
		if inactive != disabled:
			disabled = inactive
			focus_mode = Control.FOCUS_NONE if inactive else Control.FOCUS_ALL
			mouse_default_cursor_shape = Control.CURSOR_ARROW if inactive else Control.CURSOR_POINTING_HAND
		if on != chosen:
			chosen = on
			accessibility_description = "Selected" if on else ""
			queue_redraw()

	func _draw():
		var hot = is_hovered() or has_focus(true)
		var down = get_draw_mode() == DRAW_PRESSED
		var block = Rect2(Vector2.ZERO, size)
		var fill = Color("1e3035")
		var ink = PAPER
		var edge = Color("405258")
		var pt = 13 if tone == BASE else 16
		var rule = maxf(1, roundf(unit))
		if disabled:
			fill = Color("203034") if chosen else Color("142327")
			edge = Color("405258") if chosen else fill
			ink = SECONDARY if chosen else Color("819492")
		elif tone == BASE:
			fill = Color("213a37")
			edge = Color("436a60")
			ink = MINT
		elif tone == CHOICE:
			fill = Color("18292e")
			edge = fill
			ink = Color("c3cfcb")
			if chosen:
				fill = Color("284943")
				edge = Color("42635d")
				ink = Color("d3faee")
		elif tone == PRIMARY or tone == ALERT:
			fill = AMBER if tone == PRIMARY else Color("ee977a")
			edge = fill
			ink = INK
			pt = 20 if tone == PRIMARY else 16
		elif tone == NAV:
			pt = 18
		if hot and not disabled:
			fill = fill.lightened(0.12)
			edge = PAPER if tone == PRIMARY else MINT
		if down:
			fill = fill.darkened(0.13)
		draw_rect(block, fill)
		if edge != fill:
			draw_rect(block.grow(-rule * 0.5), edge, false, rule)
		if chosen:
			draw_rect(Rect2(0, size.y - rule * 2, size.x, rule * 2), SECONDARY if disabled else MINT)
		if has_focus(true):
			draw_rect(block.grow(-rule * 2.5), ink, false, rule)
		if relief_icon:
			var inset=block.grow(-3.*rule)
			draw_texture_rect(relief_icon,inset,false,Color.WHITE if hot or chosen else Color(.82,.82,.81))
			if chosen or hot:
				draw_rect(block.grow(-rule),MINT if chosen else PAPER,false,2.*rule)
			return
		if art_scene and not cover_hint.is_empty():
			# Full-height photos when there are only three regional choices.
			var pic=Rect2((Vector2(5.,5.)*unit).round(),(Vector2(123.2,77.)*unit).round())
			Cards.draw_scenery(self,pic,art_index)
			var x=roundf(141.*unit)
			draw_string(SANS,Vector2(x,roundf(26.*unit)),caption,HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(18.*unit),ink)
			draw_string(MONO,Vector2(x,roundf(46.*unit)),cover_hint,HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(12.*unit),MINT)
			draw_string(SANS,Vector2(x,roundf(69.*unit)),cover_rating,HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(14.*unit),SECONDARY)
			return
		if marked:
			draw_circle(Vector2(size.x-8*unit,size.y*.5).round(),3*unit,MINT)
		var font_size = roundi(pt * unit)
		if tone==BASE:
			while font_size>roundi(10*unit) and SANS.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x>size.x-4*unit:
				font_size-=1
		var hint_size = roundi(12 * unit)
		var w = SANS.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var hw = MONO.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, hint_size).x if hint else 0.0
		var leading = (tone == PRIMARY or tone == NAV) and size.x >= 120.*unit
		var left = roundf(unit * 15) if leading else roundf((size.x - w - hw - (unit * 9 if hint else 0.0)) / 2.0)
		if art_index >= 0:
			var cell = Rect2((Vector2(4, 3) * unit).round(), (Vector2(41.6, 26) * unit).round())
			if art_scene: Cards.draw_scenery(self,cell,art_index)
			else: Cards.draw(self, cell, art_index, art_force, art_site, not disabled)
			left = roundf(51 * unit)
			font_size = card_size()
		_write(SANS, caption, left, font_size, ink)
		if hint:
			var x = size.x - hw - unit * 15 if leading else left + w + unit * 9
			_write(MONO, hint, roundf(x), hint_size, SECONDARY)
		elif leading:
			var center = Vector2(size.x - unit * 21, size.y * 0.5).round()
			var v = Vector2(5, 5) * unit
			for i in (2 if tone == PRIMARY else 1):
				draw_polyline(PackedVector2Array([center - v, center, center + Vector2(-v.x, v.y)]), ink, 2.0 * unit, true)
				center.x -= 7.0 * unit

	func _write(font: Font, text: String, left: float, pt: int, color: Color):
		var baseline = roundf((size.y + font.get_ascent(pt) - font.get_descent(pt)) * 0.5)
		draw_string(font, Vector2(left, baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1, pt, color)

var extent: Vector2
var subtitle: String
var rules = PackedFloat32Array([82.0])
var dividers: Array[Rect2] = []
var unit = 1.0

func _init(title: String, height: int, width: int = WIDTH):
	subtitle = title
	extent = Vector2(width, height)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _place(widget: Control, bounds: Rect2):
	widget.set_meta(&"bounds", bounds)
	add_child(widget)

func label(bounds: Rect2, caption: String, pt: int = 16, color: Color = PAPER, mono: bool = false, align = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var out = Label.new()
	out.text = caption
	out.set_meta(&"point", pt)
	out.add_theme_font_override(&"font", MONO if mono else SANS)
	out.add_theme_color_override(&"font_color", color)
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	out.horizontal_alignment = align
	out.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_place(out, bounds)
	return out

# Keep editable numbers inside their slots, including after a resolution change.
func fit_line(widget: Label, caption: String):
	widget.text = caption
	widget.clip_text = true
	widget.set_meta(&"fit_line", true)
	_fit(widget)

func _fit(widget: Label):
	var slot: Rect2 = widget.get_meta(&"bounds")
	var room = (slot.end * unit).round() - (slot.position * unit).round()
	var font = widget.get_theme_font(&"font")
	var point = roundi(widget.get_meta(&"point") * unit)
	while point > roundi(9 * unit) and font.get_string_size(widget.text, HORIZONTAL_ALIGNMENT_LEFT, -1, point).x > room.x:
		point -= 1
	widget.add_theme_font_size_override(&"font_size", point)
	widget.size = room

func heading(y: int, title: String, readout: String = "") -> Label:
	label(Rect2(PAD, y, 143, 20), title.to_upper(), 13, SECONDARY, true)
	return label(Rect2(162, y, WIDTH - PAD - 162, 20), readout, 13, PAPER, true, HORIZONTAL_ALIGNMENT_RIGHT)

func key(bounds: Rect2, caption: String, callback: Callable, tone = BUTTON, hint: String = "") -> DeckButton:
	var out = DeckButton.new()
	out.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	out.focus_mode = Control.FOCUS_ALL
	out.caption = caption
	out.tone = tone
	out.hint = hint
	out.pressed.connect(callback)
	out.focus_entered.connect(out.queue_redraw)
	out.focus_exited.connect(out.queue_redraw)
	_place(out, bounds)
	return out

func strip(bounds: Rect2, captions: Array, callback: Callable) -> Array:
	var controls = []
	var pitch = (bounds.size.x + 2.0) / captions.size()
	for i in captions.size():
		var slot = Rect2(bounds.position + Vector2(i * pitch, 0), Vector2(pitch - 2.0, bounds.size.y))
		controls.append(key(slot, captions[i], callback.bind(i), CHOICE))
	return controls

func _box(fill: Color, edge: Color, pixels: int = 1) -> StyleBoxFlat:
	var box = StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(pixels)
	return box

func number(bounds: Rect2) -> LineEdit:
	var edit = LineEdit.new()
	edit.max_length = 9
	edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	edit.accessibility_name = "Map seed"
	edit.caret_blink = true
	edit.add_theme_font_override(&"font", MONO)
	edit.add_theme_color_override(&"font_color", PAPER)
	edit.add_theme_color_override(&"caret_color", AMBER)
	edit.add_theme_color_override(&"selection_color", Color("42635d"))
	edit.add_theme_stylebox_override(&"normal", _box(Color("091216"), RAIL))
	edit.add_theme_stylebox_override(&"focus", _box(Color.TRANSPARENT, AMBER))
	_place(edit, bounds)
	return edit

func fader(bounds: Rect2) -> HSlider:
	var out = HSlider.new()
	out.max_value = 100
	out.step = 1
	out.accessibility_name = "Master volume"
	out.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	out.add_theme_icon_override(&"grabber", DETENT)
	out.add_theme_icon_override(&"grabber_highlight", DETENT)
	var rail = _box(Color("23353b"), RAIL)
	rail.content_margin_top = 3
	rail.content_margin_bottom = 3
	out.add_theme_stylebox_override(&"slider", rail)
	out.add_theme_stylebox_override(&"grabber_area", _box(MINT, MINT))
	out.add_theme_stylebox_override(&"grabber_area_highlight", _box(AMBER, AMBER))
	out.add_theme_stylebox_override(&"focus", _box(Color.TRANSPARENT, SECONDARY))
	_place(out, bounds)
	return out

# Grid units position controls, never stretch their type. Snap both endpoints
# independently, including at fractional dashboard scales on 900p and 1080p.
func reflow(screen: Vector2):
	unit = minf(clampf(minf(screen.x / 1440.0, screen.y / 810.0), 1.0, 2.5), minf(screen.x / 1280.0, screen.y / 720.0))
	size = (extent * unit).round()
	position = Vector2(PAD * unit, (screen.y - size.y) / 2.0).round()
	for widget in get_children():
		var rect: Rect2 = widget.get_meta(&"bounds")
		widget.position = (rect.position * unit).round()
		if widget is HSlider:
			widget.size = rect.size
			widget.scale = Vector2.ONE * unit
			continue
		if widget is Label:
			if widget.has_meta(&"fit_line"):
				_fit(widget)
				continue
			widget.add_theme_font_size_override(&"font_size", roundi(widget.get_meta(&"point") * unit))
		elif widget is LineEdit:
			widget.add_theme_font_size_override(&"font_size", roundi(widget.get_meta(&"point",16) * unit))
		elif widget is DeckButton:
			widget.unit = unit
		widget.size = (rect.end * unit).round() - widget.position
	queue_redraw()

func _draw():
	var rect = Rect2(Vector2.ZERO, size)
	var px = maxf(1, roundf(unit))
	draw_rect(rect.grow(3 * px), Color(0.02, 0.04, 0.04, 0.20))
	draw_rect(rect, Color(INK, 0.95))
	var head = Rect2(0, 0, roundf(WIDTH * unit), roundf(82 * unit))
	draw_rect(Rect2(0, 0, size.x, head.size.y), Color("112126"))
	draw_texture_rect(RELIEF, head, false, Color(MINT, 0.13))
	draw_texture_rect(CREST, Rect2(Vector2(17, 19) * unit, Vector2(56, 42) * unit), false, MINT)
	draw_texture_rect(WORDMARK, Rect2(Vector2(87, 17) * unit, Vector2(259.5, 29) * unit), false, PAPER)
	var point = roundi(12 * unit)
	var baseline = Vector2(88, 66) * unit
	for glyph in subtitle:
		draw_string(MONO, baseline.round(), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, point, AMBER)
		baseline.x += 9 * unit
	for divider in dividers:
		draw_rect(Rect2((divider.position * unit).round(), (divider.size * unit).round()), Color(RAIL, 0.55))
	for y in rules:
		var start = Vector2(roundf(PAD * unit), roundf(y * unit))
		draw_rect(Rect2(start, Vector2(size.x - 2 * start.x, px)), Color(RAIL, 0.72))
		for x in [start.x, size.x - start.x - px]:
			draw_rect(Rect2(x, start.y - 2 * px, px, 5 * px), SECONDARY)
	draw_rect(rect.grow(-px * 0.5), RAIL, false, px)
	for i in 4:
		var corner = Vector2(0 if i % 2 == 0 else size.x, 0 if i < 2 else size.y)
		var sign_xy = Vector2(1 if i % 2 == 0 else -1, 1 if i < 2 else -1)
		draw_rect(Rect2(corner, sign_xy * Vector2(11 * unit, px)).abs(), PAPER)
		draw_rect(Rect2(corner, sign_xy * Vector2(px, 11 * unit)).abs(), PAPER)
