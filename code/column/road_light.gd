extends Node3D
# [FICTIONAL] A small pool of short-range lights for visible wheeled
# vehicles. Never touch match visibility, unit contacts or the wallet.
# Each lamp is a child of a sprung body. The projected light stays in
# world space, so cached emitters can be reassigned without reparenting.
const BUDGET=[1,2,3]
const REACH=[39.,64.,84.]
var slots=[]
var claims={}
var mask:ImageTexture
var active=0
var candidates=[]

static func brightness(day:float,rain:float) -> float:
	# A soft change across dusk. Rainy daylight also catches the reflectors.
	return maxf(1.-smoothstep(.06,.74,day),smoothstep(.48,.9,rain)*.376)

# The two broad lobes of the fluted reflector are authored in the plane
# of the projector. Its centre is clear, the shoulders lose light rapidly.
static func projector():
	var image=Image.create(128,128,false,Image.FORMAT_L8)
	for i in 128:
		for j in 128:
			var xy=(Vector2(j+.5,i+.5)-Vector2(64.,64.))/64.
			var outer=1.-smoothstep(.39,1.,(xy*Vector2(1.,1.64)).length())
			var pool=1.-smoothstep(.14,.85,(xy*Vector2(1.56,3.78)).length())
			var sides=sin(xy.x*16.+xy.y*2.)*.027
			var value=clampf(outer*(.39+sides)+.64*pool,.0,1.)
			image.set_pixel(j,i,Color(value,value,value))
	image.generate_mipmaps()
	return image

func _mask():
	if not mask: mask=ImageTexture.create_from_image(projector())
	return mask

func _slot():
	var group=Node3D.new()
	group.name="LampPair%d"%slots.size()
	group.visible=false
	add_child(group)
	var profile={holder=group,owner_id=0,heads=[],tails=[],strength=.0}
	for side in 2:
		var low=SpotLight3D.new()
		low.name="Low%d"%side
		low.light_bake_mode=Light3D.BAKE_DISABLED
		low.light_indirect_energy=.0
		low.light_volumetric_fog_energy=.82
		low.spot_angle=27.5
		low.spot_angle_attenuation=.87
		low.spot_range=18.9
		low.spot_attenuation=1.163
		low.shadow_enabled=true
		low.shadow_bias=.042
		low.shadow_normal_bias=.36
		low.shadow_opacity=.94
		low.light_projector=_mask()
		group.add_child(low)
		profile.heads.append(low)
		var red=OmniLight3D.new()
		red.name="Rear%d"%side
		red.light_bake_mode=Light3D.BAKE_DISABLED
		red.light_indirect_energy=.0
		red.light_volumetric_fog_energy=.26
		red.omni_range=2.41
		red.omni_attenuation=1.2
		red.light_size=.089
		group.add_child(red)
		profile.tails.append(red)
	slots.append(profile)
	return profile

func _release(slot):
	if slot.owner_id!=0: claims.erase(slot.owner_id)
	slot.owner_id=0
	slot.strength=.0
	slot.holder.visible=false

func _candidate(rig,eye:Vector3,face:Vector3,view:float,limit:float,power:float):
	if not is_instance_valid(rig) or rig.retired or not rig.is_visible_in_tree() or rig.is_queued_for_deletion(): return
	if rig.intact.length_squared()<.00001: return
	# An unlit parked cab must never take a limited slot from a car
	# braking a few metres farther away. Skip the dark rig before sorting.
	if power<.00001:
		if rig.signals.length_squared()<.00001: return
		if rig.intact.z+rig.intact.w<.00001: return
	var offset=rig.global_position-eye
	var square=offset.length_squared()
	if square>=limit*limit: return
	var distance=sqrt(square)
	if offset.dot(face)+18.<distance*view: return
	var id=rig.get_instance_id()
	var bias=.847 if claims.has(id) else 1.
	candidates.append([distance*bias,id,rig,distance])

func _place(slot,bulbs,power:float,distance:float,range_m:float,level:int):
	var transform_body=bulbs.global_transform
	var gain=1.-smoothstep(range_m*.76,range_m,distance)
	var lights=bulbs.signals
	slot.holder.visible=true
	slot.strength=gain*power
	for i in 2:
		var side=1. if i else -1.
		var main:SpotLight3D=slot.heads[i]
		var shape=transform_body.basis.orthonormalized()*Basis(Vector3.UP,-side*.025)*Basis(Vector3.RIGHT,-.148)
		main.global_transform=Transform3D(shape,transform_body*bulbs.front[i])
		main.light_color=Color("ffe2b4").lerp(Color("e1efff"),bulbs.get_instance_shader_parameter(&"patina")*.57)
		main.spot_range=14.2 if level==0 else 18.9
		main.light_energy=power*gain*bulbs.intact[i]*8.1
		main.visible=main.light_energy>.0005
		var tail:OmniLight3D=slot.tails[i]
		var blink=lights[2+i]
		var color=Color("ff2e18").lerp(Color("ff8a20"),blink*.67)
		var red_strength=(.095*power+.441*lights.x+.19*blink+.377*lights.y)*gain
		tail.global_position=transform_body*(bulbs.rear[i]+Vector3.BACK*.151)
		tail.light_color=color.lerp(Color("fff6eb"),lights.y*.92)
		tail.light_energy=red_strength*bulbs.intact[2+i]
		tail.visible=tail.light_energy>.005

func _near(a,b):
	return a[1]<b[1] if a[0]==b[0] else a[0]<b[0]

func _assign(power:float,quality:int):
	var maximum=BUDGET[quality]
	var reach=REACH[quality]
	candidates.sort_custom(_near)
	active=mini(maximum,candidates.size())
	var kept={}
	for i in active: kept[candidates[i][1]]=true
	for slot in slots:
		if slot.owner_id!=0 and not kept.has(slot.owner_id): _release(slot)
	for k in active:
		var item=candidates[k]
		var id=item[1]
		var target=claims.get(id)
		if not target:
			for spare in slots:
				if spare.owner_id==0:
					target=spare
					break
			if not target: target=_slot()
			claims[id]=target
			target.owner_id=id
		_place(target,item[2],power,item[3],reach,quality)
	# Keep only instance IDs between frames. A vehicle may be retired,
	# temporarily hidden or removed when the user changes the preview.
	candidates.clear()

func present(game,power:float,quality:int):
	var eye=game.camera.global_position
	var axis=-game.camera.global_basis.z
	var span=game.camera.get_viewport().get_visible_rect().size.aspect()
	var cosine=cos(atan(tan(deg_to_rad(game.camera.fov*.5))*sqrt(1.+span*span)))
	var limit=REACH[quality]
	if game.studies:
		var s=game.studies
		if not s.site_mode and not s.earth_mode and s.shell==9 and is_instance_valid(s.model):
			_candidate(s.model.lamps,eye,axis,cosine,limit,power)
	elif game.company and game.company.is_visible_in_tree():
		for frame in game.company.frames.values():
			if not frame.active or frame.sample.building or frame.sample.kind!=9: continue
			_candidate(frame.node.lamps,eye,axis,cosine,limit,power)
	_assign(power,quality)
