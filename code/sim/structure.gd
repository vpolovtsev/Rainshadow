extends RefCounted
# [FICTIONAL] Structural wear for a single game building. Fatigue is
# persistent. Contact paths and load are recalculated after a local loss.
# All lengths, strength, timing and propagation factors are game values.
const Graph=preload("res://code/sim/contacts.gd")
const GRID=9
var graph
var wear=PackedFloat32Array()
var turn=0
var imprint=0
var standing_mass=.0
var total_mass=.0
var box:Rect2
var blocks:Array[Rect2]=[]
var floor_grid=PackedByteArray()
var anchor:Vector3
var base:Transform3D
var span:Vector2
var left=0

func _init(model:String,origin:Vector3,yaw:float,size:Vector2,seed_number:int):
	graph=Graph.fetch(model)
	anchor=origin
	base=Transform3D(Basis(Vector3.UP,yaw),origin)
	span=size
	imprint=seed_number
	wear.resize(graph.count)
	left=graph.count
	for m in graph.mass: total_mass+=m
	standing_mass=total_mass

func _drop(j:int,fallen:PackedInt32Array):
	if wear[j]>=1.: return
	wear[j]=1.
	standing_mass-=graph.mass[j]
	left-=1
	fallen.append(j)

func _destabilize(fallen:PackedInt32Array,when:PackedFloat32Array):
	var waves=0
	# Only rooted components can carry a load. Redistribute the weight
	# over the surviving contacts, including across a change of route.
	var first=fallen.size()
	while true:
		var next=graph.load_path(wear)
		var before=fallen.size()
		for j in graph.count:
			if wear[j]>=1.: continue
			if next.depth[j]<0:
				when[j]=.034+minf(.39,.045*waves)+.013*maxf(.0,graph.points[j].y)
				_drop(j,fallen)
				continue
			if waves>=8: continue
			var lost=maxi(0,next.depth[j]-graph.level[j])
			var detour=1.+lost*.117
			var extra=next.load[j]*detour
			var capacity=(graph.initial[j]*2.46+2.21)*(1.-.437*wear[j])
			if extra>capacity:
				when[j]=.061+.047*waves+.009*maxf(.0,graph.points[j].y)
				_drop(j,fallen)
			elif extra>capacity*.86 and waves==0:
				wear[j]=minf(.939,wear[j]+.068)
		if fallen.size()==before: break
		waves+=1
	# A mostly bare floor and isolated foundation chips leave no obstacle.
	if left and standing_mass<total_mass*.128:
		for j in graph.count:
			if wear[j]>=1.: continue
			when[j]=.12+.035*mini(waves,7)
			_drop(j,fallen)
	return Vector2i(waves,fallen.size()-first)

func cut(at:Vector3,radius:float,whole:bool,incident:int,drift=Vector3.ZERO) -> Dictionary:
	if left<=0 or radius<=.0: return {}
	var p=base.affine_inverse()*at
	var bearing=base.basis.inverse()*drift
	if not p.is_finite(): p=Vector3(.0,.52,.0)
	p.y=clampf(p.y,.0,graph.height+.32)
	var random=RandomNumberGenerator.new()
	turn+=1
	var ticket=hash([imprint,turn,incident,Vector3i((p*119.).round())])
	random.seed=ticket
	var fallen=PackedInt32Array()
	var when=PackedFloat32Array()
	when.resize(graph.count)
	when.fill(-1.)
	var direct=0
	var wave=Vector2i.ZERO
	if whole:
		for j in graph.count:
			if wear[j]>=1.: continue
			when[j]=maxf(.0,p.distance_to(graph.points[j])*.023+random.randf_range(-.018,.025))
			_drop(j,fallen)
		direct=fallen.size()
	else:
		# Pressure is limited to the actual piece bounds. Offsetting the
		# near point toward the centre makes a large and a small face respond
		# differently. A repeated hit inherits a weakened rim.
		var reach=.498+radius*.911
		for j in graph.count:
			if wear[j]>=1.: continue
			var delta:Vector3=graph.points[j]-p
			var half:Vector3=graph.half[j]
			var closest=delta-delta.clamp(-half,half)*.79
			closest.y*=.873
			var d=closest.length()
			if d>=reach*1.74: continue
			var flex=random.randf_range(.856,1.132)
			var strain=flex*(1.-smoothstep(.27,1.71,d/reach))*1.74
			if strain+wear[j]>=1.:
				when[j]=d*.019+random.randf_range(.0,.019)
				_drop(j,fallen)
			else: wear[j]+=strain
		if fallen.is_empty(): return {}
		direct=fallen.size()
		wave=_destabilize(fallen,when)
	var remain=PackedByteArray()
	remain.resize(graph.count)
	for j in graph.count: remain[j]=int(wear[j]<1.)
	_rebuild()
	return {key=graph.key,number=turn,seed=ticket,hit=p,strength=radius,direction=bearing,
		travel=fallen,delay=when,remaining=remain,whole=left==0,weight=standing_mass/total_mass,
		waves=wave.x,direct=direct,secondary=wave.y,floor_grid=floor_grid,box=box,blocks=blocks.duplicate()}

func _rebuild():
	blocks.clear()
	box=Rect2(Vector2(anchor.x,anchor.z),Vector2.ZERO)
	if left<=0: return
	# Rasterise only surviving, low solid surfaces. An overhanging roof
	# or a hanging sign cannot keep the missing wall closed to the path grid.
	var occupied=PackedByteArray()
	occupied.resize(GRID*GRID)
	var stride=span/GRID
	for j in graph.count:
		if wear[j]>=1.: continue
		var p:Vector3=graph.points[j]
		var h:Vector3=graph.half[j]
		if p.y+h.y<.53 or p.y-h.y>2.52 or graph.mass[j]<.21: continue
		var c=Vector2(p.x,p.z)+span*.5
		var pad=Vector2(h.x,h.z)*.83
		var lo=Vector2i(((c-pad)/stride).floor()).clampi(0,GRID-1)
		var hi=Vector2i(((c+pad)/stride).floor()).clampi(0,GRID-1)
		for z in range(lo.y,hi.y+1):
			for x in range(lo.x,hi.x+1): occupied[z*GRID+x]=1
	floor_grid=occupied
	var across=Vector2(absf(base.basis.x.x),absf(base.basis.x.z))
	var along=Vector2(absf(base.basis.z.x),absf(base.basis.z.z))
	var prev={}
	for z in GRID:
		var row={}
		var x=0
		while x<GRID:
			if occupied[GRID*z+x]==0:
				x+=1
				continue
			var start=x
			while x<GRID and occupied[GRID*z+x]==1: x+=1
			var id=Vector2i(start,x)
			var size=Vector2((x-start)*stride.x,stride.y)
			var mid=base*Vector3(-span.x*.5+stride.x*start+size.x*.5,.0,-span.y*.5+(z+.5)*stride.y)
			var extent=across*size.x+along*size.y
			var r=Rect2(Vector2(mid.x,mid.z)-extent*.5,extent)
			box=r if blocks.is_empty() else box.merge(r)
			if prev.has(id):
				row[id]=prev[id]
				blocks[row[id]]=blocks[row[id]].merge(r)
			else:
				row[id]=blocks.size()
				blocks.append(r)
		prev=row
