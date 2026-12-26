extends SceneTree
# [FICTIONAL] Cross-check the two CPU grade samplers against the same
# input records. Also exercise the script-only route on portable checkouts.
const Field=preload("res://code/terrain.gd")
const Match=preload("res://code/match.gd")
var failures=0
var rng=RandomNumberGenerator.new()
var total=0
var fast=0
var slow=0
var wanted=false

func _initialize(): call_deferred("compare")

func expect(ok,label):
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures+=1

func _near(a:Vector2,radius:float) -> Vector2:
	return a+Vector2(rng.randf_range(-radius,radius),rng.randf_range(-radius,radius))

func _check(field,points:PackedVector2Array,label:String):
	var expected=PackedVector3Array()
	var at=Time.get_ticks_usec()
	for p in points:
		expected.append(Vector3(field._height_script(p),field._depth_script(p),field._verge_script(p)))
	slow+=Time.get_ticks_usec()-at
	var actual=PackedVector3Array()
	at=Time.get_ticks_usec()
	for p in points:
		actual.append(Vector3(field.height(p),field.cut_depth(p),field.verge(p)))
	fast+=Time.get_ticks_usec()-at
	var worst=Vector3.ZERO
	var bad=0
	for i in points.size():
		var delta=(expected[i]-actual[i]).abs()
		worst=worst.max(delta)
		if not actual[i].is_finite() or delta.x>.00013 or delta.y>.00001 or delta.z>.00015:
			if bad<2: print("DIFF ",points[i]," script ",expected[i]," other ",actual[i])
			bad+=1
	total+=points.size()
	expect(not bad,"%s at %d contacts, max errors in microns %s"%[label,points.size(),worst*1.e6])

func _region(region:int):
	var sim=Match.new()
	sim.setup({faction=0,region=region,seed=17091,players=2,ffa=false,light=1,weather=1},true)
	var field=Field.new()
	root.add_child(field)
	field.setup(sim)
	expect((field._contacts!=null)==wanted,"Sampler selected on landscape %s"%region)
	var points=PackedVector2Array()
	for i in 7000: points.append(_near(Vector2.ZERO,1235.))
	for i in 3800: points.append(_near(Vector2.ZERO,213.))
	for home in sim.starts:
		for i in 210: points.append(_near(home,61.))
	for line in sim.ground.spokes:
		for i in 72:
			var p=Vector2(line.x,line.y).lerp(Vector2(line.z,line.w),rng.randf())
			points.append(_near(p,6.2))
	for lane in field.lanes:
		for v in lane:
			for i in 13: points.append(_near(v,6.))
	if field.city:
		for j in field.city.crossings:
			for i in 94: points.append(_near(Vector2(j.x,j.y),7.31))
	_check(field,points,"Roads and grades %s"%region)
	points.clear()
	var anchors=[Vector2(-32.,-64.),Vector2(160.9447,156.5449),Vector2(32.,.0),
		Vector2(3.999,4.001),Vector2(-203.01,174.06),Vector2(-.02,-.08)]
	for center in anchors:
		for i in 20:
			var p=_near(center,4.12)
			var r=rng.randf_range(.182,5.38)
			field.stamp(p,r,rng.randf_range(.06,1.21))
			for k in 47: points.append(_near(p,r*1.51))
		for step in [-4.,.0,4.]:
			for eps in [-.0001,.0,.0001]:
				points.append(center+Vector2(step,eps))
				points.append(center+Vector2(eps,step))
	_check(field,points,"Overlapping edits %s"%region)
	var sample=PackedVector2Array()
	for i in anchors.size():
		var origin=anchors[i]
		var angle=rng.randf_range(-13.,13.)
		for part in 5: field.dig(origin,angle,.2)
		for n in 503: sample.append(_near(origin,5.43))
		for n in 253:
			sample.append(origin+Vector2(rng.randf_range(-5.,5.),rng.randf_range(-2.,2.)).rotated(-angle))
	_check(field,sample,"Trench beside shell holes %d"%region)
	expect((field._contacts!=null)==wanted,"Sampler retained after trench excavation %s"%region)
	var study=Field.new()
	study.study_from(field)
	var saved=field.height(anchors[1])
	const TARGET=Vector2(128.,-128.)
	var y=field.height(TARGET)
	study.stamp(TARGET,3.63,.71)
	expect(study.city==field.city and (study._contacts!=null)==wanted and
		is_equal_approx(saved,study.height(anchors[1])) and field.height(TARGET)==y and
		study.height(TARGET)<y-.2,"Copied history, isolated study %s"%region)
	_check(study,points.slice(0,2311),"Copied cuts %s"%region)
	study.free()
	field.free()

func compare():
	rng.seed=98237
	wanted=ClassDB.class_exists(&"RainshadowSurface") and not "--script-ground" in OS.get_cmdline_user_args()
	if FileAccess.file_exists("res://code/native/rainshadow_grade.gdextension") and OS.has_feature("windows") and OS.has_feature("single"):
		expect(ClassDB.class_exists(&"RainshadowSurface"),"Native extension registered when present")
	print("SAMPLER ", "C++" if wanted else "GDScript")
	if wanted:
		var blank=ClassDB.instantiate(&"RainshadowSurface")
		var small=PackedByteArray([0,1,2])
		expect(not blank.prepare(Vector2.ZERO,1,.83,small,small,small,small) and
			not blank.append_cut(0,Vector4.ONE) and blank.height(Vector2.ZERO)==0.,"An incomplete buffer cannot be sampled")
	for region in 5: _region(region)
	print("SAMPLES ",total," script ",slow," us active ",fast," us")
	print("END failures=",failures)
	quit(1 if failures else 0)
