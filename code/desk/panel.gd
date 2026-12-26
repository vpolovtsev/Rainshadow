extends "res://code/desk/station.gd"
# [FICTIONAL] Orders and prices come from the match and the editable book.
# The command deck keeps its position when the player's selection changes.

const Roster=preload("res://code/desk/roster.gd")
const PURPOSE = ["Occupies ground", "Support team", "Durable ground presence", "Area pressure", "Extended observation", "Single use", "Single use", "Rapid response", "Close support", "Local signal influence","Wider territorial presence","Faster builds and fortification","Heals surviving members","Fast ground presence","Area pressure","Restores nearby vehicles"]
const STRUCTURE = ["Protect this command house to stay in play.","Trains foot sections.","Produces ground vehicles.","Produces aircraft and drones.","Provides shelter and sector presence.","Provides cover for sections.","Single-use field hazard.","Soft obstacle.","Hard obstacle."]
const PHASE = {idle="Standby",fabricating="Fabrication",ready="Awaiting dispatch",transit="In transit",blocked="Lane blocked",interrupted="Interrupted",launch="Launch",active="In service"}
const STAGES={idle=0,fabricating=1,ready=2,transit=3,blocked=3,interrupted=4,launch=5,active=6}


var _sector_page=0


func _ready():
	Art.prepare()
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter=MOUSE_FILTER_IGNORE
	for k in Book.UNITS.size():
		var producer=Book.UNITS[k].producer
		if not _catalogue.has(producer): _catalogue[producer]=[]
		_catalogue[producer].append(k)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_map)
	add_child(_keys)
	add_child(ledger)
	ledger.closed.connect(close_income)
	ledger.locate.connect(func(p): action.emit("center",p))
	_map.cancel.connect(func(): action.emit("order","select"))
	_map.aim.connect(func(p): action.emit("center",p))
	_map.order.connect(func(p): action.emit("chart_order",p))
	_map.mouse_entered.connect(queue_redraw)
	_map.mouse_exited.connect(queue_redraw)
	_keys.action.connect(_command)
	resized.connect(_layout)
	_layout()


func dismiss():
	close_income()
	if expanded: toggle_chart()
	palette=false
	_keys.reset()


func clear_field():
	if _s.is_empty(): return
	dismiss()
	watch.clear()
	_map.release_field()
	_s={}
	_lead=0
	_tool=""


func close_palette():
	palette=false
	queue_redraw()


func close_income():
	ledger.reset()
	_map.show_income(false)
	queue_redraw()


func toggle_income():
	if ledger.visible:
		close_income()
	elif not _s.is_empty():
		if expanded: toggle_chart()
		ledger.show()
		ledger.refresh(_s.sim)
		_map.show_income(true)
		queue_redraw()


func toggle_chart():
	if _s.is_empty(): return
	if ledger.visible: close_income()
	_map._stop_drag()
	_sector_page=0
	_map.focus_sector(-1)
	expanded=not expanded
	_layout()


func _command(key:String,value):
	match key:
		"income": toggle_income()
		"map","expand": toggle_chart()
		"page": watch.page(value)
		"sector_page": _sector_page+=value
		"sector":
			if expanded: toggle_chart()
			action.emit("center",_s.sim.sectors[value].pos)
		"filter": watch.filter(value)
		"locate":
			var e=_s.sim.entities.get(value)
			if e and e.owner==0:
				if expanded: toggle_chart()
				action.emit("center",e.pos)
		"contact":
			palette=false
			if expanded: toggle_chart()
			action.emit("roster",{id=value,add=false,like=false,focus=true})
		"palette":
			if _s.tool=="build":
				palette=false
				action.emit("order","select")
			else: palette=not palette
			if _s.orbit: action.emit("orbit",null)
		_:
			if key in ["build","orbit","hq","order","roster","inspect_unit"]: palette=false
			if expanded and (key in ["build","garrison","hq","center"] or (key=="roster" and value.focus)):
				toggle_chart()
			action.emit(key,value)
	queue_redraw()


func refresh(state:Dictionary):
	var lead=0 if state.ids.is_empty() else state.ids[0]
	if lead!=_lead or _tool!=state.tool or state.orbit or (palette and state.blueprint!=_s.get("blueprint",-1)):
		palette=false
	if expanded and state.tool in ["build","garrison"] and state.tool!=_tool: toggle_chart()
	_lead=lead
	_tool=state.tool
	if ledger.visible and ledger.sim!=state.sim: close_income()
	_s=state
	if ledger.visible: ledger.refresh(_s.sim)
	_credits=floori(_s.sim.players[0].credits)
	watch.collect(_s)
	_map.refresh(_s)
	queue_redraw()


func _draw():
	if _s.is_empty(): return
	_keys.begin()
	if expanded: fill(0,0,_w,_h,Color("05111974"))
	_resources()
	_clocks()
	_heading()
	if watch.hurt and not ledger.visible and not expanded: _warning()
	_frame()
	if expanded: _directory()
	_commands()
	_notices()
	if _keys.hovered and _keys.hovered.command=="train" and not expanded: _dossier(_keys.hovered)
	_keys.finish()


# Use a live unit record even when its first order cannot be paid for.
# This preview sits above the buttons, never over the next training target.
func _dossier(key):
	var e=_s.sim.entities.get(_lead)
	if not e or not e.building: return
	var k=key.value
	var u=Book.unit(k,e.faction)
	var w=453.
	var x=_right.end.x-w
	var y=_right.position.y-138.
	var tx=x+171.
	plate(x,y,w,132,Art.HEADER)
	picture(x+11,y+11,149,109,k,e.faction,false,true,true)
	heading(Book.title(k,e.faction).to_upper(),tx,y+20,171,21)
	heading("%d Cr"%u.cost,tx+177,y+21,90,19,AMBER,RIGHT)
	var description=PURPOSE[k] if key.enabled else _keys.hint.get_slice("    /    ",0)
	label(description,tx,y+46,267,fit(SANS,description,267,15),MINT if key.enabled else ALERT)
	rule(tx,y+62,268,EDGE)
	for i in 4:
		var pos_x=tx+i*68.
		data(["HP","SIGHT","REACH","TIME"][i],pos_x,y+79,61,11,MUTED)
		var n=[str(u.hp),Book.points(u.sight),Book.points(u.reach),"%d s"%u.time][i]
		heading(n,pos_x,y+102,62,19,WHITE)


func _warning():
	var e=watch.hurt
	var x=MARGIN
	var y=78.
	var w=281.
	var over=_key(x,y,w,51,"contact",e.id,"Select and locate "+Manifest.name_of(e))
	var glow=ALERT.lerp(WHITE,.19+.21*sin(_s.sim.time*8.))
	fill(x+2,y+5,3,41,glow)
	picture(x+9,y+5,61,41,e.design,e.faction,e.building,true,true)
	var more="   +%d"%(watch.engaged-1) if watch.engaged>1 else ""
	heading("UNDER FIRE"+more,x+79,y+14,155,15,glow)
	heading(Manifest.name_of(e),x+79,y+34,158,18)
	icon("focus",x+w-23,y+25,22,MINT if over else WHITE)


func _directory():
	var x=_left.position.x
	var w=_left.size.x
	var count=_map._sectors.size()
	var rows=clampi((count+3)/4,1,maxi(2,floori((_left.position.y-192.)/43.)))
	var per_page=rows*4
	var pages=(count+per_page-1)/per_page
	_sector_page=clampi(_sector_page,0,maxi(pages-1,0))
	var height=43.*rows+38.
	var y=_left.position.y-height-43.
	_shell(x,y,w,height)
	title("SECTORS",x+13,y+16,85,17,GOLD)
	var seen=0
	for site in _map._sectors:
		if site.live: seen+=1
	data("%d / %d OBSERVED"%[seen,count],x+107,y+17,142,12,MUTED)
	if pages>1:
		for i in 2:
			var dx=x+w-109+i*69
			_key(dx,y+5,29,22,"sector_page",i*2-1,"Browse sectors",false,_sector_page>0 if not i else _sector_page<pages-1)
			icon("next" if i else "prev",dx+14,y+16,15,_ink)
		data("%d/%d"%[_sector_page+1,pages],x+w-78,y+16,38,12,WHITE,CENTER)
	else: data("CLICK TO LOCATE",x+w-182,y+17,168,12,MUTED,RIGHT)
	var step=(w-17.)/4.
	var pointed=-1
	for j in per_page:
		var i=_sector_page*per_page+j
		if i>=count: break
		var site=_s.sim.sectors[i]
		var detail=_map.sector_brief(i)
		var bx=x+11.+step*(j%4)
		var by=y+31.+43.*(j/4)
		var see=_key(bx,by,step-5.,39,"sector",i,"Locate "+site.name+"    ·    "+detail[0],_map._hover==i)
		if see: pointed=i
		var tone=detail[1]
		var p=point(bx+13.,by+19.)
		var shape=PackedVector2Array([p+Vector2.UP*5.*density,p+Vector2.RIGHT*5.*density,p+Vector2.DOWN*5.*density,p+Vector2.LEFT*5.*density,p+Vector2.UP*5.*density])
		if _map._sectors[i].live: draw_colored_polygon(shape,tone)
		else: draw_polyline(shape,tone,1.2*density,true)
		heading(site.name,bx+25,by+10,step-37.,15,_ink)
		heading(detail[0],bx+25,by+27,step-37.,13,tone)
	_map.focus_sector(pointed)


func _tabs(x,y,w):
	var step=(w+5.)/3.
	var project=_s.sim.orbit
	var working=project.team==0 and project.phase!="idle"
	var alert=working and project.phase in ["ready","blocked","interrupted"]
	for k in 3:
		var bx=x+k*step
		var cmd=["hq","palette","orbit"][k]
		var tag=["H","","L"][k]
		var active=[false,palette or _tool=="build",_s.orbit][k]
		var caption=["Base","Construct","Orbital"][k]
		var hint=["Return to the command house","Choose a structure or fieldwork","Spaceport and orbital projects"][k]
		if k==2 and working:
			caption=PHASE[project.phase] if not alert else ("Dispatch" if project.phase=="ready" else "Review")
			hint+="    /    "+PHASE[project.phase]
		_key(bx,y,step-5.,34,cmd,null,hint,active)
		var tone=AMBER if k==2 and alert else _ink
		icon(["home","build","orbit"][k],bx+21,y+17,20,tone)
		heading(caption.to_upper(),bx+39,y+16,step-76,16,tone)
		if tag!="": _keycap(tag,bx+step-33,y+17,19,tone)
		else: icon("close" if palette else "next",bx+step-25,y+17,13,tone)
	if working:
		var v=1. if alert else project.progress
		meter(x+step*2.+4.,y+31.,step-13.,v,AMBER if alert else MINT,3.)


func _commands():
	var x=_right.position.x+11.
	var y=_right.position.y+10.
	var w=_right.size.x-22.
	_shell(x-11.,y-10.,w+22.,DEPTH)
	_tabs(x,y,w)
	y+=41.
	# Dispatch the hover first. A highlighted blueprint updates the
	# adjacent equipment plate in the same draw as the pointer.
	if palette or (_s.tool=="build" and _s.blueprint>0):
		_construction(x,y,w)
	elif _s.orbit:
		_orbital(x,y,w)
	else:
		var e=_s.sim.entities.get(_lead)
		if not e: _base(x,y,w)
		elif not e.building: _orders(x,y,w,e)
		elif _catalogue.has(e.kind): _production(x,y,w,e)
		else: _base(x,y,w)
	Roster.draw(self)


func _action(x,y,w,h,cmd,arg,mark,caption,hotkey,hint,active=false,enabled=true,sub=""):
	_key(x,y,w,h,cmd,arg,hint,active,enabled)
	var extra=not sub.is_empty()
	var symbol=23 if h<60 else 28
	var gap=40 if h<60 else 46
	var cy=y+.5*h
	var cap=49 if hotkey.length()>2 else 19
	var room=w-gap-(cap+14 if not hotkey.is_empty() else 6)
	icon(mark,x+.49*gap,cy,symbol,_ink)
	heading(caption,x+gap,cy-(10 if extra else 1),room,18 if h<60 else 20,_ink)
	if extra: heading(sub,x+gap,cy+10,w-gap-7,14,GOLD if enabled else DIM)
	if not hotkey.is_empty(): _keycap(hotkey,x+w-cap-8.,cy-(9 if extra else 0),cap,_ink)


func _orders(x,y,w,e):
	var step=(w+5.)/3.
	var foot=e.kind<2
	var height=45. if foot else 70.
	_action(x,y,step-5.,height,"order","advance","advance","Advance","A","Advance to a destination",_tool=="advance")
	var can_fire=watch.guns>0
	_action(x+step,y,step-5.,height,"order","ground","ground","Point fire","F",
		"Fire at a location, including through smoke" if can_fire else "Select an armed formation",_tool=="ground",can_fire)
	_action(x+2.*step,y,step-5.,height,"order","stop","stop","Stop","X","Stop selected formations")
	y+=height+5.
	var charges=watch.smoke
	if charges.total:
		var able=charges.ready>0
		var status="Ready" if charges.total==1 else "%d of %d ready"%[charges.ready,charges.total]
		if not able: status=("Ready in %d s"%charges.wait) if charges.eligible else "Inside"
		var size_x=step if foot else (w+5.)*.5
		var hint="Deploy from all ready tanks and sections. Blocks sight for both sides."
		if not able: hint="Recharging" if charges.eligible else "Leave the building to use smoke"
		_action(x,y,size_x-5.,height,"smoke",false,"smoke","Smoke","Z",hint,charges.active>0,able,status)
		_action(x+size_x,y,size_x-5.,height,"smoke",true,"retreat","Fall back","Shift Z",
			"Deploy smoke and pull back all ready formations" if able else hint,false,able)
		if not able and charges.eligible:
			for k in 2: meter(x+k*size_x+4.,y+height-3.,size_x-13.,charges.progress,AMBER,3.)
	elif not foot:
		piece(Art.WELL,x,y,step*2.-5.,height)
		heading(Book.UNITS[e.design].name.to_upper(),x+13,y+21,step*2.-32.,19,MINT)
		label(PURPOSE[e.design],x+13,y+46,step*2.-32.,15,MUTED)
		_action(x+2.*step,y,step-5.,height,"locate",e.id,"focus","Locate","","Center the lead vehicle")
	if not foot: return
	_action(x+2.*step,y,step-5.,height,"garrison",null,"exit" if e.room else "home","Leave" if e.room else "Garrison","G",
		"Leave the current position" if e.room else "Send the lead section to a vacant building or trench",_tool=="garrison")
	y+=height+5.
	_refit(x,y,step-5.,"kit",e.kit,Book.rules.kit_price,"Kit","+%d%% vitality and +%d%% strength"%[Book.rules.kit_health_bonus,Book.rules.kit_strength_bonus])
	_refit(x+step,y,step-5.,"radio",e.radio,Book.rules.radio_price,"Radio","+%d%% sight and continuous link"%Book.rules.radio_view_bonus)
	if e.room:
		var room=_s.sim.quarters.rooms.get(e.room)
		if room:
			var price=Book.rules.fortification_price
			var status="Fortified" if room.progress>=1. else ("Working" if room.working else "Fortify")
			var fine="%d%%"%floori(room.progress*100) if room.working else ("Complete" if room.progress>=1. else "%d Cr"%price)
			var ok=room.progress==0. and not room.working and _credits>=price
			var hint="Insufficient credits" if _credits<price and room.progress==0. and not room.working else "Improve shelter and hold a wider perimeter"
			_action(x+step*2.,y,step-5.,height,"fortify",null,"fortify",status,"U",hint,room.progress>=1.,ok,fine)
			if room.working: meter(x+step*2.+4.,y+height-3.,step-13.,room.progress,MINT,3.)
	else:
		var price=Book.BUILDINGS[5].cost
		var ok=_credits>=price
		_action(x+step*2.,y,step-5.,height,"build",5,"fortify","Trench","T",
			"Place a trench in your territory" if ok else "Insufficient credits",false,ok,"%d Cr"%price)


func _refit(x,y,w,kind,installed,cost,caption,benefit):
	var reason="Fitted" if installed else ("Insufficient credits" if _credits<cost else "Lead section")
	_action(x,y,w,45,"upgrade",kind,"check" if installed else kind,caption,"",reason+"    /    "+benefit,installed,
		not installed and _credits>=cost,"Fitted" if installed else "%d Cr"%cost)


func _base(x,y,w):
	var step=(w+5.)/3.
	for k in range(1,4):
		var spec=Book.BUILDINGS[k]
		var site=watch.buildings[k]
		var bx=x+(k-1)*step
		var width=step-5.
		var can=site!=null or _credits>=spec.cost
		var hint="Place "+spec.name+"    /    "+STRUCTURE[k] if can else "Insufficient credits    /    "+spec.name
		var status="Build   ·   %d Cr"%spec.cost
		if site:
			hint="Select "+spec.name+"    /    "+STRUCTURE[k]
			if site.progress<1.: status="Building   ·   %d%%"%floori(site.progress*100.)
			else: status="Queue  %d/5"%site.queue.size() if not site.queue.is_empty() else "Train" if k==1 else "Produce"
		var hover=_key(bx,y,width,145,"roster" if site else "build",site.id if site else k,hint,false,can)
		picture(bx+4,y+4,width-8,84,k,0,true,can,hover and can)
		heading(spec.name,bx+6,y+102,width-12,19,_ink,CENTER)
		heading(status,bx+6,y+126,width-12,16,MINT if site else AMBER,CENTER)
		if site and (site.progress<1. or not site.queue.is_empty()):
			meter(bx+5,y+86,width-10,site.progress if site.progress<1. else site.produced,AMBER if site.progress<1. else MINT,3.)


func _production(x,y,w,e):
	var step=(w+5.)/3.
	var catalogue=_catalogue[e.kind]
	for i in catalogue.size():
		var k=catalogue[i]
		var u=Book.unit(k,e.faction)
		var bx=x+(i%3)*step
		var by=y+(i/3)*75.
		var reason=""
		if e.progress<1.: reason="Finish construction first"
		elif e.queue.size()>=5: reason="Production queue full"
		elif _credits<u.cost: reason="Insufficient credits"
		var hint="%s    ·    %s    ·    %d HP"%[u.name,PURPOSE[k],u.hp]
		if not reason.is_empty(): hint=reason+"    /    "+Book.title(k,e.faction)
		var can=reason.is_empty()
		var hover=_key(bx,by,step-5.,70,"train",k,hint,false,can)
		var pw=clampf((step-5.)*.5,72.,96.)
		picture(bx+4,by+24,pw,42,k,e.faction,false,can,can and hover)
		var left=bx+pw+7.
		var space=step-pw-20.
		heading(Book.title(k,e.faction),bx+7,by+11,step-19.,17,_ink)
		heading("%d Cr"%u.cost,left,by+34,space,16,AMBER if _credits<u.cost or can else _ink,RIGHT)
		heading("%d s"%u.time,left,by+54,space,14,MUTED,RIGHT)
	if catalogue.size()<6:
		_action(x+step*2.,y+75.,step-5.,70,"locate",e.id,"focus","Locate","","Right-click the map or field to set a rally point")


func _construction(x,y,w):
	var step=(w+5.)/4.
	for k in range(1,Book.BUILDINGS.size()):
		var spec=Book.BUILDINGS[k]
		var bx=x+((k-1)%4)*step
		var by=y+((k-1)/4)*75.
		var shortcut="B" if k==4 else ("T" if k==5 else "")
		var can=_credits>=spec.cost
		var hint=STRUCTURE[k] if can else "Insufficient credits    /    "+STRUCTURE[k]
		var chosen=_s.blueprint==k
		var hover=_key(bx,by,step-5.,70,"build",k,hint,chosen,can)
		var pw=clampf((step-5.)*.54,54.,76.)
		picture(bx+3,by+23,pw,43,k,0,true,can,chosen or (can and hover))
		var left=bx+pw+4.
		var space=step-pw-14.
		heading(spec.name,bx+7,by+11,step-(36 if shortcut!="" else 17),16,_ink)
		heading("%d"%spec.cost,left,by+34,space,16,AMBER,RIGHT)
		heading("%d s"%spec.time,left,by+54,space,14,MUTED,RIGHT)
		if shortcut!="": _keycap(shortcut,bx+step-28,by+12,18,_ink)


func _blueprint(x,y,width,tx,span):
	var active=_s.tool=="build" and _s.blueprint>0
	var k=_s.blueprint if active else 1
	var key=_keys.hovered
	if key and key.command=="build" and not active: k=key.value
	picture(x,y,width,112,k,0,true,true,true)
	var spec=Book.BUILDINGS[k]
	heading(spec.name.to_upper(),tx,y+11,span-119,23)
	heading("%d Cr  ·  %d s"%[spec.cost,spec.time],tx+span-118,y+12,118,16,AMBER,RIGHT)
	label(STRUCTURE[k],tx,y+40,span,15,MUTED)
	if active:
		var tip="Shift to repeat" if _credits>=spec.cost else "Insufficient credits"
		label(tip,tx,y+62,span,14,AMBER)
		var w=(span-6.)*.5
		_action(tx,y+78,w,34,"rotate",null,"reload","Rotate","R","Rotate by a quarter turn")
		_action(tx+w+6,y+78,w,34,"order","select","close","Cancel","Esc","Cancel placement")
	else:
		rule(tx,y+60,span,EDGE)
		heading("CHOOSE A BLUEPRINT",tx,y+78,span,17,MINT)
		label("Place it on clear ground in your territory.",tx,y+101,span,14,WHITE)


func _project(x,y,width,tx,span):
	var orbit=_s.sim.orbit
	var port=_s.sim.sectors[0]
	var phase=orbit.phase
	var kind=["Survey","Relay"][orbit.kind] if orbit.kind>=0 else "Spaceport"
	var status="Neutral" if port.team<0 else ("Friendly" if port.team==0 else "Rival")
	var tone=AMBER if not (port.team==0 and port.active) or phase in ["ready","blocked","interrupted"] else MINT
	piece(Art.WELL,x,y,width,112)
	Art.portrait(self,pixels(Rect2(x+2,y+2,width-4,108)),9+STAGES[phase],0,true,Color.WHITE,1.,false)
	heading("ORBITAL   /   "+kind.to_upper(),tx,y+12,span,22)
	heading(PHASE[phase],tx,y+40,span-65,18,tone)
	data("%d%%"%roundi(orbit.progress*100),tx+span-65,y+41,65,13,tone,RIGHT)
	meter(tx,y+57,span,orbit.progress,tone,6.)
	var report="Port   /   "+("Contested" if port.contested else status)
	if phase!="idle": report+="    ·    "+("Team" if orbit.team==0 else "Rival")+" project"
	label(report,tx,y+80,span,15,WHITE)
	var advice="Hold the central sector to start a project."
	if phase=="interrupted": advice="Regain uncontested port control to resume."
	elif port.team==0 and port.active:
		match phase:
			"active": advice="In service. Commission to change the benefit."
			"ready": advice="Dispatch freight to the launch pad."
			"blocked": advice="Repair the freight lane to continue."
			"idle": advice="Choose a team benefit."
			_: advice="Protect the freight lane and launch pad."
	label(advice,tx,y+102,span,fit(SANS,advice,span,14),MUTED)


func _orbital(x,y,w):
	var orbit=_s.sim.orbit
	var port=_s.sim.sectors[0]
	var control=port.team==0 and port.active
	var own=orbit.team==0
	var step=(w+5.)*.5
	var cause=""
	if not control: cause="Hold the uncontested spaceport first"
	elif orbit.phase not in ["idle","active"]: cause="A project has already been commissioned"
	for i in 2:
		var cmd="relay" if i else "survey"
		var benefit="Continuous team link" if i else "+%d%% team vision"%Book.rules.survey_view_bonus
		var price=Book.rules.relay_price if i else Book.rules.survey_price
		var active=own and orbit.phase=="active"
		var fitted=active and orbit.kind==i
		var reason=cause
		if fitted: reason="Already in service"
		elif reason=="" and _credits<price: reason="Insufficient credits"
		var hint=("Replace current benefit    /    " if active else "")+benefit
		_action(x+i*step,y,step-5.,45.,"orbital",cmd,"radio" if i else "eyes",cmd.capitalize()+"   ·   %d Cr"%price,"",
			hint if reason=="" else reason,fitted,reason=="",benefit)
	var dispatch=own and control and orbit.phase=="ready"
	var repair=own and control and orbit.phase=="blocked" and _credits>=Book.rules.repair_price
	_action(x,y+50.,step-5.,45.,"orbital","dispatch","dispatch","Dispatch","","Send freight to the port" if dispatch else "Requires a ready team project",dispatch,dispatch)
	_action(x+step,y+50.,step-5.,45.,"orbital","repair","repair","Repair lane   ·   %d Cr"%Book.rules.repair_price,"",
		"Repair the blocked freight lane" if repair else "Requires a blocked lane and %d credits"%Book.rules.repair_price,repair,repair)
	_action(x,y+100.,step-5.,45.,"center",Vector2.ZERO,"focus","Locate port","","Frame the spaceport")
	_action(x+step,y+100.,step-5.,45.,"center",orbit.works,"works","Locate works","","Frame the fabrication works")
