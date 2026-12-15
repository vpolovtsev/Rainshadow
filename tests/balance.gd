extends SceneTree
# [FICTIONAL] Isolated tests for editor overrides, progression and recovery.
const Book = preload("res://code/book.gd")
const Match = preload("res://code/match.gd")
var failures = 0
var path = "res://.work/test-bal-%d.json"%OS.get_process_id()

func expect(ok,label):
	if not ok: failures += 1
	print("PASS " if ok else "FAIL ",label)

func edit(text):
	var file = FileAccess.open(path,FileAccess.WRITE)
	file.store_string(text)
	file.close()
	Book.configure(path)

func _initialize():
	Book.configure()
	var defaults = Book.defaults
	var source=defaults.duplicate(true)
	source.NATO.scouts.erase("hp")
	expect(Book.invalid_default(source,Book.schema())=="NATO / scouts / hp","missing built-in field is rejected before export")
	source.NATO.scouts.hp=-1
	expect(Book.invalid_default(source,Book.schema())=="NATO / scouts / hp","out-of-range built-in is rejected before export")
	source.NATO.scouts.hp=65
	source.NATO.scouts._note="Developer annotation"
	expect(Book.invalid_default(source,Book.schema()).is_empty(),"built-ins accept notes")
	edit('{"[FICTIONAL] sample": 7}')
	expect(Book.issues.size()==1 and "[FICTIONAL]" not in Book.balance_notice,"developer labels excluded from user warnings")
	Book.configure()
	expect("[FICTIONAL]" in defaults._notice and Book.issues.is_empty(),"label and valid defaults")
	for f in Book.FACTIONS:
		for k in Book.CODES:
			for field in ["cost","time","hp","speed","sight","contact","reach","damage","cooldown","armor_front","armor_side","armor_back","penetration"]:
				if not Book.valid(field,defaults[f][k][field]): expect(false,f+" / "+k+" / "+field)
	expect(failures==0,"all 832 unit parameters present and in range")
	var patch = {NATO={scouts={cost=71,hp=74,contact=12}},credits_per_hectare=2.65,rules={fortification_price=49},sites={barracks={cost=103}}}
	edit(JSON.stringify(patch))
	expect(Book.issues.is_empty() and Book.unit(10,0).cost==71 and Book.unit(10,0).hp==74 and Book.unit(10,0).contact==12,"partial override reaches the intended entry")
	expect(Book.unit(10,1).hp==defaults.China.scouts.hp and Book.unit(10,0).time==defaults.NATO.scouts.time,"unmentioned fields inherited")
	expect(Book.BUILDINGS[1].cost==103 and Book.rules.fortification_price==49 and Book.rate==2.65,"other settings loaded")
	var g = Match.new()
	g.setup({faction=0,region=0,weather=1,light=1,seed=17091,players=2,ffa=false})
	var scout = g.create(g.players[0],10,false,Vector2.ZERO,0.)
	var rival = g.entities[7]
	var old = rival.pos
	rival.pos = Vector2(9.,-3.)
	g.tick+=6
	g.intel.refresh(g)
	g.intel.refresh(g)
	expect(not rival.visible and rival.charge[0]==12 and g.intel.hints.has(7),"one contribution per observation update")
	for i in 8:
		g.tick+=6
		g.intel.refresh(g)
	expect(rival.visible and not g.intel.hints.has(7) and rival.seen&1,"confirmed observation shared with AI rules")
	rival.pos = old
	g.tick+=6
	g.intel.refresh(g)
	expect(not rival.visible and not rival.charge.has(0) and not g.intel.hints.has(7),"leaving view removes contact")
	expect(scout.max_hp==74 and is_equal_approx(g.players[0].income,g.players[0].hectares*2.65),"match consumes edited ratings and rate")
	edit('{"NATO":{"scouts":{"speed":0,"hp":77,"time":1.3,"cost":false,"extra":6}},"rules":[],"credits_per_hectare":-1}')
	expect(Book.issues.size()==6 and Book.unit(10,0).hp==77 and Book.unit(10,0).cost==defaults.NATO.scouts.cost and Book.rate==defaults.credits_per_hectare,"bad fields do not discard neighboring edits")
	edit('{"NATO":')
	expect(not Book.issues.is_empty() and Book.unit(10,0).hp==defaults.NATO.scouts.hp,"syntax errors recover")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	Book.configure()
	expect(Book.issues.is_empty() and Book.BUILDINGS[1].cost==defaults.sites.barracks.cost,"reset restores defaults")
	quit(failures)
