extends RefCounted
# [FICTIONAL] The solver works in the frame of the damaged building.
# Frames live only for this release. One pair of rows belongs to one
# mesh fragment. Row 0 is rotation, row 1 displacement and settlement.
const COLUMNS=201
const GRID=25
const INTERVAL=.02
const PITCH=1.125

static func sample(graph,cut,pose:Transform3D,footing,progress:float,when:float):
	var p:Vector3=cut.hit
	var d:Vector3=cut.direction
	var interval=.506 if cut.get("key","")=="station5" else PITCH
	var data=PackedFloat32Array([graph.count,COLUMNS,GRID,interval,
		p.x,p.y,p.z,cut.strength,d.x,d.y,d.z,float(cut.seed&0xffffff),float(cut.whole),progress,.0,.0])
	data.append_array(cut.delay)
	data.append_array(PackedFloat32Array(Array(cut.remaining)))
	var start=data.size()
	data.resize(start+GRID*GRID)
	if footing:
		var corner=pose*Vector3(-(GRID-1)*.5*interval,.0,-(GRID-1)*.5*interval)
		for z in GRID:
			var at=corner+pose.basis.z*(z*interval)
			for x in GRID:
				# Include the existing pile below this batch, even after an
				# immediate second hit. Never sample the new pile itself.
				data[start+GRID*z+x]=footing.height_at(Vector2(at.x,at.z),when)-pose.origin.y
				at+=pose.basis.x*interval
	var resume:PackedFloat32Array=cut.get("resume",PackedFloat32Array())
	if not resume.is_empty():
		data[14]=resume.size()/12
		data.append_array(resume)
	return data

static func solve(graph,cut,data:PackedFloat32Array,portable=false) -> Image:
	if not portable and not "--script-ground" in OS.get_cmdline_user_args() and ClassDB.class_exists(&"RainshadowSurface"):
		var local=ClassDB.instantiate(&"RainshadowSurface")
		if local and local.has_method(&"fallen_panels"):
			var raw:PackedByteArray=local.fallen_panels(graph.raw,data.to_byte_array(),graph.shelves)
			if raw.size()==graph.count*COLUMNS*16:
				return Image.create_from_data(COLUMNS,graph.count*2,false,Image.FORMAT_RGBAH,raw)
	return _portable(graph,cut,data)

# Portable player fallback. Individual tumbling boxes collide against the
# sampled grade. Only the native solver couples neighbouring moving bodies.
static func _portable(graph,cut,data:PackedFloat32Array) -> Image:
	var image=Image.create(COLUMNS,graph.count*2,false,Image.FORMAT_RGBAH)
	image.fill(Color(0.,0.,0.,0.))
	var rng=RandomNumberGenerator.new()
	rng.seed=int(data[11])
	var base=16+graph.count*2
	var lean=Vector3.FORWARD.rotated(Vector3.UP,rng.randf_range(-PI,PI))
	var prior={}
	var ids:PackedInt32Array=cut.travel.duplicate()
	var start=base+GRID*GRID
	for j in int(data[14]):
		var at=start+j*12
		var id=int(data[at])
		ids.append(id)
		prior[id]=at
	for i in ids:
		if graph.properties[i*16+7]>data[13]+.003: continue
		var p:Vector3=graph.points[i]
		var r=p-cut.hit
		var mobile=clampf(1.-r.length()/(cut.strength*1.74+.61),.0,1.)
		var v=r.normalized()*mobile*rng.randf_range(2.7,5.62)+lean*(.39+p.y*.076)
		v+=cut.direction*(.46+mobile*2.53)
		v.y=clampf(v.y+rng.randf_range(.24,2.51)*mobile,-2.55,3.24)
		var axis=Vector3(rng.randf_range(-1.,1.),rng.randf_range(-1.,1.),rng.randf_range(-1.,1.)).normalized()
		var rate=rng.randf_range(.53,1.93)*(1.+2.67*mobile)
		var delay:float=cut.delay[i]
		var spin=.0
		var first=-1.
		var half:Vector3=graph.half[i].clampf(.042,1.31)
		var q=Quaternion.IDENTITY
		var pos=p
		var rest=Quaternion.IDENTITY
		var thick=1.
		if prior.has(i):
			var t=prior[i]
			rest=Quaternion(data[t+1],data[t+2],data[t+3],data[t+4]).normalized()
			pos+=Vector3(data[t+5],data[t+6],data[t+7])
			thick=data[t+8]
			q=rest
			delay=.0
			v=Vector3(data[t+9],data[t+10],data[t+11])+(pos-cut.hit).normalized()*.619
		for k in COLUMNS:
			var t=INTERVAL*k
			if t>delay:
				var dt=minf(t-delay,INTERVAL)
				v.y-=13.18*dt
				pos+=v*dt
				spin+=rate*dt
				q=Quaternion(axis,spin)*rest
				var grid=Vector2(pos.x,pos.z)/data[3]+Vector2.ONE*((GRID-1)*.5)
				grid=grid.clampf(.0,GRID-1.001)
				var id=base+int(grid.x)+int(grid.y)*GRID
				var lo=lerpf(data[id],data[id+1],fmod(grid.x,1.))
				var hi=lerpf(data[id+GRID],data[id+GRID+1],fmod(grid.x,1.))
				var grade=lerpf(lo,hi,fmod(grid.y,1.))
				var slab=graph.seat(pos,cut.remaining,maxf(.13,-v.y*.023))
				if slab>=0: grade=maxf(grade,(slab>>16)/1024.)
				var radius=half.dot((q.inverse()*Vector3.UP).abs())*.651+.03
				radius*=thick if first<0 else minf(thick,1.-.51*clampf((t-first)*3.87,.0,1.))
				if pos.y-grade<radius:
					if first<0: first=t
					pos.y=grade+radius
					v.y=absf(v.y)*.218
					v*=.79
					rate*=.83
			var move=pos-p
			var settle=thick if first<0 else minf(thick,.986-.51*clampf((t-first)*3.87,.0,1.))
			image.set_pixel(k,i*2,Color(q.x,q.y,q.z,q.w))
			image.set_pixel(k,i*2+1,Color(move.x,move.y,move.z,settle))
	return image
