extends RefCounted
# [FICTIONAL] Empty street vehicles. Fit a shared two-surface asset at
# each kerb. The rigid body rests on a plane through four road samples.
const Book=preload("res://code/book.gd")
const SHELLS={
	"saloon":preload("res://assets/structures/folded/saloon.res"),
	"wagon":preload("res://assets/structures/folded/wagon.res"),
	"van":preload("res://assets/structures/folded/van.res")}
var paint=ShaderMaterial.new()
var windows=ShaderMaterial.new()
var shells={}
var moving={}
var rolled={}
var field
var region=-1
var dusk=0.

func setup(sim,terrain):
	field=terrain
	region=sim.cfg.region
	paint.shader=preload("res://code/hamlet/parked.gdshader")
	paint.set_shader_parameter("enamel",preload("res://assets/units/column/enamel.png"))
	paint.set_shader_parameter("region",region)
	paint.set_shader_parameter("frost",Book.weather(sim.cfg)==3 or sim.cfg.region==4)
	windows.shader=preload("res://code/hamlet/auto_glass.gdshader")
	windows.set_shader_parameter("fractures",preload("res://assets/structures/fractures.dds"))
	for surface in [paint,windows]:
		surface.set_shader_parameter("courtyard",preload("res://assets/structures/courtyard.dds"))
		surface.set_shader_parameter("finishes",preload("res://assets/structures/finishes.dds"))

func _apply(node):
	node.material_override=null
	node.set_surface_override_material(0,paint)
	node.set_surface_override_material(1,windows)
	node.set_meta(&"street_car",true)
	node.extra_cull_margin=.87
	node.lod_bias=1.36

func station(node,sim,terrain):
	if not field: setup(sim,terrain)
	_apply(node)
	node.set_meta(&"yaw",node.rotation.y)
	var fit=stance(node)
	node.transform=fit.pose
	node.set_instance_shader_parameter("suspension",fit.ride)

func stance(node):
	var van=node.mesh.resource_path.get_file()=="van.res"
	var z0=-1.46 if van else -1.36
	var z1=1.49 if van else 1.32
	var x=.837 if van else .743
	var p=Vector2(node.position.x,node.position.z)
	var frame=Basis(Vector3.UP,node.get_meta(&"yaw"))
	var right=Vector2(frame.x.x,frame.x.z)
	var back=Vector2(frame.z.x,frame.z.z)
	var h=Vector4.ZERO
	for i in 4:
		h[i]=field.height(p+right*(x if i%2 else -x)+back*(z0 if i<2 else z1))
	# The small remainder at each corner becomes independent wheel travel.
	var sx=clampf((h.y+h.w-h.x-h.z)/(4.*x),-.327,.327)
	var sz=clampf((h.w+h.z-h.x-h.y)/((z1-z0)*2.),-.385,.385)
	var y=(h.x+h.y+h.z+h.w)*.25-(z0+z1)*.5*sz
	var support=Vector4(-sx*x+sz*z0,sx*x+sz*z0,-sx*x+sz*z1,sx*x+sz*z1)
	var ride=h-support-Vector4.ONE*y
	for i in 4: ride[i]=clampf(ride[i],-.105,.104)
	var a=frame.x+Vector3.UP*sx
	var b=frame.z+Vector3.UP*sz
	var basis=Basis(a,b.cross(a),b).orthonormalized()
	return {pose=Transform3D(basis,Vector3(p.x,y,p.y)),ride=ride}

func _seat(node,start:float,instant:bool):
	var fit=stance(node)
	var key=node.get_instance_id()
	if instant:
		node.transform=fit.pose
		node.set_instance_shader_parameter("suspension",fit.ride)
		moving.erase(key)
	else:
		moving[key]={node=node,from_pose=node.transform,pose=fit.pose,time=start,
			from_ride=node.get_instance_shader_parameter("suspension"),ride=fit.ride}

func _forget(key):
	shells.erase(key)
	moving.erase(key)

func crush(parent,node,at:Vector2,radius:float,clock:float,quiet:bool):
	var shell=MeshInstance3D.new()
	shell.mesh=node.mesh
	shell.transform=node.transform
	shell.set_meta(&"yaw",node.get_meta(&"yaw"))
	shell.set_meta(&"foundation",true)
	shell.set_meta(&"partial",false)
	shell.set_meta(&"parked",true)
	shell.visibility_range_end=node.visibility_range_end
	shell.visibility_range_end_margin=node.visibility_range_end_margin
	_apply(shell)
	parent.add_child(shell)
	var impact=node.to_local(Vector3(at.x,node.global_position.y,at.y))
	var near=Vector2(clampf(impact.x,-.84,.84),clampf(impact.z,-2.19,2.19))
	if near.length_squared()<.009: near=Vector2(.24,-.12)
	var start=clock-3. if quiet else clock
	var dent=Vector4(near.x,near.y,start,clampf(.67+.139*radius,.69,1.12))
	shell.set_instance_shader_parameter("dent",dent)
	shell.set_instance_shader_parameter("suspension",node.get_instance_shader_parameter("suspension"))
	shell.set_meta(&"fold",dent)
	var key=shell.get_instance_id()
	shells[key]=shell
	shell.tree_exiting.connect(_forget.bind(key),CONNECT_ONE_SHOT)
	_seat(shell,clock,quiet)
	return shell

# [FICTIONAL] The two snapshots are local to this one car. Swap and
# upload only when a cell yields. Straight passes over the old rut cost
# nothing here. An observer arriving late sees the end state immediately.
func adopt(id:int,node):
	var item={node=node,body=paint.duplicate(),glass=windows.duplicate(),images=[],
		panes={},version=-1}
	rolled[id]=item
	node.mesh=SHELLS[node.mesh.resource_path.get_file().get_basename()]
	node.lod_bias=9.1
	node.tree_exiting.connect(_retire_roll.bind(id),CONNECT_ONE_SHOT)
	node.set_surface_override_material(0,item.body)
	node.set_surface_override_material(1,item.glass)
	node.set_instance_shader_parameter(&"dent",Vector4.ZERO)

func _retire_roll(id:int):
	rolled.erase(id)

func press(parent,id:int,sheet,clock:float,quiet:bool):
	sheet.queued=false
	var item=rolled.get(id)
	if not item or sheet.version==item.version: return
	item.version=sheet.version
	var image=sheet.image()
	if item.images.is_empty():
		item.images=[ImageTexture.create_from_image(image),ImageTexture.create_from_image(image)]
	else:
		item.images.reverse()
		item.images[0].update(image)
	for m in [item.body,item.glass]:
		m.set_shader_parameter(&"press_now",item.images[0])
		m.set_shader_parameter(&"press_last",item.images[1])
	var node=item.node
	var p=sheet.center+sheet.shift
	node.position=Vector3(p.x,node.position.y,p.y)
	node.set_meta(&"yaw",sheet.yaw+sheet.twist)
	_seat(node,clock,true)
	var start=clock-1. if quiet else clock
	var dent=Vector4(sheet.at.x,sheet.at.y,start,sheet.weight)
	node.set_meta(&"fold",dent)
	node.set_meta(&"pressed",sheet)
	node.set_instance_shader_parameter(&"shade_origin",sheet.center)
	node.set_instance_shader_parameter(&"squeeze",Vector4(sheet.half.x,sheet.half.y,start,.0))
	parent.glazing.break_vehicle(parent,node,field,clock,dent,sheet,item.panes,quiet)

func settle(at:Vector2,radius:float,t:float,quiet:bool):
	for node in shells.values():
		var p=Vector2(node.position.x,node.position.z)
		if p.distance_squared_to(at)<pow(radius*1.5+3.,2.): _seat(node,t,quiet)

func update(t:float,night:float):
	if dusk!=night:
		dusk=night
		paint.set_shader_parameter("dusk",dusk)
		windows.set_shader_parameter("dusk",dusk)
		for pair in rolled.values():
			pair.body.set_shader_parameter(&"dusk",dusk)
			pair.glass.set_shader_parameter(&"dusk",dusk)
	if moving.is_empty(): return
	for key in moving.keys():
		var m=moving[key]
		var elapsed=maxf(.0,t-m.time)
		var weight=smoothstep(.0,.281,elapsed)
		var pose=m.from_pose.interpolate_with(m.pose,weight)
		pose.origin.y+=.064*sin(elapsed*19.)*exp(-elapsed*6.)*(1.-smoothstep(.41,.73,elapsed))
		m.node.transform=pose
		m.node.set_instance_shader_parameter("suspension",m.from_ride.lerp(m.ride,weight))
		if elapsed>=.73: moving.erase(key)
