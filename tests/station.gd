extends SceneTree
# [FICTIONAL] Layout and active-rule checks independent of the renderer.
const Book=preload("res://code/book.gd")
const Menu=preload("res://code/menu.gd")
const Plate=preload("res://code/menu/plate.gd")
const Match=preload("res://code/match.gd")
const Desk=preload("res://code/desk/sandbox.gd")
const SIZES=[Vector2(1024,576),Vector2(1280,720),Vector2(1366,768),Vector2(1600,900),
	Vector2(1920,1080),Vector2(2560,1440),Vector2(3440,1440),Vector2(3840,2160)]
var failures=0
var positions=0
var checked=0


func _initialize(): call_deferred("exercise")


func expect(ok,label):
	if not ok:
		failures+=1
		if failures<25: print("FAIL ",label)


func _inside(view,bounds,tag):
	var field=view.get_global_rect()
	expect(bounds.encloses(field),tag+" stays on screen")
	var occupied=[]
	for child in view.get_children():
		if not child.visible or not (child is BaseButton or child is LineEdit): continue
		var box=child.get_global_rect()
		var nameplate=child.accessibility_name
		expect(field.encloses(box),tag+"  "+nameplate+" in panel")
		for prior in occupied: expect(not prior.intersects(box),tag+"  "+nameplate+" collision "+str(box))
		occupied.append(box)
		if child is Plate.DeckButton and (child.tile or child.landscape>=0):
			var px=child.tile_size()
			var width=Plate.Ink.DISPLAY.get_string_size(child.caption,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
			expect(width+2.*roundf(3.*child.unit)<=box.size.x and px>=roundi(11*child.unit),tag+" fit "+child.caption)
		positions+=1


func _comparison(view):
	var keys=[]
	for line in view.ROWS: keys.append(line[0])
	expect(keys.size()==13 and Book.UNIT_KEYS.all(func(k):return k in keys),"all active fields are shown")
	var old=Book.unit(1,2).armor_side
	Book.unit(1,2).armor_side=9999.75
	for f in 4:
		view.sync(f)
		for k in Book.UNITS.size():
			view.inspect(k)
			expect(view.apply[f].chosen and view.browse[view.ORDER.find(k)].chosen,"one active design and emblem")
			for r in view.ROWS.size():
				for i in 4:
					var value=Book.unit(k,i)[view.ROWS[r][0]]
					var cell=view.details[r][i]
					var figure=str(int(value)) if value==int(value) else Book.points(value)
					expect(figure==cell[0] and cell[1]>=.0 and cell[1]<=1.,"active roster")
					checked+=1
	Book.unit(1,2).armor_side=old
	view.sync(0)
	view.inspect(2)


func _setup(menu,bounds,screen):
	var p=menu.plate
	var viewer=menu.comparison
	p.reflow(screen)
	_inside(p,bounds,str(screen)+" deployment")
	for state in [true,false]:
		viewer.expanded=state
		viewer.reflow(screen,p.unit)
		_inside(viewer,bounds,str(screen)+" comparison")
		expect(not p.get_global_rect().intersects(viewer.get_global_rect()),"comparison leaves setup available")


func exercise():
	Book.configure()
	var landscape=Image.new()
	var ok=landscape.load_png_from_buffer(FileAccess.get_file_as_bytes("res://assets/desk/fields.bin"))
	expect(ok==OK and landscape.get_size()==Vector2i(1680,192),"five landscape previews")
	var frames={}
	for i in 5:
		var area=landscape.get_region(Rect2i(i*336+8,8,320,176))
		frames[hash(area.get_data())]=true
	expect(frames.size()==5,"visually distinct landscapes")
	var cfg={faction=0,region=0,weather=1,light=1,day_minutes=48,seed=17091,start_seed=0,players=10,ffa=true}
	var sim=Match.new()
	sim.setup(cfg)
	var state={mode="brief",sim=sim,cfg=cfg,gfx={fps=false},speed=3,ids=[],message="",tool="select",hour=12.}
	var menu=Menu.new()
	root.add_child(menu)
	menu.refresh(state)
	_comparison(menu.comparison)
	await process_frame
	for screen in SIZES: _setup(menu,Rect2(Vector2.ZERO,screen),screen)
	state.mode="pause"
	menu.refresh(state)
	await process_frame
	var report=menu.overview
	expect(report.counts[0].qty==1 and report.counts[1].qty==1 and report.counts[3].qty==2,"report excludes other nine players")
	for screen in SIZES:
		menu.plate.reflow(screen)
		report.reflow(screen,menu.plate.unit)
		expect(Rect2(Vector2.ZERO,screen).encloses(report.get_global_rect()) and
			not report.get_global_rect().intersects(menu.plate.get_global_rect()),"separate report at "+str(screen))
	state.mode="play"
	menu.refresh(state)
	expect(not menu.overview and not menu.comparison and not menu.visible,"no stale overlays during play")
	var lab=Desk.new()
	root.add_child(lab)
	sim.setup(cfg,true)
	state.ids=[3,4]
	for tab in [0,1,2,3,4,5,0]:
		sim.sandbox.category=tab
		lab.refresh(state)
		for screen in SIZES:
			var bounds=Rect2(Vector2.ZERO,screen)
			var p=lab.panel
			p.reflow(screen)
			lab.playback.reflow(screen,p.unit)
			lab.inspection.reflow(screen,p.unit)
			_inside(p,bounds,str(screen)+" tab "+str(tab))
			_inside(lab.playback,bounds,str(screen)+" controls")
			_inside(lab.inspection,bounds,str(screen)+" smoke")
			expect(not p.get_global_rect().intersects(lab.inspection.get_global_rect()) and
				not lab.playback.get_global_rect().intersects(lab.inspection.get_global_rect()),"clear action tray")
			expect(lab.inspection.visible and lab.inspection.offer.ready==2,"section and tank can both cast")
	for f in 4:
		sim.sandbox.force=f
		lab.refresh(state)
		for i in 16:
			expect(lab.cards[i].art_force==f and lab.cards[i].tile and not lab.cards[i].art_scene,"unit image after scenery")
			lab.inspection.refresh(state,i)
			expect(lab.inspection.preview and not lab.inspection.buttons[0].visible,"hover never enables orders")
	await process_frame
	lab.free()
	menu.free()
	print("PASS checked ",positions," controls and ",checked," rating cells across ",SIZES.size()," screen sizes")
	print("END failures=",failures)
	quit(1 if failures else 0)
