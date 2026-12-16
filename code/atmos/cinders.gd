extends RefCounted
# [FICTIONAL] Four pairs of vertices follow a short segment of the spark's
# actual flight. Fixed seeds make each sample reproducible while stepping.
const COUNT=238
const STEPS=3
static var flight:ArrayMesh

static func ribbons() -> ArrayMesh:
	if flight: return flight
	var rng=RandomNumberGenerator.new()
	rng.seed=181332
	var draw=SurfaceTool.new()
	draw.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in COUNT:
		var seed=Vector2((i+rng.randf())/COUNT,rng.randf())
		var group=Color(rng.randf(),rng.randf(),rng.randf(),rng.randf())
		for j in STEPS+1:
			var t=float(j)/STEPS
			for x in [-1.,1.]:
				draw.set_uv(Vector2(x,t))
				draw.set_uv2(seed)
				draw.set_color(group)
				draw.add_vertex(Vector3(x,t,0.))
			if j<STEPS:
				var k=(i*(STEPS+1)+j)*2
				for n in [0,1,2,2,1,3]: draw.add_index(k+n)
	flight=draw.commit()
	return flight
