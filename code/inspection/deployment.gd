extends RefCounted
# [FICTIONAL] Viewport checks use the actual menu, hover and order paths.

var rig
var game


func _press(button):
	rig.check(button.is_visible_in_tree() and not button.disabled,"Available control  "+button.caption)
	await rig.click(button.get_global_rect().get_center())
	await rig.draw(4)


func _compare():
	var board=game.menu.comparison
	var orig=game.cfg.duplicate()
	rig.check(not board.expanded and board.kind==2 and board.force==orig.faction,"Start closed on the chosen tank")
	await _press(board.open)
	rig.check(board.expanded and not board.get_global_rect().intersects(game.menu.plate.get_global_rect()),"Compare does not obscure deployment")
	await rig.shot("compare")
	await _press(board.browse[board.ORDER.find(14)])
	rig.check(board.kind==14 and game.cfg==orig and board.details.size()==13,"Browsing a role does not choose a force")
	await rig.key(KEY_PAGEUP)
	rig.check(board.kind==3,"Page Up switches by role")
	await rig.key(KEY_PAGEDOWN)
	rig.check(board.kind==14,"Page Down returns to rockets")
	var pt=board.position+board.point(294,380)
	rig.point(pt)
	rig.button(pt,MOUSE_BUTTON_WHEEL_UP,true)
	rig.button(pt,MOUSE_BUTTON_WHEEL_UP,false)
	await rig.draw(3)
	rig.check(board.kind==3,"Scroll the table to switch designs")
	await _press(board.browse[board.ORDER.find(14)])
	await _press(board.apply[3])
	await rig.draw(24)
	await rig._field_ready("brief")
	rig.check(game.cfg.faction==3 and board.expanded and board.kind==14 and board.force==3 and game.sim.cfg.faction==3,
		"Compare survives the regenerated field and follows the selection")
	rig.point(board.position+board.point(320,board.TOP+7*board.ROW+11))
	await rig.draw(4)
	await rig.shot("rockets")
	await rig.key(KEY_ESCAPE)
	rig.check(not board.expanded and game.mode=="brief" and board.kind==14,"Close without discarding the selected role")
	await rig.choose("Compare")
	rig.check(board.expanded and game.mode=="brief","The small comparison prompt is clickable")
	await _press(board.browse[board.ORDER.find(0)])
	await rig.shot("rifle")
	await _press(board.close)
	await rig.choose(game.Book.FACTIONS[orig.faction])
	await rig.draw(22)
	await rig._field_ready("brief")
	rig.check(game.cfg==orig and game.sim.cfg==orig and not board.expanded,"Restore original setup using the left-hand strip")
	await rig.key(KEY_C)
	await _press(board.browse[board.ORDER.find(2)])
	await rig.key(KEY_C)
	await rig.key(KEY_F1)
	await rig.choose("Command")
	await rig.shot("manual")
	await rig.key(KEY_F1)
	await rig.key(KEY_F5)
	await rig.shot("options")
	await rig.choose("Done")
	await rig.choose("Quit")
	await rig.shot("confirmation")
	await rig.choose("Cancel")
	rig.check(game.menu.question.is_empty() and game.menu.comparison and game.mode=="brief","Dismiss confirmation and restore closed comparison")


func _lab():
	var config=game.cfg.duplicate()
	await rig.choose("Sandbox")
	await rig._field_ready("play")
	var lab=game.sim.sandbox
	var ui=game.desk.lab_tools
	var card=ui.inspection
	var sim=game.sim
	await rig.key(KEY_K)
	rig.point(ui.cards[8].get_global_rect().get_center())
	await rig.draw(6)
	rig.check(card.preview and card.design==8 and card.visible,"Aircraft hover shows the selected force's design")
	await rig.shot("palette")
	await rig._lab_key("Structures")
	rig.point(ui.cards[0].get_global_rect().get_center())
	await rig.draw(6)
	rig.check(card.preview and card.site and card.design==0,"Show a starting site without a production price")
	await rig.shot("structures")
	await rig._lab_key("Cover")
	await rig._lab_key("Tundra")
	await rig.shot("barriers")
	await rig._lab_key("Units")
	await rig._lab_key("Select")
	var tank=rig.owned(2,false)
	var foot=rig.owned(0,false)
	await rig.select(tank)
	await rig.draw(6)
	rig.check(card.visible and not card.preview and card.buttons[0].visible and card.offer.ready==1,"Tank selected for a smoke test")
	rig.point(ui.cards[3].get_global_rect().get_center())
	await rig.draw(6)
	rig.check(card.preview and not card.buttons[0].visible and not card.buttons[1].visible and
		game.ids==[tank.id] and sim.smoke.charges.is_empty(),"Browsing another vehicle cannot issue a smoke order")
	rig.point(rig.size*.5)
	await rig.draw(6)
	await rig.key(KEY_F9)
	await rig.shot("sandbox-clock")
	await rig.key(KEY_F9)
	var tick=sim.tick
	await _press(card.buttons[0])
	rig.check(lab.frozen and sim.tick==tick and sim.smoke.charges.size()==3 and card.buttons[0].disabled and
		card.buttons[1].disabled,"Smoke launches once from a frozen selection and disables both orders")
	await rig.click(card.buttons[1].get_global_rect().get_center())
	rig.check(game.ids==[tank.id] and sim.smoke.charges.size()==3 and tank.order!="move","Disabled action neither recasts nor clicks through")
	await rig.select(foot)
	await rig.draw(5)
	await _press(card.buttons[1])
	rig.check(sim.smoke.charges.size()==4 and foot.order=="move" and card.offer.wait>0,
		"Foot formation casts and withdraws with its own recharge")
	await rig.key(KEY_K)
	await rig.draw(89)
	await rig.key(KEY_K)
	rig.point(rig.size*.5)
	await rig.draw(5)
	await rig.shot("sandbox-smoke")
	await rig.key(KEY_F8)
	rig.check(not card.is_visible_in_tree() and ui.show_tools.visible,"Hide the smoke actions together with the palette")
	await rig.key(KEY_P)
	await rig.choose("Change setup")
	await rig.choose("Leave")
	await rig._field_ready("brief")
	rig.check(not game.sim.sandbox and game.cfg==config,"Leave the test range with setup intact")


func run(inspection):
	rig=inspection
	game=rig.game
	await _compare()
	await _lab()


func report(inspection):
	rig=inspection
	game=rig.game
	await rig.key(KEY_P)
	await rig.choose("4×")
	await rig.choose("Resume")
	var group=rig.owned(2,false)
	await rig.select(group)
	var chart=game.desk._panel._map
	var goal=game.sim.starts[0]*.611
	await rig.click(chart.position+chart._chart(goal),MOUSE_BUTTON_RIGHT)
	rig.check(group.order=="move" and group.dest.distance_to(goal)<.5,"Send a tank out along the front")
	await rig.draw(171)
	await rig.key(KEY_P)
	await rig.draw(4)
	var board=game.menu.overview
	var before=game.sim.tick
	rig.check(board.visible and board.series.size()>8 and board.received==game.sim.earnings.total and
		board.counts[0].qty>=1 and board.counts[1].qty>=1,"Match summary uses real deposits and surviving formations")
	rig.check(board.peaks[1]>board.series[0].y and board.peaks[2]>board.series[0].z,"Moving the front changes both plots")
	await rig.shot("report")
	rig.point(board.position+board.point(190,155))
	await rig.draw(4)
	rig.check(board.cursor>0 and board.cursor<board.series.size()-1 and game.sim.tick==before,"Read earlier land and income without advancing the clock")
	await rig.shot("history")
	await rig.choose("Resume")
	rig.check(game.mode=="play" and not game.menu.overview,"Dismiss report on resume")
