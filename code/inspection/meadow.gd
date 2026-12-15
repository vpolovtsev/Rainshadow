extends RefCounted
# [FICTIONAL] Three normal Sandbox camera heights at a verge on each map.
# Choose by road geometry and grade, independent of the vegetation artwork.
var game
var rig

func _site(region:int):
	var land=game.terrain
	var best=-INF
	var selected={}
	var margin=2.52 if region==2 else .94
	for line in game.sim.ground.spokes:
		var a=Vector2(line.x,line.y)
		var b=Vector2(line.z,line.w)
		var along=(b-a).normalized()
		# The middle of a long urban avenue is often another junction.
		var count=ceili(a.distance_to(b)/16.)
		for n in count:
			var midpoint=a.lerp(b,(n+.5)/count)
			for side in [-1.,1.]:
				var out=side*along.orthogonal()
				var at=midpoint+out*(3.5+margin)
				if maxf(absf(at.x),absf(at.y))>245.: continue
				if absf(land.verge(at)-margin)>.42: continue
				var open=at+out*5.4
				if not game.growth.open_ground(open,2.4): continue
				if land.verge(open)<4. or land.tillage(open)>.28: continue
				var east=out.orthogonal()
				var clear=true
				for point in [at-east*6.,at,at+east*6.,open+east*4.,open-east*4.]:
					if not game.growth.open_ground(point,1.4) or absf(land.height(point)-land.height(at))>.81:
						clear=false
						break
				if not clear: continue
				var score=-absf(at.length()-136.)*.018-absf(land.height(open)-land.height(at))
				if score>best:
					best=score
					selected={road=at,field=open,along=east,out=out}
	return selected

func _view(tag:String,at:Vector2,direction:Vector2,height:float,distance:float,pitch:float):
	rig._district_view(at,height,distance,atan2(direction.x,direction.y),pitch)
	await rig.draw(10)
	rig.check(game.camera.global_position.is_finite() and game.camera.focus.distance_to(at)<.1,"Stable lens "+tag)
	await rig.shot(tag)

func _materials(region:int):
	var growth=game.growth
	var land=game.terrain._surface
	var shared=land.get_shader_parameter("cloudlets")==growth.common.get_shader_parameter("cloudlets")
	shared=shared and land.get_shader_parameter("clearings")==growth.map
	rig.check(shared,"Matching soil shading, clearings and plant groups")
	var species=preload("res://code/growth/verge.gd")
	var planted=0
	for layer in growth.sod.layers:
		if not layer.mat.get_shader_parameter("blades"): continue
		var wild=layer.mat.get_shader_parameter("wild")
		var mesh=layer.mm.mesh
		if mesh==species.mesh(region,species.LOCAL) and wild: planted+=1
		if mesh==species.mesh(region,species.COMMON) and not wild: planted+=1
		shared=shared and layer.mat.get_shader_parameter("clearings")==growth.map and layer.extent>0.
	rig.check(shared and planted==2,"Two live regional meshes follow the ground mask")

func run(inspection):
	rig=inspection
	game=rig.game
	var original=game.cfg.duplicate()
	for region in 5:
		game.cfg.region=region
		game.cfg.weather=1
		game.cfg.light=1
		game.cfg.day_minutes=0
		await game._load_field(false,true)
		game.hidden=true
		await rig.draw(7)
		_materials(region)
		var where=_site(region)
		var tag=game.Book.REGIONS[region]
		rig.check(not where.is_empty(),"Clear roadside "+tag)
		if where.is_empty(): continue
		rig.record("Verge "+tag+" "+str(where.road)+" field "+str(where.field)+" tangent "+str(where.along))
		var start=game.sim.time
		game.sim.sandbox.hold(true)
		await _view("road-"+tag,where.road,where.along-.13*where.out,.32,10.6,.101)
		await _view("close-"+tag,where.field,where.along-.63*where.out,.168,3.84,.321)
		await _view("wide-"+tag,where.field+where.out*2.,where.along+.37*where.out,.65,25.,.294)
		rig.check(is_equal_approx(game.sim.time,start),"Map time held through "+tag)
		game.sim.sandbox.hold(false)
	game.cfg=original
	await game._load_field(true)
	await rig.draw(5)
