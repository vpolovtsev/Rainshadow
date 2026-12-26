extends "res://code/desk/ink.gd"
# [FICTIONAL] Field instruments. All dimensions are logical units. The press
# regions, map and text are snapped once in the same output-pixel grid.
signal action(key:String, value:Variant)

const Book = preload("res://code/book.gd")
const Chart = preload("res://code/desk/chart.gd")
const Keypad = preload("res://code/desk/keypad.gd")
const Manifest=preload("res://code/desk/manifest.gd")
const MARGIN=12.
const MAP_SIDE=206.
const BOTTOM=10.
const DEPTH=208.
const RIGHT=HORIZONTAL_ALIGNMENT_RIGHT
const CENTER=HORIZONTAL_ALIGNMENT_CENTER
const CARDINAL=["N","NE","E","SE","S","SW","W","NW"]
const GOLD=Color("dfb476")
const FOG=Color("0a171be9")
const DIM=Color("92a7a6")

var expanded=false
var palette=false
var _keys=Keypad.new()
var _map=Chart.new()
var ledger=preload("res://code/desk/income.gd").new()
var watch=Manifest.new()
var _s:Dictionary
var _lead:int
var _tool:String
var _w:float
var _h:float
var _credits:int
var _ink:Color
var _catalogue={}
var _left=Rect2()
var _right=Rect2()
var _side:float
var _lid:float


func _layout():
	if size.x<=0. or size.y<=0.: return
	density=minf(clampf(minf(size.x/1440.,size.y/810.),1.,2.5),minf(size.x/1280.,size.y/720.))
	_w=size.x/density
	_h=size.y/density
	ledger.density=density
	ledger.position=point(MARGIN,83.)
	ledger.size=(ledger.DIM*density).round()
	var foot=_h-BOTTOM
	_side=minf(868.,minf(_h-160.,_w-628.)) if expanded else MAP_SIDE
	_lid=foot-_side-(68. if expanded else 42.)
	_map.density=density
	_map._expanded=expanded
	_map.position=point(MARGIN+9.,_lid+33.)
	_map.size=point(_side,_side)
	if expanded:
		var gutter=MARGIN+_side+34.
		var span=minf(674.,_w-gutter-MARGIN)
		var x=gutter+(_w-MARGIN-gutter-span)*.5
		_left=Rect2(x,foot-2.*DEPTH-8.,span,DEPTH)
		_right=Rect2(x,foot-DEPTH,span,DEPTH)
	else:
		var split=clampf(478.+.131*(_w-1280.),478.,552.)
		var span=minf(_w-MARGIN*2.-_side-18.-split-14.,848.)
		_right=Rect2(_w-MARGIN-split,foot-DEPTH,split,DEPTH)
		_left=Rect2(_right.position.x-span-7.,foot-DEPTH,span,DEPTH)
	_keys.reset()
	queue_redraw()


func _shell(x:float,y:float,w:float,h:float,style=Art.SHELL):
	_keys.shield(pixels(Rect2(x,y,w,h)))
	plate(x,y,w,h,style)


func _key(x:float,y:float,w:float,h:float,command:String,arg,help:String,active=false,enabled=true):
	var hover=_keys.offer(pixels(Rect2(x,y,w,h)),command,arg,enabled,help)
	var style=Art.KEY if enabled else Art.DULL
	_ink=WHITE if enabled else DIM
	if active:
		style=Art.ACTIVE
		_ink=AMBER
	if hover and enabled:
		style=Art.DOWN if _keys.pushing(command,arg) else Art.OVER
		_ink=MINT
	piece(style,x,y,w,h)
	if active or (enabled and hover):
		fill(x+4,y+h-2,w-8,1.46,MINT if hover else AMBER)
	return hover


func _keycap(text:String,x:float,cy:float,w=18.,glow=WHITE):
	fill(x,cy-8,w,16,Color("081416d6"))
	rule(x+1,cy+8,w-2,Color(EDGE,.84))
	data(text,x,cy,w,11,glow,CENTER)


func _resources():
	var x=MARGIN
	var y=10.
	var player=_s.sim.players[0]
	_shell(x,y,434,60,Art.HEADER)
	Art.badge(self,pixels(Rect2(x+8,y+4,52,52)),_s.cfg.faction)
	title(Book.FACTIONS[_s.cfg.faction].to_upper(),x+62,y+20,70,21)
	data(Book.REGIONS[_s.cfg.region].to_upper(),x+62,y+41,65,11,GOLD)
	stem(x+131,y+9,42,EDGE)
	var hover=_keys.offer(pixels(Rect2(x+134,y+3,295,54)),"income",null,true,"Inspect connected territory and income    /    I")
	if hover or ledger.visible:
		fill(x+135,y+4,293,52,Color("75cdab18"))
		rule(x+138,y+55,285,MINT)
	var wallet=str(_credits)
	if _credits>=1000000000: wallet="%.2fB"%(_credits/1e9)
	elif _credits>=1000000: wallet="%.2fM"%(_credits/1e6)
	var rate=player.income
	var earned="+%.1f/s"%rate if rate<999.95 else "+%d/s"%roundi(rate)
	_resource(x+142,y,92,"wallet","CREDITS",wallet,AMBER)
	_resource(x+238,y,100,"trend","INCOME",earned,MINT)
	_resource(x+340,y,74,"land","LAND","%.2f ha"%player.hectares,WHITE)
	var tip=-2.3 if ledger.visible else 2.3
	draw_polyline(PackedVector2Array([point(x+411,y+17-tip),point(x+416,y+17+tip),point(x+421,y+17-tip)]),MINT if hover or ledger.visible else MUTED,1.44*density,true)


func _resource(x,y,w,mark,caption,value,tone):
	icon(mark,x+9,y+17,17,tone)
	data(caption,x+22,y+17,w-22,11,MUTED)
	heading(value,x+2,y+39,w-1,23,tone)


func _clocks():
	var x=_w-MARGIN-422
	var y=10.
	_shell(x,y,422,60,Art.HEADER)
	var time=preload("res://code/sky_clock.gd").stamp(_s.hour)
	var weather=Book.weather(_s.cfg)
	var dark=_s.hour<6. or _s.hour>18.5
	var mark=["sun","moon" if dark else "sun","rain","snow"][weather]
	icon(mark,x+25,y+29,23,Chart.ALLY if weather>1 or dark else AMBER)
	data(Book.WEATHER[weather].to_upper(),x+44,y+17,56,11)
	title(time,x+43,y+39,57,21)
	stem(x+101,y+10,40,EDGE)
	var t=floori(_s.sim.time)
	var clock="%02d:%02d"%[t/60,t%60] if t<3600 else "%d:%02d:%02d"%[t/3600,(t/60)%60,t%60]
	data("ELAPSED",x+113,y+17,73,11)
	heading(clock,x+112,y+39,75,21)
	var rate=_s.speed
	_key(x+191,y+11,30,38,"speed",rate-1,"Slower game speed",false,rate>0)
	icon("minus",x+206,y+30,15,_ink)
	title(str(Book.SPEEDS[rate]).trim_suffix(".0")+"×",x+222,y+29,46,19,WHITE,CENTER)
	_key(x+269,y+11,30,38,"speed",rate+1,"Faster game speed",false,rate<Book.SPEEDS.size()-1)
	icon("plus",x+284,y+30,15,_ink)
	stem(x+309,y+10,40,EDGE)
	_key(x+319,y+11,41,38,"manual",null,"Field manual    /    F1")
	icon("guide",x+339.5,y+30,22,_ink)
	_key(x+364,y+11,46,38,"pause",null,"Pause and settings    /    P")
	fill(x+381,y+22,4,16,_ink)
	fill(x+390,y+22,4,16,_ink)
	if _s.gfx.fps:
		piece(Art.WELL,_w-MARGIN-84,74,84,25)
		data("%d FPS"%roundi(_s.fps),_w-MARGIN-84,86,84,13,MINT,CENTER)


func _heading():
	var cx=_w*.5
	var y=10.
	_shell(cx-179,y,358,53,Art.HEADER)
	var bearing=fposmod(-rad_to_deg(_s.yaw),360.)
	var step=floori(bearing/5)
	for i in range(step-9,step+11):
		var x=cx+(i*5-bearing)*3.38
		if absf(x-cx)>109 or absf(x-cx)<39: continue
		var degree=posmod(i*5,360)
		stem(x,y+9,10 if i%3==0 else 5,MUTED)
		if i%3==0 and absf(x-cx)>=48 and absf(x-cx)<=98:
			var cardinal=degree%45==0
			data(CARDINAL[degree/45] if cardinal else "%03d"%degree,x-14,y+32,28,12,WHITE if cardinal else MUTED,CENTER)
	piece(Art.WELL,cx-37,y+7,74,36)
	var quadrant=CARDINAL[roundi(bearing/45.)%8]
	heading("%s  %03d°"%[quadrant,roundi(bearing)%360],cx-36,y+24,72,17,WHITE,CENTER)
	draw_colored_polygon(PackedVector2Array([point(cx-5,y+43),point(cx+5,y+43),point(cx,y+49)]),AMBER)
	for v in [0,1]:
		var x=cx+(-168 if not v else 122)
		var hue=MINT if not v else ALERT
		icon("fortify",x+10,y+25,21,hue)
		title(str(watch.team_houses if not v else watch.rivals),x+22,y+24,25,23,hue,CENTER)
		stem(cx+(116 if v else -116),y+9,34,EDGE)
	_keys.offer(pixels(Rect2(cx-174,y+5,348,40)),"bearing",null,true,
		"Command houses in play    /    Friendly     ·     Heading     ·     Rival    /    Click for north")


func _frame():
	var x=MARGIN
	var y=_lid
	var w=_side+18.
	var h=_h-BOTTOM-y
	plate(x,y,w,h,Art.CHART)
	# Allow the chart itself to own both buttons and the whole drag. No
	# strip of dead space in the bevel should issue a world order.
	for box in [Rect2(x,y,w,33.),Rect2(x,y+33.,9.,_side),Rect2(x+w-9.,y+33.,9.,_side),Rect2(x,y+33.+_side,w,h-33.-_side)]:
		_keys.shield(pixels(box))
	var over=_keys.offer(pixels(Rect2(x+7,y+6,w-14 if expanded else 138.,24)),"map",null,true,
		"Return to the field    /    Tab" if expanded else "Open the tactical map    /    Tab")
	if over: fill(x+8,y+6,w-16 if expanded else 137.,23,Color(MINT,.103))
	draw_colored_polygon(PackedVector2Array([point(x+21,y+9),point(x+14,y+25),point(x+21,y+21),point(x+28,y+25)]),AMBER)
	title("N",x+30,y+17,20,15,GOLD)
	var caption="TACTICAL MAP" if expanded else "SECTORS"
	title(caption,x+46,y+17,112 if expanded else 58,15,MINT if over else WHITE)
	var value="%d/%d"%[_map.secured,_s.sim.sectors.size()]
	data(value,x+(158 if expanded else 105),y+18,40,12,MINT)
	if not expanded:
		_key(x+146,y+6,34,23,"labels",null,"Show or hide unit labels    /    V",_s.get("labels",false))
		icon("eyes",x+157,y+17,15,_ink)
		title("V",x+166,y+16,11,14,_ink)
		_key(x+183,y+6,33,23,"expand",null,"Open the tactical map    /    Tab")
		title("TAB",x+183,y+16,33,14,_ink,CENTER)
	else: _keycap("TAB",x+w-47,y+17,36,AMBER)
	for i in range(1,8):
		var p=_side*i/8.
		rule(x+3,y+33+p,4,GOLD)
		rule(x+w-7,y+33+p,4,GOLD)
		stem(x+9+p,y+34+_side,4,GOLD)
	if expanded:
		var cy=y+_side+51.
		var span=_side*50./_s.sim.half
		var end=x+w-67.
		rule(end-span,cy+4,span,MUTED)
		stem(end-span,cy-3,8,MUTED)
		stem(end,cy-3,8,MUTED)
		data("100 m",end+10,cy,45,12)
		var detail=_map.report if _map.report!="" else "Drag to pan    ·    Right-click to move or rally"
		label(detail,x+13,cy,w-98.-span,14,WHITE)
		data("NORTH UP",x+w-141,y+18,77,12,MUTED,RIGHT)


func _strip(text:String,cx:float,y:float,tone:Color,left=MARGIN,right=INF):
	var bound=minf(right,_w-MARGIN)
	var w=minf(bound-left,ceilf(SANS.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(15*density)).x/density)+36.)
	var x=clampf(cx-w/2.,left,bound-w)
	piece(Art.WELL,x,y,w,31)
	fill(x+2,y+6,2,19,tone)
	label(text,x+10,y+15,w-20,fit(SANS,text,w-20,15),tone,false,CENTER)


func _notices():
	var canvas_y=75.
	var left=_left.position.x if expanded else (MARGIN+415. if ledger.visible else MARGIN+292. if watch.hurt else MARGIN)
	var right=_right.end.x if expanded or not _s.gfx.fps else _w-MARGIN-90.
	var cx=(left+right)*.5
	if _s.message!="":
		_strip(_s.message,cx,canvas_y,AMBER,left,right)
	elif _s.tool=="garrison":
		_strip("Choose a vacant building or trench    /    Esc to cancel",cx,canvas_y,MINT,left,right)
	elif _s.tool in ["advance","ground"] and not palette and not _s.orbit:
		var hint="Advance to a point" if _s.tool=="advance" else "Fire at a location"
		_strip(hint+" on the field or map    /    Esc to cancel",cx,canvas_y,MINT,left,right)
	if not expanded and get_viewport().gui_get_hovered_control()==_map:
		if _map.report!="":
			_strip(_map.report,MARGIN+114,_lid-37,WHITE)
		else:
			_strip("Drag to pan    ·    Right-click to move or rally",MARGIN+114,_lid-37,WHITE)
	if _keys.hint!="":
		if _keys.hovered.command=="train" and not expanded: return
		var pt=_keys.anchor.get_center()/density
		if pt.y<73.:
			_strip(_keys.hint,pt.x,110.,MINT,left,right)
		elif _keys.hovered.command=="contact" and pt.y<136.:
			_strip(_keys.hint,pt.x,135.,WHITE)
		elif _keys.hovered.command in ["map","expand","labels"]:
			if not expanded: _strip(_keys.hint,pt.x,_lid-37,MINT)
		else:
			var pos_y=_left.position.y-36.
			_strip(_keys.hint,pt.x,pos_y,WHITE,_left.position.x,_right.end.x)
	elif expanded:
		_strip("Select from the roster    ·    A  Advance    ·    F  Point fire    ·    Tab  Close",cx,_left.position.y-36.,WHITE,left,right)
