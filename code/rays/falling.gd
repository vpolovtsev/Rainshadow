extends RefCounted
# [FICTIONAL] Compact light blockers for falling walls. Sample the visible
# panel animation, including its per-building phase, on the presentation clock.
# Each view uses one box mesh shared across all active events in the valley.
const PATH="res://assets/structures/loose/shades.bin"
const STRIDE=20
const LIMIT=576
var shapes={}
var box_key=0

func open():
	var f=FileAccess.open(PATH, FileAccess.READ)
	if not f or f.get_32()!=1:
		push_error("Missing building shadow set. Run pipeline/hamlet/shadows.py.")
		return
	for i in f.get_32():
		var name=f.get_buffer(f.get_32()).get_string_from_ascii()
		var n=f.get_32()
		shapes[name]=f.get_buffer(n*STRIDE*4).to_float32_array()
	assert(f.get_position()==f.get_length())

func gather(scene,library,clock:float):
	if library.active.is_empty(): return
	if not box_key:
		if shapes.is_empty(): open()
		box_key=scene._surface(BoxMesh.new())
	var queue=[]
	for batch in library.active:
		if not is_instance_valid(batch.node) or not scene._near(batch.node): continue
		var distance=scene._eye.distance_to(batch.node.global_position)
		if distance>130. or not shapes.has(batch.key) or clock>=batch.until: continue
		queue.append({batch=batch,distance=distance})
	queue.sort_custom(func(a,b): return a.distance<b.distance)
	var left=LIMIT
	for entry in queue:
		var limit=252 if entry.distance<42. else (128 if entry.distance<85. else 54)
		left-=_place(scene,entry.batch.get("motion",library.moves),entry.batch,clock,mini(limit,left))
		if not left: return

# [FICTIONAL] Use a single shared shape for a bounded set of substantial
# landed pieces. A resting draw has one column, with grade-relative height.
func settled(scene,near:Array):
	if near.is_empty(): return
	if not box_key: box_key=scene._surface(BoxMesh.new())
	var left=262
	for node in near:
		if not is_instance_valid(node) or not scene._near(node): continue
		var distance=scene._eye.distance_to(node.global_position)
		if distance>=93.: continue
		var data=node.get_meta(&"deposit")
		if not data.settled: continue
		var key=node.mesh.resource_path.get_file().get_basename()
		if not shapes.has(key): continue
		var batch={key=key,node=node,graph=preload("res://code/sim/contacts.gd").fetch(key),
			started=.0,progress=1.,part=3,variant=0}
		left-=_place(scene,data.stored,batch,.0,mini(left,74 if distance<48. else 32))
		if not left: break

func _place(scene,film:Image,batch,clock:float,limit:int) -> int:
	var end=film.get_width()-1
	var frame=clampf((clock-batch.started)*50.,0.,end)
	var k=floori(frame)
	var next=mini(k+1,end)
	var w=frame-k
	var global=batch.node.global_transform
	var table:PackedFloat32Array=shapes[batch.key]
	var count=0
	var turns={}
	for i in range(0,table.size(),STRIDE):
		if batch.progress+.002<table[i+7]: continue
		var front=table[i+17]>.5
		if batch.part==1 and not front or batch.part==2 and front: continue
		var row=int(table[i+3])
		if batch.has("graph"):
			row=batch.graph.location.get(Vector3(table[i],table[i+1],table[i+2]),-1)
			if row<0: continue
		else: row=(row & ~31) + ((row+batch.variant) & 31)
		if not turns.has(row):
			var y=2*row
			var offset=film.get_pixel(k,y+1).lerp(film.get_pixel(next,y+1),w)
			if offset.a<=.001:
				turns[row]=null
			else:
				var q=film.get_pixel(k,y).lerp(film.get_pixel(next,y),w)
				var axes=Basis(Quaternion(q.r,q.g,q.b,q.a).normalized())
				if batch.has("graph"): axes=axes.scaled(Vector3(1.,maxf(.45,offset.a-1. if offset.a>1.01 else offset.a),1.))
				turns[row]=Transform3D(axes,Vector3(offset.r,offset.g,offset.b))
		if turns[row]==null: continue
		var motion:Transform3D=turns[row]
		var pivot=Vector3(table[i],table[i+1],table[i+2])
		var center=Vector3(table[i+4],table[i+5],table[i+6])
		var block=Basis(Vector3(table[i+8],table[i+9],table[i+10]),
			Vector3(table[i+11],table[i+12],table[i+13]),Vector3(table[i+14],table[i+15],table[i+16]))
		var pose=Transform3D(motion.basis*block, pivot+motion*center)
		if end==0 and film.get_pixel(0,row*2+1).a<=1.01:
			var point=global*pose.origin
			pose.origin.y+=scene._terrain.height(Vector2(point.x,point.z))-global.origin.y
		scene.instances.append({key=box_key,pose=global*pose,tint=scene.STONE,category=scene.HARD})
		count+=1
		if count>=limit: break
	return count
