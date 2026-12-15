extends "res://code/hamlet.gd"
# [FICTIONAL] A private street return for F4. Use the actual street maker,
# cover mask and falling pieces without registering anything on a player plot.
const TYPES=["Stone wall","Hedge","Garden gate"]
var line
var along:Vector2
var origin:Vector2
var focus:Vector2
var broken=false

func arrange(field,shared,point:Vector2,radius:float,yaw:float,index:int):
	_terrain=field
	_sim={ground=Ground.new()}
	if shared: _material=shared
	else: _material.shader=Masonry
	along=Vector2(cos(yaw),-sin(yaw))
	var back=Vector2(sin(yaw),cos(yaw))
	origin=point-back*(radius*.42)
	focus=origin
	if index==2:
		# The cut clips one leaf at all three demonstration scales.
		origin+=along*radius*.86
		furnish("picket",origin,yaw,field.height(origin))
		focus=origin-along*2.83
	else:
		var run=Streets.new()
		run._village=self
		run._land=field
		run._dressing.seed=6751
		var half=along*(1.56*radius+1.22)
		run._border(origin-half,origin+half,.68 if index==0 else .94,index==0)
	line=borders[0]

func break_line(point:Vector2,radius:float,when:float,settled:bool):
	if broken: return
	clock=when
	broken=true
	_sim.ground.mark(point,radius)
	impact(point,radius,settled,{})

