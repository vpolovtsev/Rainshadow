extends RefCounted
# [FICTIONAL] Lamp housings measured on the game art. Each row gives
# the centres of the two sockets, height and depth on the mesh. The last
# two figures describe the projected lens size. Neither side assumes a
# symmetric body. A raised deck has an extra pair of rear marker lights.
const HEAD=1
const SIGNAL=2
const SMALL=3
const TAIL=4
const BLINK=5
const BACKING=6
const DECK=7
static var library={}
var v=PackedVector3Array()
var n=PackedVector3Array()
var uv=PackedVector2Array()
var label=PackedVector2Array()
var stripe=PackedColorArray()
var ix=PackedInt32Array()
var front=PackedVector3Array()
var rear=PackedVector3Array()
var marks=[]
var lens_count=0

static func catalogue(key:int,donor:int):
	if not (donor in range(90,94) or donor in range(130,134) or donor in range(140,144)): return null
	var style=donor
	if key>=150 and donor in [92,93]: style=donor+100
	if not library.has(style):
		var profile=load("res://code/column/lenses.gd").new()
		library[style]=profile._make(style,donor)
	return library[style]

func _make(style:int,donor:int):
	match donor:
		90:
			_pair(HEAD,[-.605,.661,1.057,-2.26,.248,.174],false,.006,.014,.011)
			_pair(SIGNAL,[-.867,.919,1.068,-2.266,.109,.122])
			_tail([-.863,.77,.98,2.349,.181,.078])
		91:
			_pair(HEAD,[-.888,.886,1.432,-2.618,.191,.141],false,.472,.017)
			_pair(SIGNAL,[-1.049,1.049,1.434,-2.62,.062,.139],false,.472,.009)
			_tail([-.891,.891,.849,2.701,.182,.073])
		92:
			_pair(HEAD,[-.876,.900,1.265,-3.428,.204,.204],true,.099,.021)
			_pair(SIGNAL,[-.972,.996,.822,-3.526,.129,.129],true,.0,.012)
			_pair(SMALL,[-.781,.804,.822,-3.529,.208,.094],false,.0,.009)
			_tail([-.591,.610,.923,3.318,.239,.098])
			if style==192: _pair(DECK,[-1.044,1.044,1.328,3.524,.356,.093])
		93:
			_pair(HEAD,[-.788,.785,1.266,-2.902,.244,.244],true,.0,.018)
			_pair(SMALL,[-.835,.834,1.535,-2.874,.143,.143],true,.0,.011)
			_pair(SIGNAL,[-.913,.913,1.735,-2.852,.151,.063])
			_tail([-.954,.949,.968,3.076,.259,.118])
			if style==193: _pair(DECK,[-.842,.842,1.175,3.147,.356,.095])
		130:
			_pair(HEAD,[-.967,.967,1.343,-2.749,.139,.139],true,.0,.009)
			_pair(SIGNAL,[-1.093,1.093,1.415,-2.726,.054,.054],true)
			_set_rear(.886,1.206,2.745,[[.049,.0,TAIL],[-.049,.0,TAIL],[.145,.0,BLINK],[-.146,.0,BACKING]],.075,.075,true)
		131:
			_pair(HEAD,[-.811,.811,1.116,-2.561,.113,.113],true)
			_pair(SIGNAL,[-.991,.991,1.116,-2.506,.108,.108],true)
			_set_rear(.977,1.368,2.868,[[.0,.0,TAIL],[.0,.117,BLINK],[.0,-.117,BACKING]],.131,.071,false)
		132:
			_pair(HEAD,[-.758,.758,1.209,-2.405,.132,.132],true)
			_pair(SIGNAL,[-.97,.97,1.225,-2.258,.085,.085],true)
			_set_rear(.972,1.015,2.698,[[.0,.0,TAIL],[.0,.136,BLINK]],.105,.105,true)
			_pair(BACKING,[-.784,.784,.755,2.616,.093,.087])
		133:
			_pair(HEAD,[-.769,.769,1.451,-3.024,.121,.121],true)
			_pair(SIGNAL,[-1.024,1.024,1.498,-2.978,.111,.111],true)
			_pair(SMALL,[-.436,.436,1.389,-3.205,.123,.123],true)
			_set_rear(.918,1.831,2.929,[[.0,.0,TAIL],[.0,.143,BLINK],[.0,-.143,BACKING]],.103,.103,true)
		140:
			_pair(HEAD,[-.742,.742,.924,-3.89,.205,.205],true,.0,.012)
			_pair(SIGNAL,[-.962,.962,.924,-3.889,.139,.139],true)
			_tail([-.942,.942,.993,3.533,.373,.121])
		141:
			_pair(HEAD,[-1.032,1.032,1.331,-6.427,.378,.164])
			_pair(SIGNAL,[-.681,.681,1.331,-6.416,.142,.109])
			_tail([-1.103,1.103,1.341,5.628,.373,.121])
		142:
			_pair(HEAD,[-.852,.852,1.444,-4.009,.214,.214],true,.0,.013)
			_pair(SIGNAL,[-1.035,1.035,1.593,-3.983,.116,.116],true)
			_tail([-.938,.938,1.183,4.293,.373,.121])
		143:
			_pair(HEAD,[-.846,.846,.853,-5.112,.264,.14])
			_pair(SIGNAL,[-1.139,1.139,.853,-5.099,.142,.09])
			_pair(SMALL,[-1.075,1.075,3.114,-4.765,.135,.041])
			_tail([-.887,.887,1.064,4.665,.373,.121])
	var a=[]
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX]=v
	a[Mesh.ARRAY_NORMAL]=n
	a[Mesh.ARRAY_TEX_UV]=uv
	a[Mesh.ARRAY_TEX_UV2]=label
	a[Mesh.ARRAY_COLOR]=stripe
	a[Mesh.ARRAY_INDEX]=ix
	var result=ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	return {mesh=result,front=front,rear=rear,marks=marks,lamps=lens_count,style=style}

# Patrols have stacked or individually recessed lenses. Keep the
# reflecting marks on the physical lamps when changing direction.
func _set_rear(x:float,y:float,z:float,rows:Array,w:float,h:float,round_lens:bool):
	for i in 2:
		var side=1. if i else -1.
		var p=Vector3(side*x,y,z)
		rear.append(p+Vector3.BACK*.023)
		for row in rows:
			_lens(p+Vector3(side*row[0],row[1],.0),Vector2(w,h),row[2],i,round_lens,.0,.006,.0)

func _tail(row):
	var w=row[4]
	var center=Vector2(row[0],row[1])
	# Look along +z. The pale reverse section is always inboard.
	for i in 2:
		var s=1. if i else -1.
		var p=Vector3(center[i],row[2],row[3])
		var width=w*.49
		rear.append(p+Vector3.BACK*.029)
		_lens(p+Vector3.RIGHT*.021*s*w,Vector2(width,row[5]),TAIL,i,false,.0,.008,.0)
		_lens(p+Vector3.RIGHT*.389*s*w,Vector2(w*.191,row[5]),BLINK,i,false,.0,.006,.0)
		_lens(p-Vector3.RIGHT*.372*s*w,Vector2(w*.201,row[5]),BACKING,i,false,.0,.006,.0)

func _pair(kind,row,round_lens=false,rake=.0,bow=.009,taper=.0):
	for i in 2:
		var p=Vector3(row[i],row[2],row[3])
		if kind==HEAD: front.append(p+Vector3.FORWARD*(bow+.053))
		_lens(p,Vector2(row[4],row[5]),kind,i,round_lens,rake,bow,taper)

func _add(pos:Vector3,axis:Vector3,q:Vector2,key:Vector2,trim:Color):
	v.append(pos)
	n.append(axis)
	uv.append(q)
	label.append(key)
	stripe.append(trim)

func _triangle(a,b,c):
	var reverse=(v[b]-v[a]).cross(v[c]-v[a]).dot(n[a]+n[b]+n[c])>.0
	ix.append(a)
	ix.append(c if reverse else b)
	ix.append(b if reverse else c)

func _border(round_lens:bool,size:Vector2):
	var path=PackedVector2Array()
	var radius=minf(.016,minf(size.x,size.y)*.22)
	var ratio=Vector2.ONE if round_lens else Vector2(radius*2./size.x,radius*2./size.y)
	var steps=8 if round_lens else 3
	for corner in 4:
		var center=Vector2.from_angle((corner+.5)*PI*.5).sign()*(Vector2.ONE-ratio)
		if not round_lens:
			path.append(Vector2.from_angle(corner*PI*.5))
		for j in (steps if round_lens else steps+1):
			var theta=(corner+float(j)/steps)*PI*.5
			path.append(center+Vector2.from_angle(theta)*ratio)
	return path

func _lens(pos:Vector3,size:Vector2,kind:int,half:int,round_lens:bool,rake:float,bow:float,taper:float):
	var side=1. if half==1 else -1.
	var face=1. if kind>=TAIL else -1.
	var normal=Vector3(.0,-face*rake,face).normalized()
	var up=Vector3(.0,1.,rake)
	var radius=size*.5
	var path=_border(round_lens,size)
	var count=path.size()
	var key=Vector2(kind,half)
	var tint=Color(1. if round_lens else .0,.0,clampf(size.x/size.y*.25,.0,1.),1.)
	var base=v.size()
	marks.append([pos,kind,half,size])
	lens_count+=1
	# Three bands of curved glass, a silver retaining edge, a turned
	# dark rubber lip and a recessed skirt entering the original mesh.
	var band=.008 if kind==HEAD else .003
	var shape=[
		Vector4(.38,.38,bow*.855,.0),Vector4(.71,.71,bow*.496,.0),Vector4(1.,1.,.0,.0),
		Vector4(1.,1.,.0,.21),Vector4(1.+band/radius.x,1.+band/radius.y,.0019,.78),
		Vector4(1.+1.61*band/radius.x,1.+1.61*band/radius.y,-.0015,.027),
		Vector4(1.+2.*band/radius.x,1.+2.*band/radius.y,-.014,.008),
		Vector4(.99,.99,-.036,.014)]
	_add(pos+normal*(bow+.006),normal,Vector2.ZERO,key,tint)
	for j in shape.size():
		var profile:Vector4=shape[j]
		var start=v.size()
		var rim=j>=3
		for i in count:
			var q=path[i]
			var xy=q*radius*Vector2(profile.x,profile.y)
			if taper>0.: xy.x+=side*q.y*profile.y*taper
			var p=pos+normal*(profile.z+.006)+Vector3.RIGHT*xy.x+up*xy.y
			var slope=(Vector3.RIGHT*q.x/radius.x+up.normalized()*q.y/radius.y)
			var axis=(normal+slope*2.*bow*profile.x).normalized()
			if rim:
				var edge=q if round_lens else Vector2(q.x*smoothstep(.78,.96,absf(q.x)),q.y*smoothstep(.78,.96,absf(q.y)))
				var out=(Vector3.RIGHT*edge.x+up.normalized()*edge.y).normalized()
				axis=(normal+out*[-.41,.13,.74,4.,8.][j-3]).normalized()
				tint.g=profile.w
			_add(p,axis,Vector2(xy.x/radius.x,xy.y/radius.y),Vector2(.0,half) if rim else key,tint)
		for i in count:
			var a=start+i
			var b=start+(i+1)%count
			if j==0: _triangle(base,a,b)
			elif j!=3:
				_triangle(a-count,b-count,b)
				_triangle(a-count,b,a)
