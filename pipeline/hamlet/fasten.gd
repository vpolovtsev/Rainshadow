extends SceneTree
# [FICTIONAL] Associate each connected entrance, chimney or roof fitting
# with its supporting wall/roof panel, without cutting a face in half.
const Graph=preload("res://code/sim/contacts.gd")
const SOURCE="res://assets/structures/fittings/"
const DEST="res://assets/structures/seams/"

func _initialize():
	var done=0
	for file in DirAccess.get_files_at(SOURCE):
		if not file.ends_with(".res"): continue
		if not bind(file):
			push_error("Incomplete exterior "+file)
			quit(1)
			return
		done+=1
	print("Fitted ",done," exterior sets")
	quit(0 if done==24 else 1)

func root_of(ids:PackedInt32Array,x:int):
	while x!=ids[x]:
		ids[x]=ids[ids[x]]
		x=ids[x]
	return x

func join(ids:PackedInt32Array,x:int,y:int):
	x=root_of(ids,x)
	y=root_of(ids,y)
	if x!=y: ids[maxi(x,y)]=mini(x,y)

func near(graph,space:AABB):
	# The foot of a lantern or a vent is more useful than its tip.
	var p=space.get_center()-Vector3.UP*space.size.y*.27
	var best=-1
	var cost=INF
	for i in graph.count:
		var at=graph.points[i]
		var half=graph.half[i]
		var gap=p.clamp(at-half,at+half).distance_squared_to(p)
		var d=gap+p.distance_squared_to(at)*.29
		d+=1.62*graph.properties[16*i+14]+1.63*graph.properties[16*i+13]
		if d<cost:
			cost=d
			best=i
	return best

func bind(file:String):
	var name=file.get_basename()
	var key=name.left(-1)
	var graph=Graph.fetch(key)
	var src=load(SOURCE+file)
	var a=src.surface_get_arrays(0)
	var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	var tri:PackedInt32Array=a[Mesh.ARRAY_INDEX]
	var owner=PackedInt32Array()
	owner.resize(v.size())
	var anchors={}
	for i in v.size():
		owner[i]=i
		var p=Vector3i((v[i]*1500.).round())
		if anchors.has(p): join(owner,i,anchors[p])
		else: anchors[p]=i
	for k in range(0,tri.size(),3):
		join(owner,tri[k],tri[k+1])
		join(owner,tri[k+1],tri[k+2])
	var boxes={}
	for i in v.size():
		var index=root_of(owner,i)
		owner[i]=index
		if boxes.has(index): boxes[index]=boxes[index].expand(v[i])
		else: boxes[index]=AABB(v[i],Vector3.ZERO)
	var mount={}
	for index in boxes: mount[index]=near(graph,boxes[index])
	var slot=PackedFloat32Array()
	var pivot=PackedFloat32Array()
	slot.resize(v.size())
	pivot.resize(v.size()*4)
	var used={}
	for j in v.size():
		var i=mount[owner[j]]
		var center=graph.points[i]
		slot[j]=i
		pivot[4*j]=center.x
		pivot[4*j+1]=center.y
		pivot[4*j+2]=center.z
		used[i]=true
	a[Mesh.ARRAY_CUSTOM0]=pivot
	a[Mesh.ARRAY_CUSTOM2]=slot
	var mesh=ArrayMesh.new()
	var flags=(Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)|(Mesh.ARRAY_CUSTOM_R_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,[],{},flags)
	var layers=mesh.get("_surfaces")
	layers[0].vertex_data=src.get("_surfaces")[0].vertex_data
	mesh.clear_surfaces()
	mesh.set("_surfaces",layers)
	mesh.set_meta(&"fitting","[FICTIONAL] "+name)
	if ResourceSaver.save(mesh,DEST+file,ResourceSaver.FLAG_COMPRESS)!=OK: return false
	var check=ResourceLoader.load(DEST+file,"ArrayMesh",ResourceLoader.CACHE_MODE_IGNORE)
	var b=check.surface_get_arrays(0)
	for channel in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_COLOR,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2,Mesh.ARRAY_CUSTOM0,Mesh.ARRAY_CUSTOM2,Mesh.ARRAY_INDEX]:
		if a[channel]!=b[channel]: return false
	print(name," ",boxes.size()," attachments on ",used.size()," supports")
	return true
