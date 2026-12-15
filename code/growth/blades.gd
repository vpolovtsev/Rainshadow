extends RefCounted
# [FICTIONAL] Short meadow under the near camera. Roots are scattered
# across the patch. Each blade has a heel, a smooth bend and a fine tip.
# Linear color samples follow the turf and cut grass in the two leaf atlases.
const COUNT=34
const STEPS=[0.,.35,.73,1.]
const DARK=Color(.036,.054,.009)
const LIGHT=Color(.128,.145,.043)
const STRAW=Color(.219,.192,.082)
static var batch:ArrayMesh

static func mesh() -> ArrayMesh:
	if batch: return batch
	var rng=RandomNumberGenerator.new()
	rng.seed=0xcda429
	var tool=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Space the roots independently from their bends. This is one small
	# piece of a randomly rotated and stretched field of plants.
	for i in COUNT:
		var p=Vector2.from_angle(i*2.399963)*(.186*sqrt((i+rng.randf())/COUNT))
		var direction=Vector2.from_angle(rng.randf()*TAU)
		var lean=(direction+p*2.2).normalized()
		var run=rng.randf_range(.031,.139)
		var height=rng.randf_range(.052,.167)*(1.15-run*2.28)
		var width=rng.randf_range(.0017,.0059)
		var tip=lean.rotated(rng.randf_range(-.61,.61))
		var twist=rng.randf_range(-1.14,1.14)
		var pigment=DARK.lerp(LIGHT,rng.randf())
		if i%9==2: pigment=pigment.lerp(STRAW,rng.randf_range(.34,.94))
		for v in 7:
			var h=STEPS[v/2]
			var at=p+tip*(h*h*run)+lean*(h*(1.-h)*run*.6)
			var edge=lean.orthogonal().rotated(twist*h)
			if v<6: at+=edge*((1. if v%2 else -1.)*width*(1.-.67*h))
			var up=(height+.008)*h*(1.+.72*(1.-h))-.008
			tool.set_normal(Vector3(lean.x,.36+h*.53,lean.y).normalized())
			# Across the blade, not its opacity. Both sides converge on
			# the same tip and the centre of the raised vein.
			var shade=pigment.lerp(STRAW,h*h*.13)
			shade.a=.5 if v==6 else float(v%2)
			tool.set_color(shade)
			# All seven vertices share their own root, in local metres.
			# A mark that crosses one blade must not flatten the entire clump.
			tool.set_uv(p)
			tool.set_tangent(Plane(Vector3(-lean.y,0.,lean.x),1.))
			tool.set_uv2(Vector2(-2.,h))
			tool.add_vertex(Vector3(at.x,up,at.y))
		for index in [0,1,2,2,1,3,2,3,4,4,3,5,4,5,6]: tool.add_index(i*7+index)
	batch=tool.commit()
	return batch
