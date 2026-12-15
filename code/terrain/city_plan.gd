extends RefCounted
# [FICTIONAL] Derive the crossing arms from this city's actual roads. A
# short courtyard, T and crossroads leave different markings and ramps.
# Put one junction record per 4 m near a junction in the existing network
# table. CPU height, drawn paving, footprints, shadow and rays agree.
const STRIDE=128
const CELLS=STRIDE*STRIDE
var table=PackedVector4Array()
var roads=[]
var crossings=PackedVector4Array()

func _road(a:Vector2,b:Vector2,r:float):
	var horizontal=absf(a.y-b.y)<.005
	if not horizontal and absf(a.x-b.x)>.005: return
	if a.distance_squared_to(b)<12.*12.: return
	var start=a.min(b)
	var end=a.max(b)
	roads.append({p=start,q=end,r=r,x=horizontal,length=start.distance_to(end),
		axis=Vector2.RIGHT if horizontal else Vector2.DOWN})

static func _arms(a:float,b:float,x:float) -> int:
	return (1 if x-a>10.5 else 0)|(2 if b-x>10.5 else 0)

static func _index(p:Vector2) -> int:
	var u=floori(p.x*.25)+64
	var v=floori(p.y*.25)+64
	if u<0 or v<0 or u>=STRIDE or v>=STRIDE: return -1
	return v*STRIDE+u

func _mark(p:Vector2,rx:float,ry:float,across:int,along:int):
	if p.length_squared()<38.*38. or maxf(absf(p.x),absf(p.y))>244.: return
	if across==0 or along==0 or (across!=3 and along!=3): return
	# Full and three-way crossings. Exclude short turns in the courts.
	var entry=Vector4(p.x,p.y,rx+4.*across,ry+4.*along)
	crossings.append(entry)
	var x=floori(p.x*.25)+64
	var y=floori(p.y*.25)+64
	for j in range(maxi(0,y-3),mini(STRIDE,y+4)):
		for i in range(maxi(0,x-3),mini(STRIDE,x+4)):
			var slot=j*STRIDE+i
			var old=table[slot]
			if old.z!=.0:
				var center=Vector2(i-64,j-64)*4.+Vector2.ONE*2.
				if center.distance_squared_to(p)>=center.distance_squared_to(Vector2(old.x,old.y)): continue
			table[slot]=entry

func prepare(spokes:PackedVector4Array,lanes:Array[PackedVector2Array]):
	table.resize(CELLS)
	for line in spokes: _road(Vector2(line.x,line.y),Vector2(line.z,line.w),3.5)
	for lane in lanes:
		for i in range(1,lane.size()): _road(lane[i-1],lane[i],2.7)
	for a in roads:
		if not a.x: continue
		for b in roads:
			if b.x: continue
			var p=Vector2(b.p.x,a.p.y)
			if p.x<a.p.x-.005 or p.x>a.q.x+.005 or p.y<b.p.y-.005 or p.y>b.q.y+.005: continue
			_mark(p,b.r,a.r,_arms(a.p.x,a.q.x,p.x),_arms(b.p.y,b.q.y,p.y))

func write(data:Image,base:int):
	for i in table.size():
		var v=table[i]
		if v.z==.0: continue
		var at=base+i
		data.set_pixel(at&255,at>>8,Color(v.x,v.y,v.z,v.w))

func at(p:Vector2) -> Vector4:
	var slot=_index(p)
	if slot<0: return Vector4.ZERO
	return table[slot]

# Mirror rs_crossing_ramp in relief.gdshaderinc. Between both wheel
# tracks and the pavement leave a short, almost flush landing.
func ramp(p:Vector2) -> float:
	var v=at(p)
	if v.z==.0: return .0
	var d=p-Vector2(v.x,v.y)
	var edge=d.abs()-Vector2(fmod(v.z,4.),fmod(v.w,4.))
	var value=.0
	if int(v.z*.25)&(1 if d.x<0. else 2):
		value=(1.-smoothstep(.965,1.763,absf(edge.x-2.02)))*(1.-smoothstep(.51,1.689,absf(edge.y)))
	if int(v.w*.25)&(1 if d.y<0. else 2):
		value=maxf(value,(1.-smoothstep(.965,1.763,absf(edge.y-2.02)))*(1.-smoothstep(.51,1.689,absf(edge.x))))
	return value
