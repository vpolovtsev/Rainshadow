extends RefCounted

# [FICTIONAL] Game rules and numeric assumptions. Unit ratings and economy are in data/balance.json.

const FieldCover=preload("res://code/sim/field_cover.gd")
var field=FieldCover.new()
const Frame=preload("res://code/sim/structure.gd")
var district=0
const Book = preload("res://code/book.gd")
const CELL = 2.5
const BORDER_CELL = 12.
const MARGIN = 2.9
const DAMAGE_CELL = 6.0

var grid = AStarGrid2D.new()
# [FICTIONAL] The heavy map retains buildings and permanent fixtures.
# The ordinary map also routes around parked vehicles and yard stock.
var heavy = AStarGrid2D.new()
const Crossing = preload("res://code/sim/crossing.gd")
var crossing = Crossing.new()
var stock_shapes={}
var houses: Array = []
var scars = {}
var revision = 0
var shelter = {}
var _border_number=0
var plots = []
var permanent = []
var _parcel_number = 0
var stock={}
var _stock_number=0

func register_stock(area:Rect2,angle=.0,span=Vector2.ZERO,label="") -> int:
	# Negative IDs leave occupied rooms and parked cars in their own order.
	_stock_number-=1
	stock[_stock_number]=area
	var half_size=(area.size if span==Vector2.ZERO else span)*.5
	stock_shapes[_stock_number]=crossing.add(&"stock",_stock_number,area.get_center(),angle,half_size,0,null,label)
	return _stock_number

# World-space strips, indexed only where a section can be close to them.
# Cover is a formation modifier, independent of the larger navigation grid.
func register_border(a:Vector2,b:Vector2,stone:bool,bays:int=1,opening:float=0.) -> Dictionary:
	var spans=PackedByteArray()
	spans.resize(maxi(1,bays))
	spans.fill(1)
	_border_number+=1
	var record = {serial=_border_number,a=a,b=b,intact=true,protection=.76 if stone else .88,
		spans=spans,axis=a.direction_to(b),pitch=maxf(.001,a.distance_to(b)/spans.size()),opening=opening}
	var zone = Rect2(a,b-a).abs().grow(2.35)
	var first = Vector2i((zone.position/BORDER_CELL).floor())
	var last = Vector2i((zone.end/BORDER_CELL).floor())
	for z in range(first.y,last.y+1):
		for x in range(first.x,last.x+1):
			var key = Vector2i(x,z)
			if not shelter.has(key): shelter[key] = []
			shelter[key].append(record)
	crossing.fence(record)
	return record

# [FICTIONAL] Use the same bays as the visible courses. The simulation
# updates immediately. A separate mask only changes when the cut is observed.
static func break_spans(strip,standing:PackedByteArray,p:Vector2,r:float) -> PackedInt32Array:
	var broken=PackedInt32Array()
	var offset=p-strip.a
	var along=offset.dot(strip.axis)
	var side=offset.cross(strip.axis)
	if absf(side)>r: return broken
	var half_width=sqrt(maxf(0.,r*r-side*side))
	var left=along-half_width
	var right=along+half_width
	var pitch:float=strip.pitch
	if right<0. or left>standing.size()*pitch: return broken
	for j in range(maxi(0,ceili(left/pitch)-1),mini(standing.size(),floori(right/pitch)+1)):
		if not standing[j]: continue
		if strip.opening>0.:
			if j==0 and left>pitch-strip.opening: continue
			if j==1 and right<pitch+strip.opening: continue
		standing[j]=0
		broken.append(j)
	return broken

# [FICTIONAL] A long strip crosses several cells. Return it only once.
# Observers can still be catching up after the last live bay has gone.
func borders_in(p:Vector2,radius:float) -> Dictionary:
	var found={}
	if shelter.is_empty(): return found
	var first=Vector2i(((p-Vector2.ONE*radius)/BORDER_CELL).floor())
	var last=Vector2i(((p+Vector2.ONE*radius)/BORDER_CELL).floor())
	for x in range(first.x,last.x+1):
		for y in range(first.y,last.y+1):
			for wall in shelter.get(Vector2i(x,y),[]):
				found[wall.serial]=wall
	return found

func protection(p:Vector2,source=Vector2.INF) -> float:
	var result=field.protection(p,source)
	if result>Book.rules.get("hedge_multiplier",1.) and crossing.thicket(p,source):
		result=Book.rules.hedge_multiplier
	for border in shelter.get(Vector2i((p/BORDER_CELL).floor()),[]):
		if not border.intact: continue
		if p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p,border.a,border.b)) < 2.35*2.35:
			var point=p
			if source.is_finite():
				var a=border.axis.cross(source-border.a)
				var b=border.axis.cross(p-border.a)
				if a*b>.0 or absf(a-b)<.0001: continue
				point=source.lerp(p,a/(a-b))
			var x=(point-border.a).dot(border.axis)
			if source.is_finite() and (x<.0 or x>border.pitch*border.spans.size()): continue
			if border.opening>0. and absf(x-border.pitch)<border.opening: continue
			var bay=clampi(floori(x/border.pitch),0,border.spans.size()-1)
			if border.spans[bay]: result = minf(result,border.protection)
	return result
var half: float
var roads = preload("res://code/sim/routes.gd").new()
var spokes = PackedVector4Array()
var yards = PackedVector4Array()

func setup(size: float, starts: Array, region:int=0, seed_value:int=0):
	district=seed_value
	crossing=Crossing.new()
	field=FieldCover.new()
	stock_shapes.clear()
	stock.clear()
	_stock_number=0
	plots.clear()
	permanent.clear()
	houses.clear()
	_parcel_number=0
	half = size
	var n = floori((half - MARGIN) / CELL)
	for map in [grid,heavy]:
		map.region = Rect2i(-n, -n, n * 2 + 1, n * 2 + 1)
		map.cell_size = Vector2.ONE * CELL
		map.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		map.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		map.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		map.jumping_enabled = true
		map.update()
	roads.layout(size,starts,region,seed_value)
	spokes=roads.paving
	yards.clear()
	for start: Vector2 in starts:
		yards.append(Vector4(start.x,start.y,0.,48.))
	scars.clear()
	shelter.clear()
	_border_number=0

static func footprint(kind: int, pos: Vector2, yaw: float) -> Rect2:
	# Match the world X,Z rectangles reported by the civilian architecture.
	var size = Book.BUILDINGS[kind].size
	var extent = size * absf(cos(yaw)) + Vector2(size.y, size.x) * absf(sin(yaw))
	return Rect2(pos - extent * 0.5, extent)

static func hard(kind: int) -> bool:
	return kind <= 4 or kind == 8

# Streets register the survey before the port is added. Keep stable lot IDs
# while rendering catches up with edits hidden in unexplored neighbourhoods.
func register_plot(rect:Rect2,face:Vector2,size:Vector2,room:int,car:bool,model="adobe",grade=.0,yaw=NAN) -> int:
	_parcel_number+=1
	var center=rect.get_center()
	var angle=-Vector2.UP.angle_to(face) if is_nan(yaw) else yaw
	plots.append({id=_parcel_number,box=rect,region=rect,face=face,size=size,room=room,car=car,breached=false,
		model=model,origin=Vector3(center.x,grade,center.y),yaw=angle,structure=null,blocks=[]})
	if car:
		plots.back().shape=crossing.add(&"car",_parcel_number,center,angle,size*.5,0,null,model)
	return _parcel_number

# [FICTIONAL] An edit on the upper storeys stays above the street.
# Only the part near the base can disturb paving and adjacent props.
func street_radius(radius:float,contact:Vector3,aimed:int):
	if aimed<=0 or not contact.is_finite(): return radius
	for lot in plots:
		if lot.id!=aimed or lot.car: continue
		return radius*(1.-smoothstep(.37,maxf(1.32,radius*.813),contact.y-lot.origin.y))
	return radius

func strike(game,p:Vector2,radius:float,contact=Vector3.INF,aimed=0,drift=Vector3.ZERO,street=-1.) -> Dictionary:
	var changed = {}
	var r2 = (radius*radius if street<.0 else street*street)
	for i in range(plots.size()-1,-1,-1):
		var lot=plots[i]
		var box:Rect2=lot.region
		var direct=lot.id==aimed
		if not direct and (r2<=.001 or p.distance_squared_to(p.clamp(box.position,box.end))>r2): continue
		if lot.car:
			crossing.retire(lot.shape)
			plots.remove_at(i)
			changed[lot.id]={gone=true,box=box,center=box.get_center()}
			continue
		if not lot.structure:
			lot.structure=Frame.new(lot.model,lot.origin,lot.yaw,lot.size,hash([district,lot.id,lot.origin]))
		var point=contact if contact.is_finite() and (direct or not aimed) else Vector3(p.x,lot.origin.y+.61,p.y)
		var near=p.distance_to(box.get_center())<radius*.69
		var clear=radius>=7.95 and (direct or near)
		var release=lot.structure.cut(point,radius,clear,game.tick,drift)
		if release.is_empty(): continue
		if lot.room: game.quarters.remove(game,lot.room)
		if release.whole:
			plots.remove_at(i)
		else:
			lot.breached=true
			lot.box=release.box
			lot.blocks=release.blocks
		changed[lot.id]={gone=release.whole,box=release.box,center=box.get_center(),fracture=release}
	for key in stock.keys():
		if r2<=.001: break
		var rect:Rect2=stock[key]
		if p.distance_squared_to(p.clamp(rect.position,rect.end))>r2: continue
		crossing.retire(stock_shapes.get(key,0))
		stock_shapes.erase(key)
		stock.erase(key)
		changed[key]={gone=true,box=rect,center=rect.get_center()}
	if not changed.is_empty(): rebuild(game.entities)
	return changed

func replace(rects: Array, actors: Dictionary):
	permanent = rects.duplicate()
	rebuild(actors)

func rebuild(actors: Dictionary):
	houses.clear()
	for lot in plots: houses.append(lot.box)
	houses.append_array(stock.values())
	houses.append_array(permanent)
	for item in field.blocks: houses.append(item.box)
	grid.fill_solid_region(grid.region, false)
	heavy.fill_solid_region(heavy.region, false)
	for lot in plots:
		if lot.breached:
			for strip in lot.blocks: _block(strip,1.24)
		else:
			_block(lot.box,MARGIN,lot.car)
	for rect in stock.values(): _block(rect,MARGIN,true)
	for rect in permanent: _block(rect)
	for item in field.blocks:
		# [FICTIONAL] Leave the lee side accessible on foot. Keep the
		# centre of a tracked hull farther out even at a coarse turn.
		_block(item.box,2.49)
		_block(item.box,4.63,false,true)
	for id in actors:
		var e = actors[id]
		if e.building and hard(e.kind):
			if e.has("shell"):
				for strip in e.shell.blocks: _block(strip,1.24)
			else:
				_block(e.get("breached",e.box))
	revision += 1

func add(e):
	crossing.clear_plot(e.box)
	if not field.records.is_empty(): e.cleared=field.remove_plot(self,e.box.grow(.29))
	if hard(e.kind):
		_block(e.box)
		revision += 1

func _block(rect: Rect2,padding=MARGIN,soft=false,tracked_only=false):
	var padded = rect.grow(padding)
	var a = Vector2i((padded.position / CELL).ceil())
	var b = Vector2i((padded.end / CELL).floor())
	var area = Rect2i(a, b - a + Vector2i.ONE).intersection(grid.region)
	if area.has_area():
		if not tracked_only: grid.fill_solid_region(area)
		if not soft: heavy.fill_solid_region(area)

func open(p: Vector2,tracked=false) -> bool:
	var map=heavy if tracked else grid
	var cell = Vector2i((p / CELL).round())
	return map.is_in_boundsv(cell) and not map.is_point_solid(cell)

func _nearest(p: Vector2, toward: Vector2,tracked=false) -> Vector2i:
	var map=heavy if tracked else grid
	var center = Vector2i((p / CELL).round()).clamp(map.region.position, map.region.end - Vector2i.ONE)
	if not map.is_point_solid(center):
		return center
	# A click on a roof means the nearest accessible approach, not the roof.
	var best = center
	var score = INF
	for r in range(1, 25):
		for i in range(-r, r):
			var edge = Vector2i(i, -r)
			for side in 4:
				var cell = center + edge
				edge = Vector2i(-edge.y, edge.x)
				if not map.is_in_boundsv(cell) or map.is_point_solid(cell):
					continue
				var point = Vector2(cell) * CELL
				var d = point.distance_to(p) + point.distance_to(toward) * 0.6
				if d < score:
					best = cell
					score = d
		if score < INF:
			break
	return best

# [FICTIONAL] Walk every grid boundary on the proposed shortcut. A
# segment can enter the corner of a blocked cell for a fraction of a
# tick, particularly on the first turn from an off-centre position.
func clear_path(a:Vector2,b:Vector2,tracked=false) -> bool:
	var map=heavy if tracked else grid
	var start=a/CELL
	var cell=Vector2i(start.round())
	var goal=Vector2i((b/CELL).round())
	if not map.is_in_boundsv(goal) or map.is_point_solid(goal): return false
	if cell==goal: return true
	if not map.is_in_boundsv(cell): return false
	var march=(goal-cell).sign()
	var d=(b-a)/CELL
	var dx=absf(1./d.x) if march.x else INF
	var dy=absf(1./d.y) if march.y else INF
	var tx=(.5+march.x*(cell.x-start.x))*dx
	var ty=(.5+march.y*(cell.y-start.y))*dy
	while cell!=goal:
		if cell.x==goal.x: tx=INF
		if cell.y==goal.y: ty=INF
		if absf(tx-ty)<.000001:
			# Match the grid's rule for crossing a diagonal.
			if map.is_point_solid(cell+Vector2i(march.x,0)) or map.is_point_solid(cell+Vector2i(0,march.y)):
				return false
			cell+=march
			tx+=dx
			ty+=dy
		elif tx<ty:
			cell.x+=march.x
			tx+=dx
		else:
			cell.y+=march.y
			ty+=dy
		if map.is_point_solid(cell): return false
	return true


func route(a: Vector2, b: Vector2,tracked=false) -> PackedVector2Array:
	var map=heavy if tracked else grid
	var start = _nearest(a, b, tracked)
	var goal = _nearest(b, a, tracked)
	var path = PackedVector2Array()
	if map.is_point_solid(start) or map.is_point_solid(goal):
		return path
	var raw = map.get_point_path(start, goal, true)
	if raw.is_empty():
		return path
	# Native jump search provides turning points. Pull the string across open
	# fields, retaining the exact order position instead of grid quantization.
	if raw[-1].is_equal_approx(Vector2(goal) * CELL) and open(b,tracked):
		raw[-1] = b
	var cursor = 0
	while cursor < raw.size():
		var next = raw.size() - 1
		while next > cursor and not clear_path(a, raw[next],tracked):
			next = cursor + ((next - cursor) >> 1)
		a = raw[next]
		path.append(a)
		cursor = next + 1
	return path

func mark(p: Vector2, radius: float):
	if radius<=0.: return
	crossing.scour(p,radius)
	for wall in borders_in(p,radius).values():
		if not wall.intact: continue
		for j in break_spans(wall,wall.spans,p,radius):
			crossing.retire(wall.colliders[j])
		wall.intact=wall.spans.has(1)
	var reach = Vector2.ONE*radius*1.22
	var lo = Vector2i(((p-reach)/DAMAGE_CELL).floor())
	var hi = Vector2i(((p+reach)/DAMAGE_CELL).floor())
	for x in range(lo.x,hi.x+1):
		for y in range(lo.y,hi.y+1):
			var key = Vector2i(x,y)
			if not scars.has(key): scars[key] = PackedVector3Array()
			scars[key].append(Vector3(p.x,p.y,1./radius))

# The chart, surface contact and movement all measure the same strip. The
# terrain passes spatially binned subsets; the simulation has at most ten.
# Match the arc and local width correction in terrain/relief.gdshaderinc.
static func paved_distance(p: Vector2, roads: PackedVector4Array, plots: PackedVector4Array) -> float:
	var paved = 20.
	for line in roads:
		var q = Geometry2D.get_closest_point_to_segment(p,Vector2(line.x,line.y),Vector2(line.z,line.w))
		paved = minf(paved,p.distance_to(q))
	if p.length_squared() < 35.*35.:
		var radius = p.length()
		return 14.8-radius if radius < 14.8 else minf(paved,radius-14.8)
	for yard in plots:
		var home = Vector2(yard.x,yard.y)
		var q = p-home
		if yard.w < 40. or q.length_squared() > 48.*48.: continue
		var ahead = -home.normalized()
		var t = clampf((absf(q.dot(ahead))-6.)/21.,0.,1.)
		var bend = 12.1*(1.-t*t*(3.-2.*t))
		var slope = 12.1*6./21.*t*(1.-t)
		return absf(ahead.cross(q)+bend)/sqrt(1.+slope*slope)
	return paved

func surface(p: Vector2) -> float:
	var pace = 1.13 if paved_distance(p,roads.near(p),yards)<3.5 else 1.0
	var key = Vector2i((p/DAMAGE_CELL).floor())
	if scars.has(key):
		var r = 1.22
		for cut in scars[key]:
			r = minf(r,p.distance_to(Vector2(cut.x,cut.y))*cut.z)
		pace = lerpf(.73,pace,smoothstep(.66,1.22,r))
	return pace
