extends SceneTree
# [FICTIONAL] Glazing remains registered across changes of mesh, independently
# of health state and the arrival or removal of chipped glass.
const Glass=preload("res://code/hamlet/glass.gd")
const Hamlet=preload("res://code/hamlet.gd")
const Book=preload("res://code/book.gd")
const ATLAS=[Vector4(.024,.018,.976,.982),Vector4(.004,.04,.996,.98),
	Vector4(.048,.024,.96,.96),Vector4(.0,.032,.96,.98),Vector4(.04,.036,.956,.98)]
var failures=0
var counted=0
var glass

func expect(condition,label):
	if not condition: failures+=1
	print("PASS " if condition else "FAIL ",label)

func height(p): return .007*p.x-.033*p.y-.228

func _initialize(): call_deferred("exercise")

func mesh_matches(key:String,section:String):
	var mesh=load("res://assets/structures/"+section+key+".res")
	var arrays=mesh.surface_get_arrays(0)
	var tags=arrays[Mesh.ARRAY_CUSTOM1]
	if not tags or tags.size()!=arrays[Mesh.ARRAY_VERTEX].size()*4: return false
	var points=arrays[Mesh.ARRAY_VERTEX]
	var uv=arrays[Mesh.ARRAY_TEX_UV]
	var seen={}
	var records=glass.frames[key]
	var groups=arrays[Mesh.ARRAY_TEX_UV2]
	var face=arrays[Mesh.ARRAY_INDEX]
	for i in points.size():
		var offset=i*4
		var index=tags[offset]-1
		var pane=roundi(groups[i].x)%16==12 and roundi(groups[i].y) in [1,6,15,16]
		if (index>=0)!=pane: return false
		if not pane: continue
		if index>=records.size(): return false
		var frame=records[index]
		var layout=frame.tag
		for j in 4:
			if tags[offset+j]!=layout[j]: return false
		var bounds=ATLAS[layout.w/16]
		var q=(uv[i]*Vector2(4,2)).posmod(1.)
		q=(q-Vector2(bounds.x,bounds.y))/Vector2(bounds.z-bounds.x,bounds.w-bounds.y)
		var world=frame.pose*Vector3(q.x,q.y,0.)
		if world.distance_to(points[i])>.00014: return false
		seen[index]=true
	for i in range(0,face.size(),3):
		var id=tags[face[i]*4]
		if not id: continue
		if id!=tags[face[i+1]*4] or id!=tags[face[i+2]*4]: return false
		counted+=1
	return seen.size()==records.size() if section!="open/" else not seen.is_empty()

func layouts():
	var valid=true
	var windows=0
	var panes=0
	var styles={}
	for key in glass.frames:
		for frame in glass.frames[key]:
			var tag=frame.tag
			windows+=1
			var total=0.
			styles[tag.w/16]=true
			for row in (2 if tag.y else tag.w%16):
				for column in (tag.z if tag.y==0 or row==0 else tag.w%16):
					var cell=Glass.cell(tag,row,column)
					panes+=1
					total+=cell.get_area()
					if cell.position.x<0. or cell.position.y<0. or cell.end.x>1.000001 or cell.end.y>1.000001: valid=false
			if absf(total-1.)>.00001: valid=false
		for section in ["","open/","loose/"]:
			if not mesh_matches(key,section):
				printerr("bad tags ",section,key)
				valid=false
	print("Frames ",windows,"  panes ",panes,"  triangles ",counted)
	expect(valid and windows==568 and panes==2074 and styles.size()==5,"all 63 mesh variants align in the five glazing layouts")
	expect(glass.facets.size()==16 and glass.facets.all(func(list): return list.size()==28),"448 matching polygon samples")

func contact_check(batch):
	if batch.count<1 or batch.count>Glass.MAX_CHIPS: return false
	if batch.verts.size()%3 or batch.verts.size()!=batch.motion.size()/4: return false
	var mesh=batch.bake()
	var a=mesh.surface_get_arrays(0)
	if a[Mesh.ARRAY_CUSTOM0]!=batch.pivot or a[Mesh.ARRAY_CUSTOM1]!=batch.motion: return false
	for i in batch.verts.size():
		var p=i*4
		var launch=Vector3(batch.pivot[p],batch.pivot[p+1],batch.pivot[p+2])
		var v=Vector3(batch.motion[p],batch.motion[p+1],batch.motion[p+2])
		var t=batch.pivot[p+3]
		var stop=launch+v*t-Vector3.UP*5.3*t*t
		if not stop.is_finite() or absf(stop.y-height(Vector2(stop.x,stop.z))-.009)>.004: return false
		if batch.offsets[i].x+t+1.15+batch.offsets[i].y>=Glass.HOLD: return false
		if batch.verts[i].distance_to(launch)>.62: return false
	return true

# Supply sub-pane samples to the optional SwiftShader test. These coordinates
# come from the CPU path that releases the physical chip drawings.
func shader_fixture():
	var fixture=[]
	var base=Vector3(-81.768,1.1,43.1)
	for key in glass.frames:
		for frame in glass.frames[key]:
			var tag=frame.tag
			var b=ATLAS[tag.w/16]
			for row in (2 if tag.y else tag.w%16):
				for column in (tag.z if tag.y==0 or row==0 else tag.w%16):
					var box=Glass.cell(tag,row,column)
					var i=fixture.size()
					var u=Vector2(.025+((i*183)%83)*.95/83.,.018+((i*17)%73)*.96/73.)
					var q=Vector2(b.x,b.y)+(box.position+u*box.size)*Vector2(b.z-b.x,b.w-b.y)
					var id=Glass.pane_seed(Glass.address(base),tag.x,row,column)
					fixture.append([tag.x,tag.y,tag.z,tag.w,q.x,q.y,base.x,base.z,u.x,u.y,Glass.sheet(id),Glass.degree(id,.561)])
			base.x+=.337
			base.z-=.295
	var file=FileAccess.open("res://.work/registered-panes.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(fixture))
	file.close()

func atlas_check():
	var bytes=FileAccess.get_file_as_bytes("res://assets/structures/fractures.dds")
	var stride=(bytes.size()-148)/16
	var good=0
	var total=0
	var worst=0.
	for i in 16:
		var offset=148+i*stride
		var m=Image.create_from_data(512,512,true,Image.FORMAT_BPTC_RGBA,bytes.slice(offset,offset+stride))
		if m.decompress()!=OK: continue
		for shard in glass.facets[i]:
			var at=Vector2.ZERO
			for point in shard.points: at+=point
			at*=512./shard.points.size()
			var diff=absf(m.get_pixelv(Vector2i(at)).r-shard.release)
			worst=maxf(diff,worst)
			total+=1
			if diff<.055: good+=1
	print("Release threshold close at ",good," of ",total," centres. Peak deviation ",worst)
	expect(total==448 and good==448,"decoded BC7 glass and loose polygon thresholds agree")

func neighborhood(site):
	var house=site.furnish("chapel",Vector2.ZERO,.0,.0)
	var size=house.mesh.get_meta("plot")
	var bounds=Rect2(-size*.5,size)
	var lot={node=house,key=421,car=false,breached=false,room=-10}
	var ledger=[bounds]
	site._lots.append(lot)
	site.obstacles.append(bounds)
	site.windows.prepare(site._material,1)
	var p=Vector2(-3.,bounds.position.y-1.94)
	expect(not site.impact(p,1.89,true,{}),"cosmetic wear does not rebuild navigation")
	var matched=0
	var ok=lot.has("panes") and site.windows.dirty and glass.active.is_empty()
	for f in glass.frames.chapel:
		var id=f.tag.x-1
		if lot.panes[id]==0: continue
		matched+=1
		if f.pose.basis.z.z>-.1: ok=false
		var shade=site.windows.image.get_pixel(id,lot.pane_row)
		if roundi(shade.r*255.)!=lot.panes[id]: ok=false
	expect(ok and matched>=1 and matched<10,"only facing windows near the disturbance change on quiet reveal")
	var before=lot.panes.duplicate()
	site.impact(Vector2(165.,165.),3.,false,{})
	expect(lot.panes==before and glass.active.is_empty(),"distant edits and quiet discoveries emit no chips")
	for k in 2: site.impact(p,1.89,false,{})
	site.windows.publish()
	site.windows.publish()
	expect(site.windows.registered==1 and site.windows.uploads==1 and before!=lot.panes,"several impacts combine into one upload on the same row")
	var old=lot.panes
	var drop=glass.gather(house,self,"chapel",.0,.61,1.,null,true,old,old)
	expect(not drop.count,"previously missing glass cannot drop again")
	var more=Vector2(3.8,bounds.position.y-1.94)
	site.impact(more,1.89,false,{})
	expect(not glass.active.is_empty() and lot.panes!=old,"visible secondary damage produces a shower on a fresh window")
	expect(lot.room==-10 and not lot.breached and site.obstacles==ledger and site._lots.size()==1,"structure, entrance and bounds remain intact")
	# Dynamic Sandbox streets can create more lots than the field started with.
	var prior=site.windows.image.get_data()
	var neighbor=site.furnish("chapel",Vector2(29.,.0),.0,.0)
	var extra={node=neighbor,key=422,car=false,breached=false,room=-11}
	var damaged=site.windows.receive(site,extra,p+Vector2(29.,.0),1.89,true)
	site.windows.publish()
	expect(damaged>0 and extra.pane_row==1 and site.windows.rows.get_height()==2 and
		site.windows.image.get_data().slice(0,prior.size())==prior,"Window texture grows on a new plot without erasing the original row")
	neighbor.free()
	site._lots.clear()
	site.obstacles.clear()
	glass.update(8.)
	house.free()

func exercise():
	Book.configure()
	var site=Hamlet.new()
	root.add_child(site)
	site._terrain=self
	site.footing.setup(self)
	site._material.shader=Hamlet.Masonry
	glass=site.glazing
	glass.prepare()
	layouts()
	atlas_check()
	shader_fixture()
	neighborhood(site)
	var house=site.furnish("station0",Vector2(6.456,-4.96),.39,.412)
	var origin=house.global_position
	var seed_id=Glass.address(origin)
	var drops=glass.gather(house,self,"station0",.0,.53,1.,null,false)
	var caught=glass.gather(house,self,"station0",.0,.53,1.)
	var after=glass.gather(house,self,"station0",.65,1.,1.)
	var again=glass.gather(house,self,"station0",.0,.53,1.,null,false)
	print("Chips landing on fixtures ",caught.platform_count)
	var properly=caught.count==drops.count and caught.platform_count>0 and after.platform_count==0
	for i in range(0,caught.pivot.size(),4):
		var t=caught.pivot[i+3]
		if t>drops.pivot[i+3]+.001: properly=false
		if t>=drops.pivot[i+3]: continue
		var p=Vector3(caught.pivot[i],caught.pivot[i+1],caught.pivot[i+2])
		var v=Vector3(caught.motion[i],caught.motion[i+1],caught.motion[i+2])
		var point=house.to_local(p+v*t-Vector3.UP*(5.3*t*t+.009))
		var x=floori(point.x*12.5+128.)
		var z=floori(point.z*12.5+128.)
		if absf(point.y-caught.top[x+z*256]*.01)>.0006: properly=false
	expect(properly,"sill or crate contact before bare ground, after yaw and translation")
	print("Middle and late chips ",drops.count," / ",after.count)
	expect(drops.verts==again.verts and drops.motion==again.motion,"repeatable geometry at identical positions")
	expect(contact_check(drops) and contact_check(after),"arc reaches a sloping ground sample with time to settle")
	expect(glass.gather(house,self,"station0",0.,1.,.03).count==0,"no early glass from unbuilt walls")
	var old=house.transform.affine_inverse()
	var intact=true
	for i in range(0,after.pivot.size(),4):
		var p=old*Vector3(after.pivot[i],after.pivot[i+1],after.pivot[i+2])
		if p.z<-.01: intact=false
	expect(intact and after.count>0,"late fragments originate on the retained side only")
	house.position.x+=1.5
	expect(Glass.address(house.global_position)!=seed_id and glass.gather(house,self,"station0",.0,.53,1.).verts!=drops.verts,"separate houses avoid identical patterns")
	house.hide()
	expect(glass.burst(site,house,self,1.,0.,1.)==0,"no animation from a hidden house")
	house.show()
	expect(glass.burst(site,house,self,1.,.51,.5)==0,"repair releases no fragments")
	var lens=Camera3D.new()
	site.add_child(lens)
	lens.current=true
	lens.position=Vector3(5.,8.,226.)
	expect(glass.burst(site,house,self,1.,0.,1.)==0,"no distant batches")
	lens.position=Vector3(5.,8.,30.)
	var sound=[]
	glass.heard.connect(func(at,t,n,landed,raised): sound.append([at,t,n,landed,raised]))
	var n=glass.burst(site,house,self,1.,0.,1.)
	expect(n>0 and n<=Glass.MAX_CHIPS and glass.active.size()==1,"close-up uses one limited batch")
	glass.update(1.)
	glass.update(1.)
	expect(glass.active.size()==1 and glass.active[0].node.global_transform==Transform3D.IDENTITY,"same clock holds world-space geometry still")
	expect(sound.size()==1 and sound[0][3]==false and sound[0][2]==n,"one sound at the start of the batch")
	var touch=glass.active[0].landing
	var end=glass.active[0].where
	glass.update(touch-.0001)
	expect(sound.size()==1,"landing sound waits for contact")
	glass.update(touch)
	glass.update(touch+.1)
	expect(sound.size()==2 and sound[1][0].is_equal_approx(end) and sound[1][3],"exactly one landing sound at the released fragment")
	for j in 24: glass.burst(site,house,self,touch+.1+j*.02,.0,.51)
	expect(glass.active.size()==Glass.LIMIT,"batch ceiling across repeated changes")
	glass.update(9.)
	expect(glass.active.is_empty(),"spent batches retire")
	site.free()
	print("END failures=",failures)
	quit(failures)
