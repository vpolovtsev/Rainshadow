extends SceneTree
# [FICTIONAL] Test the command display with actual match state and live key areas.
const Book = preload("res://code/book.gd")
const Cards = preload("res://code/desk/cards.gd")
const PanelScript = preload("res://code/desk/panel.gd")
const Match = preload("res://code/match.gd")
var failures = 0

func expect(ok,label):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",label)
func height(_p): return 0.
func road(_p): return 0.
func _initialize(): call_deferred("exercise")

func check_entries(panel,cmd:String):
	var keys=panel._keys
	var frames=[]
	for i in keys._count:
		var button=keys._keys[i]
		if button.command!=cmd: continue
		if not Rect2(Vector2.ZERO,panel.size).encloses(button.area): return -1
		for previous in frames:
			if button.area.intersects(previous): return -1
		frames.append(button.area)
		if keys._at(button.area.get_center())!=i: return -1
	return frames.size()

func exercise():
	Book.configure()
	Cards.prepare()
	var source=Image.new()
	var raw=FileAccess.get_file_as_bytes("res://assets/cards.bin")
	expect(source.load_png_from_buffer(raw)==OK and source.get_size()==Vector2i(2000,1024),"valid portrait sheet")
	var fingerprints={}
	for f in range(5):
		for k in range(9 if f==4 else 16):
			var area=Rect2i(Cards.frame(k,f,f==4))
			var thumb=source.get_region(area)
			fingerprints[hash(thumb.get_data())]=true
	expect(fingerprints.size()==73,"all portraits are distinct")
	var sim=Match.new()
	sim.setup({faction=0,region=0,weather=1,light=1,seed=17091,players=2,ffa=false})
	var state={cfg=sim.cfg,gfx={fps=false},sim=sim,terrain=self,ids=[],speed=2,message="",tool="select",blueprint=-1,yaw=0.,center=sim.starts[0],span=73.,hour=11.,fps=60.,orbit=false}
	var panel=PanelScript.new()
	root.add_child(panel)
	panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	for resolution in [Vector2(1280,720),Vector2(1600,900),Vector2(3840,2160)]:
		panel.size=resolution
		panel._layout()
		panel.refresh(state)
		panel.palette=true
		panel.queue_redraw()
		await process_frame
		await process_frame
		expect(check_entries(panel,"build")==8,"8 selectable building cards at "+str(resolution))
		for k in [1,2,3]:
			var building=sim.create(sim.players[0],k,true,Vector2.ZERO,0.)
			state.ids=[building.id]
			building.queue=[0,1,10,11,12] if k==1 else ([2,13,14,15] if k==2 else [4,6,8])
			panel.refresh(state)
			await process_frame
			await process_frame
			expect(check_entries(panel,"train")==[0,5,6,5][k],"training cards at "+str(resolution)+" site "+str(k))
		for k in [0,1,10,11,12,2,9,13,14,15]:
			var e=sim.create(sim.players[0],k,false,Vector2.ZERO,0.)
			state.ids=[e.id]
			panel.refresh(state)
			await process_frame
			await process_frame
			expect(check_entries(panel,"smoke")==2*int(e.kind in [0,1,2]),"smoke controls match role "+str(k))
			expect(check_entries(panel,"garrison")==int(e.kind<2),"garrison control matches role "+str(k))
	panel.free()
	quit(failures)
