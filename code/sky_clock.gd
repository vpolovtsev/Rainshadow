extends RefCounted
# [FICTIONAL] The sun, sky, building windows, clock display and ambience
# use a shared artistic day. Pausing the light keeps weather and motion live.
const START = [6.7, 15.7, 18.25, 22.5]
const LENGTHS = [24, 48, 96, 0]
const DEFAULT = 48

static func hour(config:Dictionary,seconds:float) -> float:
	var minutes=int(config.get("day_minutes",DEFAULT))
	var dawn:float=START[clampi(int(config.light),0,START.size()-1)]
	var offset=float(config.get("hour_offset",.0))
	if minutes<=0: return fposmod(dawn+offset,24.)
	return fposmod(dawn+offset+seconds*(.4/minutes),24.)

static func stamp(time:float) -> String:
	var minute=posmod(floori(time*60.+.000001),1440)
	return "%02d:%02d"%[minute/60,minute%60]

static func gain(dark:bool,automatic:bool) -> float:
	return .91 if dark and automatic else .0
