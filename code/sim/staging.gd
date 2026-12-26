extends RefCounted
# [FICTIONAL] Independent deployment seed. Keep the roads' main spines,
# daylight, settlement RNG and player identities separate from the draw.
# Zero is the repeatable line-up for authored and legacy scenarios.
const RADIUS_MIN=.636
const RADIUS_MAX=.748


static func _knuth(slots:Array,rng:RandomNumberGenerator):
	for k in range(slots.size()-1,0,-1):
		var j=rng.randi_range(0,k)
		var entry=slots[k]
		slots[k]=slots[j]
		slots[j]=entry


static func draw(cfg:Dictionary,half:float) -> Array:
	var starts=[]
	var n=int(cfg.players)
	if cfg.get("start_seed",0)==0:
		for i in n:
			if cfg.ffa:
				starts.append(Vector2.LEFT.rotated(TAU*i/n)*half*.68)
			else:
				var x=-.67 if i%2==0 else .67
				var z=.0 if n==2 else lerpf(-.66,.66,float(i>>1)/((n>>1)-1))
				starts.append(Vector2(x,z)*half)
		return starts
	var rng=RandomNumberGenerator.new()
	rng.seed=int(cfg.start_seed)*39829+149*n+int(cfg.ffa)*3
	if cfg.ffa or n==2:
		var angle=rng.randf_range(-PI,PI)
		var gap=TAU/n
		for i in n:
			var phi=angle+gap*i+rng.randf_range(-.098,.098)*gap
			var reach=rng.randf_range(RADIUS_MIN,RADIUS_MAX)
			starts.append(Vector2.from_angle(phi)*half*reach)
		_knuth(starts,rng)
	else:
		# Bow the two fronts independently. Give even the end players
		# room behind their gate. Shuffle the people along each side.
		var spin=rng.randi_range(0,3)*PI*.5+rng.randf_range(-.133,.133)
		var count=n>>1
		var teams=[[],[]]
		for side in 2:
			var bend=rng.randf_range(-.042,.063)
			var spread=rng.randf_range(.479,.61) if count<4 else rng.randf_range(.584,.64)
			var step=2.*spread/(count-1)
			for j in count:
				var t=float(j)/(count-1)
				var along=lerpf(-spread,spread,t)+rng.randf_range(-.094,.094)*step
				var out=rng.randf_range(.593,.711)+bend*sin(PI*t)
				var at=Vector2(out if side else -out,along).rotated(spin)
				teams[side].append(at*half)
			_knuth(teams[side],rng)
		for j in count: starts.append_array([teams[0][j],teams[1][j]])
	return starts
