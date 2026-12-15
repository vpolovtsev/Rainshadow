extends RefCounted
# [FICTIONAL] The fracture exposes thin, heavy strips. The later shower
# contains leaf blades or needles which drift over the new bank.
const Paper=preload("res://code/growth/litter.gdshader")
const COLOUR=["42562b","445531","434b32","77863a","5a593d","858348","7a7139"]
static var sheet:Mesh
static var material:ShaderMaterial

static func shape()->Mesh:
	if sheet: return sheet
	# A folded blade with separate midrib, crumpled margins and underside.
	var v=PackedVector3Array()
	var uv=PackedVector2Array()
	var index=PackedInt32Array()
	for j in 6:
		var width=[.073,.336,.46,.422,.25,.043][j]
		for k in 3:
			var a=k-1
			var z=float(j)/5.-.5
			v.append(Vector3(a*width+.069*sin(j*1.3),(.094*abs(a)+.46*z*z+.037*cos(4.*j+a)),z))
			uv.append(Vector2(a,z))
			if j>0 and k>0:
				var i=v.size()-1
				index.append_array([i-4,i-1,i,i-4,i,i-3])
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=v
	arrays[Mesh.ARRAY_TEX_UV]=uv
	arrays[Mesh.ARRAY_INDEX]=index
	var paper=SurfaceTool.new()
	var src=ArrayMesh.new()
	src.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	paper.create_from(src,0)
	paper.generate_normals()
	sheet=paper.commit()
	material=ShaderMaterial.new()
	material.shader=Paper
	return sheet

static func packet(piece,field,copies=null):
	var thin=piece.kind==1 or piece.kind==2
	var rng=RandomNumberGenerator.new()
	rng.seed=roundi(100937.*piece.paint.r+7361.*piece.paint.b)+614*piece.kind
	var mm=MultiMesh.new()
	mm.mesh=shape()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_colors=true
	mm.use_custom_data=true
	var shards=clampi(roundi(piece.radius*43.),7,18)
	mm.instance_count=shards+(38 if thin else 29)
	var along=Vector2(piece.travel.x,piece.travel.z)
	var across=along.orthogonal()
	var leaf=Color(COLOUR[piece.kind])
	var pin=piece.start*piece.local_joint
	for k in mm.instance_count:
		var bark=k<shards
		var size=rng.randf_range(.54,1.38)
		var from:Vector3
		var drift:Vector2
		var tint:Color
		var span:Vector3
		var duration:float
		if bark:
			var h=clampf(piece.radius,.057,.351)
			from=pin+Vector3(rng.randf_range(-.6,.6),.14,rng.randf_range(-.6,.6))*h
			var slip=along.rotated(rng.randf_range(-2.6,2.6))
			drift=slip*size*(.21+2.9*h)
			duration=rng.randf_range(.39,.796)
			span=Vector3(.139,.071,.74)*h*size
			tint=Color("d29965").lerp(Color("755536"),rng.randf())
			tint.a=rng.randf_range(.012,.431)
		else:
			var start=piece.settle.lerp(piece.resting*(piece.local_joint+Vector3.UP*piece.length),rng.randf_range(.4,.94))
			var fan=across*rng.randf_range(-.096,.096)*piece.height
			var plane=Vector2(start.x,start.z)+fan
			from=Vector3(plane.x,field.height(plane)+rng.randf_range(.176,.69),plane.y)
			drift=along*rng.randf_range(-.18,.62)+across*(1. if fan.dot(across)>.0 else -1.)*rng.randf_range(.16,1.61)
			drift*=size
			duration=rng.randf_range(.93,1.78)
			span=(Vector3(.018,.025,.089) if thin else Vector3(.052,.034,.108))*size
			tint=leaf.lerp(Color("caad51"),rng.randf_range(.0,.415))
			tint.a=rng.randf_range(.54,.987)
		var point=Vector2(from.x,from.z)+drift
		var base=Vector3(point.x,field.height(point)+span.y*.14,point.y)
		var f=.064
		var dx=field.height(point+Vector2(f,.0))-field.height(point-Vector2(f,.0))
		var dz=field.height(point+Vector2(.0,f))-field.height(point-Vector2(.0,f))
		var normal=Vector3(-dx,2.*f,-dz).normalized()
		var turn=Basis(Quaternion(Vector3.UP,normal))*Basis(Vector3.UP,rng.randf()*TAU)
		var delta=from-base
		mm.set_instance_transform(k,Transform3D(turn.scaled_local(span),base))
		mm.set_instance_custom_data(k,Color(delta.x,delta.y,delta.z,duration))
		mm.set_instance_color(k,tint.srgb_to_linear())
		if copies!=null:
			copies.append([Transform3D(turn.scaled_local(span),base),Color(delta.x,delta.y,delta.z,duration),tint.srgb_to_linear()])
	return mm

static func bind(piece,field):
	var node=MultiMeshInstance3D.new()
	piece.group.add_child(node)
	node.multimesh=packet(piece,field)
	node.material_override=material
	node.extra_cull_margin=3.5
	node.set_instance_shader_parameter(&"break_time",piece.born+piece.delay)
	node.set_instance_shader_parameter(&"impact_time",piece.born+piece.delay+piece.duration)
	return node
