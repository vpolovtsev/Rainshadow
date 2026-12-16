extends RefCounted
# [FICTIONAL] The low bed carries out into the street. The short cracks
# come from the same source and only open up as the camera approaches.
const Fire=preload("res://code/atmos/fire.gd")
const COUNT=8
const CLOSE=41.
const FAR=109.
var voices=[]
var sources=[]
var ranks=[]
var nearby=.0

func setup(mix):
	for i in COUNT:
		var low=mix._local("Encounters")
		var high=mix._local("Encounters")
		low.stream=mix.clips.hearth
		low.unit_size=12.
		low.max_distance=FAR*1.23
		high.stream=mix.clips.crackle
		high.unit_size=7.4
		high.max_distance=CLOSE*1.31
		high.attenuation_filter_cutoff_hz=6350.
		voices.append({low=low,high=high,src=null})

func _release(v):
	v.low.stop()
	v.high.stop()
	v.src=null

func stop():
	nearby=.0
	for v in voices:
		if v.src!=null: _release(v)
	sources.clear()
	ranks.clear()

func _consider(s,eye:Vector3,now:float):
	var age=now-s.started
	var d2=eye.distance_squared_to(s.point)
	if d2>=FAR*FAR or age<=0. or age>=s.span*.718: return
	var cost=(d2+18.)/maxf(.08,Fire.heat(age,age/s.span,0))
	# Retain a playing voice at the edge of the audible set. Dictionary
	# identity also distinguishes simultaneous fires at a single point.
	for v in voices:
		if is_same(v.src,s):
			cost*=.74
			break
	if ranks.size()==COUNT and cost>=ranks.back(): return
	var slot=ranks.bsearch(cost)
	sources.insert(slot,s)
	ranks.insert(slot,cost)
	if ranks.size()>COUNT:
		ranks.pop_back()
		sources.pop_back()

func _play(player,point:Vector3,db:float,pitch:float,phase:float):
	if db<=-58.:
		if player.playing: player.stop()
		return
	player.volume_db=db
	player.max_db=db
	if player.playing: return
	player.global_position=point
	player.pitch_scale=pitch
	player.play(fposmod(phase,player.stream.get_length()))

func _voice(v,eye:Vector3,now:float,weather:int,trim:float):
	var s=v.src
	var p=s.point
	var d=eye.distance_to(p)
	var angle=Fire.phase(s)
	var age=now-s.started
	var fire=Fire.heat(age,age/s.span,weather)
	# A strong local disturbance quiets both wildlife loops. The same
	# smooth envelope lets the street return as the fire dies down.
	nearby=maxf(nearby,(1.-smoothstep(12.,57.,d))*smoothstep(.04,.70,fire))
	var reach=1.-smoothstep(61.,FAR,d)
	var detail=1.-smoothstep(15.,CLOSE,d)
	var roll=(.81+.19*Fire.pulse(age,angle))*sqrt(fire)*reach
	var snap=fire*detail*(.89+.14*sin(4.17*age)+.091*sin(angle+7.28*age))
	var slow=.91+.09*sin(angle+2.6)
	var fast=1.02+.076*sin(angle*1.84)
	# Deterministic offsets preserve the spacing of the loudest cracks
	# after a camera cut. Never consume the match or mixer random stream.
	_play(v.low,p,-5.4+trim+linear_to_db(maxf(.0001,roll)),slow,age*slow+angle*1.614)
	_play(v.high,p+Vector3.UP*.46,-.9+trim+linear_to_db(maxf(.0001,snap)),fast,age*fast+angle*2.391)

func update(mix,columns:Array,squalls:Array,now:float,eye:Vector3):
	if mix.muted:
		stop()
		return
	if mix.paused: return
	nearby=.0
	sources.clear()
	ranks.clear()
	for s in columns: _consider(s,eye,now)
	for storm in squalls:
		if storm.burning: _consider(storm.fire,eye,now)
	if sources.is_empty():
		stop()
		return
	# Limit the combined energy of a group under the lens. A very
	# distant fire has little influence on a nearby one.
	var overlap=0.
	for s in sources:
		overlap+=1./(1.+eye.distance_squared_to(s.point)/324.)
	var trim=-10.*log(maxf(1.,overlap))/log(10.)
	for v in voices:
		if v.src==null: continue
		var found=false
		for i in sources.size():
			if not is_same(sources[i],v.src): continue
			sources.remove_at(i)
			found=true
			break
		if not found: _release(v)
	for v in voices:
		if v.src==null:
			if sources.is_empty(): continue
			v.src=sources.pop_back()
		_voice(v,eye,now,mix.climate,trim)
