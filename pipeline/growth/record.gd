extends SceneTree
# [FICTIONAL] Offline woodland study. Capture the actual F4 split, branch
# spring, leaf deposition and dust phases on the ground used by banks.gd.
const Growth=preload("res://code/growth.gd")
const Grove=preload("res://code/growth/stands.gd")
const Woods=preload("res://code/growth/tree_study.gd")
const Dust=preload("res://code/atmos/billows.gd")
const Land=preload("res://code/terrain.gd")
const DEST="res://.work/wood47/"
const CENTER=Vector2(96.,-96.)

func vector(p:Vector3): return [p.x,p.y,p.z]
func four(p:Vector4): return [p.x,p.y,p.z,p.w]
func tint(c:Color): return [c.r,c.g,c.b,c.a]
func matrix(t:Transform3D):
	var b=t.basis
	var p=t.origin
	return [b.x.x,b.x.y,b.x.z,.0,b.y.x,b.y.y,b.y.z,.0,b.z.x,b.z.y,b.z.z,.0,p.x,p.y,p.z,1.]

func _initialize(): call_deferred("export_study")

func weather(g):
	var noise=FastNoiseLite.new()
	noise.seed=17091^0x7aca
	noise.frequency=.025
	noise.fractal_octaves=4
	var tile=noise.get_seamless_image(320,320)
	assert(tile.save_png(DEST+"cloudlets.png")==OK)
	g.common.shader=Growth.Leaves
	g.common.set_shader_parameter("cloudlets",ImageTexture.create_from_image(tile))
	var atlas=FileAccess.get_file_as_bytes(Dust.PATH).decompress(Dust.STRIDE*Dust.LAYERS,FileAccess.COMPRESSION_DEFLATE)
	var data=FileAccess.open(DEST+"dust.rgba",FileAccess.WRITE)
	data.store_buffer(atlas.slice(0,Dust.STRIDE*24))
	data.close()
	for key in Grove.KINDS:
		var mesh=g.specimen(key)
		g.stands.models.append([mesh,mesh,mesh])

func floor_patch():
	var t=Land.new()
	t._bench.resize(4096)
	t._paving.resize(4096)
	t._gravel.resize(4096)
	t._contour=Image.create_empty(2048,2048,false,Image.FORMAT_RF)
	t._spoil=Image.create_from_data(Land.SPOIL_EDGE,Land.SPOIL_EDGE,false,Image.FORMAT_RG8,FileAccess.get_file_as_bytes(Land.DATA+"spoil.bin"))
	t._work_map=ImageTexture.create_from_image(t._stamp_table())
	return t

func litter(w,d):
	var leaves=[]
	var mm=w.Litter.packet(w.tree,w.land,leaves)
	for row in leaves:
		d.append(matrix(row[0])+tint(row[1])+tint(row[2]))
	return mm.mesh

func dust(plumes,now):
	var records=[]
	for c in plumes.plumes:
		var dt=now-c.start
		if dt<=.0 or dt>c.span: continue
		plumes._place(c,dt)
		records.append(vector(c.position)+[c.size.x,c.size.y]+tint(c.packet))
	return records

func export_study():
	var g=Growth.new()
	root.add_child(g)
	weather(g)
	var library={}
	var app={growth=g,atmos={effects={billows=Dust.new()}},gfx={quality=2}}
	var air=app.atmos.effects.billows
	air.quality=2
	var blade
	for k in Woods.ORDER.size():
		air.clear()
		var t=floor_patch()
		var w=Woods.new()
		root.add_child(w)
		w.prepare(app,t,CENTER,4.,.123,k)
		var p=w.tree
		t.stamp(CENTER,4.,.9)
		air.loft(t,CENTER,4.,.0)
		w.start(.0,false)
		var live={kind=p.kind,key=Grove.KINDS[p.kind],tree=p.tree,root=four(p.common),h=p.height,r=p.radius,
			pivot=four(p.shape),shade=tint(p.paint),start=matrix(p.planted),start_time=p.delay,
			impact=p.duration+p.delay,bed=four(p.bed),curve=four(p.curve),slope=four(p.slope),pieces=[],frames=[]}
		if p.tree: blade=litter(w,live.pieces)
		for frame in 265:
			var stamp=frame/60.
			w.update_at(stamp,Vector3.ZERO)
			live.frames.append({time=stamp,active=p.time>.0,arm=matrix(p.crown),foot=matrix(p.foot),
				pin=vector(p.anchor()),cut=vector(p.cut_end()),top=vector(p.top()),rock=[p.roll,p.recoil,p.time],
				air=dust(air,stamp)})
		library[live.key]=live
		print(live.key," time ",live.impact," land ",p.cut_end()," tip ",p.top()," pin ",p.anchor())
		w.free()
		t.free()
	var a=blade.surface_get_arrays(0)
	var v=[]
	for i in a[Mesh.ARRAY_VERTEX].size():
		var uv=a[Mesh.ARRAY_TEX_UV][i]
		v.append_array(vector(a[Mesh.ARRAY_VERTEX][i])+vector(a[Mesh.ARRAY_NORMAL][i])+[uv.x,uv.y])
	library.shard={vertices=v,indices=Array(a[Mesh.ARRAY_INDEX])}
	var f=FileAccess.open(DEST+"wood.json",FileAccess.WRITE)
	f.store_string(JSON.stringify(library))
	f.close()
	g.free()
	await process_frame
	quit()
