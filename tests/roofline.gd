extends SceneTree
# [FICTIONAL] The ground mask, rendered roof and living stands need
# different shapes. These tests use the field camera's actual lift.
const Camera=preload("res://code/camera.gd")
const Stands=preload("res://code/growth/stands.gd")
var failures=0

func expect(ok,message):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",message)

func height(_p): return .0
func _initialize(): call_deferred("test")

func test():
	var camera=Camera.new()
	root.add_child(camera)
	camera.terrain=self
	camera._actual_range=29.
	var node=MeshInstance3D.new()
	node.mesh=BoxMesh.new()
	node.mesh.size=Vector3(9.,14.,10.)
	node.position=Vector3(4.5,7.,13.)
	root.add_child(node)
	var lot={node=node,breached=false}
	var plan=Rect2(0.,8.,9.,10.)
	var buildings={_lots=[lot],obstacles=[plan],yards={items=[]},outdoors=null}
	camera.blocks(buildings,[])
	var height_at_lens=camera._clearance(Vector3(.17,4.,.0),Vector3(.17,7.,16.))
	expect(height_at_lens+7.>14.2 and camera.obstacles==[plan],"Keep the eye above a tall corner without widening the walkable plan")
	var crossing=camera._roof(plan,Vector2(-12.,-1.),Vector2(1.,9.),1.,3.,14.)
	var edge=camera._roof(plan,Vector2(-.1,-1.),Vector2(-.1,9.),1.,3.,14.)
	var aims=camera._roof(plan,plan.get_center(),Vector2(21.,.0),1.,3.,14.)
	var vertical=camera._roof(plan,plan.get_center(),plan.get_center(),2.,7.,14.)
	expect(crossing>11. and edge==.0 and aims==.0 and vertical==7.,"Clip corner, parallel, inside and vertical rays separately")
	lot.breached=true
	buildings.obstacles[0]=Rect2(4.5,8.,4.5,10.)
	camera.blocks(buildings,[])
	var open=camera._clearance(Vector3(.78,1.,.0),Vector3(.78,4.,22.))
	var blocked=camera._clearance(Vector3(8.,1.,.0),Vector3(8.,4.,22.))
	expect(open==0. and blocked>10.,"A cut room leaves a clear half and keeps the surviving half")
	# A field boulder lifts the eye even in a yard without a house.
	var rock=MeshInstance3D.new()
	rock.mesh=BoxMesh.new()
	rock.mesh.size=Vector3(3.,5.,3.)
	rock.position=Vector3(.78,2.5,22.)
	root.add_child(rock)
	var yard={_lots=[],obstacles=[],yards={items=[]},outdoors={hard=[rock]}}
	camera.blocks(yard,[])
	var lift=camera._clearance(Vector3(.78,1.,.0),Vector3(.78,4.,22.))
	expect(lift>1. and camera.obstacles.is_empty(),"Clear a large rock without adding a building to the plan")
	yard.outdoors.hard.clear()
	camera.blocks(yard,[])
	expect(camera._clearance(Vector3(.78,1.,.0),Vector3(.78,4.,22.))==.0,"Refresh an empty field without stale boulders")
	var plants=Stands.new()
	var batch=Stands.Batch.new()
	batch.kind=Stands.FIR
	batch.poses.append(Transform3D(Basis.IDENTITY,Vector3(1.6,0.,13.)))
	plants.blocks[Vector3i(0,batch.kind,0)]=batch
	camera.treetops.stands=plants
	camera._avoid_trees=true
	var high=camera._clearance(Vector3(0.,3.,.0),Vector3(0.,5.,16.))
	var low=camera._clearance(Vector3(0.,1.3,.0),Vector3(0.,1.5,16.))
	var air=camera._clearance(Vector3(0.,10.,.0),Vector3(0.,18.,16.))
	expect(high>4. and low==.0 and air==.0,"The lens can pass beneath the branches or above the crown")
	batch.poses.clear()
	plants.revision+=1
	var cleared=camera._clearance(Vector3(0.,3.,.0),Vector3(0.,5.,16.))
	expect(cleared==.0 and camera.treetops.crowns.is_empty(),"Refresh a cut stand without camera travel")
	rock.free()
	node.free()
	camera.free()
	print("END failures=",failures)
	quit(1 if failures else 0)
