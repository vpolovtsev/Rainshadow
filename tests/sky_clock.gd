extends SceneTree
# [FICTIONAL] Start-of-day presets and clock speed in match time.
const SkyClock=preload("res://code/sky_clock.gd")
var failures=0

func check(ok,what):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",what)

func _initialize():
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
