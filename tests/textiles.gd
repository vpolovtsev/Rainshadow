extends SceneTree
# [FICTIONAL] Check the skinned workwear projection, pose isolation,
# turned handle, folded seam paths and all three generated fabric fields.
const Props=preload("res://code/fieldwork.gd")
const Weave=preload("res://code/people/weave.gd")
var failures=0

func expect(ok,label):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",label)

func _costume(key:String,builder:bool):
	var model=load("res://assets/units/people/"+key+".glb").instantiate()
	var actor=model.find_child("Walker",true,false)
	var mesh=actor.mesh
	var index=actor.find_blend_shape_by_name(&"BenchGrip")
	expect(index==(0 if builder else -1) and mesh.get_surface_count()==1,key+" held pose")
	var arrays=mesh.surface_get_arrays(0)
	var positions:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var flat=arrays[Mesh.ARRAY_CUSTOM0]
	expect(flat is PackedFloat32Array and flat.size()==4*positions.size(),key+" two full pattern layers")
	if not flat is PackedFloat32Array or flat.size()!=4*positions.size():
		model.free()
		return
	var target:PackedVector3Array
	if index>=0: target=mesh.surface_get_blend_shape_arrays(0)[index][Mesh.ARRAY_VERTEX]
	var absolute=mesh.blend_shape_mode==Mesh.BLEND_SHAPE_MODE_NORMALIZED
	var error=0.
	var escape=0.
	var delta=0.
	var changed=0
	var counts=Vector2i.ZERO
	var valid=true
	var bound=AABB()
	for i in positions.size():
		var p=positions[i]
		var uvw=Vector3(flat[i*4],flat[i*4+1],flat[i*4+2])
		var kind=flat[i*4+3]
		var hand=absf(kind-5.)<.001
		if hand:
			counts[int(p.x>0.)]+=1
			bound=bound.expand(uvw)
		elif kind>=11.99 and kind<=14.851:
			valid=valid and arrays[Mesh.ARRAY_TEX_UV2][i].x>.04 and uvw.length()<=18.
		else:
			var pocket=not builder and kind>=7.99 and kind<=11.001 and absf(kind-roundf(kind))<.001
			var headwear=not builder and kind>=15.99 and kind<=29.01 and absf(kind-roundf(kind))<.001
			valid=valid and (pocket or headwear or absf(kind-3.)<.001)
			error=maxf(error,p.distance_to(uvw))
		valid=valid and uvw.is_finite() and p.is_finite()
		if index<0: continue
		var shift=(target[i]-(p if absolute else Vector3.ZERO)).length()
		if hand and p.x>0.:
			if shift>.001: changed+=1
			delta=maxf(shift,delta)
		else: escape=maxf(escape,shift)
	expect(valid and error<.0002,"%s bind positions %.6f m"%[key,error])
	expect(mini(counts.x,counts.y)>725 and bound.size.x>.129 and bound.size.y>.188 and bound.size.z>.024,"%s glove points %s, open span %s"%[key,counts,bound.size])
	if builder:
		expect(escape<.00002 and changed>420 and delta>.038 and delta<.07,"%s fitted %d vertices %.5f m, outside right hand %.7f m"%[key,changed,delta,escape])
	model.free()

func _props():
	var mallet=Props.mesh("mallet").surface_get_arrays(0)
	var grain=Props.finish.get_shader_parameter("sawn")
	expect(grain.get_width()==1024 and grain.get_height()==512,"Shared radial timber field")
	var iron=0
	var wood=0
	var vest=Props.mesh("vest").surface_get_arrays(0)
	var stitches=0
	var longest=0.
	var ends=0
	var valid=true
	for uv in mallet[Mesh.ARRAY_TEX_UV]:
		if uv.x==10.: wood+=1
		elif uv.x==15.: iron+=1
		else: valid=false
	for i in vest[Mesh.ARRAY_TEX_UV].size():
		if vest[Mesh.ARRAY_TEX_UV][i].x!=16.: continue
		stitches+=1
		var cut=vest[Mesh.ARRAY_TEX_UV2][i]
		if cut.x==0.: ends+=1
		valid=valid and cut.is_finite() and cut.x>=0. and cut.y==2.
		longest=maxf(longest,cut.x)
	expect(valid and iron>=1500 and wood>=1200,"Metal %d and ash %d tagged separately"%[iron,wood])
	expect(stitches>1100 and ends>18 and longest>.48 and longest<2.,"Seams %d vertices, %d starts, longest %.3f m"%[stitches,ends,longest])

func _initialize():
	for key in ["gloves","twill","canvas"]:
		var width=512 if key=="twill" else 1024
		var bytes=FileAccess.get_file_as_bytes("res://assets/units/people/"+key+".bin")
		var pattern=Weave.pattern(key)
		expect(bytes.size()==4*width*width and pattern.get_width()==width and pattern.get_height()==width and pattern==Weave.pattern(key),key+" shared full resolution field")
		var lo=[255,255,255,255]
		var hi=[0,0,0,0]
		for i in range(0,bytes.size(),4*67):
			for c in 4:
				lo[c]=mini(lo[c],bytes[i+c])
				hi[c]=maxi(hi[c],bytes[i+c])
		var live=true
		for c in 4: live=live and hi[c]-lo[c]>14
		expect(live,"%s slope, tone and finish %s to %s"%[key,lo,hi])
	for i in 4:
		_costume("builder_%d"%i,true)
		_costume("crew_%d"%i,false)
	_props()
	print("END failures=",failures)
	quit(int(failures!=0))
