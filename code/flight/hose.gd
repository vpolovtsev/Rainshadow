extends MeshInstance3D
# [FICTIONAL] The folds are round in silhouette. Only the four control
# points change when a pilot looks around or leans against the harness.
const FLEX=preload("res://code/flight/line.gdshader")
const STEM=Vector3(.0,-.033,-.183)
const OUT=Vector3(.0,-.776,-.628)
const RECOVERY=Vector3(.078,.134,-.158)
const EDGES=10
const FOLDS=29
var valve:Vector3
var chest:Vector3


static func tube():
	var vertex=PackedVector3Array()
	var normal=PackedVector3Array()
	var uv=PackedVector2Array()
	var colour=PackedColorArray()
	var indices=PackedInt32Array()
	for i in FOLDS*4+1:
		var s=float(i)/(4.*FOLDS)
		var r=[.0163,.0187,.0196,.0187][i%4] if i>2 and i<FOLDS*4-2 else .0212
		var shade=[.213,.61,.843,.713][i%4]
		for j in EDGES:
			var angle=j*TAU/EDGES
			var x=cos(angle)
			var y=sin(angle)
			vertex.append(Vector3(r*x,r*y,s))
			normal.append(Vector3(x,y,[.0,-.571,.0,.571][i%4]).normalized())
			uv.append(Vector2(float(j)/EDGES,s))
			colour.append(Color(shade,.0,.0))
			if i==0: continue
			var k=i*EDGES+j
			var l=i*EDGES+(j+1)%EDGES
			indices.append_array(PackedInt32Array([k-EDGES,k,l-EDGES,k,l,l-EDGES]))
	var data=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=vertex
	data[Mesh.ARRAY_NORMAL]=normal
	data[Mesh.ARRAY_TEX_UV]=uv
	data[Mesh.ARRAY_COLOR]=colour
	data[Mesh.ARRAY_INDEX]=indices
	var rubber=ShaderMaterial.new()
	rubber.shader=FLEX
	var pipe=ArrayMesh.new()
	pipe.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	pipe.surface_set_material(0,rubber)
	return pipe


func fit(pilot,shared):
	pilot.add_child(self)
	name="Hose"
	mesh=shared
	gi_mode=GI_MODE_DISABLED
	cast_shadow=SHADOW_CASTING_SETTING_OFF
	custom_aabb=AABB(pilot.hips-Vector3(.41,.17,.58),Vector3(.82,1.12,.983))


func route(pilot,t:float,bank:float):
	var head=pilot.bone(&"Head")
	var strap=pilot.bone(&"Chest")
	valve=head*STEM
	chest=strap*RECOVERY
	var drift=Vector3(.061*bank+.005*sin(3.03*t),-.021,-.012)
	set_instance_shader_parameter(&"valve",valve)
	set_instance_shader_parameter(&"bow",valve+head.basis*OUT*.126+drift)
	set_instance_shader_parameter(&"bend",chest+strap.basis*Vector3(.013,-.027,-.097)+drift)
	set_instance_shader_parameter(&"chest",chest)
