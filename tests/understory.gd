extends SceneTree
# [FICTIONAL] Follow each root through the shared land and motion attributes.
const Verge=preload("res://code/growth/verge.gd")
var failures=0
var varieties={}

func expect(ok,note):
	print("PASS " if ok else "FAIL ",note)
	if not ok: failures+=1

func _initial(region:int,kind:int):
	var meadow=kind==Verge.COMMON
	var key="%s %s" % [preload("res://code/book.gd").REGIONS[region],"mat" if meadow else "plants"]
	var mesh=Verge.mesh(region,kind)
	var a=mesh.surface_get_arrays(0)
	var v=a[Mesh.ARRAY_VERTEX]
	var uv=a[Mesh.ARRAY_TEX_UV]
	var stage=a[Mesh.ARRAY_TEX_UV2]
	var normal=a[Mesh.ARRAY_NORMAL]
	var tint=a[Mesh.ARRAY_COLOR]
	var tangents=a[Mesh.ARRAY_TANGENT]
	var indices=a[Mesh.ARRAY_INDEX]
	var roots={}
	var foot={}
	var good=mesh.get_surface_count()==1 and mesh==Verge.mesh(region,kind)
	var margins=0
	for i in v.size():
		var t=Vector3(tangents[i*4],tangents[i*4+1],tangents[i*4+2])
		good=good and v[i].is_finite() and uv[i].is_finite() and stage[i].is_finite()
		good=good and stage[i].x in [Verge.SLOT,Verge.MASS] and stage[i].y>=.0 and stage[i].y<=1.
		good=good and absf(normal[i].length_squared()-1.)<.002 and absf(t.length_squared()-1.)<.002
		good=good and absf(t.dot(normal[i]))<.003 and tint[i].g>.002
		if tint[i].a<.05 or tint[i].a>.95: margins+=1
		roots[uv[i]]=true
		if stage[i].y==.0 and v[i].y<0.:
			var contact=v[i]
			if stage[i].x==Verge.MASS:
				if tint[i].a>.01: continue
				contact=(contact+v[i+1])*.5
			var offset=Vector2(contact.x,contact.z).distance_to(uv[i])
			if offset<(.0001 if meadow else .016): foot[uv[i]]=true
	var intact=true
	for j in range(0,indices.size(),3):
		var p=indices[j]
		var q=indices[j+1]
		var s=indices[j+2]
		intact=intact and uv[p]==uv[q] and uv[p]==uv[s]
		intact=intact and (v[p]-v[q]).cross(v[s]-v[q]).length_squared()>1e-13
	var bounds=mesh.get_aabb()
	var roots_min=26 if meadow else [3,3,2,42,42][region]
	expect(good and margins>=24,"%s normals, vein margins, wind and shading"%key)
	expect(intact and roots.size()>=roots_min and roots.size()==foot.size(),"%s has %d planted roots with coherent faces"%[key,roots.size()])
	expect(bounds.size.y>.09 and bounds.size.y<.78 and v.size()<=[442,587,567,1080,990][region],"%s height and geometry cost"%key)
	variations(mesh,region,kind)

func variations(mesh:Mesh,region:int,kind:int):
	var fresh=Verge.new()._make(region,kind)
	var old=mesh.surface_get_arrays(0)
	var new_mesh=fresh.surface_get_arrays(0)
	var same=true
	for data in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2,Mesh.ARRAY_COLOR,Mesh.ARRAY_INDEX]:
		same=same and old[data]==new_mesh[data]
	expect(same,"Seeded growth %d / %d regenerates exactly"%[region,kind])
	varieties[hash(old[Mesh.ARRAY_VERTEX])]=true

func _masks():
	var tiles=Verge.sheets()
	var unique={}
	var valid=tiles.size()==8
	for sheet in tiles:
		valid=valid and sheet.get_width()==128 and sheet.get_height()==256 and sheet.has_mipmaps()
		var through=0
		var opaque=0
		var tallest=0
		var shade=Vector2(1.,0.)
		for y in range(0,256,2):
			for x in range(0,128,2):
				var pixel=sheet.get_pixel(x,y)
				if pixel.r>.53:
					opaque+=1
					tallest=maxi(tallest,y)
					shade.x=minf(shade.x,pixel.g)
					shade.y=maxf(shade.y,pixel.g)
				if pixel.r<.05: through+=1
		valid=valid and opaque>1250 and through>1750 and tallest>231 and shade.y-shade.x>.18
		unique[hash(sheet.get_data())]=true
	expect(valid and unique.size()==8,"Eight different mipmapped sprays leave gaps between the blades")

func _initialize():
	_masks()
	for region in 5:
		_initial(region,Verge.COMMON)
		_initial(region,Verge.LOCAL)
	expect(varieties.size()==10,"All ten regional shapes differ")
	print("END failures=",failures)
	quit(failures)
