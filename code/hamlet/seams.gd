extends RefCounted
# [FICTIONAL] A joint is visible from the moment just one of its sides
# remains. Common base geometry is shared between every material and plot.
const DIRECTORY="res://assets/structures/seams/"
const STRIDE=16
static var profiles={}
static var strip:ArrayMesh
static var finish:ShaderMaterial
static var loose={}

static func read(key:String):
	if not profiles.has(key):
		var src=FileAccess.get_file_as_bytes(DIRECTORY+key+".bin")
		assert(src.size()>=12 and src.slice(0,4).get_string_from_ascii()=="RSS1")
		var length=src.decode_u32(4)*STRIDE*4
		assert(length>0 and length<1048576)
		var data=src.slice(12).decompress(length,FileAccess.COMPRESSION_DEFLATE)
		assert(data.size()==length)
		profiles[key]=data.to_float32_array()
	return profiles[key]

static func _quad(mesh,a,b,c,d,part):
	for p in [a,b,c,a,c,d]:
		mesh.set_uv(Vector2(p.x,part))
		mesh.set_normal(Vector3.UP)
		mesh.add_vertex(p)

static func _bar(mesh,left,right,y,tip,depth,part):
	var a=Vector3(left,y,.01)
	var b=Vector3(right,y,.01)
	var c=Vector3(right,y,tip)
	var d=Vector3(left,y,tip)
	var down=Vector3.DOWN*depth
	_quad(mesh,a,b,c,d,part)
	_quad(mesh,b,b+down,c+down,c,part)
	_quad(mesh,d,d+down,a+down,a,part)
	_quad(mesh,d+down,c+down,b+down,a+down,part)
	_quad(mesh,c,c+down,d+down,d,part)

static func _core():
	var mesh=SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	# A chipped upper skin, exposed material in section and undercut.
	for i in 5:
		var row=[]
		for x in [i*.2,(i+1)*.2]:
			row.append([Vector3(x,-.04,-.27),Vector3(x,.0,.48),
				Vector3(x,-.38,.74),Vector3(x,-.96,.53),Vector3(x,-1.,-.33)])
		for j in 4: _quad(mesh,row[0][j],row[1][j],row[1][j+1],row[0][j+1],.0)
	# An occasional short course, a joist or a pair of thin splinters.
	_bar(mesh,.31,.67,-.26,1.26,.521,1.)
	_bar(mesh,.38,.41,-.39,2.57,.084,2.)
	_bar(mesh,.51,.54,-.63,1.85,.068,3.)
	mesh.index()
	strip=mesh.commit()
	finish=ShaderMaterial.new()
	finish.shader=preload("res://code/hamlet/seams.gdshader")
	finish.set_shader_parameter(&"pigments",preload("res://assets/structures/stone.dds"))
	finish.set_shader_parameter(&"mortar",preload("res://assets/structures/chips/mortar.dds"))
	finish.set_shader_parameter(&"grit",preload("res://assets/structures/chips/grit.dds"))

# [FICTIONAL] Give a separated pair one chipped core. Which face carries
# it is stable across hits, transfers to the deposit and late floor losses.
# The same local axes serve every copy, including a rotated workshop.
static func torn(parent,graph,field,when:float,rest:bool):
	if parent.has_node("BrokenEnds"): return
	if not strip: _core()
	if not loose.has(graph.key):
		var data:PackedFloat32Array=read(graph.key)
		if not data: return
		var bits=MultiMesh.new()
		bits.transform_format=MultiMesh.TRANSFORM_3D
		bits.use_custom_data=true
		bits.mesh=strip
		bits.instance_count=data.size()/STRIDE
		bits.buffer=data
		var centres=Image.create_from_data(graph.count,1,false,Image.FORMAT_RGBF,graph.points.to_byte_array())
		loose[graph.key]={mesh=bits,centres=ImageTexture.create_from_image(centres)}
	var node=MultiMeshInstance3D.new()
	node.name="BrokenEnds"
	node.multimesh=loose[graph.key].mesh
	var shader:ShaderMaterial=finish.duplicate()
	shader.set_shader_parameter(&"detached",true)
	shader.set_shader_parameter(&"rest",rest)
	shader.set_shader_parameter(&"released",when)
	shader.set_shader_parameter(&"centres",loose[graph.key].centres)
	shader.set_shader_parameter(&"movement",parent.material_override.get_shader_parameter(&"movement"))
	shader.set_shader_parameter(&"pose",parent.global_transform)
	shader.set_shader_parameter(&"inverse_pose",parent.global_transform.affine_inverse())
	if field.has_method(&"bind_relief"): field.bind_relief(shader)
	node.material_override=shader
	node.visibility_range_end=72.
	node.visibility_range_end_margin=9.
	node.extra_cull_margin=6.25
	node.set_meta(&"shader_debris",true)
	parent.add_child(node)

static func expose(source,cut):
	if not strip: _core()
	var data:PackedFloat32Array=read(cut.key)
	var remaining:PackedByteArray=cut.remaining
	var rows=PackedFloat32Array()
	var time=source.get_meta(&"last_rupture",-10.)
	for k in range(0,data.size(),STRIDE):
		var a=remaining[int(data[k+12])]
		var b=remaining[int(data[k+13])]
		if a==b: continue
		var at=rows.size()
		rows.append_array(data.slice(k,k+STRIDE))
		rows[at+12]=float(b-a)
		var when=cut.delay[int(data[k+12] if b else data[k+13])]
		rows[at+13]=time+when if when>=.0 else -10.
	var node=source.get_node_or_null("TornCourses")
	if rows.is_empty():
		if node: node.hide()
		return 0
	if not node:
		node=MultiMeshInstance3D.new()
		node.name="TornCourses"
		node.material_override=finish
		node.visibility_range_end=162.
		node.visibility_range_end_margin=24.
		node.extra_cull_margin=.93
		node.set_meta(&"shader_debris",true)
		source.add_child(node)
	var bits=MultiMesh.new()
	bits.transform_format=MultiMesh.TRANSFORM_3D
	bits.use_custom_data=true
	bits.mesh=strip
	bits.instance_count=rows.size()/STRIDE
	bits.buffer=rows
	node.multimesh=bits
	node.show()
	return bits.instance_count
