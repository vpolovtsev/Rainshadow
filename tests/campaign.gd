extends SceneTree
# [FICTIONAL] Play long deterministic matches with the same commander logic
# for the human slot. Artificial inputs are confined to this headless test.
const Match = preload("res://code/match.gd")
const Book = preload("res://code/book.gd")
const Commanders = preload("res://code/sim/commanders.gd")
var failures=0

func _require(ok,msg):
	if ok: return
	if failures<6: print("FAIL ",msg)
	failures+=1

func _play(faction,players,ffa,length,defend):
	var g=Match.new()
	g.setup({faction=faction,region=(faction+players)%5,weather=0,light=1,seed=17091+faction,players=players,ffa=ffa})
	var me=g.players[0]
	var high=0
	var sample=[]
	var roster={}
	var lost=0
	var damaged=0
	var blips=0
	var sections=0
	var economy=0.
	var peak_at=0.
	var started=Time.get_ticks_usec()
	for i in length*30:
		if g.winner>=0 or g.defeated: break
		if defend and i%87==17 and me.alive: Commanders.think(g,me)
		var before=Time.get_ticks_usec()
		g.step(1./30.)
		sample.append(Time.get_ticks_usec()-before)
		for ev in g.events:
			if ev.type=="lost": lost+=1
			if ev.type=="hit": damaged+=1
		g.events.clear()
		if i%12: continue
		blips+=g.intel.hints.size()
		if g.entities.size()>high:
			high=g.entities.size()
			peak_at=g.time
		var earned=0.
		var area={}
		for p in g.players:
			_require(is_finite(p.credits) and p.credits>=-.0001,"invalid balance")
			if not p.alive:
				_require(p.income==0.,"eliminated salary")
				continue
			area[p.team]=p.hectares
			earned+=p.income
		var total=0.
		for hectares in area.values(): total+=hectares
		_require(is_equal_approx(earned,total*Book.rate),"incorrect team share")
		_require(total<=g.half*g.half*.0004+.001,"duplicated land")
		economy=maxf(economy,earned)
		for e in g.entities.values():
			_require(e.pos.is_finite() and e.vel.is_finite() and is_finite(e.hp),"non-finite actor")
			_require(e.hp>0 and e.hp<=e.max_hp+.01,"health out of range")
			_require(e.queue.size()<=5,"overfull production")
			if not e.building: roster[e.design]=true
			if e.room:
				sections+=1
				_require(g.quarters.rooms.has(e.room) and g.quarters.rooms[e.room].occupant==e.id,"orphaned garrison")
			if e.entering: _require(g.quarters.rooms.has(e.entering) and g.quarters.rooms[e.entering].reserved==e.id,"orphaned reservation")
		for r in g.quarters.rooms.values():
			_require(not r.occupant or g.entities.has(r.occupant),"vacant room has invalid actor")
			_require(not r.reserved or g.entities.has(r.reserved),"reservation on dead actor")
		if i%3600==0 and i: print("  ",int(g.time)," s ",g.entities.size()," actors / ",lost," losses")
	sample.sort()
	print("%s %dp ffa %s   %.1fs winner %d defeat %s   peak %d at %.0fs   %d roles   %d hits   %d losses   %d contacts   %d occupied samples   peak %.1f Cr/s   p95 %.2f ms   p99 %.2f ms   total %.1f s"%[Book.FACTIONS[faction],players,ffa,g.time,g.winner,g.defeated,high,peak_at,roster.size(),damaged,lost,blips,sections,economy,sample[floori(sample.size()*.95)]*.001,sample[floori(sample.size()*.99)]*.001,(Time.get_ticks_usec()-started)/1e6])
	_require(high>players*4 and roster.size()>=5 and economy>4.,"commander growth")
	if not defend: _require(g.winner==1 and g.defeated,"unopposed game ends")
	_require(lost>0,"contact and losses")

func _initialize():
	Book.configure()
	var args=OS.get_cmdline_user_args()
	if "ten" in args:
		_play(1,10,false,390,true)
		_play(3,10,true,390,true)
	else:
		for i in 4: _play(i,2,false,420,false)
		for i in 4: _play(i,2,false,420,true)
	print("END failures=",failures)
	quit(failures)
