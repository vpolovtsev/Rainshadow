extends SceneTree
# [FICTIONAL] Edit the same six tabs and 79 rows as the companion editor.
const Book=preload("res://code/book.gd")
const Editor=preload("res://code/balance_editor.gd")
var failures=0
func expect(ok,label):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",label)
func _initialize(): call_deferred("exercise")

func footprint(ed):
	var ok=true
	for item in ed.panel.get_children():
		if not item.visible: continue
		var slot:Rect2=item.get_meta("bounds")
		var size=(slot.end*ed.panel.unit).round()-(slot.position*ed.panel.unit).round()
		if item is Label and item.has_meta("fit_line"):
			var measured=item.get_theme_font("font").get_string_size(item.text,HORIZONTAL_ALIGNMENT_LEFT,-1,item.get_theme_font_size("font_size"))
			if measured.x>size.x or item.size.x>size.x: ok=false
		elif item is Editor.Plate.DeckButton:
			if item.art_index>=0:
				var room=item.size.x-roundf(51*item.unit)-roundf((15 if item.marked else 4)*item.unit)
				if Editor.Plate.SANS.get_string_size(item.caption,HORIZONTAL_ALIGNMENT_LEFT,-1,item.card_size()).x>room:
					ok=false
			elif item.tone==Editor.Plate.BASE:
				if Editor.Plate.SANS.get_string_size(item.caption,HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(10*item.unit)).x>size.x: ok=false
		if item is LineEdit and item.size.x>size.x: ok=false
	return ok

func comparison(ed,name):
	ed._switch(1)
	ed._choose(10)
	ed.compare.pressed.emit()
	expect(ed.comparing and ed.compare.chosen and not ed.reset_button.visible and ed.roster.columns.size()==4,"compare shows four editable columns and hides the entry reset")
	var fits=true
	var checked=0
	var captions=true
	for row in Book.CODES.size():
		ed._choose(row)
		for f in 4:
			var col=ed.roster.columns[f]
			captions=captions and col.nameplate.text==Book.title(row,f) and col.photo.texture.region==ed.Cards.frame(row,f)
			for i in Book.UNIT_KEYS.size():
				var key=Book.UNIT_KEYS[i]
				var cell=col.cells[i]
				var value=ed.draft[Book.FACTIONS[f]][Book.CODES[row]][key]
				if cell.edit.visible and cell.edit.text==str(value) and cell.base.caption=="Base "+str(ed._builtin(key,f)): checked+=1
		for size in [Vector2(1280,720),Vector2(1600,900),Vector2(1920,1080),Vector2(3840,2160)]:
			ed.panel.reflow(size)
			if not footprint(ed):
				if fits: print("Comparison overflow at ",row," ",size)
				fits=false
			for child in ed.panel.get_children():
				if not child.visible: continue
				var rect:Rect2=child.get_meta("bounds")
				var room=(rect.end*ed.panel.unit).round()-(rect.position*ed.panel.unit).round()
				if child.size.y>room.y+1. or child.size.x>room.x+1.:
					if fits: print("Comparison widget overflow ",child," ",room," ",child.size)
					fits=false
	expect(fits and captions and checked==832,"all %d unit fields, class names, portraits and ranges fit four display sizes"%checked)
	ed._resize()
	ed._choose(10)
	var digest=FileAccess.get_sha256(name)
	var fees=ed.keys.find("cost")
	var pace=ed.keys.find("speed")
	var draft=ed.draft.duplicate(true)
	for f in 4:
		var input=ed._cell(f,fees).edit
		input.text=str(303+f)
		input.text_changed.emit(input.text)
	var last=ed._cell(3,pace)
	last.edit.text="bad"
	last.edit.text_changed.emit(last.edit.text)
	ed._switch(5)
	expect(ed.comparing and last.edit.has_focus() and ed.note.text.contains("Iran") and not ed._save() and ed.draft==draft and FileAccess.get_sha256(name)==digest,"a bad value in the fourth column blocks navigation and the whole write")
	last.base.pressed.emit()
	expect(ed.changes.size()==4 and ed.menu[10].marked and ed.tabs[1].marked and ed.tabs[3].marked,"the review counts all columns including pending values")
	var focus=true
	for f in 4:
		ed._next_change()
		focus=focus and ed.comparing and ed.cursor_tab==f and ed._cell(f,fees).edit.has_focus()
	expect(focus,"F3 visits changes left to right in comparison")
	ed._cell(2,fees).base.pressed.emit()
	ed._cell(1,pace).edit.text="2.345678912"
	ed._cell(1,pace).edit.text_changed.emit(ed._cell(1,pace).edit.text)
	ed._format(1)
	expect(ed._save() and FileAccess.get_sha256(name+".bak")==digest,"one save backs up the original four-force roster")
	var sparse=JSON.parse_string(FileAccess.get_file_as_string(name))
	expect(sparse.NATO.scouts.cost==303 and sparse.China.scouts.cost==304 and not sparse.has("Russia") and sparse.Iran.scouts.cost==306 and absf(sparse.China.scouts.speed-2.345678912)<1.e-10 and sparse._notice.begins_with("[FICTIONAL]"),"column reset spares the other forces, fractional edits and source marker")
	Book.configure(name)
	expect(Book.issues.is_empty() and Book.unit(10,1).cost==304 and Book.unit(10,3).cost==306,"the four-column file is usable by the game")
	ed._compare()
	expect(not ed.comparing and ed.group==1 and ed.selection==10 and ed.cells[fees].edit.text=="304" and ed.reset_button.visible,"return to the last edited force in single-entry view")
	ed._switch(5)
	ed._choose(0)
	ed.cells[0].edit.text="1.85"
	ed._compare()
	expect(ed.comparing and ed.selection==10 and ed.draft.credits_per_hectare==1.85,"returning from Match keeps edits and restores the unit class")
	ed._switch(1)
	expect(not ed.comparing and ed.group==1 and ed.cells[fees].edit.text=="304","a force tab also closes comparison without losing a value")

func exercise():
	var name=ProjectSettings.globalize_path("res://.work/editor-check-%d.json"%OS.get_process_id())
	DirAccess.copy_absolute(ProjectSettings.globalize_path("res://data/balance.json"),name)
	Book.configure(name)
	var prev=FileAccess.get_sha256(name)
	var ed=Editor.new()
	ed.file_path=name
	root.add_child(ed)
	await process_frame
	expect(ed.changes.is_empty() and ed.review.disabled and ed.cells[0].base.disabled,"original roster has no review markers")
	var n=0
	var m=0
	var fits=true
	for f in 6:
		ed._switch(f)
		for row in ed._rows():
			ed._choose(row)
			if ed.group==f and ed.selection==row and ed._collect():
				n+=1
				m+=ed.keys.size()
			for size in [Vector2(1280,720),Vector2(1600,900),Vector2(1920,1080),Vector2(3840,2160)]:
				ed.panel.reflow(size)
				fits=fits and footprint(ed)
	expect(n==79 and m==904,"browse all 79 records and 904 fields")
	expect(fits,"editable and default values fit every tab at four resolutions")
	ed._switch(0)
	ed._choose(10)
	var index=ed.keys.find("hp")
	var original=ed.cells[index].edit.text
	ed.cells[0].edit.text="89"
	ed._changed("89",0)
	ed.cells[index].edit.text="200"
	ed._changed("200",index)
	expect(ed.changes.size()==2 and ed.review.caption.ends_with("2") and ed.tabs[0].marked and ed.menu[10].marked and not ed.cells[index].base.disabled,"pending overrides highlighted in the field, entry and tab")
	ed.cells[index].base.pressed.emit()
	expect(ed.changes.size()==1 and ed.cells[0].edit.text=="89" and ed.cells[index].edit.text==original,"one-field reset leaves a second unsaved value alone")
	ed.cells[index].edit.text="bad"
	ed._changed("bad",index)
	ed._next_change()
	expect(ed.selection==10 and ed.cells[index].edit.has_focus() and not ed.cells[index].base.disabled,"review stops at invalid entry and offers single-field recovery")
	ed._restore(index)
	ed.cells[0].edit.text="bad data"
	expect(not ed._save() and FileAccess.get_sha256(name)==prev,"reject invalid input before write")
	ed.cells[0].edit.text="89"
	ed._switch(4)
	ed._choose(1)
	ed.cells[ed.keys.find("cost")].edit.text="117"
	ed._switch(5)
	ed._choose(0)
	ed.cells[0].edit.text="2.4"
	ed._changed("2.4",0)
	expect(ed.changes.size()==3 and ed.tabs[0].marked and ed.tabs[4].marked and ed.tabs[5].marked,"review includes local and pending entries across tabs")
	for dest in [Vector2i(0,10),Vector2i(4,1),Vector2i(5,0)]:
		ed._next_change()
		expect(ed.group==dest.x and ed.selection==dest.y and ed.cells[ed.cursor].edit.has_focus(),"next change focuses "+str(dest))
	expect(ed._save(),"save changes across tabs")
	expect(FileAccess.get_sha256(name+".bak")==prev,"original backed up exactly")
	Book.configure(name)
	expect(Book.issues.is_empty() and Book.rate==2.4 and Book.unit(10,0).cost==89 and Book.BUILDINGS[1].cost==117,"restart reads revised settings")
	ed._reset()
	expect(ed._save() and ed.draft.credits_per_hectare==Book.defaults.credits_per_hectare and ed.draft.NATO.scouts.cost==89,"reset affects only current entry")
	var foreign=FileAccess.open(name,FileAccess.WRITE)
	foreign.store_string("{}")
	foreign.close()
	expect(not ed._save() and FileAccess.get_file_as_string(name)=="{}","external edits protected")
	ed.free()
	var content={"_notice":"Test edition","_notes":["R1","R2"],"NATO":{"scouts":{"cost":84,"_note":"price review"}},"rules":{"_label":"A"}}
	foreign=FileAccess.open(name,FileAccess.WRITE)
	foreign.store_string(JSON.stringify(content))
	foreign.close()
	Book.configure(name)
	ed=Editor.new()
	ed.file_path=name
	root.add_child(ed)
	await process_frame
	expect(ed.changes_only and ed.formats[1].chosen,"sparse patches open in changes-only mode")
	expect(ed.changes.size()==1 and ed.menu[10].marked and ed.tabs[0].marked and not ed.tabs[5].marked,"review skips saved notes and inherited values")
	ed._switch(1)
	ed._choose(11)
	ed.cells[ed.keys.find("speed")].edit.text="2.123456789"
	expect(ed._save(),"save a fractional point edit")
	var sparse=JSON.parse_string(FileAccess.get_file_as_string(name))
	expect(sparse._notice=="[FICTIONAL] Test edition" and sparse._notes==content._notes and sparse.NATO.scouts._note=="price review" and sparse.rules._label=="A","tag added and nested user notes preserved")
	expect(sparse.NATO.size()==1 and sparse.China.engineers.size()==1 and not sparse.has("sites") and not sparse.has("Russia"),"only edited fields and annotations are written")
	Book.configure(name)
	expect(Book.issues.is_empty() and absf(Book.unit(11,1).speed-2.123456789)<1.e-10,"fractional point survives restart")
	ed._reset()
	ed._save()
	sparse=JSON.parse_string(FileAccess.get_file_as_string(name))
	expect(not sparse.has("China") and sparse.NATO.scouts.cost==84,"reset removes override and keeps other edits")
	ed._format(0)
	ed._save()
	var complete=JSON.parse_string(FileAccess.get_file_as_string(name))
	expect(Book.invalid_default(complete,Book.schema()).is_empty() and complete.NATO.scouts._note=="price review" and complete._notice==sparse._notice,"switch back to full roster with metadata intact")
	ed.free()
	DirAccess.copy_absolute(ProjectSettings.globalize_path("res://data/balance.json"),name)
	Book.configure(name)
	ed=Editor.new()
	ed.file_path=name
	root.add_child(ed)
	await process_frame
	comparison(ed,name)
	ed.free()
	for path in [name,name+".bak"]: DirAccess.remove_absolute(path)
	quit(failures)
