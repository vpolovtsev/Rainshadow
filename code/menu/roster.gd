extends RefCounted
# [FICTIONAL] The companion editor displays the same game values as the
# single-entry view. Each column keeps its own built-in defaults.
const Book=preload("res://code/book.gd")
const Cards=preload("res://code/desk/cards.gd")
const Plate=preload("res://code/menu/plate.gd")
var columns=[]
var widgets=[]
var shifted=[]
var heading

func _move(widget,slot):
	shifted.append([widget,widget.get_meta(&"bounds"),slot])

func build(editor):
	var panel=editor.panel
	var first=panel.get_child_count()
	_move(editor.review,Rect2(516,92,211,35))
	_move(editor.format_label,Rect2(754,92,74,35))
	_move(editor.formats[0],Rect2(828,92,182,35))
	_move(editor.formats[1],Rect2(1012,92,184,35))
	heading=panel.label(Rect2(251,89,257,41),"",23)
	panel.label(Rect2(251,136,225,34),"Rating      /      Allowed range",14,Plate.SECONDARY)
	for f in Book.FACTIONS.size():
		var x=480+f*181
		var image=TextureRect.new()
		image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		image.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		image.texture=AtlasTexture.new()
		image.texture.atlas=Cards.texture
		panel._place(image,Rect2(x,136,60,37))
		panel.label(Rect2(x+66,130,107,25),Book.FACTIONS[f],16,Plate.PAPER)
		var title=panel.label(Rect2(x+66,153,107,23),"",13,Plate.SECONDARY)
		columns.append({photo=image,nameplate=title,cells=[]})
	for i in Book.UNIT_KEYS.size():
		var y=187+i*31
		var key=Book.UNIT_KEYS[i]
		var bounds=Book.LIMITS[key]
		var title=panel.label(Rect2(251,y,124,29),"",16)
		panel.fit_line(title,key.capitalize())
		var allowed=panel.label(Rect2(374,y,98,29),"",12,Plate.SECONDARY,true,HORIZONTAL_ALIGNMENT_RIGHT)
		panel.fit_line(allowed,"%s – %s"%[str(bounds[0]),str(bounds[1])])
		for f in columns.size():
			var x=480+f*181
			var edit=panel.number(Rect2(x,y,94,29))
			edit.set_meta(&"point",14)
			edit.max_length=25
			edit.select_all_on_focus=true
			edit.accessibility_name=Book.FACTIONS[f]+" "+key.capitalize()
			edit.text_changed.connect(editor._changed.bind(i,f))
			var base=panel.key(Rect2(x+97,y,76,29),"",editor._restore.bind(i,f),Plate.BASE)
			columns[f].cells.append({edit=edit,base=base})
	for i in range(first,panel.get_child_count()): widgets.append(panel.get_child(i))

func layout(visible):
	for widget in widgets: widget.visible=visible
	for slot in shifted: slot[0].set_meta(&"bounds",slot[2] if visible else slot[1])

func show_entry(editor):
	var row=editor.selection
	editor.panel.fit_line(heading,Book.UNITS[row].name)
	for f in columns.size():
		var col=columns[f]
		col.photo.texture.region=Cards.frame(row,f)
		var label=Book.title(row,f)
		col.photo.tooltip_text=Book.FACTIONS[f]+"   /   "+label
		editor.panel.fit_line(col.nameplate,label)
		for i in Book.UNIT_KEYS.size():
			var cell=col.cells[i]
			var key=Book.UNIT_KEYS[i]
			var base=editor._builtin(key,f)
			var caption=Book.FACTIONS[f]+"   /   "+key.capitalize()
			cell.edit.text=str(editor._row(editor.draft,key,f)[key])
			cell.edit.tooltip_text=caption+"   /   "+editor._units(key)
			cell.base.caption="Base "+str(base)
			cell.base.tooltip_text="Restore "+caption+" to "+str(base)
			cell.base.accessibility_name=cell.base.tooltip_text
