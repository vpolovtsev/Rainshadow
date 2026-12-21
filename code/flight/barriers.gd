extends RefCounted
# [FICTIONAL] A hull, a wing or a tail can cross another plot after
# impact. Resolve against the standing portion. The ordinary map event
# owns demolitions. A loose visual piece never issues a second blast.
var lots=[]


func gather(village,stop:Vector2,sites={},roots={}):
	if not village: return self
	for i in village._lots.size():
		var lot=village._lots[i]
		if lot.car or not village.obstacles[i].grow(83.).has_point(stop): continue
		add(village.obstacles[i],lot.node,lot)
	for id in sites:
		if not sites[id].grow(83.).has_point(stop): continue
		var node=roots.get(id)
		if node is MeshInstance3D and node.mesh: add(sites[id],node)
	return self


func add(plot:Rect2,node:MeshInstance3D,lot={}):
	var box:AABB=node.global_transform*node.mesh.get_aabb()
	var top=box.end.y-minf(.67,.085*box.size.y)
	lots.append({rect=plot,roof=top,live=node,lot=lot})


func around(b)->Array:
	var result=[]
	var center=Vector2(b.point.x,b.point.z)
	for house in lots:
		if b.point.y-house.roof>b.distance+3.: continue
		if not house.rect.grow(b.distance+2.1).has_point(center): continue
		var node=house.live
		if house.lot.get("cleared",false) or not is_instance_valid(node) or node.is_queued_for_deletion() or not node.visible: continue
		if house.lot.get("breached",false):
			var standing=house.lot.get("standing")
			if standing is Rect2: house.rect=standing
		result.append(house)
	return result


# A shallow vertical overlap comes from above. A section whose centre
# falls within a building can stay on top until the support disappears.
static func ledge(house,p:Vector3,center:Vector2)->bool:
	if not house.rect.has_point(Vector2(p.x,p.z)): return false
	return p.y>=house.roof-.48 or house.rect.has_point(center)


static func sides(b,nearby):
	for house in nearby:
		var rect:Rect2=house.rect
		var mid=Vector2(b.point.x,b.point.z)
		if rect.has_point(mid): continue
		var bounds=rect.get_center()-mid
		var from=rect.position
		var to=rect.end
		var correction=Vector3.ZERO
		var touch=Vector3.ZERO
		var deepest=.0
		var place=b.frame()
		for pin in b.probe:
			var p=place*pin
			if p.y>=house.roof-.48 or p.x<from.x or p.x>to.x or p.z<from.y or p.z>to.y: continue
			# Work back out through the face crossed from the centre.
			# Keep the longest penetration on that face, and apply the
			# impulse at the offending corner to rotate the fragment.
			var dx=p.x-from.x if bounds.x>.0 else to.x-p.x
			var dz=p.z-from.y if bounds.y>.0 else to.y-p.z
			if mid.x>from.x and mid.x<to.x: dx=INF
			if mid.y>from.y and mid.y<to.y: dz=INF
			var amount=minf(dx,dz)
			if amount<=deepest: continue
			touch=p
			correction=Vector3(-signf(bounds.x),.0,.0) if dx<dz else Vector3(.0,.0,-signf(bounds.y))
			deepest=amount
		if deepest<=.0: continue
		var speed=-b.velocity_at(touch).dot(correction)
		if speed>.0: b.impulse(touch-b.point,correction,speed*(1.+b.restitution*.612))
		b.point+=correction*(minf(.624,deepest)+.003)
		b.wall_hits+=1
		if speed>b.contact_speed:
			b.contact_speed=speed
			b.touch=touch
