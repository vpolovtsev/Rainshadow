extends SceneTree
# [FICTIONAL] Cosmetic mark anchors for ground vehicles only. Rasterise both
# sides to find painted fragments that are visible between the trim, window
# and stowage surfaces. These points never participate in a game calculation.
const OUT="res://.work/panels42/shaped/anchors.res"
const Fleet=preload("res://code/column.gd")
const Wear=preload("res://code/aftermath.gd")
const STEP=.0275
const WIDTH=200
const HEIGHT=70
const BASE=.64
const MID=WIDTH/2
const CELLS=WIDTH*HEIGHT
const DELTAS=[Vector2i(-5,0),Vector2i(5,0),Vector2i(0,-5),Vector2i(0,5),Vector2i(-3,3),
	Vector2i(3,-3),Vector2i(3,3),Vector2i(-3,-3),Vector2i(-8,0),Vector2i(8,0)]
var depth=PackedFloat32Array()
var group=PackedByteArray()
var joints=PackedByteArray()
var quality=PackedFloat32Array()
var previous=0
var total=0
var visible=0
var shifted=0.
var worst=0.

func _pixel(p:Vector3) -> Vector2:
	return Vector2(p.z/STEP+MID,(p.y-BASE)/STEP)

func _triangle(a:Vector3,b:Vector3,c:Vector3,weight:float,part:int):
	var p=_pixel(a)
	var q=_pixel(b)
	var r=_pixel(c)
	var low=p.min(q).min(r).ceil()
	var high=p.max(q).max(r).floor()
	if high.x<0 or high.y<0 or low.x>=WIDTH or low.y>=HEIGHT or low.x>high.x or low.y>high.y: return
	var f=(b-a).cross(c-a)
	var m=q-p
	var n=r-p
	var size=m.cross(n)
	if absf(size)<.000001: return
	var strength=weight*absf(f.normalized().x)
	var inv=1./size
	for y in range(maxi(0,int(low.y)),mini(HEIGHT,int(high.y)+1)):
		for z in range(maxi(0,int(low.x)),mini(WIDTH,int(high.x)+1)):
			var diff=Vector2(z,y)-p
			var u=diff.cross(n)*inv
			var v=m.cross(diff)*inv
			if minf(u,minf(v,1.-u-v))<-.000005: continue
			var x=a.x+(b.x-a.x)*u+(c.x-a.x)*v
			var id=z+y*WIDTH+(CELLS if x>0. else 0)
			if absf(x)>depth[id]:
				depth[id]=absf(x)
				quality[id]=strength
				group[id]=part

func _sides(mesh):
	depth.fill(0.)
	quality.fill(0.)
	for j in mesh.get_surface_count():
		var label=mesh.surface_get_material(j).resource_name
		var part=1 if label.ends_with("Upper") else (2 if label.ends_with("Tube") else 0)
		var weight=1. if label.begins_with("paint") else (.76 if label.begins_with("trim") else 0.)
		var a=mesh.surface_get_arrays(j)
		var p=a[Mesh.ARRAY_VERTEX]
		var t=a[Mesh.ARRAY_INDEX]
		for i in range(0,t.size(),3):
			_triangle(p[t[i]],p[t[i+1]],p[t[i+2]],weight,part)

# A broad sheet receives a better score than a narrow shiny rail in front
# of it. Retain one actual barycentric point per small projected cell.
func _anchors() -> PackedVector3Array:
	var rows=PackedVector3Array()
	joints=PackedByteArray()
	for side in 2:
		var offset=side*CELLS
		var bins={}
		var high=0.
		for y in range(6,HEIGHT-6):
			for z in range(9,WIDTH-9):
				var id=offset+y*WIDTH+z
				var base=quality[id]
				if base<.41 or depth[id]<.58: continue
				var sum=0.
				for d in DELTAS:
					var i=id+d.x+d.y*WIDTH
					sum+=quality[i]*(1.-smoothstep(.066,.22,absf(depth[id]-depth[i])))
				var strength=(.29*base+.071*sum)
				if strength<.29: continue
				high=maxf(high,strength)
				var cell=Vector2i(z/4,y/4)
				if not bins.has(cell) or bins[cell].w<strength:
					bins[cell]=Vector4(depth[id]*(-1. if side==0 else 1.),BASE+y*STEP,(z-MID)*STEP,strength)
		var threshold=high*.61
		var count=0
		for v in bins.values():
			if v.w<threshold: continue
			rows.append(Vector3(v.x,v.y,v.z))
			var q=_pixel(rows[-1]).round()
			joints.append(group[int(q.x)+WIDTH*int(q.y)+offset])
			count+=1
		if count<12:
			push_error("Too few panel anchors ",side," count ",count)
			return PackedVector3Array()
	return rows

func _observed(p:Vector3) -> bool:
	var q=_pixel(p).round()
	if q.x<0. or q.y<0. or q.x>=WIDTH or q.y>=HEIGHT: return false
	var id=int(q.x)+int(q.y)*WIDTH+(CELLS if p.x>0. else 0)
	return quality[id]>.40 and absf(depth[id]-absf(p.x))<.085

func _compare(mesh,key,half_width,sites):
	var damage=Wear.new()
	var old=damage._points(mesh)
	var unit={half_width=half_width}
	var e={air=false,id=0,kind=mini(9,key/10)}
	for i in 48:
		e.id=i*89+key
		for j in 4:
			var a=damage._patch(unit,e,old,0.,j)
			var b=damage._patch(unit,e,sites,0.,j)
			var first=Vector3(a.x,a.y,a.z)
			var second=Vector3(b.x,b.y,b.z)
			previous+=int(_observed(first))
			visible+=int(_observed(second))
			total+=1
			shifted+=first.distance_to(second)
			worst=maxf(worst,first.distance_to(second))

func _initialize():
	group.resize(CELLS*2)
	depth.resize(CELLS*2)
	quality.resize(CELLS*2)
	var fleet=Fleet.new()
	var result=Resource.new()
	result.set_meta("notice","[FICTIONAL] Art anchors for the side panels of the 24 mobile bodies")
	for series in [2,3,9,13,14,15]:
		for side in 4:
			var key=series*10+side
			var donor=Fleet.DONORS[series][side] if Fleet.DONORS.has(series) else key
			var mesh=fleet._mesh("body%d"%key)
			_sides(mesh)
			var points=_anchors()
			if points.is_empty():
				quit(1)
				return
			_compare(mesh,key,Fleet.GEAR[donor][0],points)
			print("Body ",key," sites ",points.size())
			result.set_meta("body%d"%key,points)
			if joints.has(1) or joints.has(2): result.set_meta("joints%d"%key,joints)
	print("Visible cosmetic marks ",previous," vs ",visible," of ",total," avg shift ",shifted/total," peak ",worst)
	var err=ResourceSaver.save(result,OUT,ResourceSaver.FLAG_COMPRESS)
	quit(0 if err==OK and visible==total else 1)
