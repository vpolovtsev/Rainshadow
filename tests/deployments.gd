extends SceneTree
# [FICTIONAL] Validate generated game spaces and the two independent seeds.
const Staging=preload("res://code/sim/staging.gd")
const Port=preload("res://code/sim/port.gd")
const Match=preload("res://code/match.gd")
const Book=preload("res://code/book.gd")
var failures=0


func expect(ok,label):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",label)


func _initialize():
	call_deferred("_run")


func _run():
	var same=true
	var spread=true
	var edge=INF
	var apart=INF
	var away=INF
	var total=0
	var teams=true
	var configs=0
	for n in [2,4,6,8,10]:
		var half=340.+30.*n
		for ffa in [false,true]:
			var quadrants={}
			var seen={}
			for k in 256:
				var config={faction=k%4,region=k%5,seed=17091,players=n,ffa=ffa,weather=1,light=1,
						start_seed=10091+k*181}
				var points=Staging.draw(config,half)
				var changed=config.duplicate()
				changed.seed=1307+k*7919
				same=same and points==Staging.draw(config,half) and points==Staging.draw(changed,half)
				var p0=points[0]
				quadrants[Vector2(signf(p0.x),signf(p0.y))]=true
				seen[p0]=true
				configs+=1
				for i in n:
					total+=1
					var p:Vector2=points[i]
					edge=minf(edge,half-maxf(absf(p.x),absf(p.y)))
					away=minf(away,p.length())
					for j in i:
						apart=minf(apart,p.distance_to(points[j]))
						if not ffa and (i%2)!=(j%2):
							teams=teams and p.distance_to(points[j])>half
			spread=spread and seen.size()==256 and quadrants.size()==4
	expect(same and configs==2560,"Stable independent start seed in %d matches"%configs)
	expect(spread,"Player zero can appear in every quadrant, both modes, all five counts")
	expect(teams and edge>62. and away>205. and apart>123.,"Room for %d bases, nearest pair %.1f, boundary %.1f, centre %.1f"%[total,apart,edge,away])
	var cfg={faction=0,region=0,seed=17091,players=2,ffa=false,weather=1,light=1,start_seed=0}
	expect(Staging.draw(cfg,400.)==[Vector2(-268.,.0),Vector2(268.,.0)],"Zero keeps the original deployment")
	var min_yard=INF
	var max_yard=.0
	var close=INF
	var layouts=true
	var continuity=true
	var endpoints={}
	var varied=true
	for region in 5:
		for seed_value in [0,17091,999999]:
			for players in [2,4,6,8,10]:
				for ffa in [true,false]:
					var sim=Match.new()
					cfg.seed=seed_value
					cfg.players=players
					cfg.region=region
					cfg.ffa=ffa
					cfg.start_seed=1871+721*region+players+seed_value
					sim.setup(cfg)
					var o=sim.orbit
					endpoints[o.works]=true
					var distance=o.works.length()
					min_yard=minf(min_yard,distance)
					max_yard=maxf(max_yard,distance)
					varied=varied and o.works==Port.initial(sim).works and o.pos==o.works
					for sector in sim.sectors:
						close=minf(close,sector.pos.distance_to(o.works)-sector.radius)
					var prev=Port.freight(o.works,Vector2.ZERO,.0)
					for i in range(1,101):
						var point=Port.freight(o.works,Vector2.ZERO,i*.01)
						if i*.01<Port.OFFLOAD:
							continuity=continuity and point.length()<prev.length() and prev.distance_to(point)<2.31
						else:
							continuity=continuity and absf(point.length()-Port.STOP)<.001
						prev=point
					layouts=layouts and sim.entities.size()==players*4
					for entity in sim.entities.values():
						var base=sim.starts[entity.owner]
						layouts=layouts and entity.pos.distance_to(base)<22. and entity.team==(entity.owner if ffa else entity.owner%2)
						if entity.owner==0 and entity.building and entity.kind==0:
							layouts=layouts and base==entity.pos and sim.front.controls(base,0)
	expect(layouts,"Command house, production, opening units and territory share each deployment")
	expect(varied and endpoints.size()>22 and min_yard>122. and max_yard<152. and close>13.,
			"150 maps, %d yards, range %.1f..%.1f, sector clearance %.1f"%[endpoints.size(),min_yard,max_yard,close])
	expect(continuity,"Freight crosses the service lane continuously on every map")
	print("END failures=",failures)
	quit(int(failures>0))
