extends RefCounted
# [FICTIONAL] One local roster from public match information. Keep slot order
# stable across orders, camera moves, damage, training and interior entry.

const Book=preload("res://code/book.gd")
enum { ALL, FIELD, SITES }
var lists:Array=[[],[],[]]
var groups={}
var selected={}
var mode=ALL
var start=0
var slots=1
var last_id=0
var last_mode=ALL
var buildings=[]
var home
var hurt
var active=0
var in_queue=0
var engaged=0
var manning=0
var team_houses=0
var rivals=0
var linked=0
var strength=.0
var capacity=.0
var guns=0
var personnel=0
var smoke={}
var _sim


func clear():
	for units in lists: units.clear()
	buildings.clear()
	groups.clear()
	selected.clear()
	mode=ALL
	start=0
	last_id=0
	last_mode=ALL
	home=null
	hurt=null
	_sim=null


func attacked(e):
	return _sim.tick-e.get("alert_tick",-121)<=120


func inside(e):
	var room=_sim.quarters.rooms.get(e.id)
	if room and room.occupant:
		var unit=_sim.entities.get(room.occupant)
		if unit and unit.owner==0 and unit.hp>0.: return unit
	return null


func collect(state):
	var sim=state.sim
	if sim!=_sim: clear()
	_sim=sim
	home=null
	hurt=null
	engaged=0
	active=0
	manning=0
	in_queue=0
	team_houses=0
	rivals=0
	linked=0
	strength=.0
	capacity=.0
	guns=0
	personnel=0
	for units in lists: units.clear()
	buildings=[null,null,null,null]
	groups.clear()
	selected.clear()
	var numbers=state.get("groups",{})
	for key in range(1,10):
		if not numbers.has(key): continue
		for id in numbers[key]:
			if not groups.has(id): groups[id]=key
	for id in state.ids:
		var e=sim.entities.get(id)
		if not e or e.owner!=0 or e.hp<=0.: continue
		selected[id]=true
		strength+=e.hp
		capacity+=e.max_hp
		if e.linked: linked+=1
		if e.building: continue
		if e.spec.damage>0.: guns+=1
		if e.kind<2: personnel+=e.count
	# Eliminations are public. No position, strength or order of an
	# opposing house is read to supply the score or the activity strip.
	for p in sim.players:
		if not p.alive: continue
		if p.team==0: team_houses+=1
		else: rivals+=1
	for e in sim.entities.values():
		if e.owner!=0 or e.hp<=0.: continue
		lists[ALL].append(e)
		if attacked(e):
			engaged+=1
			if not hurt or e.alert_tick>hurt.alert_tick: hurt=e
		if e.building:
			lists[SITES].append(e)
			if e.kind==0: home=e
			if e.kind<4:
				var prior=buildings[e.kind]
				if not prior or e.progress>prior.progress or (e.progress==prior.progress and e.queue.size()<prior.queue.size()):
					buildings[e.kind]=e
			if e.progress<1.: active+=1
			in_queue+=e.queue.size()
		else:
			lists[FIELD].append(e)
			if e.room: manning+=1
	smoke=sim.smoke.choice(sim,state.ids)
	var lead=0 if state.ids.is_empty() else state.ids[0]
	if lead!=last_id:
		var first=sim.entities.get(lead)
		if first and mode!=ALL and first.building!=(mode==SITES):
			mode=ALL
	if mode!=ALL and lists[mode].is_empty(): mode=ALL
	if last_mode!=mode: start=0
	if lead!=last_id or last_mode!=mode:
		for i in lists[mode].size():
			if lists[mode][i].id==lead and (i<start or i>=start+slots):
				start=(i/slots)*slots
				break
	last_id=lead
	last_mode=mode
	page(0)


func window(count:int):
	if count==slots: return
	slots=maxi(1,count)
	start=(start/slots)*slots
	for i in lists[mode].size():
		if lists[mode][i].id==last_id: start=(i/slots)*slots
	page(0)


func filter(what:int):
	mode=ALL if mode==what else what
	start=0


func page(direction:int):
	var end=maxi(0,lists[mode].size()-1)/slots*slots
	start=clampi(start+direction*slots,0,end)


static func activity(e):
	if e.building:
		if e.progress<1.: return "Building"
		if not e.queue.is_empty(): return "Exit blocked" if e.produced>=1. else "Producing"
		return "Ready"
	if e.entering: return "Entering"
	if e.room:
		return "Fortified" if e.fortified else ("Dug in" if e.dug_in else "Garrisoned")
	match e.order:
		"stop": return "Holding"
		"ground": return "Point fire"
		"move": return "Moving"
		"engage": return "Engaging"
		"advance": return "Advancing"
	return e.order.capitalize()


static func name_of(e):
	return e.spec.name if e.building else Book.title(e.design,e.faction)
