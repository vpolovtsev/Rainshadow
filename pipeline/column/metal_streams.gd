extends SceneTree
# [FICTIONAL] Bake CPU-side positions and indices for all rigid wreck
# parts. Avoid GPU readbacks when the renderer first sees a broken panel.
const Metal=preload("res://code/column/metal.gd")
var count=0
var vertices=0

func _streams(pack:ArrayMesh):
	var streams=[]
	for mesh in Metal.parts(pack):
		var surfaces=[]
		for i in mesh.get_surface_count():
			var data=mesh.surface_get_arrays(i)
			var p:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
			var idx=data[Mesh.ARRAY_INDEX]
			if not idx: idx=PackedInt32Array(range(p.size()))
			surfaces.append([p,idx])
			vertices+=p.size()
			count+=1
		streams.append(surfaces)
	return streams

func _init():
	var bank=Resource.new()
	bank.set_meta(&"notice","[FICTIONAL] Rigid salvage surfaces")
	for family in [2,3,9,13,14,15]:
		for i in 4:
			var key="body%d"%(10*family+i)
			bank.set_meta(key,_streams(load(Metal.ART+key+".res")))
	for key in ["rim","rim130","rim131","rim132","rim133","sheet130","sheet131","sheet132","sheet133",
			"rim140","rim141","rim142","rim143","sheet90","sheet91","sheet92","sheet93","sheet140","sheet141","sheet142","sheet143"]:
		bank.set_meta(key,_streams(load(Metal.ART+key+".res")))
	var err=ResourceSaver.save(bank,Metal.CACHE,ResourceSaver.FLAG_COMPRESS)
	print("Salvage surfaces ",count," points ",vertices," saved ",error_string(err))
	quit(err)
