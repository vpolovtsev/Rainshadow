extends RefCounted
# [FICTIONAL] Drive actual Sandbox widgets and field clicks. Reposition
# the camera for comparable photographs, including the frozen aftermath.
const Cards=preload("res://code/desk/cards.gd")
const Plate=preload("res://code/menu/plate.gd")
var rig
var game
var sim
var lab
var ui

func _table() -> bool:
	var panel=ui.panel.get_global_rect()
	var visible=[]
	var cards=0
	for child in ui.panel.get_children():
		if not child is BaseButton or not child.is_visible_in_tree(): continue
		var bounds=child.get_global_rect()
		if not panel.encloses(bounds): return false
		for other in visible:
			if bounds.intersects(other): return false
		visible.append(bounds)
		if child in ui.cards:
			var width=Plate.SANS.get_string_size(child.caption,HORIZONTAL_ALIGNMENT_LEFT,-1,child.card_size()).x
			if width>bounds.size.x-54*ui.panel.unit: return false
			if not child.art_scene or child.art_index!=lab.props.atlas(lab.props.slots[cards]): return false
			cards+=1
	return cards==lab.props.slots.size()

func _site() -> Vector2:
	var rng=RandomNumberGenerator.new()
	rng.seed=90343
	for i in 5000:
		var p=Vector2(rng.randf_range(-246.,246.),rng.randf_range(-246.,246.))
		if not lab.blocked(sim,p,PI*.5).is_empty(): continue
		if game.terrain.verge(p)<5. or game.terrain.verge(p)>46.: continue
		var free=true
		for rect in sim.ground.houses:
			if rect.grow(29.).has_point(p):
				free=false
				break
		if not free: continue
		for start in sim.starts:
			if start.distance_to(p)<72.: free=false
		if not free: continue
		# Leave the architectural entrance in view when the lens comes down.
		for batch in game.growth.stands.blocks.values():
			if Vector2(batch.center.x,batch.center.z).distance_to(p)>84.: continue
			for pose in batch.poses:
				var at=Vector2(pose.origin.x,pose.origin.z)
				var near=Geometry2D.get_closest_point_to_segment(at,p,p+Vector2(-27.,16.))
				if near.distance_to(at)<7.:
					free=false
					break
			if not free: break
		if free: return p
	return Vector2.INF

func _place(title:String,spot:Vector2):
	await rig._lab_key(title)
	var before=lab.placed
	var at=rig.project(spot)
	await rig.click(at)
	rig.check(lab.placed==before+1 and game.tool=="select","Placed "+title+" at "+str(at)+" "+game.message)

func run(review):
	rig=review
	game=rig.game
	await rig.choose("Sandbox")
	await rig._field_ready("play")
	sim=game.sim
	lab=sim.sandbox
	ui=game.desk.lab_tools
	await rig.key(KEY_K)
	var first=sim.tick
	var cash=sim.players[0].credits
	var plots=sim.ground.plots.size()
	var houses=game.hamlet._lots.size()
	var borders=game.hamlet.borders.size()
	await rig._lab_key("Scenery")
	var indices={}
	for region in [0,1,3,4,2]:
		await rig._lab_key(game.Book.REGIONS[region])
		rig.check(lab.scenery and lab.props.page==region and _table(),"Visible card text and controls on "+game.Book.REGIONS[region])
		for item in lab.props.slots: indices[lab.props.atlas(item)]=true
	rig.check(Cards.scenery and indices.size()==23,"Loaded 23 unique scenery images")
	await rig._lab_key("Housing block")
	await rig.key(KEY_R)
	var point=_site()
	rig.check(point.is_finite(),"Open patch on the field")
	if not point.is_finite(): return
	await rig._study_point(point+Vector2(-1.8,-3.6),-1.04,.48,58.,5.68)
	var anchor=rig.project(point)
	rig.point(anchor)
	await rig.draw(4)
	var outline=game.reticle.preview
	rig.check(outline and outline.is_visible_in_tree() and outline.allowed and outline.current=="estate" and
		sim.ground.plots.size()==plots and not sim.quarters.at(point),"Preview visible before placement and absent from the ledger")
	await rig.shot("site")
	await rig.key(KEY_F3)
	rig.check(outline and not outline.is_visible_in_tree(),"Clean camera hides placement visuals")
	await rig.key(KEY_F3)
	await rig.click(anchor)
	if sim.ground.plots.size()!=plots+1:
		rig.check(false,"Housing footprint "+game.message)
		return
	rig.check(not outline.is_visible_in_tree(),"Placed preview disappears without leaving a duplicate")
	await rig._study_point(point,0.,1.34,87.,0.)
	anchor=rig.project(point)
	var lot=game.hamlet._lots.back()
	var block=sim.ground.plots.back()
	var room=sim.quarters.rooms[lot.room]
	point=room.box.get_center()
	rig.check(block.id==lot.key and room.front.is_equal_approx(Vector2.LEFT) and not sim.ground.open(point) and room.box in game.camera.obstacles and game.hamlet.panels.openings.has("estate"),"Rotated cross-region house has a room, camera obstruction, panels and blocked ground")
	await rig._lab_key("Housing block")
	rig.point(anchor)
	await rig.draw(3)
	rig.check(outline.is_visible_in_tree() and not outline.allowed,"Blocked preview over the occupied plot")
	await rig.click(anchor)
	rig.check(lab.placed==1 and game.tool=="place","Repeated placement on the same plot is rejected")
	await rig._lab_key("Tundra")
	rig.check(game.tool=="select" and lab.props.slots.has("lodge"),"Unavailable regional selection cancels cleanly")
	var gate=point+Vector2(-15.,14.)
	var vehicle=point+Vector2(-4.,12.)
	await _place("Stone wall",gate)
	await _place("Panel van",vehicle)
	if game.hamlet.borders.size()!=borders+1 or game.hamlet._lots.size()!=houses+2: return
	var wall=game.hamlet.borders.back()
	var car=game.hamlet._lots.back()
	rig.check(car.car and car.node.get_surface_override_material(1)==game.hamlet.parking.windows and wall.strip.intact and lab.frozen and sim.tick==first,"Parked glass, standing cover and two new lots on the held frame")
	await rig._lab_key("Units")
	rig.check(not ui.cards[0].art_scene and ui.cards[0].art_index==0,"Production art restored in the same card slots")
	await rig._lab_key("Tank")
	rig.point(rig.project(room.threshold+room.front*8.))
	await rig.draw(3)
	rig.check(outline.visible and outline.current=="unit2/0" and outline.allowed,"Unit preview uses the selected force and card")
	await rig.shot("motor-preview")
	await _place("Rifle section",room.threshold+room.front*7.)
	if game.ids.is_empty(): return
	var group=sim.entities[game.ids[0]]
	await rig.key(KEY_G)
	await rig.click(rig.project(point,2.))
	rig.check(group.entering==lot.room and room.reserved==group.id,"Room selected with G and a roof click")
	await rig.click(ui.playback.speeds[-1].get_global_rect().get_center())
	for i in 75:
		if group.room: break
		await rig.draw()
	await rig.draw(5)
	rig.check(group.room==lot.room and ui.fortify.is_visible_in_tree() and not ui.guide.visible,"Entry completed and fortification offered")
	await rig._lab_key("Fortify")
	await rig.key(KEY_K)
	rig.check(room.working and sim.players[0].credits==cash,"Fortify uses the free test economy")
	var eye=point+Vector2(-2.3,-3.8)
	await rig._study_point(eye,-1.04,.315,50.,7.15)
	await rig.key(KEY_K)
	for i in 96:
		if group.fortified: break
		await rig.draw()
	await rig.draw(8)
	await rig.key(KEY_K)
	rig.check(group.fortified and ui.fortify.disabled and ui.fortify.caption=="Fortified","Finished work shows its state")
	await rig._lab_key("Scenery")
	await rig._lab_key("City")
	rig.point(ui.cards[lab.props.slots.find("estate")].get_global_rect().get_center())
	await rig.draw(5)
	await rig.shot("occupied")
	await rig._lab_key("Heavy")
	await rig.click(rig.project(point,2.9))
	rig.check(block.breached and lot.breached and not group.room and not sim.quarters.rooms.has(lot.room),"First wall loss releases the group and leaves a damaged shell")
	await rig.key(KEY_L)
	await rig.draw(19)
	await rig.key(KEY_K)
	await rig.shot("half")
	await rig._study_point(point,0.,1.34,87.,0.)
	await rig._lab_key("Ruin")
	var pixel=rig._wall_pixel(lot,Vector3(1.,4.,1.))
	if not pixel.is_finite(): return
	await rig.click(pixel)
	rig.check(not game.hamlet._lots.has(lot) and not sim.ground.plots.has(block) and sim.ground.open(point),"Ruin removes the surviving shell and reopens the plot")
	await rig._lab_key("Light")
	await rig.click(rig.project(gate,.3))
	rig.check(wall.strip.intact and wall.strip.spans.has(0) and wall.strip.spans==wall.seen,"A gap breaks the visible and simulated wall together")
	await rig._lab_key("Heavy")
	await rig.click(rig.project(vehicle,.8))
	rig.check(not game.hamlet._lots.has(car) and sim.ground.plots.size()==plots and game.hamlet.obstacles.size()==houses,"Street vehicle crush uses live parking and restores navigation")
	await rig.key(KEY_K)
	await rig.draw(32)
	await rig.key(KEY_K)
	await rig._study_point(eye,-1.04,.51,48.,1.1)
	await rig.shot("cleared")
	await rig.key(KEY_P)
	await rig.draw(3)
	await rig.choose("Reset sandbox")
	await rig.choose("Reset")
	await rig._field_ready("play")
	rig.check(game.sim.sandbox.placed==0 and game.sim.ground.plots.size()==plots and game.hamlet.borders.size()==borders and game.sim.sandbox.category==lab.UNITS,"A reset discards new plots, cover, work and terrain cuts")
	await rig.key(KEY_P)
	await rig.draw(3)
	await rig.choose("Change setup")
	await rig.choose("Leave")
	await rig._field_ready("brief")
