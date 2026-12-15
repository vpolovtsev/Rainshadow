extends RefCounted
# [FICTIONAL] Newly deposited soil can break loose under a passing boot or
# wheel. Only the cells crossed by the moving contact have to be visited.
# A piece makes one short secondary hop, then remains part of its patch.
const CELL=1.5
const MARGIN=.31
var cells={}
var kicked=0
var instant=false

func _cell(point:Vector2):
	return Vector2i((point/CELL).floor())

func deposit(batch,settled:float):
	if not batch.soil: return
	batch.ready=settled
	batch.cells={}
	for i in batch.offsets.size():
		var d:Vector3=batch.offsets[i]
		var key=_cell(batch.center+Vector2(d.x,d.z))
		if not cells.has(key): cells[key]=[]
		if not batch.cells.has(key):
			batch.cells[key]=[]
			cells[key].append([batch,batch.cells[key]])
		batch.cells[key].append(i)

func retire(batch):
	if not batch.soil: return
	for key in batch.cells:
		var list=cells[key]
		for i in range(list.size()-1,-1,-1):
			if is_same(list[i][0],batch): list.remove_at(i)
		if list.is_empty(): cells.erase(key)

func boot(chips,leg,size:float,clock:float):
	if cells.is_empty() or leg.clearance>.164: return
	var forward=Vector2(-sin(leg.yaw),-cos(leg.yaw))
	var lateral=Vector2(-forward.y,forward.x)*leg.side
	var center=leg.foot+.012*size*lateral
	sweep(chips,center-forward*.135*size,center+forward*.211*size,.073*size,leg.clearance,clock,leg)

func wheel(chips,stroke,width:float,clock:float):
	if cells.is_empty(): return
	sweep(chips,stroke[0],stroke[1],width*.53,.0,clock)

func sweep(chips,a:Vector2,b:Vector2,width:float,clearance:float,clock:float,leg=null):
	if cells.is_empty(): return
	var pad=Vector2.ONE*(width+MARGIN)
	var lo=_cell(a.min(b)-pad)
	var hi=_cell(a.max(b)+pad)
	var forward=(b-a).normalized()
	if forward==Vector2.ZERO: forward=Vector2.UP
	var normal=Vector2(-forward.y,forward.x)
	for z in range(lo.y,hi.y+1):
		for x in range(lo.x,hi.x+1):
			var key=Vector2i(x,z)
			if not cells.has(key): continue
			for pair in cells[key]:
				var batch=pair[0]
				if clock<batch.ready: continue
				var ids=pair[1]
				for n in range(ids.size()-1,-1,-1):
					var i:int=ids[n]
					var point:Vector3=batch.offsets[i]
					var base:Basis=batch.bases[i]
					var height=base.y.length()
					if clearance>.016+.73*height: continue
					var here:Vector2=batch.center+Vector2(point.x,point.z)
					var near=Geometry2D.get_closest_point_to_segment(here,a,b)
					var radius=maxf(base.x.length(),base.z.length())*.56
					if here.distance_squared_to(near)>pow(width+radius,2): continue
					# Only pay for a terrain sample if this contact reaches
					# a loose piece. A raised floor leaves the earth alone.
					if leg:
						if absf(leg.landing.y-chips.land.height(leg.foot))>.151: return
						leg=null
					var shift=(here-a).dot(normal)
					var side=signf(shift)
					if absf(shift)<.003: side=1. if i%2==0 else -1.
					var k=fposmod(.618034*i,1.)
					var step=normal*side*(width+radius+.032+.063*k-absf(shift))
					step+=forward*(.045+.102*(1.-k))
					var before=chips._rest(here,point,batch.node.position.y,base,true)
					point+=Vector3(step.x,0.,step.y)
					point.y*=.72
					base=base.scaled_local(Vector3.ONE*.72)
					# Sample the very same packed position used by resettle.
					# Adding the step to the world point instead rounds twice
					# and changes the slope seen by small pieces.
					var landing:Vector2=batch.center+Vector2(point.x,point.z)
					var after=chips._rest(landing,point,batch.node.position.y,base,true)
					# The same new resting pose is reused by later terrain cuts.
					batch.bases[i]=base
					batch.offsets[i]=point
					var d=before.origin-after.origin
					var cue=Color(d.x,d.y,d.z,-.25 if instant else -1.-clock)
					chips._kick(batch.node.multimesh,i,after,cue)
					if batch.has("turf"): chips.Sods.follow(batch,i,after,cue)
					ids.remove_at(n)
					kicked+=1
