extends SceneTree
# [FICTIONAL] Exercise the exported blink end points after the full authoring
# and import path. Check every continuous intermediate position of the lids.
const Weave=preload("res://code/people/weave.gd")
const DIR="res://assets/units/people/"
var failures=0

func expect(ok,label):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",label)

func _face(key):
	var model=load(DIR+key+".glb").instantiate()
	var arrays=model.find_child("Walker",true,false).mesh.surface_get_arrays(0)
	var p:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var idx:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
	var mark:PackedFloat32Array=arrays[Mesh.ARRAY_CUSTOM0]
	var uv:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV2]
	var delta=PackedVector3Array()
	delta.resize(p.size())
	var line=PackedVector3Array()
	var fans=[Vector2i.ZERO,Vector2i.ZERO]
	var tips=[Vector2i.ZERO,Vector2i.ZERO]
	var reach=0.
	var fixed=0
	var count=0
	for k in p.size():
		var kind=mark[k*4+3]
		if kind<11.8 or kind>14.9: continue
		delta[k]=Vector3(mark[k*4],mark[k*4+1],mark[k*4+2])*(-.000915)
		var side=int(uv[k].x>.5)
		if kind<13.8:
			var row=int(kind>12.8)
			if absf(kind-12.-row)<.001: fans[side][row]+=1
			if absf(kind-12.38-row)<.001: tips[side][row]+=1
		else:
			count+=1
			reach=maxf(reach,delta[k].length())
			if kind>14.849 and delta[k].is_zero_approx(): fixed+=1
			if absf(kind-14.)<.001: line.append(p[k]+delta[k])
	expect(count==2304 and fixed==144 and reach>.004 and reach<.009,
		"%s %d lid positions, %d pinned, %.5f m travel"%[key,count,fixed,reach])
	expect(fans==tips and fans==[Vector2i(156,78),Vector2i(156,78)],
		"%s matching upper and lower lash roots %s and tips %s"%[key,fans,tips])
	var paired=0
	for i in line.size():
		for j in range(i+1,line.size()):
			if line[i].distance_to(line[j])<.000002: paired+=1
	expect(line.size()==144 and paired==70,"%s %d pairs and four shared corners close within 2 microns"%[key,paired])
	var least=INF
	var triangles=0
	for i in range(0,idx.size(),3):
		var j=idx[i]
		var k=idx[i+1]
		var l=idx[i+2]
		var kind=maxf(mark[4*j+3],maxf(mark[4*k+3],mark[4*l+3]))
		if kind<13.8 or kind>14.9: continue
		triangles+=1
		var ab=(p[k]-p[j])*1000.
		var ac=(p[l]-p[j])*1000.
		var u=(delta[k]-delta[j])*1000.
		var v=(delta[l]-delta[j])*1000.
		# Signed area in the resting face plane is a quadratic. A triangle
		# can invert twice between successive screenshots. Include its vertex.
		var c=ab.cross(ac).z
		var b=ab.cross(v).z+u.cross(ac).z
		var a=u.cross(v).z
		var winding=signf(c)
		least=minf(least,minf(absf(c),winding*(a+b+c)))
		if absf(a)>.0000000001:
			var t=-b/(2.*a)
			if t>0. and t<1.: least=minf(least,winding*((a*t+b)*t+c))
	expect(triangles>4464 and least>.000001,"%s %d triangles including both bridges, minimum signed double area %.7f"%[key,triangles,least])
	model.free()

func _maps():
	var irides=DIR+"irides.bin"
	var charts=FileAccess.get_file_as_bytes(irides)
	expect(charts.size()==1920*2304*2,"Twenty paired iris and sclera patches")
	if charts.size()!=1920*2304*2: return
	var eyes=Weave.linear_field(irides,1920,2304,Image.FORMAT_RG8)
	expect(eyes.get_size()==Vector2(1920,2304),"Linear two channel eye texture")
	var distinct={}
	for tile in 20:
		var offset=((tile%5)*384+floori(tile*.2)*576*1920)*2
		var ring=0
		var branches=0
		var sample=PackedByteArray()
		for row in range(0,576,4):
			var at=offset+3840*row
			for x in range(0,768,6):
				sample.append(charts[at+x])
				if row<384 and charts[at+x]>123: ring+=1
				if row>=384 and charts[at+x+1]>32: branches+=1
		distinct[hash(sample)]=true
		expect(ring>500 and branches>60,"%d iris variation %d and vessels %d"%[tile,ring,branches])
	expect(distinct.size()==20,"Each member has a distinct iris")
	var path=DIR+"follicles.bin"
	var bytes=FileAccess.get_file_as_bytes(path)
	expect(bytes.size()==4480*3072,"One linear hair chart per face")
	if bytes.size()!=4480*3072: return
	var groom=Weave.linear_field(path,4480,3072,Image.FORMAT_R8)
	var tissue=Weave.pattern("tissue")
	expect(groom.get_size()==Vector2(4480,3072) and tissue.get_size()==Vector2(1024,1024),"Shared hair and skin resolution")
	var seen={}
	for id in 20:
		var begin=(id%5)*896+floori(id*.2)*768*4480
		var counts=Vector2i.ZERO
		var signature=PackedByteArray()
		for y in range(1,768,5):
			var row=begin+y*4480
			for x in range(0,896,9):
				var ink=bytes[row+x]
				signature.append(ink)
				if ink>40: counts[int(y>=224)]+=1
		seen[hash(signature)]=true
		expect(counts.x>127 and counts.y>1,"Brow and stubble %d %s"%[id,counts])
	expect(seen.size()==20,"Twenty distinct hair charts")

func _initialize():
	for i in 4:
		_face("crew_%d"%i)
		_face("builder_%d"%i)
	_maps()
	print("END failures=",failures)
	quit(int(failures!=0))
