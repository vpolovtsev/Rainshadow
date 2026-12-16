extends RefCounted
# [FICTIONAL] Sandbox pointer queries only. A cell contains conservative
# footprints, never a substitute for the visible mesh or the final hit.
const CELL=16.
enum Group { HOUSE, WALL, POST, YARD }
var cells={}
var addresses={}
var serial=0

func add(type:int,item:Dictionary,reach:float=.0):
	var node=item.node
	var box:Rect2
	if reach>.0:
		box=Rect2(item.spot,Vector2.ZERO).grow(reach)
	else:
		var shape:AABB=node.global_transform*node.mesh.get_aabb()
		box=Rect2(Vector2(shape.position.x,shape.position.z),Vector2(shape.size.x,shape.size.z)).grow(.81)
	var low=Vector2i((box.position/CELL).floor())
	var high=Vector2i((box.end/CELL).floor())
	serial+=1
	var record=[serial,type,item,low,high]
	addresses[node.get_instance_id()]=record
	for z in range(low.y,high.y+1):
		for x in range(low.x,high.x+1):
			var key=Vector2i(x,z)
			if not cells.has(key): cells[key]={}
			cells[key][serial]=record

func remove(node):
	var id=node.get_instance_id()
	var saved=addresses.get(id)
	if not saved: return
	addresses.erase(id)
	var low=saved[3]
	var high=saved[4]
	for z in range(low.y,high.y+1):
		for x in range(low.x,high.x+1):
			var key=Vector2i(x,z)
			var tile=cells[key]
			tile.erase(saved[0])
			if tile.is_empty(): cells.erase(key)

# Each short interval spans at most two tiles per axis. Visit its whole
# rectangle, including corners shared by a diagonal and its neighbours.
# A long wall can cross several tiles. Preserve registration order when
# a pixel lies exactly on the join between neighbouring shapes.
func along(eye:Vector3,dir:Vector3,distance:float) -> Array:
	var start=Vector2(eye.x,eye.z)/CELL
	var offset=Vector2(dir.x,dir.z)*(distance/CELL)
	var n=maxi(1,ceili(maxf(absf(offset.x),absf(offset.y))))
	var found={}
	var visited={}
	var a=start
	for k in range(1,n+1):
		var b=start+offset*(float(k)/n)
		var low=Vector2i((a.min(b)-Vector2(.001,.001)).floor())
		var high=Vector2i((a.max(b)+Vector2(.001,.001)).floor())
		for z in range(low.y,high.y+1):
			for x in range(low.x,high.x+1):
				var key=Vector2i(x,z)
				if visited.has(key): continue
				visited[key]=true
				if cells.has(key): found.merge(cells[key])
		a=b
	var keys=found.keys()
	keys.sort()
	var result=[[],[],[],[]]
	for index in keys:
		var item=found[index]
		result[item[1]].append(item[2])
	return result
