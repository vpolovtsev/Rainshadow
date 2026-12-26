extends RefCounted
# [FICTIONAL] Shared selection readout. The portraits remain bound to IDs,
# including inside a building. A camera change never reorders the roster.

const Book=preload("res://code/book.gd")
const Art=preload("res://code/desk/illustration.gd")
const Manifest=preload("res://code/desk/manifest.gd")
const CENTER=HORIZONTAL_ALIGNMENT_CENTER
const RIGHT=HORIZONTAL_ALIGNMENT_RIGHT


static func _filters(d,x,y):
	var watch=d.watch
	for i in [0,1]:
		var k=i+1
		var count=watch.lists[k].size()
		var picked=watch.mode==k
		var caption="Forces" if not i else "Sites"
		var hint="Return to the full roster" if picked else ("Show formations" if not i else "Show structures and fieldworks")
		d._key(x,y+i*31,92,28,"filter",k,hint,picked,count>0)
		d.icon("group" if not i else "works",x+13,y+14+i*31,15,d._ink)
		d.title(caption,x+25,y+13+i*31,39,14,d._ink)
		d.heading(str(count),x+61,y+13+i*31,24,15,d.MINT if not picked else d.AMBER,RIGHT)


static func _badge(d,x,y,w,text,tone):
	d.fill(x,y,w,16,d.FOG)
	d.heading(text,x,y+7,w,14,tone,CENTER)


static func _portrait(d,x,y,w,e):
	var watch=d.watch
	var pick=watch.selected.has(e.id)
	var current=watch.activity(e)
	var inside=watch.inside(e) if e.building else null
	if inside: current="Holds "+Manifest.name_of(inside)
	var hp="%d / %d HP"%[ceili(e.hp),ceili(e.max_hp)]
	var hint="%s    ·    %s    ·    %s    /    Double-click to locate"%[Manifest.name_of(e),current,hp]
	var hover=d._keys.offer(d.pixels(Rect2(x,y,w,59)),"roster",e.id,true,hint)
	var hurt=watch.attacked(e)
	var rim=d.AMBER if pick else (d.MINT if hover else d.EDGE)
	if hurt: rim=d.ALERT.lerp(d.WHITE,.35+.35*sin(d._s.sim.time*8.))
	d.piece(Art.SELECTED if pick else Art.PORTRAIT,x,y,w,54)
	var tint=Color(1.19,1.19,1.19) if hover else Color.WHITE
	Art.portrait(d,d.pixels(Rect2(x+1,y+1,w-2,51)),e.design,e.faction,e.building,tint)
	if hurt or pick or hover:
		d.fill(x+3,y,w-6,2,rim)
		for dx in [0,w-2]:
			d.fill(x+dx,y+4,2,47,rim)
	if watch.groups.has(e.id): _badge(d,x+2,y+2,15,str(watch.groups[e.id]),d.AMBER)
	if hurt: _badge(d,x+w-17,y+2,15,"!",d.ALERT)
	elif inside or e.room or (not e.building and not e.linked):
		d.fill(x+w-19,y+2,17,17,d.FOG)
		d.icon("shield" if inside or e.room else "radio",x+w-10.5,y+10,14,d.MINT if inside or e.room else d.ALERT)
	if e.building:
		if e.progress<1. or not e.queue.is_empty():
			var progress=e.progress if e.progress<1. else e.produced
			var caption="%d%%"%floori(e.progress*100.) if e.progress<1. else "×%d"%e.queue.size()
			_badge(d,x+w-32,y+33,30,caption,d.AMBER)
			d.meter(x+1,y+50,w-2,progress,d.AMBER,3)
	elif e.kind<2:
		_badge(d,x+w-19,y+35,17,str(e.count),d.WHITE)
	if not e.building and d._s.sim.tick<e.get("screen_until",0):
		d.fill(x+2,y+34,17,17,d.FOG)
		d.icon("smoke",x+10,y+42,15,d.WHITE)
	var fraction=e.hp/e.max_hp
	d.meter(x+1,y+54,w-2,fraction,d.health(fraction),5)


static func row(d):
	var x=d._left.position.x+11.
	var y=d._left.position.y+10.
	var span=d._left.size.x-22.
	var watch=d.watch
	var entries=watch.lists[watch.mode]
	_filters(d,x,y)
	var w=span-100.
	x+=100.
	var paging=entries.size()>floori((w+4.)/66.)
	d._keys.scroll_area=d.pixels(Rect2(x,y,w,59))
	if paging:
		w-=54.
		watch.window(floori((w+4.)/66.))
		for k in 2:
			var dx=x+k*(w+31.)
			var sign=-1 if not k else 1
			var enabled=watch.start>0 if not k else watch.start+watch.slots<entries.size()
			var more="Previous" if not k else "Next"
			var hint="%s page    /    %d–%d of %d    ·    Scroll over the roster"%[more,watch.start+1,mini(watch.start+watch.slots,entries.size()),entries.size()]
			d._key(dx,y,23,59,"page",sign,hint,false,enabled)
			d.icon("prev" if not k else "next",dx+11.5,y+29,17,d._ink)
		x+=27.
	else:
		watch.window(floori((w+4.)/66.))
	var step=minf(99.,(w+4.)/maxi(1,mini(watch.slots,entries.size())))
	var used=mini(watch.slots,entries.size()-watch.start)
	for j in used:
		_portrait(d,x+j*step,y,step-4.,entries[watch.start+j])
	var extra=w-used*step
	if not paging and extra>91.:
		var ax=x+used*step+2.
		d.piece(Art.WELL,ax,y,extra-2.,59)
		var attention=watch.hurt
		if attention:
			var hover=d._keys.offer(d.pixels(Rect2(ax,y,extra-2.,59)),"contact",attention.id,true,"Select and locate "+Manifest.name_of(attention))
			d.heading("UNDER FIRE",ax+4,y+18,extra-10.,16,d.WHITE if hover else d.ALERT,CENTER)
			d.heading(Manifest.name_of(attention),ax+4,y+39,extra-10.,16,d.WHITE,CENTER)
		elif watch.in_queue>0 or watch.active>0:
			d.heading("IN PROGRESS",ax+4,y+17,extra-10.,14,d.AMBER,CENTER)
			d.heading("%d queued · %d sites"%[watch.in_queue,watch.active],ax+4,y+39,extra-10.,16,d.WHITE,CENTER)
		elif watch.mode==Manifest.ALL:
			d.title("CTRL + 1–9",ax+4,y+17,extra-10.,14,d.GOLD,CENTER)
			d.heading("Save a group",ax+4,y+39,extra-10.,15,d.MUTED,CENTER)
		else:
			d.heading("FILTERED",ax+4,y+17,extra-10.,14,d.AMBER,CENTER)
			d.heading("Show all",ax+4,y+39,extra-10.,15,d.WHITE,CENTER)
			d._keys.offer(d.pixels(Rect2(ax,y,extra-2.,59)),"filter",watch.mode,true,"Return to the full roster")


static func _hero(d,x,y,width,e):
	d.picture(x,y,width,112,e.design,e.faction,e.building,true,true)
	var id=e.id
	var guest=d.watch.inside(e) if e.building else null
	var hover=d._keys.offer(d.pixels(Rect2(x,y,width,81 if guest else 112)),"locate",id,true,"Locate "+Manifest.name_of(e)+" on the field")
	d.fill(x+4,y+4,20,20,d.FOG)
	d.icon("focus",x+14,y+14,16,d.MINT if hover else d.WHITE)
	_badge(d,x+width-47,y+4,43,"#%03d"%id,d.AMBER)
	if guest:
		d._key(x+4,y+81,width-8,28,"inspect_unit",guest.id,"Select "+Manifest.name_of(guest))
		d.icon("section",x+20,y+95,17,d._ink)
		d.heading("Select garrison",x+35,y+94,width-46,16,d._ink)
	elif d.watch.attacked(e):
		d.fill(x+3,y+90,width-6,19,d.FOG)
		d.title("UNDER FIRE",x+3,y+99,width-6,15,d.ALERT,CENTER)


static func _identity(d,x,y,w,name_text,hp,total):
	var value="%d / %d HP"%[ceili(hp),ceili(total)]
	var reserve=clampf(value.length()*7.3+6.,100.,161.)
	d.heading(name_text.to_upper(),x,y+12,w-reserve,25)
	d.heading(value,x+w-reserve+4,y+13,reserve-4,17,d.WHITE,RIGHT)
	d.meter(x,y+32,w,hp/maxf(1.,total),d.health(hp/maxf(1.,total)),8)


static func _line(d,text,x,y,w,tone):
	d.label(text,x,y,w,d.fit(d.SANS,text,w,15),tone)


static func _rates(d,e,x,y,w):
	var info=Book.ratings(e.spec)
	var tone=d.MUTED
	if e.has("last_hit") and d._s.sim.tick-e.last_hit.tick<100:
		info="%s   /   %s   /   −%.1f HP"%[e.last_hit.zone.to_upper(),e.last_hit.outcome.to_upper(),e.last_hit.amount]
		tone=d.AMBER
	d.data(info,x,y,w,d.fit(d.MONO,info,w,12),tone)


static func _unit(d,e,x,y,w):
	var watch=d.watch
	var grouped=watch.selected.size()>1
	var count=watch.selected.size()
	var name_text="%d formations"%count if grouped else Manifest.name_of(e)
	_identity(d,x,y,w,name_text,watch.strength,watch.capacity)
	var linked=watch.linked==count
	var status=("%d/%d linked"%[watch.linked,count]) if grouped else ("Linked" if linked else "No link")
	var hue=d.MINT if linked else d.AMBER
	d.icon("radio",x+9,y+56,19,hue)
	d.heading(status,x+24,y+55,100,17,hue)
	var state=Manifest.activity(e)
	if d._s.sim.tick<e.get("screen_until",0): state="Smoke  ·  "+state
	d.heading(state,x+116,y+55,w-116,17,d.WHITE,RIGHT)
	if grouped:
		_line(d,"Lead   /   "+Manifest.name_of(e),x,y+79,w,d.WHITE)
		_line(d,"%d personnel   ·   %d armed   ·   %d smoke ready"%[watch.personnel,watch.guns,watch.smoke.ready],x,y+102,w,d.MUTED)
		return
	if e.kind<2:
		var kit="Kit fitted" if e.kit else "Standard kit"
		var radio="Upgraded radio" if e.radio else "Field radio"
		_line(d,"%d / %d members   ·   %s   ·   %s"%[e.count,e.spec.count,kit,radio],x,y+79,w,d.WHITE)
		if e.room:
			var type="Trench" if e.dug_in else "Shelter"
			_line(d,"%s   /   %d%% damage reduction"%[type,roundi(100.*(1.-e.cover))],x,y+102,w,d.MINT)
		else:
			var field=d._s.sim.ground.field
			var item=field.nearest(e.pos)
			if item:
				var factor=Book.rules[field.FIELDS[item.kind]]
				_line(d,"%s   /   %d%% from covered side"%[field.LABELS[item.region][item.kind],roundi(100.*(1.-factor))],x,y+102,w,d.MINT)
			else: _rates(d,e,x,y+102,w)
	else:
		var designation=e.spec.name if e.spec.name!=name_text else d.PURPOSE[e.design]
		var detail="%s   ·   Sight %s   ·   Reach %s"%[designation,Book.points(e.spec.sight),Book.points(e.spec.reach)]
		_line(d,detail,x,y+79,w,d.WHITE)
		_rates(d,e,x,y+102,w)


static func _queue(d,e,x,y,w):
	var n=e.queue.size()
	var text="Queue  %d/5"%n
	var remaining=""
	if n:
		text+="    ·    "+Book.title(e.queue[0],e.faction)
		var eta=ceili((1.-e.produced)*Book.unit(e.queue[0],e.faction).time)
		remaining="Blocked" if e.produced>=1. else "%d s"%eta
	else:
		text+="    ·    Right-click to set a rally point"
	d.heading(text,x,y+55,w-(67. if n else 0.),17)
	if n: d.heading(remaining,x+w-65,y+55,65,17,d.AMBER if e.produced>=1. else d.MINT,RIGHT)
	var dx=(w+4.)/5.
	for i in 5:
		var left=x+i*dx
		if i<n:
			d.picture(left,y+70,dx-4.,37,e.queue[i],e.faction,false,true,i==0)
			if i==0: d.meter(left,y+107,dx-4.,e.produced,d.AMBER if e.produced>=1. else d.MINT,5)
		else:
			d.piece(Art.WELL,left,y+70,dx-4.,37)
			d.data("%02d"%(i+1),left,y+88,dx-4.,12,d.DIM,CENTER)


static func _building(d,e,x,y,w):
	_identity(d,x,y,w,Manifest.name_of(e),e.hp,e.max_hp)
	var guest=d.watch.inside(e)
	if e.progress<1.:
		var eta=ceili((1.-e.progress)*e.spec.time)
		d.heading("CONSTRUCTION    ·    %d%%"%floori(e.progress*100.),x,y+59,w-80,17,d.AMBER)
		d.heading("%d s"%eta,x+w-80,y+59,80,16,d.WHITE,RIGHT)
		d.meter(x,y+75,w,e.progress,d.AMBER,6)
		_line(d,d.STRUCTURE[e.kind],x,y+100,w,d.MUTED)
	elif e.kind in [1,2,3]:
		_queue(d,e,x,y,w)
	else:
		_line(d,d.STRUCTURE[e.kind],x,y+60,w,d.WHITE)
		var room=d._s.sim.quarters.rooms.get(e.id)
		if room:
			var strength="Fortified" if room.progress>=1. else ("Fortifying  %d%%"%floori(room.progress*100.) if room.working else "Garrison")
			var note=strength+"    /    "+Manifest.name_of(guest) if guest else "One section   ·   Available"
			d.icon("shield",x+10,y+91,21,d.MINT)
			_line(d,note,x+29,y+91,w-29,d.MINT)
		else:
			d.heading("DEPLOYED",x,y+91,w,17,d.MINT)


static func _objective(d,x,y,w):
	var sides=d._s.cfg.players/2
	var mode="%d FFA"%d._s.cfg.players if d._s.cfg.ffa else "%d v %d"%[sides,sides]
	d.heading("FIELD OBJECTIVE",x,y+11,w-70,21,d.AMBER)
	d.data(mode,x+w-68,y+12,68,13,d.MUTED,RIGHT)
	d.heading("Eliminate rival command houses",x,y+38,w,22)
	_line(d,"Expand the front. %s Cr/s per connected hectare."%Book.points(Book.rate),x,y+65,w,d.MUTED)
	var home=d.watch.home
	if home:
		d.heading("HOME",x,y+95,45,14,d.MINT)
		d.meter(x+50,y+93,w-117,home.hp/home.max_hp,d.health(home.hp/home.max_hp),7)
		d.data("%d%%"%ceili(100.*home.hp/home.max_hp),x+w-65,y+96,65,13,d.WHITE,RIGHT)


static func draw(d):
	var frame=d._left
	d._shell(frame.position.x,frame.position.y,frame.size.x,frame.size.y)
	row(d)
	var x=frame.position.x+11.
	var y=frame.position.y+84.
	var w=frame.size.x-22.
	d.rule(x,y-8,w,d.EDGE)
	var width=clampf(w*.323,160.,190.)
	var tx=x+width+13.
	var span=w-width-16.
	if d._s.orbit:
		d._project(x,y,width,tx,span)
		return
	if d.palette or (d._s.tool=="build" and d._s.blueprint>0):
		d._blueprint(x,y,width,tx,span)
		return
	var e=d._s.sim.entities.get(d._lead)
	if not e:
		if d.watch.home: _hero(d,x,y,width,d.watch.home)
		_objective(d,tx,y,span)
		return
	_hero(d,x,y,width,e)
	if e.building: _building(d,e,tx,y,span)
	else: _unit(d,e,tx,y,span)
