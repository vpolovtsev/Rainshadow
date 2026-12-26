extends SceneTree
# [FICTIONAL] Test the command display with actual match state and live key areas.
const Book = preload("res://code/book.gd")
const Cards = preload("res://code/desk/cards.gd")
const PanelScript = preload("res://code/desk/panel.gd")
const Art=preload("res://code/desk/illustration.gd")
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
	var actors=Image.new()
	expect(actors.load_png_from_buffer(FileAccess.get_file_as_bytes("res://assets/desk/subjects.bin"))==OK and actors.get_size()==Vector2i(3200,2560),"command portrait and spaceport atlas")
	var details={}
	var alpha=true
	for i in 80:
		var area=Art.frame(i-64 if i>=64 else i%16,i/16,i>=64)
		var tile=actors.get_region(Rect2i(area))
		details[hash(tile.get_data())]=true
		if i<73 and not tile.detect_alpha(): alpha=false
	expect(details.size()==80 and alpha,"every command subject distinct with transparent unit art")
	Art.prepare()
	expect(Art.subjects and Art.panels and Art.badges and Art.subjects.get_image().has_mipmaps(),"native chrome, insignia and portrait mips")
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
	# The directory reads only current or last observed sector reports.
	var unknown=panel._map._sectors[1]
	unknown.live=false
	unknown.team=panel._map.UNKNOWN
	var blank=panel._map.sector_brief(1)
	sim.sectors[1].team=1
	sim.sectors[1].contested=true
	expect(blank==panel._map.sector_brief(1) and blank[0]=="Unobserved","hidden game state cannot update a directory card")
	unknown.team=0
	var stale=panel._map.sector_brief(1)
	expect("Last seen" in stale[0] and not "Contested" in stale[0],"stale owner separated from live contest")
	var other=sim.entities[5]
	panel.watch.collect(state)
	var n=panel.watch.lists[0].size()
	sim.damage(other,other.hp*.9)
	panel.watch.collect(state)
	expect(panel.watch.lists[0].size()==n and not panel.watch.hurt and not other in panel.watch.lists[0],"no rival roster or loss alert")
	panel.free()
	quit(failures)
