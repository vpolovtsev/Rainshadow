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
var clump = SphereMesh.new()
var material = ShaderMaterial.new()
var patches = []
var land
var crumbs=preload("res://code/atmos/crumbs.gd").new()
var rng = RandomNumberGenerator.new()

func setup(field):
	land = field
	clump.radius = .54
	clump.height = 1.05
	clump.radial_segments = 9
	clump.rings = 5
	material.shader = SHADER
	material.set_shader_parameter(&"powder",land._region==4 or land._surface.get_shader_parameter(&"winter")==true)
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
	for batch in patches:
		if p.distance_squared_to(batch.center)>pow(batch.reach+radius*1.54,2): continue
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

func scatter(p:Vector2, radius:float, family:String, clock:float, quality:int, quiet=false,sources=PackedVector3Array()):
	var row=not sources.is_empty()
	var leaves=family=="leaves"
	var masonry = family=="stone"
	var vehicle = family=="metal"
	var wood = family=="timber"
	var soil = family=="earth"
	var n = ([73,218,326] if soil else ([86,268,387] if masonry else [23,51,86]))[quality]
	var primary = maxi(12,roundi(n*clampf(radius*.25,.43,1.35)))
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
	if soil: Forms._prepare_forms()
	for i in count:
		var angle = rng.randf()*TAU
		var scale_factor = pow(rng.randf(),3.18 if soil else 2.83)
		var length = (.032+.236*scale_factor if soil else .064+.567*scale_factor)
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
		if soil and i<primary and i%3==0:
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
			extent*=1.+.65*clampf(best,0.,1.)
		if masonry and i%3!=0: offset *= .67
		var delta = Vector2.from_angle(angle)*radius*offset
		if i>=primary:
			# Smaller pieces land in loose pockets around the larger ones.
			var parent=offsets[3*((i-primary)%(primary/3))]
			delta=Vector2(parent.x,parent.z)+Vector2.from_angle(angle)*(.053+.32*sqrt(scale_factor))
			extent*=.45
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
		if row:
			spawn=sources[i%sources.size()]-node.position+Vector3(rng.randf_range(-.12,.12),rng.randf_range(.01,.28),rng.randf_range(-.12,.12))
			duration=rng.randf_range(.33,.68) if masonry else rng.randf_range(.49,1.04)
		var shift = spawn-final
		var cue=Color(shift.x,shift.y,shift.z,duration)
		if soil:
			# Retain the same flight seed on the sparse tuft mesh, even
			# though its own instance indices are packed differently.
			c.a=fposmod(float(i)*.618034,1.)
			if sprouts.size()<limit and i<primary and extent.z>.158 and extent.x>.11 and extent.y>.065:
				if offset>.79 and offset<1.39 and land.soft_ground(p+delta)>.79:
					sprouts.append([i,pose,c,cue])
		_put(mm,i,pose,c,cue)
		offsets.append(point)
	patches.append({node=node,center=p,reach=reach,offsets=offsets,bases=bases,soil=soil})
	if not sprouts.is_empty(): Sods.plant(patches.back(),sprouts,material,clock-10. if quiet else clock)
	crumbs.deposit(patches.back(),clock if quiet else clock+1.57)
	if patches.size()>128:
		var oldest=patches.pop_front()
		crumbs.retire(oldest)
		oldest.node.queue_free()
