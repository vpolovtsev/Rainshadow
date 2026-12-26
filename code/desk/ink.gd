extends Control
# [FICTIONAL] Layout helpers draw the game meters and order panel.

# All panel dimensions are in instrument units. Snap each edge and rasterize text
# at output resolution, rather than stretching a low resolution overlay.
const SANS = preload("res://ui/sans.ttf")
const MONO = preload("res://ui/mono.ttf")
const DISPLAY=preload("res://ui/BarlowCondensed-Bold.ttf")
const Art=preload("res://code/desk/illustration.gd")
const GRAPHITE = Color("0e1a1df8")
const INSET = Color("19282d")
const KEY = Color("1b2b30")
const EDGE = Color("536665")
const RULE = Color("364b4e")
const MUTED = Color("afbfba")
const WHITE = Color("f5f1df")
const MINT = Color("8ae0c3")
const AMBER = Color("f6bd70")
const ALERT = Color("ff8263")
const SHADOW = Color("02090c77")

var density = 1.0

func point(x:float, y:float) -> Vector2:
	return Vector2(roundf(x*density), roundf(y*density))

func pixels(rect:Rect2) -> Rect2:
	var origin = (rect.position*density).round()
	return Rect2(origin, (rect.end*density).round()-origin)

func fill(x:float, y:float, w:float, h:float, color:Color) -> void:
	draw_rect(pixels(Rect2(x,y,w,h)), color)

func rule(x:float, y:float, w:float, color:Color=RULE) -> void:
	draw_rect(Rect2(point(x,y), Vector2(roundf(w*density), maxf(1,roundf(density*0.7)))), color)

func stem(x:float, y:float, h:float, color:Color=RULE) -> void:
	draw_rect(Rect2(point(x,y), Vector2(maxf(1,roundf(density*0.7)), roundf(h*density))), color)

func label(text:String, x:float, cy:float, w:float, pt:int=15, color:Color=WHITE, mono:bool=false, align:int=HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var font:Font = MONO if mono else SANS
	var sz = maxi(1,roundi(pt*density))
	var origin = point(x,cy)
	origin.y += roundf((font.get_ascent(sz)-font.get_descent(sz))*0.5)
	draw_string(font, origin, text, align, roundf(w*density), sz, color)

func data(text:String, x:float, cy:float, w:float, pt:int=12, color:Color=MUTED, align:int=HORIZONTAL_ALIGNMENT_LEFT) -> void:
	label(text,x,cy,w,pt,color,true,align)

func title(text:String,x:float,cy:float,w:float,pt:int=20,color:Color=WHITE,align:int=HORIZONTAL_ALIGNMENT_LEFT):
	var font:Font=DISPLAY
	var sz=maxi(1,roundi(pt*density))
	var origin=point(x,cy)
	origin.y+=roundf(.5*(font.get_ascent(sz)-font.get_descent(sz)))
	draw_string(font,origin,text,align,roundf(w*density),sz,color)


# Use the active font's actual pixel advance, including fractional desktop
# scale. A large custom price or extended watch clock must fit its cell.
func fit(font:Font,text:String,w:float,pt:int) -> int:
	var room=roundf(w*density)
	while pt>10 and font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(pt*density)).x>room:
		pt-=1
	return pt


func heading(text:String,x:float,cy:float,w:float,pt:int=20,color:Color=WHITE,align:int=HORIZONTAL_ALIGNMENT_LEFT):
	title(text,x,cy,w,fit(DISPLAY,text,w,pt),color,align)


func piece(style:int,x:float,y:float,w:float,h:float,tint=Color.WHITE):
	Art.frame_piece(self,pixels(Rect2(x,y,w,h)),style,density,tint)


func plate(x:float, y:float, w:float, h:float,style=Art.SHELL) -> void:
	fill(x+3,y+3,w-5,h+1,Color("03090d6a"))
	fill(x+2,y+2,w-3,h,SHADOW)
	piece(style,x,y,w,h)


func picture(x:float,y:float,w:float,h:float,k:int,faction:int,site=false,enabled=true,active=false):
	piece(Art.SELECTED if active else Art.PORTRAIT,x,y,w,h)
	var tone=Color.WHITE if enabled else Color(.793,.809,.812,.828)
	Art.portrait(self,pixels(Rect2(x+1,y+.5,w-2,h-2.)),k,faction,site,tone)


func meter(x:float, y:float, w:float, ratio:float, color:Color, h:float=4.0) -> void:
	var filled=w*clampf(ratio,.0,1.)
	fill(x,y,w,h,Color("060e12"))
	if filled>.0:
		fill(x,y,filled,h,color)
		if h>=4:
			rule(x,y,filled,Color(WHITE,.391))
			rule(x,y+h-1,filled,Color(GRAPHITE,.247))
	var count=10 if w>105 else 5
	if h>=4:
		for i in range(1,count):
			stem(x+w*i/count,y,h,Color(GRAPHITE,.831))


func health(value:float):
	return MINT if value>.61 else (AMBER if value>.306 else ALERT)


# Stroke masters on a 24-unit grid. Symbols describe game roles, not equipment.
const SYMBOLS = {
	"wallet":[[4,6,8,4,16,4,20,6,20,9,16,11,8,11,4,9,4,6,8,8,16,8,20,6],[4,11,4,13,8,15,16,15,20,13,20,11],[4,15,4,18,8,20,16,20,20,18,20,15]],
	"land":[[2,6,9,3,15,6,22,3,22,18,15,21,9,18,2,21,2,6],[9,3,9,18],[15,6,15,21]],
	"trend":[[3,17,10,10,14,14,21,5],[14,5,21,5,21,12],[4,21,8,21,8,18],[13,21,16,21,16,17],[20,21,20,15]],
	"back":[[13,4,5,12,13,20],[6,12,21,12]],
	"next":[[8,5,16,12,8,19]],
	"prev":[[16,5,8,12,16,19]],
	"focus":[[3,9,3,3,9,3],[15,3,21,3,21,9],[3,15,3,21,9,21],[15,21,21,21,21,15],[12,9,15,12,12,15,9,12,12,9]],
	"retreat":[[13,4,5,11,13,18],[6,11,17,11,20,14,20,20],[13,8,17,4]],
	"fortify":[[2,21,4,6,4,3,8,3,8,7,11,7,11,3,14,3,14,7,17,7,17,3,20,3,20,8,22,21,2,21],[10,20,10,15,12,13,14,15,14,20]],
	"check":[[3,12,9,18,21,5]],
	"reload":[[5,13,6,17,10,20,15,20,20,16,20,10,17,5,11,4,5,8],[5,2,5,8,11,8],[13,9,13,13,16,15]],
	"dawn":[[2,16,22,16],[6,20,18,20],[6,16,7,13,10,11,14,11,17,13,18,16],[9,6,12,3,15,6],[12,3,12,9],[4,9,6,11],[18,11,20,9]],
	"dusk":[[2,16,22,16],[6,20,18,20],[6,16,7,13,10,11,14,11,17,13,18,16],[9,6,12,9,15,6],[12,3,12,9],[4,9,6,11],[18,11,20,9]],
	"sun":[[8,9,12,7,16,9,17,13,14,17,10,17,7,13,8,9],[12,1,12,4],[12,20,12,23],[1,12,4,12],[20,12,23,12],[4,4,6,6],[18,18,20,20],[4,20,6,18],[18,6,20,4]],
	"moon":[[12,3,7,4,4,7,3,12,5,17,9,20,14,21,19,18,21,14,16,15,12,12,10,8,10,5,12,3]],
	"rain":[[4,16,2,13,3,9,6,8,8,4,13,3,16,4,18,8,21,9,22,13,20,15],[10,13,7,18],[15,13,10,22],[18,16,15,21]],
	"snow":[[12,2,12,22],[3,7,21,17],[3,17,21,7],[8,4,12,7,16,4],[8,20,12,17,16,20],[3,12,7,9,7,5],[17,19,17,15,21,12]],
	"radio":[[12,7,12,20],[9,20,15,20],[8,6,6,9,8,12],[16,6,18,9,16,12],[5,3,2,7,2,11,5,15],[19,3,22,7,22,11,19,15]],
	"shield":[[12,2,21,6,20,13,16,19,12,22,8,19,4,13,3,6,12,2],[12,6,12,17]],
	"exit":[[12,3,4,3,4,21,12,21],[9,12,22,12,16,6],[22,12,16,18]],
	"clock":[[12,3,17,4,21,9,21,15,17,20,12,21,7,20,3,15,3,9,7,4,12,3],[12,6,12,12,16,15]],
	"medic":[[9,3,15,3,15,9,21,9,21,15,15,15,15,21,9,21,9,15,3,15,3,9,9,9,9,3]],
	"repair":[[7,13,3,17,3,21,7,21,14,14,19,14,22,10,22,6,18,10,14,10,14,6,18,2,14,2,10,5,10,10,7,13]],
	"eyes":[[2,12,7,7,12,5,17,7,22,12,17,17,12,19,7,17,2,12],[9,10,12,8,15,10,15,14,12,16,9,14,9,10]],
	"night":[[2,16,6,5,10,5,10,13],[14,13,14,5,18,5,22,16],[2,13,10,13,10,19,2,19,2,13],[14,13,22,13,22,19,14,19,14,13],[10,10,14,10]],
	"home":[[2,11,12,3,22,11],[5,10,5,21,19,21,19,10],[10,21,10,14,14,14,14,21]],
	"build":[[2,8,12,3,22,8,12,13,2,8],[2,12,12,17,22,12],[2,16,12,21,22,16]],
	"orbit":[[8,10,9,7,12,6,15,7,17,10,17,13],[16,16,14,18,11,18,8,16],[15,5,19,4,22,5,21,8,18,12,12,16,5,19,2,18,3,14,6,11]],
	"smoke":[[2,18,5,18,6,16,10,15,12,16,14,14,18,14,20,15,22,15],[3,13,2,10,4,8,7,8,9,5,13,4,16,6,17,8,20,7,22,9,22,11],[8,21,11,20,14,21,19,19]],
	"advance":[[4,5,11,12,4,19],[12,5,19,12,12,19]],
	"ground":[[3,8,3,3,8,3],[16,3,21,3,21,8],[3,16,3,21,8,21],[16,21,21,21,21,16],[6,12,18,12],[12,6,12,18]],
	"stop":[[5,5,19,5,19,19,5,19,5,5]],
	"guide":[[12,6,9,4,2,4,2,18,9,18,12,20,15,18,22,18,22,4,15,4,12,6,12,20]],
	"close":[[5,5,19,19],[5,19,19,5]],
	"plus":[[4,12,20,12],[12,4,12,20]], "minus":[[4,12,20,12]],
	"flag":[[5,22,5,3,11,3,14,6,21,6,19,10,21,14,13,14,10,11,5,11]],
	"section":[[2,6,12,12,22,6],[2,12,12,18,22,12]],
	"ground_unit":[[2,12,7,5,17,5,22,12,17,19,7,19,2,12],[7,12,17,12]],
	"air":[[3,17,12,3,21,17,12,13,3,17],[12,16,12,22]],
	"drone":[[3,10,10,3,20,3,20,10,13,17,3,17,3,10],[4,21,20,21]],
	"signal":[[4,19,4,15],[9,19,9,11],[14,19,14,7],[19,19,19,3]],
	"works":[[3,21,3,9,9,4,15,4,21,9,21,21,3,21],[7,21,7,11,17,11,17,21],[7,15,17,15]],
	"group":[[2,8,7,5,12,8,7,11,2,8],[12,8,17,5,22,8,17,11,12,8],[7,15,12,12,17,15,12,18,7,15]],
	"kit":[[4,5,12,2,20,5,19,14,12,21,5,14,4,5],[8,11,16,11],[12,7,12,15]],
	"dispatch":[[3,13,21,4,15,21,11,15,3,13],[11,15,21,4]],
}

func icon(symbol:String, cx:float, cy:float, box:float, color:Color) -> void:
	mark(self,symbol,point(cx,cy),box,density,color)


static func mark(view:CanvasItem,symbol:String,origin:Vector2,box:float,unit:float,color:Color):
	var scale_px = box*unit/24.0
	for stroke in SYMBOLS[symbol]:
		var path = PackedVector2Array()
		for i in range(0,stroke.size(),2):
			path.append(origin + Vector2(stroke[i]-12,stroke[i+1]-12)*scale_px)
		view.draw_polyline(path,color,maxf(1.25,box*0.072)*unit,true)
