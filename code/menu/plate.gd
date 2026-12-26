extends Control
# [FICTIONAL] Menu metrics and choices display the current game settings.

const Ink=preload("res://code/desk/ink.gd")
const Art=Ink.Art
const SANS = preload("res://ui/sans.ttf")
const MONO = preload("res://ui/mono.ttf")
const CREST = preload("res://ui/desk/crest.svg")
const WORDMARK = preload("res://ui/menu/rainshadow.svg")
const RELIEF = preload("res://ui/menu/relief.svg")
const DETENT = preload("res://ui/menu/detent.svg")
const PAPER = Ink.WHITE
const SECONDARY = Ink.MUTED
const RAIL = Color("536665")
const MINT = Ink.MINT
const AMBER = Ink.AMBER
const INK = Color("0c171b")
const WIDTH = 368
const Geometry=preload("res://code/menu/geometry.gd")
const PAD=Geometry.PAD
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
	var landscape=-1
	var emblem=-1
	var symbol=""
	var tile=false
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
		var rule = maxf(1, roundf(unit))
		var ink = PAPER
		var frame = Art.DULL if tone==CHOICE else Art.KEY
		var mod = Color.WHITE
		var pt = 13 if tone == BASE else 16
		if chosen:
			frame=Art.ACTIVE
			ink=AMBER
		elif tone==BASE:
			ink=MINT
		elif tone==CHOICE:
			ink=Color("d8e1dc")
		elif tone in [PRIMARY,ALERT]:
			frame=Art.COMMIT
			ink=INK
			pt=23 if tone==PRIMARY else 18
			if tone==ALERT: mod=Color(1.19,.69,.72)
		elif tone==NAV:
			pt=18
		if disabled:
			frame=Art.KEY if chosen else Art.DULL
			ink=SECONDARY if chosen else Color("849595")
			mod=Color(.78,.79,.8)
		elif down:
			if frame==Art.COMMIT: mod*=Color(.8,.8,.8)
			else:
				frame=Art.DOWN
				ink=PAPER
		elif hot:
			if frame==Art.COMMIT or chosen: mod*=Color(1.15,1.15,1.15)
			else:
				frame=Art.OVER
				ink=PAPER
		Art.frame_piece(self,block,frame,unit,mod)
		if chosen:
			draw_rect(Rect2(3*rule, size.y - rule * 2, size.x-6*rule, rule * 2), SECONDARY if disabled else AMBER)
		if has_focus(true):
			draw_rect(block.grow(-rule * 2.5), ink, false, rule)
		if landscape>=0 or tile:
			_tile(ink)
			return
		if emblem>=0 or not symbol.is_empty():
			_stamped(ink)
			return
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
		if tone in [PRIMARY, ALERT]:
			var title=caption.to_upper()
			var limit=size.x-unit*(56 if leading else 10)
			while font_size>roundi(12*unit) and Ink.DISPLAY.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x>limit:
				font_size-=1
			if not leading:
				left=roundf((size.x-Ink.DISPLAY.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x)*.5)
			_write(Ink.DISPLAY,title,left,font_size,ink)
		else: _write(SANS, caption, left, font_size, ink)
		if hint:
			var x = size.x - hw - unit * 15 if leading else left + w + unit * 9
			_write(MONO, hint, roundf(x), hint_size, SECONDARY)
		elif leading:
			var center = Vector2(size.x - unit * 21, size.y * 0.5).round()
			var v = Vector2(5, 5) * unit
			for i in (2 if tone == PRIMARY else 1):
				draw_polyline(PackedVector2Array([center - v, center, center + Vector2(-v.x, v.y)]), ink, 2.0 * unit, true)
				center.x -= 7.0 * unit

	# Keep project portraits undistorted, and the text in a separate band
	# with a fixed baseline across adjacent faces at any window scale.
	func _tile(ink:Color):
		var x=roundf(3*unit)
		var h=roundf(size.y-25*unit)
		var field=Rect2(x,x,size.x-2*x,h)
		if landscape>=0:
			Art.landscape(self,field,landscape)
		else:
			Art.frame_piece(self,field,Art.SELECTED if chosen else Art.PORTRAIT,unit)
			var w=minf(field.size.x,field.size.y*1.69)
			field.position.x=roundf((size.x-w)*.5)
			field.size.x=w
			Art.portrait(self,field,art_index,art_force,art_site)
		var font=Ink.DISPLAY
		var px=tile_size()
		var y=roundf(size.y-12*unit+.5*(font.get_ascent(px)-font.get_descent(px)))
		draw_string(font,Vector2(x,y),caption,HORIZONTAL_ALIGNMENT_CENTER,size.x-2*x,px,ink)

	func tile_size() -> int:
		var px=roundi(16*unit)
		while px>roundi(11*unit) and Ink.DISPLAY.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>size.x-roundf(7*unit):
			px-=1
		return px

	func _stamped(ink:Color):
		var span=roundf(minf(size.y-4*unit,38*unit) if emblem>=0 else 19*unit)
		var pt=roundi((19 if emblem>=0 else 17)*unit)
		var font=Ink.DISPLAY
		var room=size.x-span-10*unit
		while pt>roundi(12*unit) and font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x>room:
			pt-=1
		var w=font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x
		var left=roundf((size.x-span-w-4*unit)*.5)
		if emblem>=0:
			Art.badge(self,Rect2(left,roundf((size.y-span)*.5),span,span),emblem)
		else:
			Ink.mark(self,symbol,Vector2(left+.5*span,.5*size.y).round(),19,unit,ink if chosen else MINT)
		_write(font,caption,left+span+roundf(4*unit),pt,ink)

	func _write(font: Font, text: String, left: float, pt: int, color: Color):
		var baseline = roundf((size.y + font.get_ascent(pt) - font.get_descent(pt)) * 0.5)
		draw_string(font, Vector2(left, baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1, pt, color)

var extent: Vector2
var column=WIDTH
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
	return label(Rect2(162, y, column - PAD - 162, 20), readout, 13, PAPER, true, HORIZONTAL_ALIGNMENT_RIGHT)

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
	unit=Geometry.scale_at(screen)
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
			widget.queue_redraw()
		widget.size = (rect.end * unit).round() - widget.position
	queue_redraw()

func _draw():
	var rect = Rect2(Vector2.ZERO, size)
	var px = maxf(1, roundf(unit))
	draw_rect(rect.grow(3 * px), Color(0.02, 0.04, 0.04, 0.20))
	Art.frame_piece(self,rect,Art.SHELL,unit)
	var head = Rect2(0, 0, roundf(WIDTH * unit), roundf(82 * unit))
	Art.frame_piece(self,Rect2(0,0,size.x,head.size.y),Art.HEADER,unit)
	draw_texture_rect(RELIEF, head.grow(-4*unit), false, Color(MINT, 0.18))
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
