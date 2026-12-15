extends SceneTree
# [FICTIONAL] Regression test for the connected claim ledger and update cost.
const Book=preload("res://code/book.gd")
const Match=preload("res://code/match.gd")
const BASELINE=[389050743,2523002982,3329216638,3456407346,94197223,3503490857,3715874566,604518290]
var results=[]
var failures=0

func _case(players,ffa,spread):
	var g=Match.new()
	g.setup({faction=1,region=1,weather=1,light=1,seed=17091,players=players,ffa=ffa})
	var rng=RandomNumberGenerator.new()
	rng.seed=240893
	var troops=[]
	for p in g.players:
		for i in 14:
			var pos = g.starts[p.id].lerp(Vector2.ZERO,rng.randf_range(.1,1.35))+Vector2.from_angle(rng.randf_range(-PI,PI))*rng.randf_range(2.,spread)
			if i==11: pos=Vector2(g.half-4.,-g.half+4.)
			var e=g.create(p,[0,1,10,11,12,2,3,9,13,14,15][i%11],false,pos,0.)
			e.fortified=i==1
			troops.append(e)
	var samples=[]
	var rng_hash=PackedInt64Array()
	for tick in 32:
		for i in (troops.size() if tick%8==0 else 8):
			var which = rng.randi_range(0,troops.size()-1)
			troops[which].pos+=Vector2.from_angle(rng.randf_range(-PI,PI))*rng.randf_range(4.,17.)
		var start=Time.get_ticks_usec()
		g.front.update(g)
		samples.append(Time.get_ticks_usec()-start)
		rng_hash.append(hash(g.front.ownership))
		rng_hash.append(hash(g.front.friendly))
		for p in g.players: rng_hash.append(roundi(p.income*10000.))
	results.append(hash(rng_hash))
	samples.sort()
	print("Players ",players," free ",ffa," spread ",spread," median ",samples[16]," us p95 ",samples[30]," us")
	var version = g.front.version
	g.front.update(g)
	if g.front.version!=version: failures+=1

func _initialize():
	Book.configure()
	for n in [2,10]:
		for field in [false,true]:
			_case(n,field,53.)
			_case(n,field,389.)
	print("Signatures ",results)
	if not BASELINE.is_empty() and results!=BASELINE: failures+=1
	print("END failures=",failures)
	quit(failures)
