extends RefCounted
# [FICTIONAL] A one-minute record of territory payments to the local
# commander. Keep purchases, refunds and opening credits out of receipts.
const RATE=30
const WINDOW=60
const SIZE=RATE*WINDOW
var received=0.
# [FICTIONAL] Whole-match receipts for the pause and result summaries.
# Exact totals and peaks are independent of the graph's sample interval.
const MAX_POINTS=480
var total=.0
var high_income=.0
var high_area=.0
var interval=RATE
var timeline=PackedVector3Array()
var ticks=0
var history=PackedVector3Array()
var _amounts=PackedFloat64Array()

func reset(player):
	received=0.
	total=.0
	high_income=player.income
	high_area=player.hectares
	interval=RATE
	timeline=PackedVector3Array([Vector3(.0,player.hectares,player.income)])
	ticks=0
	_amounts.resize(SIZE)
	_amounts.fill(0.)
	history=PackedVector3Array([Vector3(0.,player.hectares,player.income)])

func deposit(player,amount:float):
	var slot=ticks%SIZE
	received+=amount-_amounts[slot]
	_amounts[slot]=amount
	ticks+=1
	total+=amount
	high_income=maxf(high_income,player.income)
	high_area=maxf(high_area,player.hectares)
	if ticks%interval==0:
		timeline.append(Vector3(seconds(),player.hectares,player.income))
		if timeline.size()>MAX_POINTS:
			# Retain both endpoints and every other real sample.
			for i in range(1,MAX_POINTS/2+1): timeline[i]=timeline[2*i]
			timeline.resize(MAX_POINTS/2+1)
			interval*=2
	if ticks%RATE==0:
		history.append(Vector3(ticks/float(RATE),player.hectares,player.income))
		if history.size()>WINDOW+1: history.remove_at(0)

func seconds() -> float:
	return ticks/float(RATE)
