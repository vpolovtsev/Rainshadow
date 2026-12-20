extends RefCounted
# [FICTIONAL] Local triangle streams for solid wreck parts. Keep the same
# order at bake and load. Skip colours, UVs and normals in the ray copy.
const ART="res://assets/units/column/salvage/"
const CACHE=ART+"metal.res"
static var bank:Resource

static func parts(pack:ArrayMesh) -> Array:
	var meshes=[pack]
	if pack.has_meta(&"interior"): meshes.append(pack.get_meta(&"interior"))
	if pack.has_meta(&"pieces"):
		for child in pack.get_meta(&"pieces"):
			meshes.append(child)
			if child.has_meta(&"mounted"): meshes.append(child.get_meta(&"mounted"))
			if child.has_meta(&"gathered"): meshes.append(child.get_meta(&"gathered"))
	return meshes

static func load_part(key:String) -> ArrayMesh:
	var mesh=load(ART+key+".res") as ArrayMesh
	if mesh.has_meta(&"ray_surfaces"): return mesh
	if not bank: bank=load(CACHE)
	var streams=bank.get_meta(key)
	var pieces=parts(mesh)
	assert(pieces.size()==streams.size())
	for i in pieces.size():
		assert(pieces[i].get_surface_count()==streams[i].size())
		pieces[i].set_meta(&"ray_surfaces",streams[i])
	return mesh
