extends RefCounted
# [FICTIONAL] Scenery only. A nearby ground change can crack the windows
# facing it. Use a separate row per building, leaving the room ledger, wall
# cut and navigation grid entirely alone. No queries into live unit state.
const WIDTH=96
const LIMIT=164
var image:Image
var rows:ImageTexture
var dirty=false
var uploads=0
var registered=0

func prepare(material:ShaderMaterial,plots:int):
	image=Image.create(WIDTH,maxi(1,plots),false,Image.FORMAT_R8)
	rows=ImageTexture.create_from_image(image)
	material.set_shader_parameter("window_marks",rows)

func publish():
	if dirty:
		rows.update(image)
		uploads+=1
		dirty=false

func receive(parent,lot,p:Vector2,radius:float,quiet:bool):
	if not image or lot.car or lot.breached: return 0
	var glass=parent.glazing
	var source=lot.node
	var key=source.mesh.resource_path.get_file().get_basename()
	if not glass.frames.has(key): return 0
	var planes=glass.frames[key]
	if planes.size()>WIDTH: return 0
	var old:PackedByteArray=lot.get("panes",PackedByteArray())
	if old.is_empty(): old.resize(planes.size())
	var values=old.duplicate()
	var changed=0
	var area=clampf(radius*.93+2.18,2.3,7.6)
	var target=source.to_local(Vector3(p.x,source.global_position.y,p.y))
	for frame in planes:
		var id=frame.tag.x-1
		if old[id]>=LIMIT: continue
		var midpoint=frame.pose*Vector3(.5,.5,.0)
		var delta=target-midpoint
		var outward=frame.pose.basis.z
		if outward.y>.62 or outward.dot(delta)<-.09: continue
		var gap=Vector2(delta.x,delta.z).length()-radius
		var flank=1.-smoothstep(.0,area,gap)
		var rise=1.-smoothstep(1.38,1.38+area*1.29,midpoint.y)
		var accent=.733+.267*float((id*59+lot.key*17)&127)/127.
		var shift=roundi(157.*flank*rise*accent)
		if shift<12: continue
		values[id]=mini(LIMIT,old[id]+shift)
		changed+=1
	if not changed: return 0
	if not lot.has("pane_row"):
		if registered>=image.get_height():
			# New sandbox plots can outlive the original street count.
			# Keep old row IDs and upload every mark to the resized texture.
			var next=Image.create(WIDTH,image.get_height()*2,false,Image.FORMAT_R8)
			next.blit_rect(image,Rect2i(Vector2i.ZERO,image.get_size()),Vector2i.ZERO)
			image=next
			rows.set_image(image)
		lot.pane_row=registered
		registered+=1
		source.set_instance_shader_parameter("window_row",lot.pane_row)
	for i in values.size():
		if values[i]!=old[i]:
			image.set_pixel(i,lot.pane_row,Color(values[i]/255.,.0,.0))
	lot.panes=values
	dirty=true
	# A previously unobserved edit is shown in its final condition. It
	# must not replay a downward shower or release any sound here.
	if not quiet:
		glass.burst(parent,source,parent._terrain,parent.clock,0.,.64,1.,old,values)
	return changed

func nearby(parent,p:Vector2,radius:float,quiet:bool,cuts:Dictionary):
	if not image: return
	var margin=radius+7.61
	for i in parent._lots.size():
		var lot=parent._lots[i]
		if lot.car or lot.breached or cuts.has(lot.key): continue
		var rect=parent.obstacles[i]
		if p.distance_squared_to(p.clamp(rect.position,rect.end))>margin*margin: continue
		receive(parent,lot,p,radius,quiet)
		parent.chips.nearby(parent,lot.node,p,radius,quiet)
