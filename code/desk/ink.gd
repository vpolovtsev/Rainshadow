extends Control
# [FICTIONAL] Layout helpers draw the game meters and order panel.

# All panel dimensions are in instrument units. Snap each edge and rasterize text
# at output resolution, rather than stretching a low resolution overlay.
const SANS = preload("res://ui/sans.ttf")
const MONO = preload("res://ui/mono.ttf")
const GRAPHITE = Color("0c171bf2")
const INSET = Color("19282d")
const KEY = Color("1b2b30")
const EDGE = Color("536665")
const RULE = Color("364b4e")
const MUTED = Color("98aaa7")
const WHITE = Color("e1e4da")
const MINT = Color("86cabe")
const AMBER = Color("efac56")
const ALERT = Color("ff9075")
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

func plate(x:float, y:float, w:float, h:float) -> void:
	fill(x-1,y+2,w+2,h+1,SHADOW)
	fill(x,y,w,h,GRAPHITE)
	rule(x,y,w,EDGE)
	stem(x,y,h)
	stem(x+w-1,y,h)
	rule(x,y+h-1,w)
	rule(x,y,9,MUTED)
	rule(x+w-9,y,9,MUTED)

func meter(x:float, y:float, w:float, ratio:float, color:Color, h:float=4.0) -> void:
	fill(x,y,w,h,RULE)
	if ratio > 0:
		fill(x,y,w*minf(1,ratio),h,color)
	for i in range(1,10):
		stem(x+w*i*0.1,y,h,GRAPHITE)

# Stroke masters on a 24-unit grid. Symbols describe game roles, not equipment.
const SYMBOLS = {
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
	var origin = point(cx,cy)
	var scale_px = box*density/24.0
	for stroke in SYMBOLS[symbol]:
		var path = PackedVector2Array()
		for i in range(0,stroke.size(),2):
			path.append(origin + Vector2(stroke[i]-12,stroke[i+1]-12)*scale_px)
		draw_polyline(path,color,maxf(1.25,box*0.072)*density,true)
