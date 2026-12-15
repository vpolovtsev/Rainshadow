extends SceneTree
# [FICTIONAL] Time of day and saved display controls.
const Game=preload("res://code/rainshadow.gd")
const SkyClock=preload("res://code/sky_clock.gd")
var failures=0

func check(ok,what):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",what)

const Horizon=preload("res://code/atmos/skyfield.gd")

func _atmosphere():
	var ok=true
	var prev=Horizon.heading(.0)
	for i in range(1,1441):
		var p=Horizon.heading(i/60.)
		var m=Horizon.moon(p)
		ok=ok and p.is_normalized() and m.is_normalized() and p.distance_to(prev)<.006
		if p.y<.01: ok=ok and m.y>.10
		prev=p
	check(ok and Horizon.heading(.0).is_equal_approx(prev),"Smooth keys and a lit moon through midnight")
	for name in Horizon.DATA:
		var shape=Horizon.DATA[name]
		var raw=FileAccess.get_file_as_bytes(Horizon.ROOT+name+".bin")
		var stride=8 if name=="air" else (4 if name=="shelves" else 1)
		check(raw.size()==stride*shape[0]*shape[1],"Full extent of "+name)
		if name!="air" or raw.size()!=96*6144*8: continue
		var high=.0
		var light=.0
		ok=true
		for i in range(0,raw.size(),8):
			for c in range(0,6,2):
				var sample=raw.decode_half(i+c)
				if not is_finite(sample) or sample<.0: ok=false
				high=maxf(high,sample)
			var sun=raw.decode_half(i+6)
			if not is_finite(sun) or sun<.0 or sun>1.: ok=false
			light=maxf(light,sun)
		check(ok and high>3. and high<21. and light>.77,"Finite linear light and HDR headroom in all 589824 cells")
	var field=Horizon.new()
	var sky=ShaderMaterial.new()
	sky.shader=preload("res://art/weather.gdshader")
	var seen={}
	for biome in 5:
		var cfg={seed=17091,region=biome}
		field.choose(sky,cfg)
		var key=field.pattern
		seen[key]=true
		field.choose(sky,{seed=17092,region=biome})
		ok=ok and field.pattern!=key and field.pattern.x>=0. and field.pattern.x<1.
		field.choose(sky,cfg)
		ok=ok and field.pattern==key
	check(ok and seen.size()==5,"Seed and region rotate the cloud banks deterministically")

func _forest():
	var old=FileAccess.get_file_as_bytes("res://assets/terrain/catchment.bin")
	var new_height=FileAccess.get_file_as_bytes("res://assets/terrain/spurs.bin")
	var size=2048*2048*4
	check(old.size()==size and new_height.size()==size,"Two complete 2048 square surveys")
	if old.size()!=size or new_height.size()!=size: return
	var agreed=true
	var modified=0
	for v in range(0,2048,3):
		for u in range(0,2048,3):
			var index=(v*2048+u)*4
			var base=old[index]*256+old[index+1]
			var ridge=new_height[index]*256+new_height[index+1]
			if maxf(absf(float(u)-1023.5),absf(float(v)-1023.5))<260.:
				if maxi(189*48,base)!=ridge: agreed=false
			elif absi(base-ridge)>48: modified+=1
	check(agreed and modified>119000,"Near roots are unchanged and distant relief has local variation")
	var f=FileAccess.open("res://assets/terrain/uplands.bin",FileAccess.READ)
	var length=f.get_32()
	var deck=f.get_buffer(f.get_length()-4).decompress(length,FileAccess.COMPRESSION_DEFLATE)
	check(length==deck.size(),"Upland transforms decompress")
	var cursor=0
	var count=0
	var rooted=true
	for z in range(-5,5):
		for x in range(-5,5):
			var number=deck.decode_u32(cursor)
			cursor+=4
			count+=number
			if cursor+number*64>deck.size():
				check(false,"Truncated upland tile")
				return
			for i in range(0,number,7):
				var start=cursor+i*64
				var px=deck.decode_float(start+12)
				var h=deck.decode_float(start+28)
				var pz=deck.decode_float(start+44)
				var height=deck.decode_float(start+52)
				rooted=rooted and floori(px/1010.)==x and floori(pz/1010.)==z and maxf(absf(px),absf(pz))>1390.
				rooted=rooted and is_finite(h) and h>=-8.01 and h<941. and height>4. and height<32.
			cursor+=number*64
	check(rooted and count>300000 and cursor==deck.size(),"%d trees in 100 bounded upland tiles"%count)

func _initialize():
	_atmosphere()
	_forest()
	check(Game.reflection_mode(false)==0 and Game.reflection_mode(true)==1,"Existing reflection preferences keep Off and Screen")
	check(Game.reflection_mode(2)==2 and Game.reflection_mode(null)==1 and Game.reflection_mode(-2)==0,"Hybrid setting survives reload and malformed values fall back")
	var table=["06:42","15:42","18:15","22:30"]
	for k in table.size():
		var c={light=k}
		var start=SkyClock.hour(c,.0)
		check(SkyClock.stamp(start)==table[k],"start "+table[k])
		check(is_equal_approx(SkyClock.hour(c,720.),fposmod(start+6.,24.)),"quarter day with old config")
		for n in SkyClock.LENGTHS:
			c.day_minutes=n
			var ok=true
			for i in 1441:
				var t=n*i/24. if n>0 else i*5.
				var expect=fposmod(start+i/60.,24.) if n>0 else start
				ok=ok and SkyClock.stamp(SkyClock.hour(c,t))==SkyClock.stamp(expect)
			check(ok,"start %d • period %d • 1,441 ticks"%[k,n])
	check(SkyClock.gain(true,true)>.85 and SkyClock.gain(true,false)==0. and SkyClock.gain(false,true)==0. and SkyClock.gain(false,false)==0.,"night vision is opt-in at darkness")
	print("END failures=",failures)
	quit(int(failures>0))
