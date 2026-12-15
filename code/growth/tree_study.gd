extends "res://code/growth/windfall.gd"
# [FICTIONAL] Single tree at the edge of a private, fully deformable bank.
# Use the same scanned mesh, timing, support fit and shader as the field.
const ORDER=[Grove.LIME,Grove.FIR,Grove.OAK,Grove.ALDER,Grove.SPRUCE,Grove.HEDGE,Grove.STONE]
const CAMERAS=["Orbit","Break","Plan","Crown"]
const WAIT=1.26
var tree
var center:Vector2
var span:float
var facing:float

func prepare(app,field,point:Vector2,radius:float,bearing:float,index:int):
	arrange(field,app.growth,app.gfx.quality,app.atmos.effects.billows,true)
	center=point
	facing=bearing
	span=radius
	var dir=Vector2(cos(bearing),-sin(bearing)).rotated(.13)
	var loc=point+dir*radius*.856
	var kind=ORDER[index]
	var height=(3.91+.79*radius)/Grove.HEIGHTS[kind]
	if kind==Grove.STONE or kind==Grove.HEDGE: height=.91+.092*radius
	var rot=Basis(Vector3.UP,bearing+.53+index*1.447)*Basis(Vector3.FORWARD,.017)
	var basis=rot.scaled_local(Vector3(height*.963,height,height*1.056))
	var start=Vector3(loc.x,field.height(loc)-height*(.12 if kind==Grove.STONE else .072),loc.y)
	tree=plant(kind,Transform3D(basis,start),Color(.61,.487,.69,.34))
	update_at(.0,start)

func start(stamp:float,still:bool):
	break_at(tree,center,span,stamp,still)
	update_at(stamp,tree.pivot)

func current():
	if not tree.started or tree.time<=.0: return "STANDING"
	if tree.finished: return "RESTING"
	if tree.grounded: return "CONTACT"
	return "FALLING" if tree.tree else "MOVING"

func aim(lens:int)->Vector3:
	var joint=tree.anchor()
	if lens==1: return joint if tree.tree else tree.cut_end()
	if lens==3: return tree.cut_end().lerp(tree.top(),.69)
	if lens==2: return Vector3(center.x,land.height(center),center.y).lerp(joint.lerp(tree.top(),.49),.88)
	return joint.lerp(tree.top(),.437)

func distance(lens:int):
	if lens==1: return clampf(1.89+2.51*tree.radius,2.,5.5)
	if lens==2: return maxf(14.7,span*3.4+tree.height*1.7)
	if lens==3: return clampf(1.42+tree.height*.87,3.4,9.4)
	return maxf(8.1,tree.height*2.04+span*.49)
