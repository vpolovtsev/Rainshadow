extends RefCounted

# [FICTIONAL] Game rules and numeric assumptions. Unit ratings and economy are in data/balance.json.

# One shared area ledger for all teams. A formation holds a local footprint
# and a narrower strip back to its command house. Enemy influence cuts strips.
# Only cells still joined to a living HQ generate credits. No aircraft income.
const N = 96
const Book = preload("res://code/book.gd")
# A padded raster keeps the footprint loop contiguous even at map edges.
# Never publish its guard band. The largest editable combined score is 280.
const BORDER = 36
const STRIDE = N+BORDER*2
const FIRST = BORDER*(STRIDE+1)
const OFFSETS = [-STRIDE,-1,1,STRIDE]
var ownership := PackedByteArray()
var friendly := PackedByteArray()
var version := 0
var _review=-1
var _pockets=PackedInt32Array()
var sharing=1
var pitch:float
var _winner := PackedByteArray()
var _pressure := PackedInt32Array()
var _friction := PackedInt32Array()
var _mask := PackedByteArray()
var _open := PackedByteArray()
var _slots := PackedInt32Array()
var _moulds := {}
var _key := PackedInt32Array()
var _painted := PackedInt32Array()
var _queue := PackedInt32Array()

func setup(half:float):
	version = 0
	_review=-1
	_pockets.clear()
	sharing=1
	pitch = half*2./N
	_moulds.clear()
	_key.clear()
	for a in [ownership,friendly,_queue]:
		a.resize(N*N)
		a.fill(0)
	for a in [_pressure,_friction,_mask,_winner,_slots]:
		a.resize(STRIDE*STRIDE)
		a.fill(0)
	_mask.fill(1)
	_painted.resize(N*N*11)
	_painted.fill(0)
	for y in N:
		for x in N:
			var at := FIRST+y*STRIDE+x
			_mask[at]=0
			_slots[at]=y*N+x

func _cell(p:Vector2) -> Vector2i:
	return Vector2i((p/pitch+Vector2.ONE*(N*.5)).floor()).clampi(0,N-1)

func controls(p:Vector2, team:int) -> bool:
	var q = _cell(p)
	return ownership[q.y*N+q.x]==team+1

# Only return our own uncontested cells with no connected path. A cell
# shared with the opposition or occupied by another team discloses nothing.
# Build this optional overlay at most once for each change of front.
func unpaid() -> PackedInt32Array:
	if _review==version: return _pockets
	_review=version
	_pockets.clear()
	for y in N:
		var start=FIRST+y*STRIDE
		for x in N:
			var at=start+x
			if _winner[at]!=1 or _open[at]: continue
			if _friction[at]>0 and _pressure[at]-_friction[at]<=4: continue
			_pockets.append(y*N+x)
	return _pockets

func _kernel(radius:int) -> PackedInt32Array:
	var samples := PackedInt32Array()
	var r := ceili(radius/pitch)
	assert(r<=BORDER)
	for y in range(-r,r+1):
		for x in range(-r,r+1):
			var strength := radius-sqrt(x*x+y*y)*pitch
			if strength>=0.: samples.append(((y*STRIDE+x)<<9) | (roundi(strength)+1))
	_moulds[radius] = samples
	return samples

func _stamp(center:Vector2i, radius:int, team:int):
	var start := FIRST+center.y*STRIDE+center.x
	var samples:PackedInt32Array = _moulds[radius] if _moulds.has(radius) else _kernel(radius)
	for value:int in samples:
		var at := start+(value>>9)
		var power := value&511
		var old := _pressure[at]
		if old<power:
			if _winner[at]!=team: _friction[at]=old
			_pressure[at]=power
			_winner[at]=team
		elif _winner[at]!=team and _friction[at]<power:
			_friction[at]=power

func update(game):
	var anchors = []
	var claims = []
	var key = PackedInt32Array()
	var share = {}
	for p in game.players:
		if p.alive: share[p.team+1] = share.get(p.team+1,0)+1
	sharing=share.get(1,0)
	# An eliminated commander changes the split even if an ally occupies
	# the same cells and no new unit entered the field.
	for p in game.players: key.append(p.team*2+int(p.alive))
	key.append(-1)
	for e in game.entities.values():
		if e.air or e.hp<=0. or e.progress<1. or not game.players[e.owner].alive: continue
		if e.building and e.kind not in [0,4]: continue
		var point = _cell(e.pos)
		var team = e.team+1
		var reach = (Book.rules.base_claim if e.kind==0 else Book.rules.bunker_claim) if e.building else (Book.rules.foot_claim if e.kind<2 else Book.rules.vehicle_claim)
		if e.get("fortified",false): reach += Book.rules.fortification_bonus
		if e.get("design",-1)==10: reach += Book.rules.scout_bonus
		if e.building and e.kind==0:
			anchors.append({point=point,team=team})
		else:
			claims.append({point=point,home=_cell(game.starts[e.owner]),radius=reach,team=team})
		key.append(e.id)
		key.append((point.y*N+point.x)*512+reach)
	if key==_key and version>0: return
	_key = key
	_winner.fill(0)
	_pressure.fill(0)
	_friction.fill(0)
	for h in anchors: _stamp(h.point,Book.rules.base_claim,h.team)
	# Avoid redrawing identical corridors in dense groups.
	for c in claims:
		_stamp(c.point,c.radius,c.team)
		var d = Vector2(c.home-c.point)
		var n = ceili(d.length()*pitch/31.)
		for i in range(1,n):
			var q = c.point+Vector2i((d*(float(i)/n)).round())
			var id = (c.team*N+q.y)*N+q.x
			if _painted[id]==version+1: continue
			_painted[id] = version+1
			_stamp(q,Book.rules.corridor_claim,c.team)
	_open = _mask.duplicate()
	ownership.fill(0)
	friendly.fill(0)
	var counts := PackedInt32Array()
	counts.resize(11)
	var last := 0
	for h in anchors:
		var at:int = FIRST+h.point.x+h.point.y*STRIDE
		if not _open[at]:
			_open[at]=1
			_winner[at]=h.team
			_queue[last]=at
			last+=1
	var cursor := 0
	while cursor<last:
		var cell := _queue[cursor]
		cursor+=1
		var team := int(_winner[cell])
		var index := _slots[cell]
		counts[team]+=1
		ownership[index]=team
		if team==1: friendly[index]=255
		for offset:int in OFFSETS:
			var slot := cell+offset
			if _open[slot] or _winner[slot]!=team: continue
			var opposition := _friction[slot]
			if opposition>0 and _pressure[slot]-opposition<=4: continue
			_open[slot]=1
			_queue[last]=slot
			last+=1
	for p in game.players:
		var team = p.team+1
		p.hectares = counts[team]*pitch*pitch/10000. if p.alive else 0.
		p.income = p.hectares*Book.rate/share[team] if p.alive else 0.
	version += 1


