extends SceneTree
# [FICTIONAL] Snow ownership, climate changes, building stages and the
# independent release and reset of two halves at the same world origin.
const Roof=preload("res://code/hamlet/winter.gd")
var errors=0

class Carrier:
	signal released(batch,film)
	var material=ShaderMaterial.new()

func expect(ok,label):
	if not ok: errors+=1
	print("PASS " if ok else "FAIL ",label)

func _initialize(): call_deferred("exercise")

func survey():
	var counts=Vector2i.ZERO
	var indices=Vector3i.ZERO
	var normal=true
	for key in Roof.KEYS:
		var mesh=Roof.read(key)
		if mesh==null:
			normal=false
			continue
		var n=mesh.surface_get_array_len(0)
		var k=mesh.surface_get_array_index_len(0)
		var levels=mesh.get_meta(&"survey_indices")
		indices+=levels
		normal=normal and levels.x==k and levels.y<k and levels.z<levels.y and levels.z>250
		var data=mesh.surface_get_arrays(0)
		var tags=data[Mesh.ARRAY_CUSTOM0]
		var lift=data[Mesh.ARRAY_CUSTOM1]
		var side=data[Mesh.ARRAY_TEX_UV2]
		var face=data[Mesh.ARRAY_INDEX]
		var centers={}
		var front=false
		var back=false
		var panel=load("res://assets/structures/loose/"+key+".res")
		var pivots=panel.surface_get_arrays(0)[Mesh.ARRAY_CUSTOM0]
		for i in range(0,pivots.size(),4):
			centers[Vector4(pivots[i],pivots[i+1],pivots[i+2],pivots[i+3])]=true
		normal=normal and k>1200 and k%3==0 and n>=1000 and tags.size()==4*n and lift.size()==4*n
		for j in n:
			var id=j*4
			var point=Vector4(tags[id],tags[id+1],tags[id+2],tags[id+3])
			if not centers.has(point) or not point.is_finite(): normal=false
			if side[j].x>.5: front=true
			else: back=true
		for j in range(0,face.size(),3):
			var a=face[j]
			for i in [face[j+1],face[j+2]]:
				if side[i].x!=side[a].x or tags[i*4+3]!=tags[a*4+3]: normal=false
		counts+=Vector2i(n,k)
		expect(front and back and normal,"Matching roof panels for "+key)
	expect(normal and Roof.KEYS.size()==21,"21 frozen roofs, total vertices and indices "+str(counts))
	expect(indices.z*3<indices.x*2 and indices.y*4<indices.x*3,"Medium and distant geometry "+str(indices))

# [FICTIONAL] Probe real release frames and sample the sloped test floor.
func height(p): return .031*p.x-.085*p.y

func dust():
	var puffs=preload("res://code/atmos/billows.gd").new()
	puffs.ground=self
	puffs.quality=2
	var panel=Carrier.new()
	panel.material.shader=Roof.CAP
	var skin=Roof.new()
	skin.bind(panel,null,3,1)
	var buf=FileAccess.get_file_as_bytes("res://assets/structures/loose/motion.bin")
	var frames=Image.create_from_data(141,1024,false,Image.FORMAT_RGBAH,buf)
	var total=0
	var checked=0
	var exact=true
	var replay=true
	for key in Roof.KEYS:
		var obj=MeshInstance3D.new()
		root.add_child(obj)
		obj.position=Vector3(67.,2.3,-15.)
		obj.rotation.y=.73
		skin.place(obj,key)
		var cover=obj.get_node("SnowCap")
		for part in [0,1,2]:
			var batch={part=part,variant=posmod(checked*13,32),started=3.42,progress=1.}
			var result=[]
			var identity=puffs.rng.state
			for take in 2:
				puffs.plumes.clear()
				puffs._shed(cover,batch,frames,14.)
				var points=[]
				for c in puffs.plumes:
					points.append([c.origin,c.flow,c.start,c.width,c.color])
					if c.flow.y>0.:
						var at=Vector2(c.origin.x,c.origin.z)
						exact=exact and is_equal_approx(c.origin.y,height(at)+.42)
					exact=exact and c.start>batch.started and c.start<batch.started+2.8 and c.color>3. and c.origin.is_finite()
				if take==0: result=points
				else: replay=replay and points==result
				replay=replay and puffs.rng.state==identity
			exact=exact and result.size()>=2 and result.size()<=12
			total+=result.size()
			checked+=1
			puffs.plumes.clear()
			batch.progress=.0
			puffs._shed(cover,batch,frames,14.)
			exact=exact and puffs.plumes.is_empty()
		obj.free()
		skin.profiles.clear()
	expect(exact and checked==63,"Settling snow aligns with the timed clip and terrain, "+str(total)+" clouds across 63 releases")
	expect(replay,"Replay restores every cloud and leaves the other wind cues alone")

# [FICTIONAL] A rising test pile acts independently from the later cut.
var cut=.0

func height_at(p:Vector2,when:float):
	return height(p)+.62*smoothstep(1.53,2.71,when)+cut

func loose():
	var stage=Node3D.new()
	root.add_child(stage)
	var fx=preload("res://code/atmos/billows.gd").new()
	fx.ground=self
	fx.quality=2
	var pool=fx.drift
	pool.bind(stage,self,null)
	expect(pool.pool.is_empty() and not stage.get_child_count(),"No additional draws in a warm field")
	var skin=Roof.new()
	var library=preload("res://code/hamlet/pieces.gd").new()
	library.prime("lodge")
	skin.bind(library,null,3,1)
	pool.bind(stage,self,skin.skin)
	var source=MeshInstance3D.new()
	stage.add_child(source)
	source.position=Vector3(-33.,2.03,12.)
	source.rotation.y=1.34
	skin.place(source,"lodge")
	var snow=source.get_node("SnowCap")
	var event={started=1.23,part=1,variant=14,progress=1.}
	var eye=source.position+Vector3.UP*4.
	var signature=[]
	var precise=true
	var replay=true
	var changed=0
	for take in 2:
		fx.clear()
		fx._shed(snow,event,library.moves,10.)
		var b=pool.pool[0]
		pool.draw(event.started,eye)
		var data=[]
		precise=precise and not b.node.visible and b.pieces.size()>28 and b.pieces.size()<=pool.CAP
		for chip in b.pieces:
			data.append([chip.from,chip.velocity,chip.start,chip.resting,chip.size])
			var first=pool.pose(chip,chip.start,b.origin)
			var mid=pool.pose(chip,chip.start+chip.span*.54,b.origin)
			var touch=pool.pose(chip,chip.start+chip.span,b.origin)
			var last=pool.pose(chip,chip.start+chip.span+chip.hop+.001,b.origin)
			var at=Vector2(chip.resting.x,chip.resting.z)
			var y=height_at(at,chip.start+chip.span+chip.hop)+chip.size.y*.29
			precise=precise and first.origin.is_equal_approx(chip.from-b.origin) and first.basis.determinant()>0.
			precise=precise and mid.origin.y>first.origin.lerp(touch.origin,.54).y
			precise=precise and touch.origin.distance_to(chip.contact-b.origin)<.001 and last.origin.distance_to(chip.resting-b.origin)<.001
			precise=precise and absf(last.origin.y+b.origin.y-y)<.001 and is_finite(chip.span)
		if take==0: signature=data
		else: replay=data==signature
		pool.draw(1.84,eye)
		var snapshot=b.mesh.buffer
		precise=precise and b.node.visible and b.mesh.visible_instance_count>0
		pool.draw(1.84,eye+Vector3.RIGHT*200.)
		precise=precise and not b.node.visible
		pool.draw(1.84,eye)
		precise=precise and b.node.visible and snapshot==b.mesh.buffer
		pool.draw(6.,eye)
		precise=precise and b.mesh.visible_instance_count==b.pieces.size()
		var original=b.pieces[0].resting.y
		cut=-.463
		pool.resettle(Vector2(eye.x,eye.z),4.,6.)
		pool.draw(6.,eye)
		if absf(b.pieces[0].resting.y-original-cut)<.001: changed+=1
		pool.draw(7.,eye)
		cut=.0
		pool.draw(7.+pool.HOLD,eye)
		precise=precise and not b.node.visible and not b.mesh.visible_instance_count and b.pieces.is_empty()
	expect(precise,"Loose crust has a continuous release, ballistic arc, skip, contact and held clock")
	expect(replay and changed==2,"Repeat %d pieces, settle on a rising pile and refit immediately to a held cut"%signature.size())
	fx.clear()
	for i in pool.LIMIT+3:
		event.started+=.17
		event.part=1+i%2
		fx._shed(snow,event,library.moves,12.)
	pool.draw(event.started+5.,eye)
	expect(pool.pool.size()==pool.LIMIT and pool.cursor==3 and pool.pool[2].first==event.started and is_equal_approx(pool.pool[3].first,event.started-.17*(pool.LIMIT-1)),"Bounded overlap and oldest group reuse")
	fx.level(0)
	var empty=true
	for b in pool.pool: empty=empty and b.pieces.is_empty() and not b.node.visible
	expect(empty,"Fast tier and reset discard all loose snow")
	stage.free()

func exercise():
	survey()
	dust()
	loose()
	var roof=Roof.new()
	var panel=Carrier.new()
	panel.material.shader=Roof.CAP
	var source=MeshInstance3D.new()
	root.add_child(source)
	roof.bind(panel,null,1,2)
	roof.place(source,"tin")
	expect(source.get_child_count()==0 and not roof.skin,"A clear summer has no extra draw or texture binding")
	roof.bind(panel,null,1,4)
	roof.place(source,"tin")
	var coat=source.get_node_or_null("SnowCap")
	expect(coat and is_equal_approx(roof.skin.get_shader_parameter(&"fall"),.72),"A tundra thaw keeps uneven cover")
	if not coat:
		source.free()
		quit(1)
		return
	var film=MeshInstance3D.new()
	source.add_child(film)
	var key=&"release_clock"
	var state=coat.get_instance_shader_parameter(key)
	expect(state==Vector4(roof.FUTURE,roof.FUTURE,.0,1.),"Whole roof before release")
	roof.stage(source,.52)
	expect(is_equal_approx(coat.get_instance_shader_parameter(key).w,.52),"Partial installation")
	roof.stage(source,1.)
	var batch={node=film,variant=19,started=1.125,part=1,progress=1.}
	panel.released.emit(batch,null)
	state=coat.get_instance_shader_parameter(key)
	expect(state==Vector4(1.125,roof.FUTURE,19.,1.),"Only the front starts")
	batch.part=2
	batch.started=1.375
	panel.released.emit(batch,null)
	state=coat.get_instance_shader_parameter(key)
	expect(state==Vector4(1.125,1.375,19.,1.),"Second loss cannot rewind the first")
	roof.repair(source)
	roof.open_front(source)
	expect(coat.get_instance_shader_parameter(key)==Vector4(-100.,roof.FUTURE,.0,1.),"Quiet cut hides the detached section")
	roof.repair(source)
	batch.part=0
	panel.released.emit(batch,null)
	expect(coat.get_instance_shader_parameter(key)==Vector4(1.375,1.375,19.,1.),"Both sides move together on complete loss")
	roof.repair(source)
	expect(coat.get_instance_shader_parameter(key)==Vector4(roof.FUTURE,roof.FUTURE,.0,1.),"Replay restores the entire roof")
	var elsewhere=Roof.new()
	var sample=Carrier.new()
	sample.material.shader=Roof.CAP
	elsewhere.bind(sample,null,3,0)
	expect(elsewhere.skin and elsewhere.skin.get_shader_parameter(&"fall")==1.,"Snow in a different landscape")
	source.free()
	print("END failures=",errors)
	quit(int(errors>0))
