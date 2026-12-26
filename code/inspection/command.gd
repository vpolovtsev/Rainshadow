extends RefCounted
# [FICTIONAL] Native HUD replay. The first part uses the live keyboard and
# mouse controls from the default start through production and smoke.
# The overflow and damage fixture at the end is deliberately separate.

var ride
var game
var view
var desk
var sim
var home
var barracks
var foot
var tank


func _area(cmd,arg):
	var keys=desk._keys
	for i in keys._count:
		var key=keys._keys[i]
		if key.command==cmd and key.value==arg: return key.area
	return Rect2()


func _button(cmd,arg,shift=false,ctrl=false,twice=false):
	var hit=_area(cmd,arg)
	ride.check(hit.has_area(),"active hit area for %s %s"%[cmd,arg])
	if not hit.has_area(): return
	var pt=hit.get_center()
	ride.point(pt,0,ctrl)
	for down in [true,false]:
		var event=InputEventMouseButton.new()
		event.position=pt
		event.global_position=pt
		event.shift_pressed=shift
		event.ctrl_pressed=ctrl
		event.button_index=MOUSE_BUTTON_LEFT
		event.double_click=twice and down
		event.pressed=down
		view.push_input(event,true)
	await ride.draw(4)


func _pic(tag,hover=Vector2.ZERO):
	ride.point(ride.size*Vector2(.75,.263) if hover==Vector2.ZERO else hover)
	await ride.draw(3)
	await ride.shot(tag)


func _roster():
	var select=desk.watch.selected
	ride.check(select.is_empty() and desk.watch.lists[0].size()==4,"initial force and sites without enemy entries")
	var fits=true
	for e in [home,barracks]:
		for p in [e.box.position,e.box.end,Vector2(e.box.end.x,e.box.position.y),Vector2(e.box.position.x,e.box.end.y)]:
			fits=fits and ride.project(p).y<desk._left.position.y*desk.density
	ride.check(fits,"both headquarters and barracks above the command bar")
	await ride.key(KEY_V)
	await ride.draw(4)
	var marks=game.reticle.callouts.marks
	var visible=marks.has(tank.id) and marks.has(barracks.id) and marks.has(home.id) and marks.has(foot.id)
	ride.check(visible and marks.size()==4,"V labels the opening force only")
	if visible:
		var clean=true
		for id in marks:
			for other in marks:
				if id!=other and marks[id].box.intersects(marks[other].box): clean=false
		ride.check(clean,"field labels are separated")
		await ride.click(marks[tank.id].box.get_center())
		ride.check(game.ids==[tank.id],"clickable label selects a tank")
		await _pic("labels")
	await _button("labels",null)
	ride.check(not game.reticle.labels and marks.is_empty(),"the map toolbar switches field labels off")
	await _button("filter",1)
	ride.check(desk.watch.mode==1 and _area("roster",tank.id).has_area(),"filter by forces")
	await _button("roster",foot.id)
	ride.check(game.ids==[foot.id],"roster selects the formation")
	await _button("roster",tank.id,true)
	ride.check(game.ids==[foot.id,tank.id],"Shift combines infantry and armor")
	await ride.key(KEY_2,true)
	await ride.draw(3)
	ride.check(desk.watch.groups.get(tank.id,0)==2,"control group number displayed")
	await _pic("pair")
	await _button("roster",foot.id,true)
	ride.check(game.ids==[tank.id],"Shift removes one member")
	await _button("filter",1)
	await ride.key(KEY_2)
	ride.check(game.ids==[foot.id,tank.id] and desk.watch.mode==0,"saved group returns to full roster")
	var before=game.ids.duplicate()
	var p=_area("roster",foot.id).get_center()
	var q=_area("roster",home.id).get_center()
	ride.point(p)
	ride.button(p,MOUSE_BUTTON_LEFT,true)
	ride.point(q,MOUSE_BUTTON_MASK_LEFT)
	ride.button(q,MOUSE_BUTTON_LEFT,false)
	await ride.draw(4)
	ride.check(before==game.ids,"dragging across the roster does not submit a key")
	await ride.click(desk._right.position*desk.density+Vector2.ONE*4.)
	ride.check(before==game.ids,"the backing plate swallows stray presses")
	await _button("roster",tank.id,false,false,true)
	ride.check(game.ids==[tank.id] and game.camera.focus.distance_to(tank.pos)<.05,"double-click locates a formation")
	await _pic("armor")
	await _button("bearing",null)
	ride.check(is_zero_approx(game.camera.bearing),"compass faces north")
	await ride.key(KEY_H)


func _orders():
	var map=desk._map
	ride.check(map._material and map._sheet.visible and map._landmarks>0,"public relief and neutral roofs on the chart")
	await _button("roster",barracks.id)
	var mark=sim.starts[0]*.72
	await ride.click(map.position+map._chart(mark),MOUSE_BUTTON_RIGHT)
	ride.check(barracks.rally.distance_to(mark)<.5,"quick rally from the small map")
	await _button("train",0)
	await _button("train",11)
	ride.check(barracks.queue==[0,11],"training queue preserves order")
	await _pic("train",_area("train",1).get_center())
	await _button("palette",null)
	await _pic("build",_area("build",5).get_center())
	ride.check(desk._keys.hovered and desk._keys.hovered.command=="build" and desk._keys.hovered.value==5 and not desk._keys.hint.is_empty(),"hover selects the trench preview")
	await _button("build",5)
	ride.check(game.tool=="build" and game.blueprint==5,"illustrated trench blueprint")
	var yaw=game.reticle.preview_yaw
	await _button("rotate",null)
	ride.check(is_equal_approx(absf(angle_difference(yaw,game.reticle.preview_yaw)),PI*.5),"rotation on the blueprint")
	await _pic("trench")
	await _button("order","select")
	ride.check(game.tool=="select","placement cancelled by a button")
	await _button("roster",tank.id)
	await ride.key(KEY_TAB)
	ride.check(desk.expanded and map.size.x>desk.density*520.,"Tab expands without hiding orders")
	await _pic("map",map.position+map._chart(Vector2.ZERO))
	ride.check("Spaceport" in map.report and map._labels.size()==sim.sectors.size(),"map names and ownership follow the pointer")
	if sim.sectors.size()>16:
		await _button("sector_page",1)
		ride.check(desk._sector_page==1,"next sector page")
		await _pic("directory")
		await _button("sector_page",-1)
		ride.check(desk._sector_page==0,"previous sector page")
	await _pic("sectors",_area("sector",2).get_center())
	ride.check(map.highlighted==2,"roster of sectors connects to the map")
	var target=sim.starts[0]*.53
	await ride.click(map.position+map._chart(target))
	ride.check(game.camera.focus.distance_to(target)<.5 and game.ids==[tank.id],"chart pan retains selection")
	await ride.click(map.position+map._chart(mark),MOUSE_BUTTON_RIGHT)
	ride.check(tank.order=="move" and tank.dest.distance_to(mark)<.5,"right-click point movement")
	await _button("order","advance")
	await ride.click(map.position+map._chart(target))
	ride.check(tank.order=="advance" and tank.dest.distance_to(target)<.5 and game.tool=="select","A followed by a map point")
	await _pic("advance")
	await ride.key(KEY_F)
	await ride.click(map.position+map._chart(Vector2.ZERO),MOUSE_BUTTON_RIGHT)
	ride.check(game.tool=="select" and tank.order=="advance","right button cancels an aimed action")
	await ride.key(KEY_F)
	await ride.click(map.position+map._chart(Vector2.ZERO))
	ride.check(tank.order=="ground" and tank.dest.length()<.5 and tank.target==0,"F gives a blind point, never a target identity")
	await ride.key(KEY_X)
	await ride.key(KEY_ESCAPE)
	ride.check(not desk.expanded and game.mode=="play" and tank.order=="stop","Escape closes expanded map first")
	await _button("map",null)
	await _button("sector",1)
	ride.check(not desk.expanded and game.camera.focus.distance_to(sim.sectors[1].pos)<.05,"sector list locates a public position")
	await ride.key(KEY_TAB)
	await ride.key(KEY_I)
	ride.check(not desk.expanded and desk.ledger.visible,"income and chart fit without overlapping")
	await ride.key(KEY_ESCAPE)
	await _button("orbit",null)
	ride.check(game.orbit,"orbital panel")
	await _pic("orbital")
	await _button("center",sim.orbit.works)
	ride.check(game.camera.focus.distance_to(sim.orbit.works)<.05,"locate fabrication works")
	await _button("orbit",null)
	await ride.key(KEY_H)


func _smoke():
	await _button("roster",foot.id)
	await _button("smoke",false)
	ride.check(foot.has("canister_due") and desk.watch.smoke.ready==0,"infantry charge spent and cooldown visible")
	await _button("roster",tank.id,true)
	ride.check(desk.watch.smoke.ready==1 and desk.watch.smoke.total==2,"mixed preparation states")
	await _pic("one-ready")
	await _button("smoke",true)
	ride.check(tank.has("canister_due") and desk.watch.smoke.ready==0,"withdrawal uses only the remaining screen")
	await ride.draw(57)
	await _pic("screen")
	await ride.key(KEY_TAB)
	ride.check(not sim.smoke.banks.is_empty(),"expanded map has observed smoke")
	await _pic("map-smoke")
	await ride.key(KEY_ESCAPE)


func _overflow_fixture():
	ride.record("Fixture   /   Roster overflow, local damage and contact")
	for i in 13:
		var pos=home.pos+Vector2(32.-i*4.,-42.).rotated(-sim.home_yaw)
		sim.create(sim.players[0],0,false,pos,sim.home_yaw)
	sim.damage(barracks,barracks.max_hp*.38)
	game._publish_actions()
	game.refresh_due=0.
	await ride.draw(5)
	var watch=desk.watch
	ride.check(watch.hurt==barracks and _area("contact",barracks.id).has_area(),"building hit links to the affected site")
	await _pic("hit")
	await _button("contact",barracks.id)
	ride.check(game.ids==[barracks.id] and game.camera.focus.distance_to(barracks.pos)<.1,"jump to alert")
	await _button("filter",1)
	await _button("page",1)
	ride.check(watch.start==watch.slots,"page a long army")
	var scroll=desk._keys.scroll_area.get_center()
	var zoom=game.camera.range_m
	await ride.click(scroll,MOUSE_BUTTON_WHEEL_UP)
	ride.check(watch.start==0 and game.camera.range_m==zoom,"scroll the roster without zooming the world")
	await _button("roster",foot.id,false,true)
	ride.check(game.ids.size()>=14 and game.ids.all(func(id):return sim.entities[id].design==0 and sim.entities[id].owner==0),"Control selects only one's own matching designs")
	await ride.key(KEY_V)
	await ride.draw(4)
	var tags=game.reticle.callouts.marks
	var separated=true
	for id in tags:
		if not sim.entities[id].visible: separated=false
		for other in tags:
			if id!=other and tags[id].box.intersects(tags[other].box): separated=false
	ride.check(separated and not tags.is_empty(),"crowded callouts remain separate and observed")
	await _pic("platoon")


func run(host):
	ride=host
	game=ride.game
	view=ride.viewport
	desk=game.desk._panel
	sim=game.sim
	home=ride.owned(0,true)
	barracks=ride.owned(1,true)
	foot=ride.owned(0,false)
	tank=ride.owned(2,false)
	await _roster()
	await _orders()
	await _smoke()
	await _overflow_fixture()
	await ride.key(KEY_F1)
	await ride.choose("Command")
	ride.check(game.mode=="manual","command chapter via field manual")
	await _pic("manual")
	await ride.key(KEY_ESCAPE)
	ride.check(game.mode=="play","return from manual")
