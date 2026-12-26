extends Control
# [FICTIONAL] Separate offline editor for Rainshadow game points. No match
# runs in this mode. Read/write the same sidecar validated by Book.
const Book = preload("res://code/book.gd")
const Cards = preload("res://code/desk/cards.gd")
const Plate = preload("res://code/menu/plate.gd")
const Roster = preload("res://code/menu/roster.gd")
const GROUPS = ["Income","Ground control","Garrisons","Field support","Section upgrades","Spaceport","Smoke"]
const FIELDS = [
	["credits_per_hectare","opening_credits"],
	["base_claim","bunker_claim","foot_claim","vehicle_claim","corridor_claim","fortification_bonus","scout_bonus"],
	["fortification_price","fortification_time","occupied_multiplier","fortified_multiplier",
	 "rock_multiplier","hedge_multiplier","fence_multiplier"],
	["support_gain","support_distance","engineer_bonus","fortify_speed_bonus"],
	["kit_price","radio_price","kit_health_bonus","kit_strength_bonus","radio_view_bonus"],
	["survey_price","relay_price","repair_price","survey_view_bonus","fabrication_time","transit_time","launch_time"],
	["foot_smoke_cooldown","tank_smoke_cooldown","foot_smoke_radius","tank_smoke_radius","smoke_time","fallback_distance"],
]
const HELP = {
	"cost":"credits", "time":"seconds", "hp":"health points", "speed":"pace rating",
	"sight":"view rating", "contact":"ID points per update", "damage":"game points",
	"reach":"range rating", "cooldown":"match ticks", "penetration":"game points",
	"armor_front":"front points", "armor_side":"side points", "armor_back":"back points",
	"credits_per_hectare":"credits per second", "opening_credits":"credits",
	"fortification_price":"credits", "fortification_time":"seconds", "support_gain":"HP per update",
	"support_distance":"board distance",
	"foot_smoke_cooldown":"seconds","tank_smoke_cooldown":"seconds","smoke_time":"seconds",
	"foot_smoke_radius":"board distance","tank_smoke_radius":"board distance","fallback_distance":"board distance",
	"rock_multiplier":"damage factor","hedge_multiplier":"damage factor","fence_multiplier":"damage factor",
	"occupied_multiplier":"damage factor", "fortified_multiplier":"damage factor",
}
var file_path = ""
var initial_hash = ""
var formats = []
var changes_only = false
var metadata = {}
var draft = {}
var panel
var tabs
var menu=[]
var title
var description
var photo
var note
var cells=[]
var keys=[]
var group=0
var selection=0
var pending=false
var warned=false
var saving
var current_name=""
var review
var changes=[]
var cursor=-1
var cursor_tab=-1
var comparing=false
var roster
var compare
var format_label
var reset_button
var last_unit=Vector2i.ZERO

func _ready():
	get_window().title="Rainshadow   /   Balance editor"
	if file_path.is_empty():
		file_path = OS.get_executable_path().get_base_dir().path_join("balance.json")
	initial_hash = _signature()
	draft=Book.settings.duplicate(true)
	metadata=Book.local.duplicate(true)
	changes_only=not Book.loaded_from.is_empty() and Book.issues.is_empty() and not _complete(draft,metadata)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	Cards.prepare()
	panel=Plate.new("STUDIO  /  BALANCE",682,1220)
	add_child(panel)
	tabs=panel.strip(Rect2(388,24,650,37),Book.FACTIONS+["Sites","Match"],_switch)
	compare=panel.key(Rect2(1044,24,154,37),"Compare forces",_compare,Plate.CHOICE)
	compare.tooltip_text="Compare and edit one unit class across all four forces (F2)."
	panel.dividers.append(Rect2(230,99,1,487))
	for i in Book.CODES.size():
		menu.append(panel.key(Rect2(18,99+i*31,194,29),"",_choose.bind(i),Plate.CHOICE))
	photo=TextureRect.new()
	photo.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	photo.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	photo.texture=AtlasTexture.new()
	photo.texture.atlas=Cards.texture
	panel._place(photo,Rect2(253,98,112,70))
	title=panel.label(Rect2(384,96,390,42),"",28)
	description=panel.label(Rect2(384,135,390,29),"",15,Plate.SECONDARY,true)
	review=panel.key(Rect2(783,107,203,40),"No changes",_next_change)
	review.tooltip_text="Step through every field that differs from its built-in value (F3)."
	reset_button=panel.key(Rect2(998,107,196,40),"Reset this entry",_reset)
	panel.rules.append(181.)
	for i in 14:
		var x=252+(i/7)*478
		var y=193+(i%7)*55
		var heading=panel.label(Rect2(x,y,195,25),"",17)
		var base=panel.key(Rect2(x+200,y,86,23),"",_restore.bind(i),Plate.BASE)
		var range_label=panel.label(Rect2(x,y+24,284,18),"",12,Plate.SECONDARY,true)
		var edit=panel.number(Rect2(x+293,y+1,141,39))
		edit.max_length=25
		edit.select_all_on_focus=true
		edit.text_changed.connect(_changed.bind(i))
		cells.append({heading=heading,note=range_label,edit=edit,base=base})
	format_label=panel.label(Rect2(730,525,105,36),"Save as",16,Plate.SECONDARY)
	formats=panel.strip(Rect2(826,524,370,37),["Full roster","Changes only"],_format)
	_formats()
	panel.rules.append(602.)
	note=panel.label(Rect2(19,614,798,51),"",16,Plate.MINT)
	note.clip_text=true
	note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	panel.key(Rect2(841,619,147,43),"Close",_close)
	saving=panel.key(Rect2(1000,619,196,43),"Save changes",_save,Plate.PRIMARY)
	get_viewport().size_changed.connect(_resize)
	_resize()
	_show_entry()
	if "--compare" in OS.get_cmdline_user_args(): _compare()
	if DisplayServer.get_name()=="headless":
		print("Balance editor ready  /  ", "Compare forces" if comparing else "Single entry","  /  ",changes.size()," changes")
	if not Book.issues.is_empty():
		_status("Some values could not be loaded. Check Balance lists the errors. Saving replaces them with defaults and backs up the old file.",true)
	else:
		_status("Base restores one field. F2 compares forces. F3 finds changes. Ctrl + S saves. Restart the game to apply.")
	get_tree().auto_accept_quit=false
	get_window().close_requested.connect(_close)

func _resize():
	var screen=get_viewport_rect().size
	panel.reflow(screen)
	panel.position=((screen-panel.size)*.5).round()

func _complete(data,values):
	if not values is Dictionary: return false
	for key in data:
		if not values.has(key): return false
		if data[key] is Dictionary and not _complete(data[key],values[key]): return false
	return true

func _formats():
	formats[0].set_choice(not changes_only)
	formats[1].set_choice(changes_only)

func _format(index):
	if changes_only==(index==1): return
	changes_only=index==1
	_formats()
	pending=true
	warned=false
	_status("Save only values that differ from the built-in defaults. Other entries will inherit future changes." if changes_only else "Save the complete roster. All current values will override future changes.")

# [FICTIONAL] Preserve annotation keys at every valid level. They stay out
# of the numeric controls and the match data. Always retain the source tag.
func _serialize(data,defaults,local):
	var output={}
	if not local is Dictionary: local={}
	for source in [defaults,local]:
		for key in source:
			if key.begins_with("_"): output[key]=source[key]
	for key in data:
		var value=data[key]
		if value is Dictionary:
			var child=_serialize(value,defaults[key],local.get(key,{}))
			if not child.is_empty(): output[key]=child
		elif not changes_only or value!=defaults[key]:
			output[key]=value
	return output

func _signature():
	return FileAccess.get_sha256(file_path) if FileAccess.file_exists(file_path) else ""

func _comparison(active):
	if comparing==active: return
	comparing=active
	if not roster:
		roster=Roster.new()
		roster.build(self)
	roster.layout(active)
	for widget in [title,description,reset_button]: widget.visible=not active
	compare.set_choice(active)
	_resize()

func _compare():
	if not _collect(): return
	if group>=4:
		group=last_unit.x
		selection=last_unit.y
	elif comparing and cursor_tab>=0: group=cursor_tab
	_comparison(not comparing)
	_show_entry()
	if comparing: _status("Edit any column. Each Base button restores one value. Choose a force or press F2 to return.")
	else: _status("F2 compares forces. F3 finds changes. Ctrl + S saves every entry.")

func _switch(i):
	if (not comparing and i==group) or not _collect(): return
	_comparison(false)
	group=i
	selection=mini(selection,_rows()-1)
	_show_entry()

func _count(tab):
	if tab==5: return GROUPS.size()
	return Book.SITE_KEYS.size() if tab==4 else Book.CODES.size()

func _rows():
	return _count(group)

func _choose(i):
	if i==selection or not _collect(): return
	selection=i
	_show_entry()

func _caption(i):
	if comparing: return Book.UNITS[i].name
	if group==5: return GROUPS[i]
	return Book.BUILDINGS[i].name if group==4 else Book.title(i,group)

func _section(data,tab,index,key=""):
	if tab==5: return data if key=="credits_per_hectare" else data.rules
	if tab==4: return data.sites[Book.SITE_KEYS[index]]
	return data[Book.FACTIONS[tab]][Book.CODES[index]]

func _row(data,key="",force=-1):
	return _section(data,group if force<0 else force,selection,key)

func _builtin(key,force=-1):
	var value=_row(Book.defaults,key,force)[key]
	return int(value) if Book.LIMITS[key][0] is int else float(value)

func _fields(tab,index):
	if tab<4: return Book.UNIT_KEYS
	return FIELDS[index] if tab==5 else _section(draft,tab,index).keys()

func _units(key):
	if key.ends_with("_bonus") and key not in ["scout_bonus","fortification_bonus"]: return "percent"
	if key.ends_with("_price"): return "credits"
	if key.ends_with("_time"): return "seconds"
	return HELP.get(key,"area points")

func _show_entry():
	cursor=-1
	cursor_tab=-1
	if group<4: last_unit=Vector2i(group,selection)
	for i in tabs.size(): tabs[i].set_choice(not comparing and group==i)
	for i in menu.size():
		menu[i].visible=i<_rows()
		if menu[i].visible:
			menu[i].caption=_caption(i)
			menu[i].set_choice(i==selection)
			menu[i].set_card(i if group!=5 else -1,group,group==4)
	photo.visible=group!=5 and not comparing
	if photo.visible: photo.texture.region=Cards.frame(selection,group,group==4)
	current_name=_caption(selection)
	keys=_fields(group,selection)
	if comparing:
		for cell in cells:
			for item in cell.values(): item.hide()
		roster.show_entry(self)
		_review()
		return
	panel.fit_line(title,current_name)
	var label="Shared settings for all forces"
	if group<4: label=Book.FACTIONS[group]+"   /   "+Book.UNITS[selection].name+"   /   "+Book.CODES[selection]
	elif group==4: label="All forces   /   "+Book.SITE_KEYS[selection]
	panel.fit_line(description,label)
	for i in cells.size():
		var cell=cells[i]
		for item in cell.values(): item.visible=i<keys.size()
		if i>=keys.size(): continue
		var key=keys[i]
		var bounds=Book.LIMITS[key]
		panel.fit_line(cell.heading,key.capitalize())
		panel.fit_line(cell.note,"%s    %s – %s"%[_units(key),str(bounds[0]),str(bounds[1])])
		cell.edit.accessibility_name=cell.heading.text
		cell.edit.text=str(_row(draft,key)[key])
		cell.base.caption="Base "+str(_builtin(key))
		cell.base.tooltip_text="Restore "+key.capitalize()+" to "+str(_builtin(key))
		cell.base.accessibility_name=cell.base.tooltip_text
	_review()

# [FICTIONAL] The review compares game ratings with packed defaults. Metadata
# and the on-disk format never count as changed ratings.
func _editing(tab):
	return tab<4 if comparing else tab==group

func _cell(tab,index):
	return roster.columns[tab].cells[index] if comparing else cells[index]

func _review():
	changes.clear()
	for key in menu: key.marked=false
	for tab in tabs.size():
		tabs[tab].marked=false
		for row in _count(tab):
			var fields=_fields(tab,row)
			for i in fields.size():
				var key=fields[i]
				var original=_section(Book.defaults,tab,row,key)[key]
				var value=_section(draft,tab,row,key)[key]
				var changed=value!=original
				if row==selection and _editing(tab):
					var cell=_cell(tab,i)
					var text=cell.edit.text
					var valid=_valid_value(key,text)
					if valid and text!=str(value): changed=text.strip_edges().to_float()!=original
					cell.base.set_choice(false,valid and not changed)
					cell.base.focus_mode=Control.FOCUS_NONE
					var ink=Plate.MINT if changed else Plate.PAPER
					cell.edit.add_theme_color_override(&"font_color",ink if valid else Plate.AMBER)
				if changed:
					changes.append(Vector3i(tab,row,i))
					tabs[tab].marked=true
					if _editing(tab): menu[row].marked=true
	review.caption="Next change  ·  %d"%changes.size() if changes else "No changes"
	review.set_choice(false,changes.is_empty())

func _next_change():
	if not _collect(): return
	_review()
	if changes.is_empty(): return
	var start=(cursor_tab if cursor_tab>=0 else (0 if comparing else group))*10000+selection*100+cursor
	var found=0
	for i in changes.size():
		var pos=changes[i]
		if pos.x*10000+pos.y*100+pos.z>start:
			found=i
			break
	var dest=changes[found]
	if dest.x>=4: _comparison(false)
	group=dest.x
	selection=dest.y
	_show_entry()
	cursor=dest.z
	cursor_tab=dest.x
	var input=_cell(group,cursor).edit
	input.grab_focus()
	input.select_all()
	_status("Change %d of %d   /   %s   /   %s    ·    Choose Base to restore this value."%[found+1,changes.size(),Book.FACTIONS[group]+" "+current_name if comparing else current_name,keys[cursor].capitalize()])

func _restore(i,force=-1):
	var key=keys[i]
	var base=_builtin(key,force)
	_cell(force,i).edit.text=str(base)
	_row(draft,key,force)[key]=base
	cursor_tab=force
	pending=true
	warned=false
	cursor=i
	_review()
	_status("Restored %s for %s. Save to apply."%[key.capitalize(),Book.FACTIONS[force]+" "+current_name if comparing else current_name])

func _valid_value(key,text):
	var value=text.strip_edges()
	return value.is_valid_float() and Book.valid(key,value.to_float())

func _status(msg,error=false):
	note.text=msg
	note.add_theme_color_override(&"font_color",Plate.AMBER if error else Plate.MINT)

func _changed(text,i,force=-1):
	cursor_tab=force
	warned=false
	pending=true
	var key=keys[i]
	var valid=_valid_value(key,text)
	cursor=i
	_review()
	if valid: _status("Unsaved changes. Save once for all entries.")
	else: _status(_hint(key),true)

func _hint(key):
	var b=Book.LIMITS[key]
	return "%s requires %s between %s and %s."%[key.capitalize(),"a whole number" if b[0] is int else "a number",str(b[0]),str(b[1])]

func _collect():
	# Validate the complete view before changing the draft. One bad number
	# in a different column must not lead to a partial set of edits.
	var edits=[]
	for tab in tabs.size():
		if not _editing(tab): continue
		for i in keys.size():
			var key=keys[i]
			var edit=_cell(tab,i).edit
			if not _valid_value(key,edit.text):
				var prefix=Book.FACTIONS[tab]+"   /   " if comparing else ""
				_status(prefix+_hint(key),true)
				edit.grab_focus()
				return false
			var row=_row(draft,key,tab)
			if edit.text==str(row[key]): continue
			var value=edit.text.strip_edges().to_float()
			edits.append([row,key,int(value) if Book.LIMITS[key][0] is int else value])
	for change in edits: change[0][change[1]]=change[2]
	return true

func _reset():
	if comparing: return
	for key in keys: _row(draft,key)[key]=_builtin(key)
	_show_entry()
	pending=true
	warned=false
	_status("Restored the built-in values for this entry. Save to apply.")

func _save():
	if not _collect(): return false
	_review()
	if initial_hash!=_signature():
		_status("The file changed outside this editor. Close and reopen to load the changes. Nothing was overwritten.",true)
		return false
	var temp=file_path+".pending-%d"%OS.get_process_id()
	var file=FileAccess.open(temp,FileAccess.WRITE)
	if not file:
		_status("Cannot create a file in the player directory.",true)
		return false
	var data=_serialize(draft,Book.defaults,metadata)
	if not data._notice is String: data._notice=Book.defaults._notice
	if not data._notice.begins_with("[FICTIONAL]"): data._notice="[FICTIONAL] "+data._notice
	var encoded=JSON.stringify(data,"  ",false,true)+"\n"
	file.store_string(encoded)
	file.flush()
	file.close()
	var check=FileAccess.get_file_as_string(temp)
	if check!=encoded or not JSON.parse_string(check) is Dictionary:
		DirAccess.remove_absolute(temp)
		_status("Save could not be verified. Original retained.",true)
		return false
	if initial_hash!=_signature():
		DirAccess.remove_absolute(temp)
		_status("The file changed while saving. Close and reopen to load it.",true)
		return false
	if not initial_hash.is_empty() and DirAccess.copy_absolute(file_path,file_path+".bak")!=OK:
		DirAccess.remove_absolute(temp)
		_status("Could not create a backup. Original retained.",true)
		return false
	if DirAccess.rename_absolute(temp,file_path)!=OK:
		DirAccess.remove_absolute(temp)
		_status("Could not replace balance.json. Check directory permissions.",true)
		return false
	initial_hash=_signature()
	metadata=data
	pending=false
	warned=false
	_status("Saved to player/balance.json. Restart the game to apply the new values.")
	return true

func _close():
	if pending and not warned:
		warned=true
		_status("There are unsaved changes. Save changes or close again to discard.",true)
		return
	get_tree().quit()

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		if event.ctrl_pressed and event.keycode==KEY_S:
			_save()
			get_viewport().set_input_as_handled()
		elif event.keycode==KEY_F2:
			_compare()
			get_viewport().set_input_as_handled()
		elif event.keycode==KEY_F3:
			_next_change()
			get_viewport().set_input_as_handled()
		elif event.keycode==KEY_ESCAPE: _close()
