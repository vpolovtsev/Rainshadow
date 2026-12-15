extends SceneTree
# [FICTIONAL] Test scenarios exercise invented game rules and effects.

const Scene = preload("res://code/rays/scene.gd")
const Field = preload("res://code/terrain.gd")
var errors = 0

func expect(ok, label):
	print("PASS " if ok else "FAIL ",label)
	if not ok: errors += 1

func forms():
	Field._prepare_forms()
	var ids={}
	var signatures={}
	var agrees=true
	var edges=true
	var highest=-INF
	for x in range(-87,88):
		for z in range(-5,6):
			var stamp=Vector4(x*.125,z*.125,.25,.74)
			ids[Field._variant(stamp)]=true
	expect(ids.size()==128,"signed coordinates cover all 16 profiles and eight orientations")
	for tag in range(128):
		var sample=Field._form(Vector2.ZERO,tag)
		agrees=agrees and sample.r==-1. and sample.g==1. and sample.b==0.
		var profile=PackedFloat32Array()
		var high=-INF
		var low=INF
		for i in 72:
			var dir=Vector2.from_angle(TAU*i/72.)
			var q=Field._form(dir*.96,tag)
			profile.append(q.r)
			low=minf(low,q.r)
			high=maxf(high,q.r)
			var empty=Field._form(dir*1.529,tag)
			edges=edges and empty==Color(0.,0.,0.,0.)
			agrees=agrees and q.r>-.8 and q.r<.72 and q.g>=0. and q.g<=1.
		highest=maxf(highest,high)
		agrees=agrees and high>.15 and high-low>.12
		signatures[hash(profile)]=true
	expect(signatures.size()==128 and agrees,"unique uneven crests and shared center depth on all orientations")
	expect(edges,"every form tapers to zero before the cell cutoff")
	print("Largest normalized rim sample ",highest)

func _initialize():
	forms()
	var t = Field.new()
	t._bench.resize(4096)
	t._paving.resize(4096)
	t._gravel.resize(4096)
	t._contour = Image.create_empty(2048,2048,false,Image.FORMAT_RF)
	t._grade = 0.
	t._spoil = Image.create_from_data(Field.SPOIL_EDGE,Field.SPOIL_EDGE,false,Image.FORMAT_RG8,FileAccess.get_file_as_bytes("res://assets/terrain/spoil.bin"))
	var s = Scene.new()
	var cam = {global_basis=Basis.IDENTITY,optical_axis=Vector3.ZERO}
	var p = Vector2(8,8)
	s._eye = Vector3(8,10,64)
	s._ground(t,cam)
	s._sample(t,9223372036854775807)
	var tile = s._tiles[Vector2i.ZERO]
	var old = tile.draw.key
	s._eye.x += 118.
	s._ground(t,cam)
	s._sample(t,9223372036854775807)
	expect(tile.draw.key == old,"loaded tile retained at 118 m")
	var base = t.height(p)
	t.stamp(p,4.,.71)
	s._ground(t,cam)
	expect(not tile.draw.is_empty(),"surface remains present during replacement")
	for i in 100:
		if s._pending.is_empty(): break
		s._ground(t,cam)
	expect(tile.draw.key != old,"stationary retained tile replaced")
	expect(s.retired.count(old)==1,"old key retired exactly once")
	var sampled = false
	for entry in s.additions:
		if entry.key == tile.draw.key:
			for v in entry.vertices:
				if v.x==8 and v.z==8: sampled = absf(v.y-base+.71)<.001
	expect(sampled,"replacement contains new height")
	var serial = s._serial
	for i in 20: s._ground(t,cam)
	expect(s._serial==serial and s._pending.is_empty(),"idle rebuilds stop")
	var cell = t._cell(Vector2(32.,32.))
	t.stamp(Vector2(32.,32.),4.,.74)
	for offset in [0,-1,-64,-65]:
		expect(t._work.has(cell+offset),"tile corner stored "+str(offset))
	expect(absf(t._clods(Vector2(2.125,-4.75))-t._clods(Vector2(-5.875,3.25)))<.0001,"repeat path agrees across negative coordinates")
	var peak = -INF
	var low = INF
	var base_height = t._base(Vector2(32.,32.))
	for i in 64:
		var q = Vector2(32.,32.)+Vector2.from_angle(TAU*i/64.)*3.84
		peak = maxf(peak,t.height(q)-base_height)
		low = minf(low,t.height(q)-base_height)
	expect(peak>.12 and peak-low>.1,"uneven displaced crest")
	for i in 18: t.stamp(Vector2(32.,32.),4.,.74)
	expect(t.height(Vector2(32.,32.))>=-1.851,"successive impacts have a bounded floor")
	# The private view shares immutable maps but never the active cell runs.
	var draft=Field.new()
	draft.study_from(t)
	var previous=t._stamp_table().get_data()
	expect(draft._stamp_table().get_data()==previous and not draft._subwork.is_empty(),"study starts from crowded cells too")
	var focus=Vector2(39.,39.)
	draft.stamp(focus,2.,.62)
	expect(t._stamp_table().get_data()==previous and draft.height(focus)<t.height(focus)-.5,"local change stays outside the original index")
	s._eye=Vector3(8,10,64)
	var first_key=tile.draw.key
	s._ground(draft,cam)
	s._sample(draft,9223372036854775807)
	var other=s._tiles[Vector2i.ZERO].draw.key
	expect(other!=first_key and s.retired.count(first_key)==1,"private terrain retires the old query even in an unchanged cell")
	s._ground(t,cam)
	s._sample(t,9223372036854775807)
	expect(s._tiles[Vector2i.ZERO].draw.key!=other and s.retired.count(other)==1,"returning to the field retires the private query")
	draft.free()
	var ground = preload("res://code/sim/ground.gd").new()
	ground.setup(400.,[])
	ground.mark(Vector2(6.,6.),4.)
	expect(ground.surface(Vector2(6.,6.))<.8 and ground.surface(Vector2(11.,6.))>=1.,"scar matches footprint rather than grid boundaries")
	var strip = ground.register_border(Vector2(11.,1.),Vector2(11.,6.),true)
	expect(ground.protection(Vector2(12.2,1.))<.8 and ground.protection(Vector2(19.,4.))==1.,"cover crosses cell seam")
	strip.intact = false
	expect(ground.protection(Vector2(12.2,1.))==1.,"broken cover no longer protects")
	t.free()
	quit(errors)

