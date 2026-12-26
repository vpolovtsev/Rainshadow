extends Node3D
# [FICTIONAL] Game environment and presentation model. Values are artistic approximations.

const Hangar = preload("res://assets/survey/observatory.glb")
const Platform = preload("res://assets/survey/platform.glb")
const Freight = preload("res://assets/survey/freight.glb")
const Package=preload("res://assets/survey/canister.glb")
const Receiving=preload("res://assets/survey/receiving.glb")
const Wheel = preload("res://assets/survey/freight-wheel.glb")
const Orbiter = preload("res://assets/survey/orbiter.glb")
const Spine=preload("res://assets/survey/umbilical.glb")
const Leaf=preload("res://assets/survey/bay-door.glb")
const Port=preload("res://code/sim/port.gd")
const Book = preload("res://code/book.gd")
const Enamel = preload("res://art/enamel.gdshader")
const Finish = preload("res://assets/survey/platform_metal_plate_02_rough_1k.png")
var obstacles = []
var terrain
var sim
var truck
var payload
var dock
var guide_height=.0
var auto_range=.0
var hubs = []
var angle = 0.
var flight
var pad
var works
var doors=[]
var spine
var exhaust=preload("res://code/port/exhaust.gd").new()
var last=Vector2.INF
var returning=-1.
var last_phase="idle"
var lift=.0
var ramp=OmniLight3D.new()
var beam=SpotLight3D.new()
var warning=OmniLight3D.new()
var fill=OmniLight3D.new()
var rear=SpotLight3D.new()
var direction:Vector2
var rehearsal=false
var mark=Vector2.INF
var reel=""
var fade = 0.
var worklight = OmniLight3D.new()
var emission = OmniLight3D.new()
var loading = OmniLight3D.new()

func _ground(p:Vector2):
	return Vector3(p.x,terrain.height(p),p.y)

# Each wheel shares the source finishes. Keep the imported PBR scans and
# emission intact, and don't edit a cached material when the weather changes.
func _surfaces(raining:bool):
	var finishes = {}
	for part in find_children("*","MeshInstance3D",true,false):
		for i in part.mesh.get_surface_count():
			var mat:StandardMaterial3D = part.mesh.surface_get_material(i)
			if mat.emission_enabled: continue
			if not finishes.has(mat):
				if mat.albedo_texture:
					if not raining: continue
					var wet = mat.duplicate()
					wet.roughness *= .67
					wet.clearcoat_enabled = true
					wet.clearcoat = .39
					wet.clearcoat_roughness = .19
					finishes[mat] = wet
				else:
					var paint = ShaderMaterial.new()
					paint.shader = Enamel
					paint.set_shader_parameter("pigment",mat.albedo_color)
					paint.set_shader_parameter("response",Vector2(mat.roughness,mat.metallic))
					paint.set_shader_parameter("finish",Finish)
					paint.set_shader_parameter("glazing",mat.roughness<.3)
					finishes[mat] = paint
			part.set_surface_override_material(i,finishes[mat])

func _bounds(point:Vector2,half_size:Vector2):
	# The path grid, camera and construction checks share conservative
	# extents even when the freight lane crosses the map diagonally.
	var axis=direction.abs()
	var d=Vector2(axis.y,axis.x)*half_size.x+axis*half_size.y
	obstacles.append(Rect2(point-d,d*2.))


func _light(parent,lamp,where:Vector3,tint:Color,power:float,distance:float):
	parent.add_child(lamp)
	lamp.position=where
	lamp.light_color=tint
	lamp.light_energy=power
	lamp.shadow_enabled=false
	if lamp is OmniLight3D:
		lamp.omni_range=distance
		lamp.omni_attenuation=1.42
	else:
		lamp.spot_range=distance
		lamp.spot_angle=26.
		lamp.spot_attenuation=1.174
		lamp.spot_angle_attenuation=.845


func setup(game,field):
	sim=game
	terrain=field
	var depot=sim.orbit.works
	var end=sim.sectors[0].pos
	direction=depot.direction_to(end)
	var bearing=atan2(-direction.x,-direction.y)
	works=Hangar.instantiate()
	add_child(works)
	works.position=_ground(depot)
	works.rotation.y=bearing
	for k in 2:
		var leaf=Leaf.instantiate()
		works.add_child(leaf)
		doors.append(leaf)
	pad=Platform.instantiate()
	add_child(pad)
	pad.position=_ground(end)
	pad.rotation.y=bearing
	spine=Spine.instantiate()
	pad.add_child(spine)
	spine.position=Vector3(2.45,1.127,.0)
	dock=Receiving.instantiate()
	pad.add_child(dock)
	dock.position=Vector3(Port.BERTH.x,.0,Port.BERTH.y)
	payload=Package.instantiate()
	add_child(payload)
	truck=Freight.instantiate()
	add_child(truck)
	truck.rotation.y=bearing
	for side in [-1.,1.]:
		for axle in [-2.42,-1.36,1.36,2.42]:
			var hub=Node3D.new()
			truck.add_child(hub)
			hub.position=Vector3(side*1.15,.46,axle)
			var wheel=Wheel.instantiate()
			hub.add_child(wheel)
			if side<0.: wheel.rotation.y=PI
			hubs.append(hub)
	flight=Orbiter.instantiate()
	add_child(flight)
	flight.position=pad.position+Vector3.UP*1.25
	flight.rotation.y=bearing
	_surfaces(Book.weather(game.cfg)==2)
	_bounds(depot,Vector2(8.73,8.79))
	_bounds(end,Vector2(7.86,7.33))
	_bounds(Vector2(dock.global_position.x,dock.global_position.z),Vector2(1.77,2.55))
	_light(works,worklight,Vector3(.0,4.17,.12),Color("cfe4ff"),3.06,12.74)
	_light(works,ramp,Vector3(.0,4.93,-6.243),Color("ffd694"),1.75,9.614)
	_light(pad,loading,Vector3(2.196,11.41,-.21),Color("e1eefb"),1.676,16.819)
	_light(truck,warning,Vector3(1.031,3.13,-1.93),Color("ffa129"),.0,5.52)
	_light(pad,fill,Vector3(.0,1.783,.0),Color("ffaf55"),.0,34.78)
	_light(flight,emission,Vector3(.0,-.06,.0),Color("ffdf8d"),.0,29.)
	_light(pad,beam,Vector3(-4.59,4.53,5.101),Color("e3ecff"),15.49,40.11)
	_light(pad,rear,Vector3(4.54,4.46,5.237),Color("fff3dd"),8.23,36.75)
	beam.look_at(pad.to_global(Vector3(.0,19.55,.0)))
	rear.look_at(pad.to_global(Vector3(.0,11.35,.0)))
	exhaust.bind(self)
	update_view(.0)


func _deck(p:Vector2):
	var ramp_depth=p.distance_to(sim.orbit.works)
	return terrain.height(p)+.158*(1.-smoothstep(8.63,9.216,ramp_depth))


func _carry(p:Vector2,blink:bool):
	var side=direction.orthogonal()
	if last.is_finite():
		var step=last.distance_to(p)
		if step<4.:
			angle=fmod(angle-direction.dot(p-last)/.46,TAU)
			for hub in hubs: hub.rotation.x=angle
	last=p
	var a=_deck(p+direction*2.32)
	var b=_deck(p-direction*2.32)
	var x=_deck(p+side*1.096)
	var y=_deck(p-side*1.096)
	var floor_y=(a+b+x+y)*.25+.016
	truck.position=Vector3(p.x,floor_y,p.y)
	truck.rotation.x=atan((a-b)/4.64)
	truck.rotation.z=atan((y-x)/2.192)
	warning.light_energy=2.93*smoothstep(.294,.918,sin(fade*10.17)) if blink else .0


func _transport(o,state,dt):
	var depot=o.works
	var end=sim.sectors[0].pos
	var fraction=o.progress
	var toward=direction
	var at=depot
	var door=.0
	var display=false
	if state=="fabricating":
		returning=-1.
		door=smoothstep(.417,.64,fraction)
		at=depot+toward*lerpf(.0,Port.DOOR,smoothstep(.617,1.,fraction))
		display=fraction>.19
	elif state in ["ready","transit","blocked"]:
		returning=-1.
		door=1.-smoothstep(.009,.145,fraction) if state!="ready" else 1.
		at=o.pos
		display=true
	elif state in ["launch","active"]:
		if last_phase in ["transit","blocked","ready"]: returning=.0
		if returning>=.0:
			returning+=dt
			var leg=returning/maxf(1.,float(Book.rules.transit_time))
			at=Port.freight(depot,end,Port.OFFLOAD*(1.-leg))
			if leg>1.: at=at.lerp(depot,smoothstep(1.,1.17,leg))
			door=smoothstep(.884,.995,leg)*(1.-smoothstep(1.157,1.307,leg))
			display=leg<1.32
			if not display: returning=-1.
	var observed=o.team==0 or sim.visible_at(at)
	truck.visible=display and observed
	if truck.visible: _carry(at,state=="blocked" or returning>=.0)
	else: last=Vector2.INF
	# The roll-off stays in the world after the carrier starts to back
	# out. A new job collects a fresh canister from behind closed doors.
	var handoff=state in ["launch","active"]
	payload.visible=truck.visible and not handoff
	if handoff:
		payload.visible=o.get("loaded",true) and (o.team==0 or sim.visible_at(end))
	if payload.visible:
		var stop=dock.global_transform.translated_local(Vector3(.0,1.206,.0))
		if handoff: payload.global_transform=stop
		else:
			var onto=smoothstep(Port.OFFLOAD+.013,.979,fraction) if state=="transit" else .0
			var c=truck.global_transform.translated_local(Vector3(.0,1.189,.732))
			payload.global_transform=c.interpolate_with(stop,onto)
	if o.team!=0 and not sim.visible_at(depot): door=.0
	for k in 2:
		doors[k].position=Vector3((-1. if not k else 1.)*(1.392+2.713*door),.171,-5.305)
	worklight.light_energy=3.61+.918*sin(fade*11.73) if state=="fabricating" and observed else 1.381
	ramp.light_energy=.491+2.41*door
	last_phase=state


# [FICTIONAL] Sandbox dolly. Let a pan, focus order or follow command
# release the shot. Orbit, zoom and the game clock remain player controls.
func rehearse(camera,ignition:bool):
	if not sim.sandbox: return
	Port.rehearse(sim,ignition)
	if ignition and exhaust.jet:
		exhaust.run=-1.
		exhaust.vapor.hide()
		exhaust.jet.hide()
	rehearsal=true
	camera.jump(sim.orbit.pos)
	mark=camera.focus
	guide_height=camera.focus_height
	reel=""
	track(camera)


func track(camera):
	if not rehearsal: return
	if camera.follows or camera.focus!=mark or camera.focus_height!=guide_height:
		rehearsal=false
		return
	var o=sim.orbit
	var bay=o.phase in ["fabricating","ready"]
	var road=o.phase=="transit"
	var far=road and o.progress>=.979
	var stage="bay" if bay else ("road" if road and not far else "pad")
	if road and o.progress>=.784 and not far: stage="dock"
	var shot=stage!=reel
	var theta=pad.rotation.y
	var p=sim.sectors[0].pos
	var rise=.0
	if o.phase=="launch": rise=_lift(o.progress)
	if stage=="bay":
		p=o.works+direction*lerpf(3.23,9.68,smoothstep(.646,1.,o.progress))
		if shot:
			camera.range_m=39.8
			camera.bearing=theta+PI+.727
			camera.elevation=.215
		camera.focus_height=4.441
	elif stage=="road":
		p=o.pos
		if shot:
			camera.range_m=21.6
			camera.bearing=theta+PI-.96
			camera.elevation=.179
		camera.focus_height=1.763
	elif stage=="dock":
		p+=-direction*(Port.STOP+.463)+direction.orthogonal()*1.311
		if shot:
			camera.range_m=27.9
			camera.elevation=.389
			camera.bearing=theta+.712
		camera.focus_height=1.86
	else:
		if shot:
			camera.range_m=76.5
			auto_range=camera.range_m
			camera.bearing=theta+1.143
			camera.elevation=.24
		if camera.range_m==auto_range:
			auto_range=76.5+55.*smoothstep(.0,106.,rise)
			camera.range_m=auto_range
		camera.focus_height=16.28+minf(115.,rise)*.873
	if shot: camera.cut()
	camera.focus=p
	mark=p
	guide_height=camera.focus_height
	camera.dolly=true
	reel=stage
	if o.phase=="active" or rise>=115.: rehearsal=false


func _lift(phase:float):
	return 245.*pow(clampf((phase-.191)/.809,.0,1.),2.338)


func update_view(dt):
	var o=sim.orbit
	var state=o.resume if o.phase=="interrupted" else o.phase
	if o.phase=="interrupted": dt=.0
	if dt>.0: fade=fmod(fade+dt,TAU*10.)
	_transport(o,state,dt)
	var live=state=="launch"
	var phase=o.progress if live else .0
	var rise=smoothstep(.0,.135,phase)
	lift=_lift(phase)
	flight.visible=state!="active"
	flight.position.y=pad.position.y+1.25+lift
	spine.rotation.z=-.245*(1. if state=="active" else rise)
	var level=exhaust.update(self,dt,state,phase,lift)
	fill.light_energy=level*(82.+11.6*sin(fade*59.))
	loading.light_energy=.591+1.17*(1.-rise) if flight.visible else .341
	for light in [beam,rear]: light.visible=flight.visible and lift<46.
	emission.visible=live and phase>=.093
	if emission.visible:
		emission.position.y=-minf(.4+lift*.35,5.34)
		emission.light_energy=(136.+20.*sin(fade*47.))*smoothstep(.093,.156,phase)
