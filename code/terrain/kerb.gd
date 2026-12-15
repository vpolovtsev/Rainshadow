extends RefCounted
# [FICTIONAL] Instanced lengths of kerb, paired inlets and street covers.
# The static batches never step. Only displaced stones and castings move.
const Foundry=preload("res://code/terrain/foundry.gd")
const Finish=preload("res://code/terrain/casting.gdshader")
const K=Foundry.Kind
const STEP=56.
static var SHRINK=Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*.0001),Vector3(0.,-12.,.0))
var groups={}
var counts=[0,0,0,0,0,0,0,0,0]
var moving={}
var disabled={}
static var bottoms={}
var cracks={}
var material=ShaderMaterial.new()
var field
var parent
var random=RandomNumberGenerator.new()
var changed=0
var extra=.0
var _access={}

func _entrances():
	for plot in parent.yards.plots:
		if plot.lines<=0: continue
		var half=plot.side*(plot.width*.5+.192)
		var throat=plot.p-plot.back*(plot.depth*.5-.06)
		var area=Rect2(throat-half,half*2.-plot.back*4.14).abs()
		var a=Vector2i((area.position/16.).floor())
		var b=Vector2i((area.end/16.).floor())
		for x in range(a.x,b.x+1):
			for z in range(a.y,b.y+1):
				var cell=Vector2i(x,z)
				if not _access.has(cell): _access[cell]=[]
				_access[cell].append(area)

func _dropped(p:Vector2) -> bool:
	for rect in _access.get(Vector2i((p/16.).floor()),[]):
		if rect.has_point(p): return true
	return false

func _group(point:Vector2,kind:int):
	var bin=Vector3i(floori(point.x/STEP),kind,floori(point.y/STEP))
	if groups.has(bin): return groups[bin]
	var anchor=Vector3((bin.x+.5)*STEP,.0,(bin.z+.5)*STEP)
	var view=MultiMeshInstance3D.new()
	var mm=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_custom_data=true
	mm.mesh=Foundry.shape(kind)
	view.multimesh=mm
	view.position=anchor
	view.name=["Kerbstones","Gullies","Hatches","Concrete","Slabs"][kind if kind<5 else (3 if kind&1 else 4)]
	view.material_override=material
	view.visibility_range_end=109. if kind!=K.COVER else 86.
	view.visibility_range_end_margin=7.
	parent.add_child(view)
	var g={mm=mm,kind=kind,base=anchor,view=view,coords=PackedVector3Array(),poses=[],paint=PackedColorArray(),bin=bin}
	groups[bin]=g
	return g

static func _extend(g):
	# Resize only on the first fragment and on reaching a power of two.
	var mm:MultiMesh=g.mm
	var n=mm.instance_count
	mm.visible_instance_count=-1
	mm.instance_count=maxi(8,n*2)
	for i in n:
		mm.set_instance_transform(i,g.poses[i])
		mm.set_instance_custom_data(i,g.paint[i])
	mm.visible_instance_count=n

func _place(p:Vector2,kind:int,pose:Transform3D,shade:Color,live=false) -> Dictionary:
	var g=_group(p,kind)
	var i=g.coords.size()
	var local=pose
	local.origin-=g.base
	g.coords.append(Vector3(p.x,pose.origin.y,p.y))
	if live:
		if i>=g.mm.instance_count: _extend(g)
		g.mm.set_instance_transform(i,local)
		g.mm.set_instance_custom_data(i,shade)
		g.mm.visible_instance_count=i+1
	g.poses.append(local)
	g.paint.append(shade)
	counts[kind]+=1
	return {g=g,i=i,local_pose=local} if live else {}

static func _v(p:Vector2,h:float) -> Vector3:
	return Vector3(p.x,h,p.y)

func _kerb(p:Vector2,axis:Vector2,length:float,left:float,right:float,flush:bool):
	var edge=Vector2(-axis.y,axis.x)
	var rise=random.randf_range(.009,.018)
	var h=(left+right)*.5+rise
	var x=_v(axis*length,right-left)
	var z=_v(edge,random.randf_range(-.038,.042))
	var pose=Transform3D(Basis(x,z.cross(x).normalized(),z),_v(p,h))
	var coat=Color(random.randf(),random.randf(),random.randf(),.0)
	if not flush: _place(p,K.CURB,pose,coat)

func _casting(p:Vector2,axis:Vector2,kind:int,flush=false):
	var z=Vector2(-axis.y,axis.x)
	var row=field.height(p)
	var reach=.28 if kind==K.COVER else .178
	var a=field.height(p+axis*.292)
	var b=field.height(p-axis*.292)
	var c=field.height(p+z*reach)
	var d=field.height(p-z*reach)
	if maxf(absf(a-b),absf(c-d))>.081: return
	var x3=_v(axis,(a-b)/.584)
	var z3=_v(z,(c-d)/(2.*reach))
	var h=maxf(row,maxf((a+b)*.5,(c+d)*.5))-.0035
	var pose=Transform3D(Basis(x3,z3.cross(x3).normalized(),z3).orthonormalized(),_v(p,h))
	var coat=Color(random.randf(),random.randf(),random.randf(),.0)
	if not flush: _place(p,kind,pose,coat)

func _length(plan,road,side:float):
	var axis:Vector2=road.axis*side
	var out=Vector2(-axis.y,axis.x)
	var begin:Vector2=road.p if side>0. else road.q
	var length:float=road.length
	var n=maxi(1,roundi(length/1.031))
	var span=length/n
	var last=INF
	var next_drain=14.+random.randf()*8.
	var next_cover=23.+random.randf()*21.
	var offset=road.r+.183
	for i in n:
		var distance=(i+.5)*span
		var center=begin+axis*distance
		if maxf(absf(center.x),absf(center.y))>265. or center.length_squared()<35.*35.:
			last=INF
			continue
		var p=center+out*offset
		var sample=p+out*.212
		var verge=field.verge(sample)
		# Let an intersecting road own its whole width. This test also
		# keeps the approaches to the command courtyards open.
		if verge<.269 or verge>.467:
			last=INF
			continue
		var step=axis*span*.5
		var left=last if is_finite(last) else field.height(sample-step)
		var right=field.height(sample+step)
		last=right
		# Flush driveways keep the public sidewalk but omit the proud
		# kerb units and drains immediately between the stall and road.
		# Preserve the seeded road survey, including all paint samples.
		# A private entrance must never move a public cover farther along.
		var flush=_dropped(p)
		_kerb(p,axis,span-.013,left,right,flush)
		if plan.ramp(sample)>.0: continue
		# Put a drain just beyond the landing where there is a channel.
		var t=plan.at(center)
		var delta=center-Vector2(t.x,t.y)
		var near=false
		if t.z>0.:
			var side_width=fmod(t.z if road.x else t.w,4.)
			var along=absf(axis.dot(delta))-side_width
			near=absf(along-5.814)<=.5*span
			if along<4.7: continue
		if near or distance>next_drain:
			var site=center+out*(road.r-.208)
			if field.verge(site)>-.408:
				_casting(site,axis,K.INLET,flush)
			next_drain=distance+random.randf_range(30.,47.)
		if distance>next_cover and side>0.:
			var shift=random.randf_range(.54,1.52)*(-1. if random.randf()<.5 else 1.)
			_casting(center+axis*.37+out*shift,axis,K.COVER)
			next_cover=distance+random.randf_range(37.,59.)

func setup(village):
	parent=village
	field=parent._terrain
	if not field.city: return
	for kind in K.size():
		if not bottoms.has(kind): _underside(kind)
	material.shader=Finish
	material.set_shader_parameter(&"deposits",field._surface.get_shader_parameter(&"photos"))
	material.set_shader_parameter(&"pigment",preload("res://assets/structures/stone.dds"))
	material.set_shader_parameter(&"relief",preload("res://assets/structures/relief.dds"))
	material.set_shader_parameter(&"granules",field._surface.get_shader_parameter(&"spoil_slope"))
	material.set_shader_parameter(&"fracture",preload("res://assets/structures/chips/mortar.dds"))
	material.set_shader_parameter(&"broken",preload("res://assets/structures/chips/grit.dds"))
	material.set_shader_parameter(&"winter",field._surface.get_shader_parameter(&"winter"))
	random.seed=parent._sim.cfg.seed*7123+23
	var plan=field.city
	_entrances()
	for road in plan.roads:
		_length(plan,road,1.)
		_length(plan,road,-1.)
	for g in groups.values():
		var mm:MultiMesh=g.mm
		mm.instance_count=g.poses.size()
		for i in mm.instance_count:
			mm.set_instance_transform(i,g.poses[i])
			mm.set_instance_custom_data(i,g.paint[i])
		# Keep authoritative transforms on the CPU. Hidden renderers and
		# inactive batches need no graphics readback during a second cut.

# A stone can bridge a lip but must touch it. Find a plane from opposite
# sides, then lower the underside until a corner or its middle bears weight.
func _seat(p:Vector2,axis:Vector2,width:float,depth:float,lift:float) -> Transform3D:
	var out=Vector2(-axis.y,axis.x)
	var a=axis*width*.43
	var b=out*depth*.428
	var center=field.height(p)
	var slope=Vector2((field.height(p+a)-field.height(p-a))/(.86*width),
		(field.height(p+b)-field.height(p-b))/(.856*depth)).limit_length(.996)
	var x=_v(axis,slope.x).normalized()
	var back=_v(out,slope.y)
	var basis=Basis(x,back.cross(x).normalized(),back).orthonormalized()
	var h=center
	# Find support under the middle and shoulders. Avoid perching on
	# an isolated spike at a single corner of the cut.
	var runner=center
	for u in [-.404,.0,.404]:
		for v in [-.409,.0,.409]:
			if u==.0 and v==.0: continue
			var arm=basis*Vector3(width*u,.0,depth*v)
			var touch=field.height(p+Vector2(arm.x,arm.z))-arm.y
			if touch>=h:
				runner=h
				h=touch
			elif touch>runner: runner=touch
	var embed=clampf((h-runner)*.78,.0,.167)
	return Transform3D(basis,_v(p,maxf(center,h-embed)+lift))

static func _key(g,i:int) -> Vector4i:
	return Vector4i(g.bin.x,g.bin.z,g.kind,i)

# Cache the contact samples before play. Reading a mesh back here on
# the first cut was stalling the renderer in the middle of the impact.
static func _underside(kind:int):
	var cells={}
	var data=Foundry.shape(kind).surface_get_arrays(0)
	for i in data[Mesh.ARRAY_VERTEX].size():
		if data[Mesh.ARRAY_TEX_UV2][i].x>5.5: continue
		var v=data[Mesh.ARRAY_VERTEX][i]
		if v.y>-.012: continue
		var key=Vector2i(floori(v.x*13.),floori(v.z*13.))
		if not cells.has(key) or cells[key].y>v.y: cells[key]=v
	bottoms[kind]=PackedVector3Array(cells.values())

func _contact(kind:int,pose:Transform3D) -> Transform3D:
	# The broken edge rarely follows its nominal rectangle. A cheap
	# collection of actual underside vertices catches a corner that
	# would otherwise leave a small gap after the second blast.
	var highest=Vector2.ZERO
	var high=-INF
	var rim=PackedVector3Array()
	for v in bottoms[kind]:
		var q=pose.basis*v
		var point=pose.origin+q
		var y=field.height(Vector2(point.x,point.z))-q.y
		rim.append(Vector3(q.x,y,q.z))
		if y>high:
			highest=Vector2(q.x,q.z)
			high=y
	if is_finite(high):
		var bury=[.081,.014,.022][kind] if kind<K.END else (.097 if kind&1 else .061)
		var second=-INF
		for q in rim:
			if highest.distance_squared_to(Vector2(q.x,q.z))>.034: second=maxf(second,q.y)
		var settle=minf(.115,maxf(.0,high-second-bury)*.63) if is_finite(second) else .0
		pose.origin.y=minf(pose.origin.y,high-bury-settle)
	return pose

func _relocate(g,i:int,source:Transform3D,end:Transform3D,born:float,strength:float):
	var id=_key(g,i)
	if born<.0 or strength<.086:
		g.poses[i]=end
		g.mm.set_instance_transform(i,end)
		moving.erase(id)
	else:
		var arc=(.085+strength*random.randf_range(.164,.472))
		moving[id]={g=g,i=i,a=source,b=end,born=born,arc=arc,kick=random.randf_range(-.586,.586)*strength,
			duration=.293+sqrt(arc)*.607}
	g.coords[i]=g.base+end.origin
	# An impact can move a fragment across its original batch boundary.
	# Keep the address stable, extending the lookup by the measured travel.
	extra=maxf(extra,maxf(absf(end.origin.x),absf(end.origin.z))-STEP*.5)
	changed+=1

func update(now:float):
	if moving.is_empty(): return
	for id in moving.keys():
		var job=moving[id]
		var t=clampf((now-job.born)/job.duration,.0,1.)
		if t>=1.:
			job.g.poses[job.i]=job.b
			job.g.mm.set_instance_transform(job.i,job.b)
			moving.erase(id)
			continue
		var pose:Transform3D=job.a.interpolate_with(job.b,t)
		var lift=4.*t*(1.-t)
		pose.origin.y+=job.arc*lift
		pose.basis*=Basis(Vector3.FORWARD,lift*job.kick)
		job.g.poses[job.i]=pose
		job.g.mm.set_instance_transform(job.i,pose)

func _chips(p:Vector2,h:float,axis:Vector2,kind:int,center:Vector2,r:float,born:float):
	var tile=kind==K.PAVING
	kind+=2*(absi(hash(p))%3)
	for s in [-1.,1.]:
		var side=axis*s
		var face=Vector2(-side.y,side.x)
		var start=p-side*(.251 if tile else .25)
		var power=1.-smoothstep(.19,1.38,start.distance_to(center)/r)
		var scale=random.randf_range(.423,.512)
		var depth=.913 if tile else .238
		var shove=start-center
		var thrust=shove.normalized().rotated(random.randf_range(-.471,.471))
		var target=start+thrust*power*random.randf_range(.33,1.34)
		var spin=side.rotated(random.randf_range(-.869,.869)*power)
		var source=Transform3D(Basis(_v(side,.0)*scale,Vector3.UP,_v(face,.0)),_v(start,h))
		var shape=_place(start,kind,source,Color(random.randf(),random.randf(),random.randf(),.84),true)
		var pose=_seat(target,spin,scale*.959,depth,.046 if tile else .094)
		pose.basis.x*=scale
		pose=_contact(kind,pose)
		pose.origin-=shape.g.base
		_relocate(shape.g,shape.i,shape.local_pose,pose,born,power)

func _split_slabs(center:Vector2,radius:float,born:float):
	# An intact walk is shaded by the ground. On first break, free
	# paired, solid fragments from the nearest row of the slab grid.
	var span=Vector2.ONE*(radius*1.29+.46)
	var low=Vector2i(((center-span)/1.026).floor())
	var high=Vector2i(((center+span)/1.026).floor())
	for y in range(low.y,high.y+1):
		for x in range(low.x,high.x+1):
			var cell=Vector2i(x,y)
			if cracks.has(cell): continue
			var point=(Vector2(cell)+Vector2.ONE*.5)*1.026
			var distance=point.distance_to(center)
			if distance>radius*1.15 or distance<radius*.342: continue
			var edge=field.verge(point)
			if edge<.612 or edge>1.765: continue
			var cut=field.cut_depth(point)
			if absf(cut)<.021: continue
			cracks[cell]=true
			var axis=Vector2.RIGHT if (x+y)&1 else Vector2.DOWN
			_chips(point,field.height(point)-cut,axis,K.PAVING,center,radius,born)

func _transform(g,i:int,center:Vector2,r:float,born:float):
	var id=_key(g,i)
	if disabled.has(id): return
	var at=g.coords[i]
	var p=Vector2(at.x,at.z)
	var distance=p.distance_to(center)
	if distance>r*1.536+.607: return
	var source:Transform3D=g.poses[i]
	var rest:Transform3D=moving[id].b if moving.has(id) else source
	var axis=Vector2(rest.basis.x.x,rest.basis.x.z).normalized()
	var width=rest.basis.x.length()
	var breadth=.283
	var lift=.092
	match g.kind:
		K.INLET:
			width=.671
			breadth=.432
			lift=.011
		K.COVER:
			width=.721
			breadth=.713
			lift=.009
		K.PAVING,K.FLAG,K.TILE:
			breadth=.913
			lift=.046
		K.END,K.NOTCH,K.CORNER:
			breadth=.235
	var step=axis*width*.442
	var power=1.-smoothstep(.156,1.325,distance/r)
	var bent=maxf(absf(field.cut_depth(p)),maxf(absf(field.cut_depth(p-step)),absf(field.cut_depth(p+step))))
	if bent<.023 and power<.14: return
	if g.kind==K.CURB and distance<r*.972 and random.randf()>.31:
		g.poses[i]=SHRINK
		g.mm.set_instance_transform(i,SHRINK)
		moving.erase(id)
		disabled[id]=true
		_chips(p,source.origin.y,axis,K.END,center,r,born)
		return
	var force=(p-center).normalized().rotated(random.randf_range(-.365,.365))
	var offset=power*random.randf_range(.368,1.728)
	var direction=axis.rotated(random.randf_range(-.723,.723)*power)
	var target=p+force*offset
	var pose=_seat(target,direction,width,breadth,lift)
	pose.basis.x*=rest.basis.x.length()
	pose=_contact(g.kind,pose)
	pose.origin-=g.base
	var color=g.paint[i]
	color.a=maxf(color.a,.213+.681*power)
	g.paint[i]=color
	g.mm.set_instance_custom_data(i,color)
	_relocate(g,i,source,pose,born,power)

func impact(center:Vector2,radius:float,born:float):
	if groups.is_empty() or radius<=.0: return
	random.seed=hash(center)+int(radius*6517.)+63
	# Snapshot counts before any split. A piece must never take two
	# independent displacements on the same click.
	var targets=[]
	var half=Vector2.ONE*(radius*1.55+maxf(3.,extra+.73))
	var lo=Vector2i(((center-half)/STEP).floor())
	var hi=Vector2i(((center+half)/STEP).floor())
	for x in range(lo.x,hi.x+1):
		for y in range(lo.y,hi.y+1):
			for kind in counts.size():
				var g=groups.get(Vector3i(x,kind,y))
				if g: targets.append([g,g.coords.size()])
	for pair in targets:
		var g=pair[0]
		for i in pair[1]:
			var v=g.coords[i]
			if center.distance_squared_to(Vector2(v.x,v.z))>pow(radius*1.54+.72,2.): continue
			_transform(g,i,center,radius,born)
	_split_slabs(center,radius,born)
