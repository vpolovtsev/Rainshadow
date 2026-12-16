extends RefCounted
# [FICTIONAL] Optional cost trace for a scripted Sandbox release.
# Keep collection out of the timed replay by default. Server timings
# may arrive after the corresponding CPU frame, so keep the neighbours.
var view:RID
var tree:SceneTree
var start=0
var render=0
var prior:Vector3i
var rows=[]
var tap=PackedInt64Array()

# The preceding counter read happens after the draw callback. Log it
# separately so it cannot be mistaken for time spent handling input.
func mark():
	tap.append(Time.get_ticks_usec())

func _frame():
	start=Time.get_ticks_usec()

func _render():
	render=Time.get_ticks_usec()

func bind(rig,pipelines:Vector3i):
	prior=pipelines
	tree=rig.get_tree()
	view=rig.viewport.get_viewport_rid()
	tree.process_frame.connect(_frame)
	RenderingServer.frame_pre_draw.connect(_render)
	RenderingServer.viewport_set_measure_render_time(view,true)

func sample(i:int,first:int,last:int,pipelines:Vector3i):
	var previous=prior
	prior=pipelines
	# CPU durations are consecutive. Read the GPU counters separately.
	rows.append([i,(last-first)*.001,(start-first)*.001,(render-start)*.001,
			(last-render)*.001,RenderingServer.get_frame_setup_time_cpu(),
			RenderingServer.viewport_get_measured_render_time_cpu(view),
			RenderingServer.viewport_get_measured_render_time_gpu(view),str(pipelines-previous)])

func finish(rig,tag:String):
	tree.process_frame.disconnect(_frame)
	RenderingServer.frame_pre_draw.disconnect(_render)
	RenderingServer.viewport_set_measure_render_time(view,false)
	var aligned=true
	rig.check(tap.size()==5,"Trace complete pointer dispatch "+tag)
	if tap.size()==5:
		var intervals=[]
		for i in 4: intervals.append((tap[i+1]-tap[i])*.001)
		rig.record(("TAP "+tag+" previous sample %.3f / motion %.3f / down %.3f / up %.3f")%intervals)
	rig.record("TRACE "+tag+" frame from edit / total / before process / process to draw / draw to return / setup / renderer CPU / renderer GPU / surface, draw, specialization")
	for row in rows:
		var residual=row[1]-row[2]-row[3]-row[4]
		aligned=aligned and absf(residual)<.005 and minf(row[2],minf(row[3],row[4]))>=0.
		if row[0]>=-4 and row[0]<=17 or row[1]>32.:
			rig.record(("COST "+tag+" %3d  %.2f  %.2f  %.2f  %.2f  %.2f  %.2f  %.2f  %s")%row)
	rig.check(rows.size()==190 and aligned,"Ordered process and draw callbacks for "+tag)
