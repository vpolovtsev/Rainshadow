extends SceneTree
# [FICTIONAL] Release, survey and settle on repeatable slopes with a
# dummy renderer. The Vulkan replay checks the drawn trails separately.
const Ash=preload("res://code/atmos/ash.gd")
const Fire=preload("res://code/atmos/fire.gd")
const Embers=preload("res://code/atmos/cinders.gd")
var failures=0
var calls=0
var drop=.0
var visits=PackedVector2Array()

func height(p:Vector2):
	calls+=1
	visits.append(p)
	return .191*p.x+.164*p.y-drop

func expect(ok,msg):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",msg)

func _initialize(): call_deferred("exercise")

func exercise():
	var stage=Node3D.new()
	root.add_child(stage)
	var ash=Ash.new()
	ash.bind(stage)
	var point=Vector3(6.,2.6,-2.6)
	var s=Fire.source(point,1.,29.)
	var eye=point+Vector3.BACK*13.
	ash.release(s)
	var batch=ash.pool[0]
	ash.draw(self,.0,eye,1)
	ash.draw(self,1.42,point+Vector3.RIGHT*123.,1)
	expect(ash.pool.size()==8 and calls==0 and not batch.node.visible,"Hidden and future batches defer terrain work")
	ash.draw(self,2.5,eye,1)
	var clock=batch.node.get_instance_shader_parameter(&"origin_age")
	var saved=batch.offsets.duplicate()
	var survey=calls
	var mean=Vector2.ZERO
	var valid=saved.size()==Ash.FLAKES
	for i in saved.size():
		var target=saved[i]
		valid=valid and target.length()<15.6 and batch.radii[i]>=.0055 and batch.radii[i]<.043
		mean+=target
	mean/=saved.size()
	expect(valid and mean.x>2. and mean.y>.48 and batch.node.visible and calls>=Ash.FLAKES and
			clock==Vector4(point.x,point.y,point.z,1.5),"Bounded landings, prevailing wind and actual field clock")
	for i in 81:
		var distance=46. if i%2==0 else 125.
		ash.draw(self,2.5,point+Vector3.LEFT*distance,1)
	expect(saved==batch.offsets and survey==calls and clock==batch.node.get_instance_shader_parameter(&"origin_age"),
			"Camera motion and culling cannot move a held release")
	var at=saved[11]+Vector2(point.x,point.z)
	drop=.86
	visits.clear()
	ash.resettle(self,at+Vector2(31.,29.),3.14)
	expect(visits.is_empty(),"A distant cut does no work")
	ash.resettle(self,at,1.14)
	var hit=at in visits
	for visit in visits:
		hit=hit and visit.distance_to(at)<1.89
	expect(hit and visits.size()<survey and saved==batch.offsets,"Resurvey only the affected destinations after a new crater")
	ash.draw(self,47.,eye,1)
	expect(batch.node.visible and batch.offsets.size()==Ash.FLAKES,"Deposits last longer than the smoke")
	ash.draw(self,95.,eye,1)
	expect(not batch.node.visible and batch.src==null and batch.offsets.is_empty(),"Expired material retires")
	ash.clear()
	ash.release(s)
	ash.draw(self,8.,eye,1)
	expect(saved==batch.offsets,"Late view and replay choose the same destinations")
	ash.clear()
	ash.release(Fire.source(point,1.,5.2,true))
	ash.draw(self,4.,eye,2)
	expect(batch.offsets.size()*2==Ash.FLAKES,"Reduced fall in rain")
	ash.draw(self,6.2,eye,2)
	expect(batch.src==null and not batch.node.visible,"Model study has a shorter lifetime")
	ash.clear()
	for i in 10: ash.release(Fire.source(point+Vector3.RIGHT*i,1.,24.))
	ash.draw(self,3.,eye,1)
	valid=true
	for b in ash.pool:
		valid=valid and b.src.point.x>=point.x+2. and b.node.visible
	ash.clear()
	for b in ash.pool:
		valid=valid and b.src==null and not b.node.visible and b.offsets.is_empty()
	expect(valid,"Reuse and reset the bounded pool")
	var mesh=Embers.ribbons()
	var pairs=Embers.COUNT*(Embers.STEPS+1)*2
	var idx=Embers.COUNT*Embers.STEPS*6
	expect(mesh==Embers.ribbons() and mesh.surface_get_array_len(0)==pairs and
			mesh.surface_get_array_index_len(0)==idx and Ash.flake().surface_get_array_len(0)==33,
			"Streak segments and folded mesh are shared")
	stage.free()
	print("END failures=",failures)
	quit(int(failures>0))
