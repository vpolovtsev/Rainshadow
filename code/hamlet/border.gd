extends RefCounted
# [FICTIONAL] A boundary stays a single draw until an observed cut. Rebuild
# only the affected run from its original sections. Independent masks keep
# earlier cuts from growing back and distant changes from leaking into view.
const CHANNELS=[Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_COLOR,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2]
var vertices=PackedVector3Array()
var normals=PackedVector3Array()
var paint=PackedColorArray()
var uv=PackedVector2Array()
var finish=PackedVector2Array()
var indices=PackedInt32Array()

func _quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,axis:Vector3,shade:Color,layer:Vector2,offset:float):
	var first=vertices.size()
	var direction=(c-a).cross(b-a).normalized()
	if direction.length_squared()<.5: return
	var reverse=direction.dot(axis)<0.
	if reverse: direction=-direction
	vertices.append_array(PackedVector3Array([a,b,c,d]))
	for j in 4:
		paint.append(shade)
		normals.append(direction)
		finish.append(layer)
	var far=offset+a.distance_to(d)*.5
	uv.append_array(PackedVector2Array([Vector2(0.,offset),Vector2(a.distance_to(b)*.5,offset),
		Vector2(d.distance_to(c)*.5,far),Vector2(0.,far)]))
	for j in ([0,2,1,0,3,2] if reverse else [0,1,2,0,2,3]):
		indices.append(first+j)

# Each two-sided gate has an open walk between the leaves. A leaf uses
# only its own boards, rail and posts, including the original paint.
func _gate(data,mask,selection=null):
	var points=data[Mesh.ARRAY_VERTEX]
	var idx=data[Mesh.ARRAY_INDEX]
	var remap=PackedInt32Array()
	remap.resize(points.size())
	remap.fill(-1)
	var result=[]
	result.resize(Mesh.ARRAY_MAX)
	for k in CHANNELS:
		if data[k]!=null: result[k]=data[k].slice(0,0)
	for i in (range(0,idx.size(),3) if selection==null else selection):
		var x=points[idx[i]].x+points[idx[i+1]].x+points[idx[i+2]].x
		if not mask[int(x>0.)]: continue
		for j in range(i,i+3):
			var source=idx[j]
			if remap[source]<0:
				remap[source]=result[Mesh.ARRAY_VERTEX].size()
				for k in CHANNELS:
					if data[k]!=null: result[k].append(data[k][source])
			indices.append(remap[source])
	result[Mesh.ARRAY_INDEX]=indices
	return result

# Streets._border emits three pairs of vertices per station, plus the
# turned-down ends. Preserve those positions and chip the new edges.
func _course(data,mask,strip):
	var points=data[Mesh.ARRAY_VERTEX]
	var along=Vector3(strip.axis.x,0.,strip.axis.y)
	var lateral=Vector3(strip.axis.y,0.,-strip.axis.x)
	var layers=data[Mesh.ARRAY_TEX_UV2]
	var shades=data[Mesh.ARRAY_COLOR]
	var previous=[]
	for i in mask.size()+1:
		var before=i>0 and mask[i-1]==1
		var after=i<mask.size() and mask[i]==1
		if not before and not after: continue
		var j=(i+1)*6
		var ring=[points[j],points[j+1],points[j+3],points[j+5]]
		var edge=(before!=after)
		var broken=edge and i>0 and i<mask.size()
		var outward=along if before else -along
		if broken:
			# Mix broken coping with darker, freshly exposed returns.
			for k in [1,2]:
				var rough=.5+.5*sin(17.961*i+4.721*k+strip.a.x*.16+strip.a.y*.22)
				var loss=minf(strip.pitch*.29,.04+.18*rough)
				ring[k]-=outward*loss+Vector3.UP*minf(.24,.052+.82*loss)
		if before:
			for s in 3:
				var normal=[-lateral,Vector3.UP,lateral][s]
				_quad(previous[s],previous[s+1],ring[s+1],ring[s],normal,shades[j+s*2],
					layers[j+s*2],(i-1)*strip.pitch*.5)
		if edge:
			var shade=shades[j]*(.76 if broken else 1.)
			_quad(ring[0],ring[1],ring[2],ring[3],outward,shade,layers[j],.27)
		previous=ring
	return _surface()

func _surface():
	var result=[]
	result.resize(Mesh.ARRAY_MAX)
	result[Mesh.ARRAY_VERTEX]=vertices
	result[Mesh.ARRAY_NORMAL]=normals
	result[Mesh.ARRAY_TEX_UV]=uv
	result[Mesh.ARRAY_TEX_UV2]=finish
	result[Mesh.ARRAY_COLOR]=paint
	result[Mesh.ARRAY_INDEX]=indices
	return result

static func _original(wall):
	if not wall.has("original"): wall.original=wall.source.surface_get_arrays(0)
	return wall.original

func build(wall,mask:PackedByteArray) -> ArrayMesh:
	var data=_original(wall)
	var subset=_gate(data,mask) if wall.strip.opening>0. else _course(data,mask,wall.strip)
	return _wrap(subset)

static func _wrap(subset):
	var result=ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,subset)
	result.set_meta(&"street_surface",[subset[Mesh.ARRAY_VERTEX],subset[Mesh.ARRAY_INDEX]])
	return result

# [FICTIONAL] The two posts, long rails and planks of a gate leave
# independently. Split on the imported mesh's own material and board seams.
static func _boards(data,mask):
	var v=data[Mesh.ARRAY_VERTEX]
	var idx=data[Mesh.ARRAY_INDEX]
	var layers=data[Mesh.ARRAY_TEX_UV2]
	var groups={}
	for i in range(0,idx.size(),3):
		var a=v[idx[i]]
		var b=v[idx[i+1]]
		var c=v[idx[i+2]]
		var p=(a+b+c)/3.
		if not mask[int(p.x>0.)]: continue
		# The measurements match gate() in pipeline/hamlet/streets.py.
		var layer=roundi(layers[idx[i]].x)
		var group=0
		if layer not in [5,6]:
			group=int(absf(p.x)>2.85)
		elif maxf(absf(absf(a.x)-2.85),maxf(absf(absf(b.x)-2.85),absf(absf(c.x)-2.85)))>1.54:
			group=2+int(p.y>.53)
		else:
			var board=roundi((absf(p.x)-2.85)/.228)+6
			group=4+board
		if not groups.has(group): groups[group]=[]
		groups[group].append(i)
	var out=[]
	for k in groups:
		var mesh=_wrap(new()._gate(data,mask,groups[k]))
		out.append({mesh=mesh,trim=Vector2.ZERO,part=k})
	return out

# Split the course twice vertically and stagger the joints. Both layers
# share the same broken line. The formerly internal surfaces use raw stone.
func _block(data,base:int,s,span:Vector2,upper:bool):
	var v=data[Mesh.ARRAY_VERTEX]
	var normal=Vector3(s.axis.y,0.,-s.axis.x)
	var along=Vector3(s.axis.x,0.,s.axis.y)
	var color=data[Mesh.ARRAY_COLOR][base]
	var layer=Vector2(0.,17.)
	var stone=Vector2(4.,17.)
	var ends=[]
	for t in [span.x,span.y]:
		var low=v[base].lerp(v[base+6],t)+Vector3.UP*.17
		var top=v[base+1].lerp(v[base+7],t)
		var right=v[base+3].lerp(v[base+9],t)
		var bottom=v[base+5].lerp(v[base+11],t)+Vector3.UP*.17
		var key=low.dot(Vector3(3.879,0.,2.726))
		var mid=low.lerp(top,.46+.089*sin(key))
		var side=bottom.lerp(right,.47+.101*sin(key+.317))
		var skew=along*minf(.071,s.pitch*.08)*sin(key*3.62)*sin(PI*t)
		# Expose chipped corners along each interior face and vary the
		# width of the broken brick without opening a hole in the shell.
		var inward=1. if ends.is_empty() else -1.
		var inset=along*inward*minf(.075,s.pitch*(span.y-span.x)*.19)
		top+=inset*(.42+.41*cos(key*5.12))
		low+=inset*(.66+.29*sin(key*9.1))
		top+=normal*.032
		right-=normal*(.029+.025*cos(key*8.))
		side-=normal*.035
		low+=normal*.036
		bottom-=normal*.028
		mid+=skew
		side+=.61*skew
		ends.append([mid,top,right,side] if upper else [low,mid,side,bottom])
	var l=ends[0]
	var r=ends[1]
	for k in 4:
		var j=(k+1)%4
		var plane=[-normal,Vector3.UP,normal,Vector3.DOWN][k]
		var cap=k==1 or k==3
		_quad(l[k],l[j],r[j],r[k],plane,color*(.86 if cap else 1.),stone if cap else layer,0.)
	_quad(l[0],l[1],l[2],l[3],-along,color*.73,stone,0.)
	_quad(r[0],r[1],r[2],r[3],along,color*.75,stone,0.)
	return _wrap(_surface())

static func release(wall,bay:int,mask:PackedByteArray):
	var s=wall.strip
	var data=_original(wall)
	if s.opening>0.: return _boards(data,mask)
	if s.protection>=.8:
		return [{mesh=new().build(wall,mask),trim=Vector2(0.,1.),part=0}]
	var pieces=[]
	var base=(bay+1)*6
	var key=s.a.x*.47+s.a.y*1.129+bay*5.352
	for group in 2:
		var across=(3 if group==1 else 2) if s.pitch>.76 else (2 if s.pitch>.39 else 1)
		var left=0.
		for j in across:
			var right=1. if j==across-1 else (j+1.+.164*sin(key+j*3.112+group*1.163))/across
			var span=Vector2(left,right)
			var mesh=new()._block(data,base,s,span,group==1)
			pieces.append({mesh=mesh,trim=span if group==1 else Vector2.ZERO,part=group*3+j})
			left=right
	return pieces

