extends Node3D
# [FICTIONAL] Audio and visual effects use authored game timing and response curves.

# One batch per impacted patch. Geometry persists after the short trajectories
# end. The GPU only needs start offsets, flight time and a shared field clock.
const Forms = preload("res://code/terrain.gd")
const Sods=preload("res://code/terrain/sods.gd")
const SHADER = preload("res://code/atmos/fragments.gdshader")
const PALETTE = {
	"earth":["544437","665442","493b32","7c6a56","675140"],
	"stone":["887b6e","978976","aa927a","766551","b5ab96","7b4c35"],
	"timber":["5e4930","766248","4b402a","4a4829"],
	"leaves":["4a5326","636a2b","384122","3a4726","5f5031"],
	"metal":["433c37","252522","4c4033","736a58","1e1c1c"]
}
var shape:Mesh
var clump=preload("res://code/terrain/clod.gd").mesh()
var billows
var asphalt=preload("res://code/terrain/pavement.gd").new()
var ledges=preload("res://code/terrain/ledge.gd").new()
var powder=false
var material = ShaderMaterial.new()
var patches = []
var land
var crumbs=preload("res://code/atmos/crumbs.gd").new()
var rng = RandomNumberGenerator.new()

func setup(field):
	land = field
	powder=land._region==4 or land._surface.get_shader_parameter(&"winter")==true
	ledges.bind(field,powder)
	asphalt.bind(field,powder)
	if land._region!=3: Sods.mesh()
	material.shader = SHADER
	material.set_shader_parameter(&"powder",powder)
	material.set_shader_parameter("deposits",land._surface.get_shader_parameter("photos"))
	material.set_shader_parameter("heights",land._surface.get_shader_parameter("spoil_slope"))
	material.set_shader_parameter("surface_map",preload("res://assets/units/column/enamel.png"))
	# An irregular broken prism with chipped corners and a tilted fracture face.
	var stone = SurfaceTool.new()
	stone.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring = [Vector2(-.48,-.32),Vector2(-.31,-.51),Vector2(.32,-.46),Vector2(.54,-.29),Vector2(.39,.43),Vector2(-.36,.47),Vector2(-.5,.21)]
	var bottom = []
	var top = []
	for i in ring.size():
		var v = ring[i]
		bottom.append(Vector3(v.x,-.48,v.y))
		top.append(Vector3(v.x*(.76+.18*cos(i)),.35+.17*sin(i*2.94+1.2),v.y*.81))
	for i in ring.size():
		var j = (i+1)%ring.size()
		for tri in [[bottom[i],bottom[j],top[i]],[top[i],bottom[j],top[j]],
				[top[i],top[j],Vector3(0,.52,0)],[bottom[j],bottom[i],Vector3(0,-.48,0)]]:
			var normal = (tri[2]-tri[0]).cross(tri[1]-tri[0]).normalized()
			for v in tri:
				stone.set_normal(normal)
				stone.add_vertex(v)
	shape = stone.commit()
	# [FICTIONAL] Instantiate the fragment material at map load. The first
	# live cut should not have to prepare the shader on the render thread.
	material.get_rid()
	asphalt.finish.get_rid()

# [FICTIONAL] Set the larger clods into the lip. Small fragments use the
# center sample. Retain the initial shape when a later cut tilts it again.
func _rest(sample:Vector2,offset:Vector3,base:float,basis:Basis,soil:bool) -> Transform3D:
	var y=land.height(sample)
	if soil:
		var span=maxf(basis.z.length(),basis.x.length())
		if span>.135:
			var run=span*.355
			var a=land.height(sample-Vector2(run,0.))
			var b=land.height(sample+Vector2(run,0.))
			var c=land.height(sample-Vector2(0.,run))
			var d=land.height(sample+Vector2(0.,run))
			var normal=Vector3(a-b,2.*run,c-d).normalized()
			basis=Basis(Quaternion(Vector3.UP,Vector3.UP.lerp(normal,.81).normalized()))*basis
			y-=clampf((y-(a+b+c+d)*.25)*.66,0.,basis.y.length()*.42)
		y+=minf(0.,land._clods(sample))*.034
	return Transform3D(basis,Vector3(offset.x,y+offset.y-base,offset.z))

func resettle(p:Vector2,radius:float):
	if billows: billows.ash.resettle(land,p,radius)
	for batch in patches:
		if p.distance_squared_to(batch.center)>pow(batch.reach+radius*1.54,2): continue
		if batch.has("shelves"): ledges.update(land,batch,p,radius)
		if batch.has("seal"): asphalt.seal.update(land,batch,p,radius)
		if batch.has("paving"): asphalt.update(land,batch,p,radius)
		var mm = batch.node.multimesh
		for i in mm.instance_count:
			var pt = batch.offsets[i]
			var sample = batch.center+Vector2(pt.x,pt.z)
			if p.distance_squared_to(sample)>radius*radius*2.37: continue
			# Keep authored orientation in CPU memory. GPU readback would stall
			# a dense chain of edits, and a dummy device returns identity.
			var pose=_rest(sample,pt,batch.node.position.y,batch.bases[i],batch.soil)
			mm.set_instance_transform(i,pose)
			if batch.has("turf"): Sods.follow(batch,i,pose)
			if batch.fallout.has(i): billows.refit(batch.fallout[i],batch.node.position+pose.origin)

func _put(mm:MultiMesh,i:int,pose:Transform3D,color:Color,trajectory:Color):
	mm.set_instance_transform(i,pose)
	mm.set_instance_color(i,color)
	mm.set_instance_custom_data(i,trajectory)

func _kick(mm:MultiMesh,i:int,pose:Transform3D,cue:Color):
	mm.set_instance_transform(i,pose)
	mm.set_instance_custom_data(i,cue)

# [FICTIONAL] Wall chips and twigs begin on the actual broken bays.
# A large building keeps its own high, slow plume of loose material.
func scatter_deposit(debris,clock:float,quality:int,quiet=false):
	var family="metal" if debris.get("car",false) else ("stone" if debris.stone else "timber")
	scatter(debris.p,debris.radius,debris.get("family",family),clock,quality,quiet,debris.get("sources",PackedVector3Array()))

# [FICTIONAL] Sample the exposed surface once at the opening. Separate
# the cool chipped road from dusty loam, blown sand and a winter cap.
func _soil(p:Vector2) -> float:
	if powder: return -1.
	if land.soft_ground(p)<.41: return 1.
	return -.5 if land._region==3 else 0.

func scatter(p:Vector2, radius:float, family:String, clock:float, quality:int, quiet=false,sources=PackedVector3Array(),push=Vector2.ZERO):
	var rolling=not push.is_zero_approx()
	var row=not sources.is_empty()
	var leaves=family=="leaves"
	var masonry = family=="stone"
	var vehicle = family=="metal"
	var wood = family=="timber"
	var soil = family=="earth"
	var n = ([73,218,326] if soil else ([86,268,387] if masonry else [23,51,86]))[quality]
	var primary = maxi(12,roundi(n*clampf(radius*.25,.43,1.35)))
	if rolling: primary=clampi(primary/3,5,34)
	var count=primary+(primary/2 if soil and quality>0 else 0)
	rng.seed = hash(p)+roundi(radius*157.)+patches.size()
	var mm = MultiMesh.new()
	mm.mesh = clump if soil else shape
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.instance_count = count
	var node = MultiMeshInstance3D.new()
	node.multimesh = mm
	node.position = Vector3(p.x,land.height(p),p.y)
	node.material_override = material
	node.set_instance_shader_parameter("soil",soil)
	node.set_instance_shader_parameter("stone",masonry)
	var bed=_soil(p) if soil else 0.
	if soil: node.set_instance_shader_parameter("bed",bed)
	node.set_instance_shader_parameter("born",clock-10. if quiet else clock)
	node.visibility_range_end = 152. if masonry else 98.
	node.visibility_range_end_margin = 8.
	var reach = radius*2.4
	for position in sources: reach=maxf(reach,position.distance_to(node.position)+.75)
	node.custom_aabb = AABB(Vector3(-reach,-4.,-reach),Vector3(2.*reach,16.,2.*reach))
	add_child(node)
	var offsets = PackedVector3Array()
	var palette = PALETTE[family]
	var bases:Array[Basis]=[]
	var sprouts=[]
	var limit=mini(primary/7,12 if quality==1 else 19) if soil and quality>0 and land._region!=3 else 0
	var tag=Forms._variant(Vector4(p.x,p.y,0.,0.))
	var fallout={}
	var dust=0
	var capacity=0
	if soil:
		Forms._prepare_forms()
		if billows and billows.quality>0 and quality>0 and not quiet and radius>.78:
			var near=not billows.eye.is_finite() or billows.eye.distance_squared_to(node.position)<69.*69.
			if near: capacity=24 if quality==1 else 40
	var patch_size=clampf(sqrt(radius*.25),.49,1.05)
	for i in count:
		var angle = rng.randf()*TAU
		var shoulder=soil and i<primary and i%3==0
		var scale_factor = pow(rng.randf(),3.18 if soil else 2.83)
		var length=.064+.567*scale_factor
		if soil:
			# Heavy sheets stay at the rim. The high scatter is mostly
			# small chips. A tiny cut cannot lift a lawn-sized sheet.
			length=(.027+.182*scale_factor if shoulder else .012+.086*scale_factor)*patch_size
			if bed>.6: length*=.81
			elif bed<-.1 and bed>-.9: length*=.78
		var thickness = length*rng.randf_range(.31,.74)
		var width = length*rng.randf_range(.47,1.15)
		if wood or vehicle:
			thickness *= .22
			width *= .41
			length *= 1.57
		var extent = Vector3(width,thickness,length)
		if row:
			extent*=.43 if masonry else .62
			if leaves: extent*=Vector3(.35,.066,.65)
		var offset = rng.randf_range(.48,1.98) if soil else rng.randf_range(.31,1.59)
		if shoulder:
			# Heavy clods favor the raised parts of this particular lip.
			# Keep a few well outside it to break up the silhouette.
			var best=-INF
			for j in 4:
				var direction=rng.randf()*TAU
				var distance=rng.randf_range(.79,1.36)
				var form=Forms._form(Vector2.from_angle(direction)*distance,tag)
				var rank=form.a*.69+form.r+.15*rng.randf()
				if rank>best:
					best=rank
					offset=distance
					angle=direction
			extent*=1.+.41*clampf(best,0.,1.)
		if soil:
			extent.y*=.91 if bed<.5 else .58
			if shoulder and bed<.5: extent.x*=1.06
		if masonry and i%3!=0: offset *= .67
		var delta = Vector2.from_angle(angle)*radius*offset
		if rolling:
			var origin=sources[i%sources.size()]-node.position
			delta=Vector2(origin.x,origin.z)+push*radius*(.353+.819*rng.randf())+delta*.711
			extent*=.443 if masonry else .351
		if i>=primary:
			# Smaller pieces land in loose pockets around the larger ones.
			var parent=offsets[3*((i-primary)%(primary/3))]
			delta=Vector2(parent.x,parent.z)+Vector2.from_angle(angle)*(.053+.32*sqrt(scale_factor))
			extent*=.77
		var contact = extent.y*(.05 if soil else .18)
		if masonry and not row: contact += rng.randf_range(.0,.32)*maxf(0.,1.-offset)
		var point=Vector3(delta.x,contact,delta.y)
		var rotation = Basis.from_euler(Vector3(rng.randf_range(-.23,.22),rng.randf()*TAU,rng.randf_range(-.31,.31)))
		var basis=rotation.scaled_local(extent)
		bases.append(basis)
		var pose=_rest(p+delta,point,node.position.y,basis,soil)
		var final=pose.origin
		var c = Color(palette[rng.randi_range(0,palette.size()-1)]).srgb_to_linear()
		var spawn = final*rng.randf_range(.04,.41)
		spawn.y = rng.randf_range(1.75,5.82) if masonry else rng.randf_range(.32,1.32)
		var duration = rng.randf_range(.61,1.25) if masonry else rng.randf_range(.43,1.18)
		if soil:
			# Short low arcs for slabs from the shoulder. Use the actual
			# ground at the peel point along the lip, including a prior cut.
			var bulk=smoothstep(.059,.182,maxf(extent.x,extent.z))
			var height_key=spawn.y-.32
			var time_key=(duration-.43)/.75
			var launch=clampf(.48+.42*height_key,.0,.96)
			spawn=spawn.lerp(final*launch,bulk)
			var inner=.26+.819*height_key
			if bulk>.001:
				var lift=land.height(p+Vector2(spawn.x,spawn.z))-node.position.y
				inner=lerpf(inner,lift+.088,bulk)
			spawn.y=inner*minf(1.,.49+patch_size) if bulk<=.001 else inner
			var short_arc=.295+.214*time_key
			duration=lerpf(.437+.699*time_key,short_arc,bulk)*(.61+.39*patch_size)
		if row:
			spawn=sources[i%sources.size()]-node.position+Vector3(rng.randf_range(-.12,.12),rng.randf_range(.01,.28),rng.randf_range(-.12,.12))
			duration=rng.randf_range(.33,.68) if masonry else rng.randf_range(.49,1.04)
		if rolling: duration*=.537
		var shift = spawn-final
		var cue=Color(shift.x,shift.y,shift.z,duration)
		if soil:
			# Retain the same flight seed on the sparse tuft mesh, even
			# though its own instance indices are packed differently.
			c.a=fposmod(float(i)*.618034,1.)
			if fallout.size()<capacity and i<primary and extent.z>.073:
				var puff=extent.z>.115 and dust<capacity/4
				if puff: dust+=1
				fallout[i]=billows.loosen(node.position+final,cue,clock,c.a,bed,extent.z,puff)
			if sprouts.size()<limit and i<primary and extent.z>.158 and extent.x>.11 and extent.y>.065:
				if offset>.79 and offset<1.39 and land.soft_ground(p+delta)>.79:
					sprouts.append([i,pose,c,cue])
		_put(mm,i,pose,c,cue)
		offsets.append(point)
	patches.append({node=node,center=p,reach=reach,offsets=offsets,bases=bases,soil=soil,fallout=fallout})
	if soil or (vehicle and not row):
		asphalt.anchor(land,patches.back(),radius,clock-10. if quiet else clock,quality)
	if soil and bed<=.0:
		ledges.anchor(land,patches.back(),radius,clock-10. if quiet else clock,quality)
	if not sprouts.is_empty(): Sods.plant(patches.back(),sprouts,material,clock-10. if quiet else clock)
	crumbs.deposit(patches.back(),clock if quiet else clock+1.57)
	if patches.size()>128:
		var oldest=patches.pop_front()
		crumbs.retire(oldest)
		oldest.node.queue_free()

# [FICTIONAL] Draw the actual fragment layouts once behind the valley
# loading screen. Material creation alone misses the multimesh formats.
func prepare(eye:Camera3D):
	var stage=Node3D.new()
	add_child(stage)
	stage.global_transform=eye.global_transform.translated_local(Vector3(0.,0.,-7.))
	var shapes=[shape,asphalt.mesh(),asphalt.seal.mesh()]
	for i in shapes.size():
		var mm=MultiMesh.new()
		mm.mesh=shapes[i]
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_custom_data=true
		mm.use_colors=i==0
		mm.instance_count=1
		mm.set_instance_transform(0,Transform3D(Basis.IDENTITY,Vector3(i-1.,0.,0.)))
		mm.set_instance_custom_data(0,Color(-10.,.4,.7,.72))
		if i==0: mm.set_instance_color(0,Color.WHITE)
		var node=MultiMeshInstance3D.new()
		node.multimesh=mm
		node.material_override=material if i==0 else asphalt.finish
		node.custom_aabb=AABB(Vector3(-4.,-3.,-3.),Vector3(8.,6.,6.))
		stage.add_child(node)
		if i==0: node.set_instance_shader_parameter(&"born",-10.)
	await RenderingServer.frame_post_draw
	stage.queue_free()
