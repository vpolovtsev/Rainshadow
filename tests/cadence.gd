extends SceneTree
# [FICTIONAL] Exercise the same scheduler as the active walking rig.
const Walker=preload("res://code/people/walker.gd")
var failures=0


func expect(ok,label):
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures+=1


func _group(d:float,hz:int,rate:int):
	var bins=PackedInt32Array()
	bins.resize(rate*2)
	var maximum=0.
	var worst=0.
	for j in 96:
		var w=Walker.new()
		w.offset_time=fposmod(.487+j*.61803398875,1.)/.9847
		if not w.pose_due(d,.0,true): failures+=1
		w.elapsed=.0
		var seconds=.0
		for i in bins.size():
			var dt=1./rate
			if w.pose_due(d,dt,false):
				bins[i]+=1
				seconds+=w.elapsed
				maximum=maxf(maximum,w.elapsed)
				w.elapsed=.0
		worst=maxf(worst,absf(2.-seconds-w.elapsed))
		w.free()
	var total=0
	var peak=0
	for x in bins:
		total+=x
		peak=maxi(peak,x)
	var count=96*2*mini(hz,rate)
	var cost=96.*mini(hz,rate)/rate
	expect(worst<.00001 and absi(total-count)<=6 and peak<cost+6 and maximum<1./hz+1./rate+.0001,
		"%d solves at %.0f m, %d Hz display, peak %d, longest %.4f"%[total,d,rate,peak,maximum])


func _initialize():
	for rate in [24,60,72,144]:
		_group(37.,rate,rate)
		_group(67.,30,rate)
		_group(118.,15,rate)
	var w=Walker.new()
	w.offset_time=1.257
	expect(w.pose_due(233.,.0,true),"Immediate first pose")
	expect(w.pose_due(221.,.29,false),"Long interval makes one full solve")
	w.elapsed=.0
	expect(w.pose_due(7.,.005,false),"Cut to close range resumes on the same frame")
	expect(w.pose_due(226.,.0,true) and w.elapsed==.0,"A fresh actor forgets the old interval")
	w.free()
	print("END failures=",failures)
	quit(failures)
