extends SceneTree
# [FICTIONAL] Test the drawn skin against the actual game triangles.
# Scenery damage has no effect on the structural, cover or income ledger.
const Hamlet=preload("res://code/hamlet.gd")
const Book=preload("res://code/book.gd")
const Finish=preload("res://code/hamlet/wall_losses.gd")
var haze=preload("res://code/atmos/billows.gd").new()
var town=Hamlet.new()
var store=town.chips
var failures=0
var bearings=0
var marks=0
var steady=0
var intact_faces=0
var particle_count=0
var lifted=0
var contact=0
var peak=.0
var rest_peak=.0

func _initialize(): call_deferred("exercise")
func height(v:Vector2): return .028*v.x+.017*v.y
func check(ok,what):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",what)

func _planes(mesh):
	var data=mesh.surface_get_arrays(0)
	var tags=data[Mesh.ARRAY_TEX_UV2]
	var v=data[Mesh.ARRAY_VERTEX]
	var i=data[Mesh.ARRAY_INDEX]
	var p=PackedVector3Array()
	for j in range(0,i.size(),3):
		var group=tags[i[j]].y
		if group<32. or group>=64.:continue
		for n in 3: p.append(v[i[j+n]])
	var plane=TriangleMesh.new()
	plane.create_from_faces(p)
	return plane

func _anchored(key):
	var whole=_planes(town._model(key))
	var retained=_planes(load("res://assets/structures/open/"+key+".res"))
	var ok=true
	var sides=[0,0]
	for spot in store.plans[key]:
		marks+=1
		sides[int(spot.back)]+=1
		var at:Transform3D=spot.at
		var n=at.basis.z.normalized()*.007
		if not at.basis.is_conformal() or at.basis.determinant()<=0.: return false
		if spot.tint.length_squared()<=.01 or spot.uv.z<=.0 or spot.uv.w>=.0: return false
		if spot.kind<0 or spot.kind>=5 or spot.side<0 or spot.side>=4: return false
		for i in 49:
			var radius=.0 if i==0 else (.453 if i<=16 else .866)
			var angle=i*TAU/(16. if i<=16 else 32.)
			var p=at*Vector3(cos(angle)*radius,sin(angle)*radius,.0)
			if not whole.intersect_segment(p+n,p-n) or (spot.back and not retained.intersect_segment(p+n,p-n)):
				if ok: print("Unsupported ",key," ",at.origin," ",p," on ",spot.kind)
				ok=false
			bearings+=1
	return ok and sides[0]>=2 and sides[1]>=1

func _scaled(mesh):
	# Test at 100x so that TriangleMesh's fixed vertex welding and
	# intersection tolerances do not swallow submillimetre fragments.
	var faces=mesh.get_faces()
	for j in faces.size(): faces[j]*=100.
	var result=TriangleMesh.new()
	result.create_from_faces(faces)
	return result

func _surface(k,mask:Image):
	var rim=_scaled(store.rims[k])
	var whole=_scaled(store.falling[k])
	var coverage=0
	var gaps=0
	var unfilled=0
	var ledge=Vector3(.0,.0,41.)
	for j in range(2,320,4):
		for i in range(2,320,4):
			var pixel=mask.get_pixel(k%4*320+i,k/4*320+j)
			if pixel.r<.5: continue
			var at=100.*Vector3((i+.5)/160.-1.,(j+.5)/160.-1.,.0)
			if not rim.intersect_segment(at+ledge,at-ledge): gaps+=1
			if not whole.intersect_segment(at+ledge,at-ledge): unfilled+=1
			coverage+=1
	if gaps>0 or unfilled>0:
		print("Rim ",k,"  missing ",gaps," at rest, ",unfilled," before motion of ",coverage)
	steady+=coverage-gaps
	intact_faces+=coverage-unfilled
	var data=store.falling[k].surface_get_arrays(0)[Mesh.ARRAY_CUSTOM0]
	for i in range(0,data.size(),4):
		var id=floori(data[i+3])
		if id>=store.pivots[k].size(): return false
		var q=store.pivots[k][id]
		if data[i]!=q.x or data[i+1]!=q.y or data[i+2]!=q.z or absf(data[i+3]-id-q.w)>.00002: return false
	particle_count+=store.pivots[k].size()
	return gaps==0 and unfilled==0 and coverage>600

func _place(key):
	var node=town.street_mesh(town._model(key))
	node.rotation.y=.71
	node.position=Vector3(2.,height(Vector2(2.,3.)),3.)
	return node

func _show(key):
	var node=_place(key)
	haze.clear()
	var spot=store.choose(node,0,null,.0,true)
	if not spot: return false
	var n=spot.at.basis.z.normalized()
	var aim=node.to_global(spot.at.origin+n*.823)
	var point=Vector2(aim.x,aim.z)
	var ok=true
	store.nearby(town,node,point,.719,true)
	ok=ok and store.active.is_empty() and store.marks(node).size()==1 and node.material_override==store.exposed
	var first=store.marks(node)[0]
	ok=ok and (first.spot.at.basis.z.normalized().dot(n)>.95)
	ok=ok and first.node.transform==first.spot.at and first.node.mesh==store.rims[first.art]
	for j in 5: store.nearby(town,node,point,2.1,true)
	ok=ok and store.marks(node).size()<=3 and store.active.is_empty()
	store.clear(node)
	ok=ok and haze.plumes.is_empty() and not store.marks(node) and node.material_override==town._material
	for variant in 3:
		var time=11.*(variant+1)
		haze.clear()
		store.apply(town,node,spot,0,false,time,false,variant)
		store.update(time)
		if store.active.size()!=1: return false
		var row=store.active[0]
		var batch=store.marks(node)[0]
		var frame=node.global_transform*spot.at
		var pivots=store.pivots[batch.art]
		ok=ok and row.parts==pivots.size() and not store.changed
		var chart=row.node.get_instance_shader_parameter(&"face_uv")
		ok=ok and chart!=null and absf(chart.x-spot.uv.x-fposmod(node.global_position.x*.3177,1.))<.000002
		ok=ok and row.node.get_instance_shader_parameter(&"face_tone")==spot.tint
		var shelf_count=0
		var hits=[]
		for i in row.parts:
			var q=pivots[i]
			var fields=store.times.get_pixel(i,row.row)
			var t=fields.a
			var p=frame*Vector3(q.x,q.y,.0)
			var speed=frame.basis*Vector3(fields.r,fields.g,fields.b)
			var at=p+speed*t-Vector3.UP*5.3*t*t
			var delay=.064*q.z+.043*Vector2(q.x,q.y).length()
			hits.append([at,time+t+delay])
			var y=height(Vector2(at.x,at.z))+q.w*frame.basis.y.length()
			if t<=.0 or t>1.941 or not at.is_finite() or at.y<y-.004: ok=false
			if at.y>y+.006:
				shelf_count+=1
			else:
				peak=maxf(peak,absf(at.y-y))
				contact+=1
			var rest=store.times.get_pixel(i,row.row+Finish.MAX_ACTIVE)
			var target=at+Vector3(speed.x*rest.r,rest.g*frame.basis.y.length(),speed.z*rest.r)
			if rest.r==.0:
				if rest.b!=.0 or rest.a!=.0 or absf(rest.g)>.0001: ok=false
				continue
			var slope=Vector3(-.028,1.,-.017).normalized()
			var intended=height(Vector2(target.x,target.z))+q.w*frame.basis.y.length()/slope.y
			var normal=(frame.basis*Vector3(-rest.b,1.,-rest.a)).normalized()
			if slope.distance_to(normal)>.00002: ok=false
			if absf(rest.r-(.142+.117*q.z)*.215)>.00001: ok=false
			rest_peak=maxf(rest_peak,absf(intended-target.y))
		ok=ok and shelf_count<=row.shelves
		ok=ok and haze.plumes.size()>=4 and haze.plumes.size()<=6
		for j in range(3,haze.plumes.size()):
			var match_one=false
			var puff=haze.plumes[j]
			for mark in hits:
				if absf(mark[1]-puff.start)<.0001 and mark[0].distance_to(puff.origin-Vector3.UP*.049)<.0002:
					match_one=true
					break
			ok=ok and match_one
		lifted+=shelf_count
		store.update(time)
		ok=ok and store.active[0].node==row.node and store.active[0].until==row.until
		store.update(time+7.)
		ok=ok and store.active.is_empty() and not row.node.visible and batch.node.visible
		store.clear(node)
	node.free()
	return ok

func _facility(key):
	var site=_place(key)
	var state=.0
	var ok=true
	for step in [[.0,0],[.142,1],[.42,2],[.58,3],[.76,1],[.57,3],[.45,2],[.22,1],[.0,0],[.82,1],[.0,0]]:
		var d=step[0]
		var opened=d>=.65
		site.mesh=load("res://assets/structures/open/"+key+".res") if opened else town._model(key)
		store.facility(town,site,d,state,true,.0)
		var rows=store.marks(site)
		if rows.size()!=step[1]:
			print("Loss count ",key," ",d," ",rows.size()," of ",step[1])
			ok=false
		for j in rows.size():
			if opened and not rows[j].spot.back: ok=false
			var address=site.get_instance_shader_parameter(store.CHANNELS[j])
			if address!=rows[j].address: ok=false
		if not store.active.is_empty(): ok=false
		state=d
	site.free()
	return ok

func _stress():
	var models=[]
	for j in 19:
		var node=_place("station0")
		models.append(node)
		store.apply(town,node,store.choose(node,0),0,false,61.)
	store.update(61.)
	var rows={}
	for a in store.active: rows[a.row]=true
	var ok=rows.size()==Finish.MAX_ACTIVE and store.active.size()==Finish.MAX_ACTIVE
	for node in models: node.free()
	store.update(61.)
	return ok and store.active.is_empty()

func exercise():
	root.add_child(town)
	town._material.shader=Hamlet.Masonry
	town.windows.prepare(town._material,1)
	town._terrain=self
	store.prepare(town._material)
	store.released.connect(haze.flake)
	var mask=Image.create_from_data(1280,1280,false,Image.FORMAT_RGBA8,FileAccess.get_file_as_bytes(Finish.DIR+"cuts.bin"))
	var ok=true
	for key in store.plans:
		ok=_anchored(key) and ok
	check(ok and marks==642,"%d socket centres and %d support rays on intact and surviving walls"%[marks,bearings])
	ok=true
	for k in 15: ok=_surface(k,mask) and ok
	check(ok and particle_count>1000,"15 meshes, %d open and %d pre-release samples, %d unique fragments"%[steady,intact_faces,particle_count])
	for key in store.plans:
		check(_show(key),"unseen edit, falling fragments, contact and rest on "+key)
	for j in 4: check(_facility("station%d"%j),"staged damage, wall loss and repair on site %d"%j)
	check(contact>2900 and peak<.004 and rest_peak<.00005,"%d ground, %d raised shelf, worst contact %.4f mm, rest %.4f mm"%[contact,lifted,peak*1000.,rest_peak*1000.])
	check(_stress(),"bounded active rows and immediate owner retirement")
	town.free()
	print("END failures=",failures)
	quit(int(failures>0))
