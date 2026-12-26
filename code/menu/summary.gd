extends "res://code/desk/ink.gd"
# [FICTIONAL] Only the local commander's receipts and surviving formations.
# Hover compares two simultaneous samples. A pause never advances the clock.

const Book=preload("res://code/book.gd")
const BOX=Vector2(482,482)
const PLOT=Rect2(18,132,446,196)
const CENTER=HORIZONTAL_ALIGNMENT_CENTER
const RIGHT=HORIZONTAL_ALIGNMENT_RIGHT
const GROUPS=["INFANTRY","VEHICLES","AIRCRAFT","SITES"]
var counts=[]
var series=PackedVector3Array()
var peaks=[]
var cursor=-1
var received=.0
var wallet=.0
var faction=-1


func _ready():
	mouse_filter=MOUSE_FILTER_STOP
	mouse_exited.connect(_leave)


func reflow(screen:Vector2,scale_by:float):
	density=scale_by
	size=(BOX*density).round()
	position=Vector2(screen.x-18*density-size.x,(screen.y-size.y)*.5).round()
	queue_redraw()


func collect(sim):
	var account=sim.players[0]
	faction=account.faction
	wallet=account.credits
	var paid=sim.earnings
	received=paid.total
	peaks=[.0,maxf(account.hectares,paid.high_area),maxf(account.income,paid.high_income)]
	series=paid.timeline.duplicate()
	var last=Vector3(paid.seconds(),account.hectares,account.income)
	if series[-1].x==last.x: series[-1]=last
	else: series.append(last)
	counts.clear()
	for seed in [0,2,8,0]: counts.append({role=seed,qty=0,full=.0,hp=.0,best=.0})
	var by_role={}
	for e in sim.entities.values():
		if e.owner!=0 or e.hp<=.0: continue
		var i=3 if e.building else (2 if e.air else (0 if e.kind<2 else 1))
		var row=counts[i]
		var role=e.kind if e.building else e.design
		var key=role+32*i
		by_role[key]=by_role.get(key,0)+1
		if by_role[key]>row.best:
			row.role=role
			row.best=by_role[key]
		row.hp+=e.hp
		row.full+=e.max_hp
		row.qty+=1
	queue_redraw()


func _leave():
	cursor=-1
	queue_redraw()


func _gui_input(event):
	if not event is InputEventMouseMotion or series.is_empty(): return
	var p=event.position/density
	var index=-1
	if PLOT.has_point(p):
		var seconds=series[-1].x*(p.x-PLOT.position.x)/PLOT.size.x
		var best=INF
		for i in series.size():
			var distance=absf(series[i].x-seconds)
			if distance<=best:
				index=i
				best=distance
	mouse_default_cursor_shape=CURSOR_CROSS if index>=0 else CURSOR_ARROW
	if index!=cursor:
		cursor=index
		queue_redraw()


func _figure(value:float):
	if value>=1000000000: return "%.2fB"%(value/1e9)
	if value>=1000000: return "%.2fM"%(value/1e6)
	return str(floori(value))


func _time(at:float):
	return "%02d:%02d"%[floori(at/60.),floori(at)%60]


func _graph(col:int,y:float,tone:Color,measure:String,units:String):
	var peak=peaks[col]
	var now=series[-1].x
	var k=cursor if cursor>=0 else series.size()-1
	var tag=measure+"    "+Book.points(series[k][col])+" "+units
	data(tag,18,y-17,244,14,tone)
	data("PEAK    "+Book.points(peak)+" "+units,267,y-17,196,13,MUTED,RIGHT)
	piece(Art.WELL,17,y,448,67)
	for i in range(1,6): stem(21+i*73.333,y+5,57,Color(EDGE,.38))
	for i in range(1,3): rule(20,y+5+i*19,442,Color(EDGE,.27))
	var probe=Vector2.ZERO
	var path=PackedVector2Array()
	var left=21.
	var last=y+62.
	for i in series.size():
		var px=21.+440.*series[i].x/maxf(.001,now)
		var py=y+62.-56.*series[i][col]/maxf(.00001,peak)
		if px>left:
			fill(left,last,px-left,y+62.-last,Color(tone,.16))
			path.append(point(px,last))
		var dot=point(px,py)
		if path.is_empty() or path[-1]!=dot: path.append(dot)
		if i==k: probe=dot
		left=px
		last=py
	if path.size()>=2: draw_polyline(path,tone,1.72*density,true)
	if cursor>=0: stem(probe.x/density,y+3,61,WHITE)
	draw_circle(probe,3.4*density,WHITE,true,-1,true)


func _draw():
	if faction<0: return
	plate(0,0,BOX.x,BOX.y)
	piece(Art.HEADER,0,0,BOX.x,72)
	Art.badge(self,pixels(Rect2(13,7,57,57)),faction)
	title("FIELD REPORT",77,24,161,26)
	data(Book.FACTIONS[faction].to_upper(),78,50,146,14,AMBER)
	for i in 2:
		var x=228+i*119
		data(["RECEIVED","BALANCE"][i],x,21,109,12,MUTED,RIGHT)
		heading(_figure([received,wallet][i])+" Cr",x,46,109,23,[MINT,AMBER][i],RIGHT)
	var now=series[-1].x
	var time="MATCH    "+_time(now) if cursor<0 else "AT    "+_time(series[cursor].x)
	data(time,18,93,193,13,WHITE)
	data("HOVER TO INSPECT",225,93,238,12,MUTED,RIGHT)
	_graph(1,135,MINT,"TEAM LAND","ha")
	_graph(2,239,AMBER,"YOUR INCOME","Cr/s")
	data("START",18,321,108,12,MUTED)
	data(_time(now),340,321,123,12,MUTED,RIGHT)
	rule(18,338,446,EDGE)
	data("YOUR FORMATIONS AND SITES",18,355,285,13,WHITE)
	data("STRENGTH",313,355,151,12,MUTED,RIGHT)
	for i in counts.size():
		var x=18+i*112.5
		var row=counts[i]
		if row.qty:
			picture(x,371,108,62,row.role,faction,i==3)
			var ratio=row.hp/maxf(1.,row.full)
			meter(x,432,108,ratio,health(ratio),4)
		else: piece(Art.DULL,x,371,108,65)
		fill(x+2,373,34,23,GRAPHITE)
		data(str(row.qty),x+2,384,34,13,WHITE,CENTER)
		data(GROUPS[i],x,451,108,12,MUTED,CENTER)
