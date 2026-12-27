extends RefCounted
# [FICTIONAL] Inspect elapsed time while the ordinary match is running.
# Column times are milliseconds. Viewport costs can lag the callback,
# so compare their distributions, not the times in a single row.
const NAMES=["world","placement","sky","terrain","company","streets","growth","effects","rays","interface"]
const DETAIL=["foot","vehicles","sites","air","banks","motor","soil","dust_pass","world_rays","unit_rays","submit","step","events","snapshot"]
var parts=PackedInt64Array()
var start_mark=0
var action_at=0
var action_tick=0
var action_type=""
var action_kind
var spikes=[]
var view:RID
var times=PackedInt64Array()
var records=[]


func open(viewport,count:int):
	view=viewport.get_viewport_rid()
	parts.resize(DETAIL.size())
	times.resize(NAMES.size()+1)
	records.resize(count)
	RenderingServer.viewport_set_measure_render_time(view,true)


func mark(slot:int):
	if slot==0: parts.fill(0)
	times[slot]=Time.get_ticks_usec()


func section():
	start_mark=Time.get_ticks_usec()


func _end_event():
	if action_at:
		var micros=Time.get_ticks_usec()-action_at
		if micros>900: spikes.append([action_tick,action_type,action_kind,micros])
		action_at=0


func event(tick:int,value):
	_end_event()
	action_tick=tick
	action_type=value.type
	action_kind=value.get("kind","")
	action_at=Time.get_ticks_usec()


func split(index:int):
	if index==12: _end_event()
	var now=Time.get_ticks_usec()
	parts[index]+=now-start_mark
	start_mark=now


func capture(index:int,wall:float,game):
	var field=game.atmos.effects
	var row=PackedFloat64Array([index,game.sim.tick,wall,
		RenderingServer.viewport_get_measured_render_time_cpu(view),
		RenderingServer.viewport_get_measured_render_time_gpu(view),
		(times[-1]-times[0])*.001])
	for i in NAMES.size():
		row.append((times[i+1]-times[i])*.001)
	for part in parts: row.append(part*.001)
	row.append(game.nodes.size())
	row.append(game.lighting.rays.active_count)
	row.append(field.wake.active.size())
	row.append(field.motors.count)
	row.append(field.motors.ordered.size())
	row.append(field.screens.playing.size())
	records[index]=row


func save(rig,label:String):
	RenderingServer.viewport_set_measure_render_time(view,false)
	var title=label.replace(" ","-")
	var path=rig.base.path_join("times-"+title+".csv")
	var file=FileAccess.open(path,FileAccess.WRITE)
	rig.check(file!=null,"Create live trace "+title)
	if not file: return
	var names=["frame","tick","elapsed","viewport_cpu","viewport_gpu","process"]
	names.append_array(NAMES)
	names.append_array(DETAIL)
	names.append_array(["nodes","instances","dust","hot","rolls","screens"])
	file.store_csv_line(names)
	for row in records:
		var fields=PackedStringArray()
		for value in row: fields.append(str(value))
		file.store_csv_line(fields)
	file.close()
	for entry in spikes: rig.record("Trace tick %d %s %s %d usec"%entry)
	spikes.clear()
	var complete=true
	for row in records:
		complete=complete and row.size()==names.size() and row[5]>.0 and row[2]>.0
	rig.check(complete,"Live trace %s, %d full intervals"%[title,records.size()])
