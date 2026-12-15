extends RefCounted
# [FICTIONAL] A one-minute record of territory payments to the local
# commander. Keep purchases, refunds and opening credits out of receipts.
const RATE=30
const WINDOW=60
const SIZE=RATE*WINDOW
var received=0.
var ticks=0
var history=PackedVector3Array()
var _amounts=PackedFloat64Array()

func reset(player):
	received=0.
	ticks=0
	_amounts.resize(SIZE)
	_amounts.fill(0.)
	history=PackedVector3Array([Vector3(0.,player.hectares,player.income)])

func deposit(player,amount:float):
	var slot=ticks%SIZE
	received+=amount-_amounts[slot]
	_amounts[slot]=amount
	ticks+=1
	if ticks%RATE==0:
		history.append(Vector3(ticks/float(RATE),player.hectares,player.income))
		if history.size()>WINDOW+1: history.remove_at(0)

func seconds() -> float:
	return ticks/float(RATE)
