extends RefCounted
# [FICTIONAL] Closed visual route for the unit viewer. The two passes
# cross at different heights and turn in opposite directions. No match
# actor, pathfinding rule or combat value consumes this motion.
const LENGTH=24.
const LEAD=-.768
const FORE=171.
const SIDE=79.
var forward:Vector2
var right:Vector2
var pad=Vector2.ZERO
var climb=.0
var beat=.0
var bank=.0
var terrain


func place(ground,axis:Vector2,across:Vector2):
	terrain=ground
	forward=axis
	right=across
	return self


func route(a:float):
	return pad+forward*(FORE*sin(a))+right*(SIDE*sin(2.*a))


func derivative(a:float):
	return forward*(FORE*cos(a))+right*(2.*SIDE*cos(2.*a))


func lean(a:float):
	var d=derivative(a)
	var dd=-forward*(FORE*sin(a))-right*(4.*SIDE*sin(2.*a))
	return -d.cross(dd)/d.length_squared()*TAU/LENGTH


func altitude(a:float):
	var centre=cos(a)
	return 26.6+23.*(1.-centre*centre)+9.*(1.-centre)-6.4*sin(3.*a)


func height(a:float):
	# Anticipate the next ridge and soften the gradient on the pass.
	var y=.0
	for d in [-.162,-.081,.0,.081,.162]:
		y+=terrain.height(route(a+d))*(.4 if d==.0 else .15)
	return y+altitude(a)


func sample(elapsed:float,e,jet):
	beat=fposmod(elapsed,LENGTH)
	var a=beat*TAU/LENGTH+LEAD
	var dt=TAU/LENGTH
	e.pos=route(a)
	e.vel=derivative(a)*dt
	e.yaw=atan2(-e.vel.x,-e.vel.y)
	e.travel=elapsed*47.
	var speed=e.vel.length()
	bank=clampf(atan(speed*lean(a+.036)*.092),-1.246,1.246)
	var rise=(height(a+.029)-height(a-.029))*(dt/.058)
	climb=atan2(rise,speed)
	# Lead the next turn before the stick and attitude settle into it.
	jet.glance=clampf(lean(a+.221)*1.747,-1.,1.)
	var accel=derivative(a+.116).length()-derivative(a-.116).length()
	jet.airbrake=smoothstep(11.,52.,-accel)*.984
	jet.throttle=clampf(.664+.0067*accel+.417*climb+.136*cos(a*2.),.256,.992)
	return height(a)-terrain.height(e.pos)
