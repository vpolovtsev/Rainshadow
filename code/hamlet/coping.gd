extends RefCounted
# [FICTIONAL] Scan placement along stepped walls and planted returns. Keep
# the decorative poses with their own bay during a break or later settling.
const Scans=preload("res://code/growth/scans.gd")
var material:ShaderMaterial

func _finish(winter:bool):
	if material: return
	material=ShaderMaterial.new()
	material.shader=preload("res://code/hamlet/coping.gdshader")
	Scans.bind(material)
	material.set_shader_parameter(&"frost",winter)

func stations(wall):
	var data=preload("res://code/hamlet/border.gd")._original(wall)
	var v:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
	var strip=wall.strip
	var stone=strip.protection<.8
	var per_bay=maxi(1,roundi(strip.pitch/.313)) if stone else 3
	var yaw=atan2(strip.axis.x,strip.axis.y)
	var poses=[]
	var rng=RandomNumberGenerator.new()
	rng.seed=hash(strip.a)+2279
	for i in strip.spans.size():
		var first=(i+1)*6
		var bed=(v[first]+v[first+5])*.5+Vector3.UP*.22
		var next=(v[first+6]+v[first+11])*.5+Vector3.UP*.22
		var cap=(v[first+1]+v[first+3])*.5
		var other=(v[first+7]+v[first+9])*.5
		for k in per_bay:
			var t=(k+rng.randf_range(.433,.567))/per_bay
			var root=bed.lerp(next,t)
			var top=cap.lerp(other,t)
			var basis:Basis
			if stone:
				root=top-Vector3.UP*rng.randf_range(.046,.095)
				basis=Basis.from_euler(Vector3(rng.randf_range(-.13,.13),yaw+rng.randf_range(-.23,.23),rng.randf_range(-.23,.23)))
				basis=basis.scaled_local(Vector3(rng.randf_range(.386,.486),rng.randf_range(.189,.307),strip.pitch/per_bay*1.11))
			else:
				var size=maxf(.45,top.y-root.y)
				var offset=[-.116,.097,-.024][(k+i)%3]
				root+=Vector3(strip.axis.y*offset,-.074,-strip.axis.x*offset)
				var tall=(size*rng.randf_range(1.19,1.48)+.15)/1.41
				basis=Basis(Vector3.UP,rng.randf()*TAU).scaled_local(Vector3(.84,tall,.698))
			poses.append([i,Transform3D(basis,root),Color(rng.randf(),0.,0.),t])
	return poses

func _layer(parent,name:String,poses:Array,first:float,last:float):
	var batch=parent.get_node_or_null(NodePath(name))
	if not batch:
		batch=MultiMeshInstance3D.new()
		batch.name=name
		batch.material_override=material
		batch.visibility_range_begin=first
		batch.visibility_range_end=last
		batch.extra_cull_margin=.14
		var mm=MultiMesh.new()
		mm.mesh=Scans.mesh(name)
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_custom_data=true
		mm.instance_count=poses.size()
		batch.multimesh=mm
		parent.add_child(batch)
	var draw=batch.multimesh
	for i in poses.size():
		draw.set_instance_transform(i,poses[i][1])
		draw.set_instance_custom_data(i,poses[i][2])
	draw.visible_instance_count=poses.size()

func place(parent,wall,mask:PackedByteArray,winter:bool,span=Vector2(0.,1.)):
	if wall.strip.opening>0. or span==Vector2.ZERO: return
	_finish(winter)
	if not wall.has("poses"): wall.poses=stations(wall)
	var shown=[]
	for item in wall.poses:
		if mask[item[0]] and item[3]>=span.x and item[3]<span.y: shown.append(item)
	if shown.is_empty(): return
	if wall.strip.protection<.8:
		_layer(parent,"stone_far",shown,0.,82.)
	else:
		# Only the low, distant silhouette uses the old continuous strip.
		# Near the lens the actual shrub branches surround each join.
		parent.set_meta("shrub",true)
		parent.visibility_range_begin=59.
		if parent.has_meta("downed_edge"): parent.layers=0
		var close=[]
		for item in shown:
			if item[3]>.33 and item[3]<.67: close.append(item)
		_layer(parent,"hedge",close,0.,9.)
		_layer(parent,"hedge_wood",shown,0.,85.)

