extends RefCounted
# [FICTIONAL] An open run of steel shoes. Points are pin centres, in
# vehicle XZ with absolute Y. Shared pins keep the links on either side
# of a gap independent and retain the width of each rigid shoe.
const HZ=72
const STEP=1./HZ
const LIMIT=174
const WIDTH=.429
var side=1.
var direction=1.
var pitch=.19
var width=.6
var rims=PackedVector3Array()
var positions=PackedVector3Array()
var axes=PackedVector3Array()
var previous=PackedVector3Array()
var floor_y=PackedFloat32Array()
var heights=PackedFloat32Array()
var lean=PackedFloat32Array()
var sampled=PackedVector3Array()
var fixed=PackedByteArray()
var sequences=[]
var home
var terrain
var n=0
var tick=0
var settled=false
var last_tap=-80
var taps=0
var first=0
var last=0
var hit=Vector3.INF
var slide=Vector3.ZERO
var lane=.0
var horn=.113
var guide=Vector3.RIGHT
var rail_start=0

func _height(p:Vector3):
	return terrain.height(home.home+home.right*p.x+home.back*p.z)

func _scan(i:int,force=false):
	var p=positions[i]
	if not force:
		var d=p-sampled[i]
		if d.x*d.x+d.z*d.z<.00052: return
	var delta=axes[i]*(width*WIDTH)
	var a=_height(p-delta)
	var b=_height(p+delta)
	var mid=_height(p)
	heights[i]=maxf((a+b)*.5,mid-.006)
	floor_y[i]=heights[i]+.04
	lean[i]=clampf((b-a)/(width*WIDTH*2.),-.47,.47)
	sampled[i]=p

func _block(i:int):
	var p=positions[i]
	p.x=side*maxf(lane-.084,p.x*side)
	# The return runs behind a guard until it clears the end
	# wheel. Keep the upper tail in the inclined plane of the hull.
	# Past the lip or below the plate the run can swing outward.
	if i>=rail_start:
		var end=rims[0]
		var overhang=direction*(p.z-end.x)
		var outside=(p-positions[n-1]).dot(guide)*side
		var gap=.002+maxf(.0,overhang-.37)*.18+maxf(.0,end.y-p.y-.075)*.31
		if outside>gap: p-=guide*side*(outside-gap)
	var floor_limit=floor_y[i]
	if i>=rail_start:
		# A guard and its supporting beam occupy the gap between
		# the terminal and road wheels. Deflect the upper run
		# around the end instead of letting it fold through the gap.
		var end=rims[0]
		var past=direction*(p.z-end.x)
		if past<.0 and p.y<end.y+.092:
			if -past<end.y+.092-p.y: p.z=end.x
			else: p.y=end.y+.092
		if p.y<heights[i]+.296:
			# A dangling end may rest on the guide horns of the lower
			# tail. Evaluate this only in the last few centimetres.
			for j in range(1,sequences[0].y+1):
				var lower=positions[j]
				if lower.y>heights[i]+.183: continue
				if absf(lower.z-p.z)<pitch*.72 and absf(lower.x-p.x)<width*.85:
					floor_limit=maxf(floor_limit,lower.y+horn+.039)
	if p.x*side-lane<width*.894:
		for hub in rims:
			var dy=p.y-hub.y
			var dz=p.z-hub.x
			# The last loaded wheel presses the pads into the earth. If
			# both limits meet, allow contact beneath it instead of
			# forcing the pins apart on either side of the tread patch.
			if dy<-.61*hub.z and absf(dz)<hub.z*.77:
				var underside=hub.y-sqrt(maxf(.0,hub.z*hub.z-dz*dz))
				if underside<floor_limit+.017:
					floor_limit=minf(floor_limit,maxf(heights[i]-.045,underside))
					p.y=minf(p.y,underside)
					continue
			var sq=dy*dy+dz*dz
			if sq>hub.z*hub.z: continue
			var radial=hub.z/sqrt(maxf(.000001,sq))
			var outer=lane+width*.894-p.x*side
			if outer<hub.z-sqrt(sq):
				p.x+=outer*side
			else:
				p.y=hub.y+dy*radial
				p.z=hub.x+dz*radial
	p.y=maxf(floor_limit,p.y)
	positions[i]=p

# A run from the last road wheel over the guide. Only the changed
# section leaves the shader path. Keep a lower tail, a return over
# the raised wheel and, on a second split, a completely loose piece.
func begin(pile,field,head:float,sign_x:float,initial:PackedVector3Array,
		wheels:PackedVector3Array,breadth:float,step:float,seed_value:int,break_twice:bool):
	home=pile
	terrain=field
	side=sign_x
	direction=head
	pitch=step
	width=breadth
	rims=wheels
	lane=absf(initial[0].x)
	tick=0
	taps=0
	last_tap=-80
	settled=false
	hit=Vector3.INF
	var rng=RandomNumberGenerator.new()
	rng.seed=seed_value
	var count=initial.size()-1
	var outer=0
	for i in count:
		if initial[i].z*head>initial[outer].z*head: outer=i
	first=clampi(outer+rng.randi_range(-4,2),4,count-4)
	last=first
	if break_twice:
		first=clampi(outer-rng.randi_range(1,3),3,count-6)
		last=clampi(first+rng.randi_range(3,6),first+3,count-3)
	sequences.clear()
	positions.clear()
	for pair in [Vector2i(0,first),Vector2i(first,last),Vector2i(last,count)]:
		if pair.y<=pair.x: continue
		var base=positions.size()
		positions.append_array(initial.slice(pair.x,pair.y+1))
		sequences.append(Vector3i(base,positions.size()-1,pair.x))
	n=positions.size()
	rail_start=sequences[-1].x
	floor_y.resize(n)
	heights.resize(n)
	lean.resize(n)
	sampled.resize(n)
	fixed.resize(n)
	fixed.fill(0)
	axes.resize(n)
	axes.fill(Vector3.RIGHT)
	fixed[0]=1
	fixed[n-1]=1
	previous=positions.duplicate()
	var throw=rng.randf_range(.64,1.31)
	var pull=rng.randf_range(.29,2.8)
	for j in sequences.size():
		var line=sequences[j]
		var loose=j>0 and j<sequences.size()-1
		var drift=Vector3(side*rng.randf_range(2.14,3.7),rng.randf_range(1.87,3.42),head*rng.randf_range(1.17,2.83))
		var centre=positions[(line.x+line.y)/2]
		var spin=Vector3(head*3.7,rng.randf_range(-1.72,1.72),side*1.63)
		for i in range(line.x,line.y+1):
			_scan(i,true)
			if fixed[i]: continue
			var t=float(i-line.x)/(line.y-line.x)
			var v=drift+spin.cross(positions[i]-centre)
			if j==0: v=Vector3(side*throw*t,.381*t,head*1.7)*t
			elif not loose: v=Vector3(side*pull*1.41,.29,head*1.53)*(1.-t)
			previous[i]-=v*STEP

func _solve(line:Vector3i,flip:bool):
	# At each hinge, block angles that would fold two steel pads
	# through one another. Do not turn an open run into an elastic cord.
	var start=line.x
	var end=line.y
	for i in range(start+1,end):
		var p=positions[i-1]
		var q=positions[i+1]
		var delta=q-p
		var length=delta.length()
		if length<pitch*1.876 and length>.000001:
			var correction=delta*((1.-pitch*1.876/length)*.41)
			if not fixed[i-1]: positions[i-1]+=correction
			if not fixed[i+1]: positions[i+1]-=correction
	for k in range(start,end):
		var a=k if not flip else end+start-1-k
		var b=a+1
		var d=positions[b]-positions[a]
		var w=1. if fixed[a] or fixed[b] else .5
		var shift=d*(w*(1.-pitch/maxf(d.length(),.00001)))
		if not fixed[a]: positions[a]+=shift
		if not fixed[b]: positions[b]-=shift

# A steel pin lets the neighbouring pads fold in one direction.
# Recover each piece's in-plane turn from angular momentum around
# its anchor or free centroid. Reject a sideways fan at the joints.
func _turn(line:Vector3i):
	var mid=Vector3.ZERO
	var anchored=fixed[line.x] or fixed[line.y]
	if anchored:
		mid=positions[line.x if fixed[line.x] else line.y]
	else:
		for i in range(line.x,line.y+1): mid+=positions[i]
		mid/=float(line.y-line.x+1)
	var moment=.0
	var inertia=.0
	for i in range(line.x,line.y+1):
		var p=positions[i]-mid
		var speed=positions[i]-previous[i]
		moment+=p.z*speed.x-p.x*speed.z
		inertia+=p.x*p.x+p.z*p.z
	var yaw=atan2(-axes[line.x].z,axes[line.x].x)
	var limit=.038 if anchored else .074
	yaw+=clampf(moment/maxf(inertia,.076),-limit,limit)
	if anchored:
		var stop=.106 if fixed[line.y] else .376
		yaw=clampf(yaw,-stop,stop)
	var axis=Vector3(cos(yaw),.0,-sin(yaw))
	for i in range(line.x,line.y+1):
		axes[i]=axis
		if not fixed[i]:
			var error=axis.dot(positions[i]-mid)
			positions[i]-=axis*(error*.917)

# A reversed shoe rests on its inward tooth. Let the panel
# rocker lift one or both of the joining pins as the angle changes.
func _pads(line:Vector3i):
	var reach=.014
	for j in range(line.x,line.y):
		var t=positions[j].direction_to(positions[j+1])*direction
		var next=t.z*axes[j].x-t.x*axes[j].z
		var point=maxf(.012,maxf(.043*next,-horn*next))
		floor_y[j]=heights[j]+maxf(reach,point)
		reach=point
	floor_y[line.y]=heights[line.y]+reach

func _step():
	tick+=1
	for i in range(1,n-1):
		var p=positions[i]
		var v=p-previous[i]
		var rub=tick>2 and p.y<=floor_y[i]+.005
		if rub:
			if v.y<-.02 and tick-last_tap>=9:
				last_tap=tick
				taps+=1
				hit=p
				slide=v/STEP
			v.y=maxf(.0,-v.y*.187)
			v*=.693
		else: v*=.987
		previous[i]=p
		positions[i]=p+v+Vector3.DOWN*(10.7*STEP*STEP)
		_scan(i)
	for line in sequences:
		_turn(line)
		_pads(line)
	for j in 5:
		for line in sequences: _solve(line,bool(j%2))
		for i in range(1,n-1): _block(i)
	if tick>=LIMIT:
		settled=true
		for i in range(1,n-1): _scan(i,true)
		for line in sequences: _pads(line)
		for i in range(1,n-1): _block(i)

func advance(t:float):
	if settled: return
	var to=clampi(floori(t*HZ+.00001),0,LIMIT)
	while tick<to: _step()

func seat(changed=false):
	for i in range(1,n-1):
		var before=heights[i]
		_scan(i,true)
		changed=changed or absf(heights[i]-before)>.0001
		var drop=(heights[i]-before)*(1.-smoothstep(.051,.284,positions[i].y-before))
		positions[i].y+=drop
		previous[i].y+=drop
	for line in sequences: _pads(line)
	if changed and settled:
		if sequences.size()==3:
			# Translate the entire unsupported length down to the new
			# ground before relaxing the individual hinges.
			var loose=sequences[1]
			var lift=INF
			for i in range(loose.x,loose.y+1): lift=minf(lift,positions[i].y-floor_y[i])
			if lift>.0:
				for i in range(loose.x,loose.y+1): positions[i].y-=lift
		for j in 18:
			for line in sequences: _solve(line,bool(j%2))
			if j in [5,11,17]:
				for i in range(1,n-1): _scan(i,true)
				for line in sequences: _pads(line)
			for i in range(1,n-1): _block(i)
		# Store the new horizontal locations, including any lateral
		# deflection at a hub. Repeated grade notices must not creep.
		for i in range(1,n-1): _scan(i,true)
		for line in sequences: _pads(line)

func pose(i:int):
	var a=positions[i]
	var b=positions[i+1]
	var t=(b-a).normalized()*direction
	var grade=.5*(lean[i]+lean[i+1])
	var weight=1.-smoothstep(.048,.452,(a.y+b.y-heights[i]-heights[i+1])*.5)
	var x=axes[i]+Vector3.UP*(grade*weight)
	var y=t.cross(x).normalized()
	if y.length_squared()<.5: y=t.cross(Vector3.UP).normalized()
	x=y.cross(t)
	return Transform3D(Basis(x,y,t),(a+b)*.5)
