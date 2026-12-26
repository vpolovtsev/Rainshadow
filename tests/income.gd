extends SceneTree
# [FICTIONAL] Compare actual territory deposits against the player's
# receipts and the overlay. Includes a team split and an isolated footprint.
const Book=preload("res://code/book.gd")
const Match=preload("res://code/match.gd")
const DeskPanel=preload("res://code/desk/panel.gd")
var failures=0
var focused=Vector2.INF
func expect(ok,label):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",label)
func height(_p): return 0.
func road(_p): return 0.
func _initialize(): call_deferred("exercise")

func scalar():
	var receipts=preload("res://code/sim/earnings.gd").new()
	var sample={hectares=4.,income=3.}
	receipts.reset(sample)
	for i in 1800: receipts.deposit(sample,.1)
	expect(absf(receipts.received-180.)<.00001 and receipts.history.size()==61,"one minute of payments and both ends of the plot")
	sample.income=6.
	for i in 307: receipts.deposit(sample,.2)
	expect(absf(receipts.received-210.7)<.00001 and receipts.history.size()==61 and receipts.history[0].x==10. and receipts.history[-1].z==6.,"partial seconds turn over one payment at a time")
	expect(absf(receipts.total-241.4)<.00001 and receipts.high_income==6. and receipts.high_area==4.,"result keeps all receipts and peaks, including the partial second")
	receipts.reset(sample)
	for i in range(30*1920):
		sample.hectares=99. if i==121 else floori(i/30.)*.01
		receipts.deposit(sample,.2)
	var trail=receipts.timeline
	expect(trail.size()==241 and receipts.interval==240 and trail[0].x==.0 and trail[-1].x==1920. and
		trail[114].x==912. and is_equal_approx(trail[114].y,9.11),"bound the full match plot while retaining real samples and both ends")
	expect(absf(receipts.total-11520.)<.001 and receipts.high_area==99. and
		absf(receipts.received-360.)<.00001,"decimating a long match preserves its peak, total and one minute ledger")
	receipts.reset(sample)
	expect(receipts.timeline.size()==1 and receipts.total==.0 and receipts.interval==30 and receipts.high_area==sample.hectares,"clear prior summary on rematch")
	expect(receipts.received==0. and receipts.ticks==0 and receipts.history.size()==1,"clear prior receipts on rematch")

func accounts():
	var g=Match.new()
	var cfg={faction=0,region=0,weather=1,light=1,seed=17091,players=4,ffa=false}
	g.setup(cfg)
	var allied=g.players.filter(func(p):return p.team==0)
	var p=allied[0]
	expect(g.front.sharing==2 and absf(2.*p.income-p.hectares*Book.rate)<.00001,"only living teammates split the area rate")
	var start=p.credits
	for i in 407: g.step(1./30.)
	expect(absf(g.earnings.received-(p.credits-start))<.00001 and g.earnings.history.size()==14,"actual deposits agree with wallet change before spending")
	var paid=g.earnings.received
	var bought=g.upgrade(3,"kit")
	expect(bought=="" and p.credits<start+paid and g.earnings.received==paid and g.earnings.total==paid,"a purchase leaves receipts unchanged")
	allied[1].alive=false
	g.front.update(g)
	expect(g.front.sharing==1 and absf(p.income-p.hectares*Book.rate)<.00001 and allied[1].income==0.,"recompute share when a teammate leaves")
	g.setup(cfg)
	expect(g.earnings.ticks==0 and g.earnings.received==0. and g.front.unpaid().is_empty(),"fresh match clears the time window and pocket cache")

func press(view,box):
	var event=InputEventMouseButton.new()
	event.position=box.get_center()*view.density
	event.button_index=MOUSE_BUTTON_LEFT
	for down in [true,false]:
		event.pressed=down
		view._gui_input(event)

func isolated():
	var g=Match.new()
	g.setup({faction=0,region=0,weather=1,light=1,seed=17091,players=2,ffa=false})
	var p=g.players[0]
	var claim=g.entities[3]
	var block=g.entities[7]
	var away=block.pos
	var axis=-g.starts[0].normalized()
	var push=axis*291.+axis.orthogonal()*84.
	claim.pos=g.starts[0]+push
	g.front.update(g)
	var linked=p.hectares
	expect(g.front.controls(claim.pos,0) and g.front.unpaid().is_empty(),"a connected extension is paid")
	block.pos=g.starts[0]+push*.49
	g.front.update(g)
	var cells=g.front.unpaid()
	var all_out=true
	for id in cells:
		if g.front.ownership[id]!=0 or g.front.friendly[id]!=0: all_out=false
	expect(cells.size()>20 and all_out and not g.front.controls(claim.pos,0) and g.front.unpaid()==cells,"the separate overlay contains only unpaid friendly claims")
	var earned=g.front.friendly.count(255)*g.front.pitch*g.front.pitch/10000.
	expect(p.hectares<linked and absf(p.hectares-earned)<.00001,"every paid hectare comes from the connected mask")
	var state={cfg=g.cfg,gfx={fps=true},sim=g,terrain=self,ids=[],speed=2,message="",tool="select",blueprint=-1,yaw=0.,center=g.starts[0],span=73.,hour=11.,fps=60.,orbit=false}
	var panel=DeskPanel.new()
	root.add_child(panel)
	panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	panel.action.connect(func(key,arg):
		if key=="center": focused=arg)
	for resolution in [Vector2(1280,720),Vector2(1920,1080),Vector2(3840,2160)]:
		panel.size=resolution
		panel._layout()
		panel.refresh(state)
		panel._command("income",null)
		panel.refresh(state)
		await process_frame
		await process_frame
		var report=panel.ledger
		var frame=report.get_rect()
		var inside=Rect2(Vector2.ZERO,resolution).encloses(frame)
		expect(report.visible and inside and panel._map.show_pockets and frame.end.y<panel._map.position.y-50.*panel.density,"report fits above the field chart at "+str(resolution))
		var id=report.focus_cell
		press(report,report.LAND)
		var switched=report.area
		press(report,report.PAY)
		expect(switched and not report.area and report._value(.0125)=="0.0125","plot changes perspective and preserves small amounts")
		press(report,report.FIND)
		if focused.is_finite():
			var q=g.front._cell(focused)
			expect(cells.has(id) and q.y*g.front.N+q.x==id,"locate requests the center of an unpaid cell")
		else: expect(false,"locate emits camera request")
		focused=Vector2.INF
		press(report,report.EXIT)
		expect(not report.visible and not panel._map.show_pockets,"dismiss clears the extra chart layer")
	block.pos=away
	g.front.update(g)
	expect(g.front.unpaid().is_empty() and is_equal_approx(linked,p.hectares),"reconnection immediately restores paid land")
	panel.free()

func exercise():
	Book.configure()
	scalar()
	accounts()
	await isolated()
	print("END failures=",failures)
	quit(failures)
