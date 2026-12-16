extends SceneTree
# [FICTIONAL] Animation. Measure actual posed glove vertices in the frame
# of the decorative hand-held item rather than testing the target alone.
const People=preload("res://code/people.gd")
const Book=preload("res://code/book.gd")
const Glove=preload("res://tests/glove_points.gd")
var failures=0
var seat_checks=0
var seat_misses=0

func _initialize(): call_deferred("exercise")
func height(p): return p.x*.026+.08*sin(p.y*1.3)

func expect(ok,label):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",label)


# Sample the actual near and distant meshes. Exclude the moving tape.
# Index nearby triangles once per costume, then keep the same surface
# witnesses for the entire motion including turns and rebounds.
const STRIDE=.019
const REACH=.009
var worst=[10000,10000,10000]

func grid(mesh:ArrayMesh):
	var data=mesh.surface_get_arrays(0)
	var xyz:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
	var uv:PackedVector2Array=data[Mesh.ARRAY_TEX_UV]
	var near:PackedInt32Array=data[Mesh.ARRAY_INDEX]
	var src=RenderingServer.mesh_get_surface(mesh.get_rid(),0)
	var bytes:PackedByteArray=src.lods[0].index_data
	var far=PackedInt32Array()
	if xyz.size()<65536:
		far.resize(bytes.size()/2)
		for j in far.size(): far[j]=bytes.decode_u16(j*2)
	else: far=bytes.to_int32_array()
	expect(src.lods.size()==1 and far.size()<near.size() and far.size()==mesh.get_meta("distant_indices"),"both costume meshes")
	var result=[]
	for idx in [near,far]:
		var cells={}
		for off in range(0,idx.size(),3):
			if is_equal_approx(uv[idx[off]].x,6.): continue
			var a=xyz[idx[off]]
			var b=xyz[idx[off+1]]
			var c=xyz[idx[off+2]]
			var lo=((a.min(b).min(c)-Vector3.ONE*REACH)/STRIDE).floor()
			var hi=((a.max(b).max(c)+Vector3.ONE*REACH)/STRIDE).floor()
			if hi.x<-20 or lo.x>13 or hi.y<-12 or lo.y>6: continue
			var face=[a,b,c]
			for x in range(lo.x,hi.x+1):
				for y in range(lo.y,hi.y+1):
					for z in range(lo.z,hi.z+1):
						var key=Vector3i(x,y,z)
						if not cells.has(key): cells[key]=[]
						cells[key].append(face)
		result.append(cells)
	return result

static func closest(p:Vector3,a:Vector3,b:Vector3,c:Vector3):
	var ab=b-a
	var ac=c-a
	var normal=ab.cross(ac)
	var area=normal.length_squared()
	if area>1.e-23:
		var s=(p-a).cross(ac).dot(normal)/area
		var t=ab.cross(p-a).dot(normal)/area
		if s>=0. and t>=0. and s+t<=1.: return a+ab*s+ac*t
	var u=Geometry3D.get_closest_point_to_segment(p,a,b)
	var v=Geometry3D.get_closest_point_to_segment(p,b,c)
	var w=Geometry3D.get_closest_point_to_segment(p,c,a)
	if p.distance_squared_to(v)<p.distance_squared_to(u): u=v
	return w if p.distance_squared_to(w)<p.distance_squared_to(u) else u

func witness(point:Vector3,cells:Dictionary):
	var best=REACH*REACH
	var result=Vector3.INF
	for tri in cells.get(Vector3i((point/STRIDE).floor()),[]):
		var q=closest(point,tri[0],tri[1],tri[2])
		var d=point.distance_squared_to(q)
		if d<best:
			result=q
			best=d
	return result

func measure(actor,hands,tips,levels,anchors):
	var rig=actor.rig
	var fixed=(rig.get_bone_global_pose(actor.bones[2])*actor.gear.model.transform).affine_inverse()
	var centers=[]
	var matrices={}
	for side in 2:
		var center=Vector3.ZERO
		var points=PackedVector3Array()
		for weights in hands[side]:
			var point=Vector3.ZERO
			for item in weights:
				var key=item[0]
				if not matrices.has(key): matrices[key]=fixed*rig.get_bone_global_pose(key)
				point+=(matrices[key]*item[1])*item[2]
			center+=point
			points.append(point)
		centers.append(center/maxi(1,points.size()))
		if anchors[side].is_empty():
			for cells in levels:
				var matched={}
				for j in points.size():
					var q=witness(points[j],cells)
					if q.is_finite(): matched[j]=q
				anchors[side].append(matched)
		var seated=true
		for matched in anchors[side]:
			var pads=0
			var ends=0
			var fingers={}
			for j in matched:
				var d=points[j].distance_squared_to(matched[j])
				if d<=.005*.005: pads+=1
				if d<=.008*.008 and tips[side].has(j):
					ends+=1
					fingers[tips[side][j]]=true
			worst=[mini(pads,worst[0]),mini(ends,worst[1]),mini(fingers.size(),worst[2])]
			if pads<112 or ends<75 or fingers.size()<3: seated=false
		seat_checks+=1
		if not seated: seat_misses+=1
	return centers

func exercise():
	Book.configure()
	var people=People.new()
	var peak=0.
	var slip=0.
	var contact_error=0.
	var shoulder=0.
	var settles=0.
	var bodies=0
	for f in 4:
		var unit={id=277+f*71,design=0,kind=0,spec=Book.unit(0,f),count=5,yaw=0.,faction=f}
		var section=people.spawn(unit)
		root.add_child(section)
		var first=section.members[0]
		var levels=grid(first.gear.model.mesh)
		var shape=first.body.mesh
		expect(shape.get_meta(&"steps",0)>=7 and shape.get_meta(&"tailoring",[]).size()==2,
			"tailored gloves, retained body draws and both wrists")
		var anchors=[[],[]]
		for actor in section.members:
			bodies+=1
			expect(actor.body.mesh==shape and actor.gear.model.mesh==first.gear.model.mesh,"shared costume")
			var tips=[{},{}]
			var hands=Glove.gloves(actor,{},tips)
			var baseline=[]
			var peak_pack=.0
			var peak_hands=.0
			var p=Vector2.ZERO
			var held=false
			for i in 186:
				var step=1./30.
				var speed=1.24 if i<45 else (3.16 if i<108 else .0)
				var yaw=smoothstep(1.44,2.33,step*i)*1.07
				p+=Vector2.UP.rotated(-yaw)*speed*step
				var t=5.41+step*i
				actor.advance(p,yaw,speed,self,step,t,5.)
				var r=actor.rig
				var gear=actor.gear
				var chest=r.get_bone_global_pose(actor.bones[2])
				var prop=chest*gear.model.transform
				var load_shift=r.get_bone_pose_position(actor.bones[5])-actor.load_rest
				peak_pack=maxf(peak_pack,load_shift.length())
				peak_hands=maxf(peak_hands,actor.carry_lag.length())
				shoulder=maxf(shoulder,gear.cloth_delta.length())
				if i%12==0:
					var means=measure(actor,hands,tips,levels,anchors)
					if baseline.is_empty(): baseline=means
					for side in 2:
						slip=maxf(slip,means[side].distance_to(baseline[side]))
						var palm=r.get_bone_global_pose(actor.bones[8+3*side])
						contact_error=maxf(contact_error,palm.origin.distance_to(prop*gear.cuffs[side]))
				if i==89:
					var a=[prop,actor.pack_lag,gear.cloth_delta]
					actor.advance(p,yaw,speed,self,.0,t,5.)
					held=a==[r.get_bone_global_pose(actor.bones[2])*gear.model.transform,actor.pack_lag,gear.cloth_delta]
			peak=maxf(peak,peak_pack)
			settles=maxf(settles,actor.pack_lag.length())
			expect(held and peak_pack>.001 and peak_pack<=.033 and peak_hands>.005 and peak_hands<=.088,
				"bounded load, moving hands and frozen pose %d/%d"%[f,actor.carriage])
		print("Minimum contacts ",worst," through costume ",f)
		section.free()
	print("Actors ",bodies," pack ",peak," palm drift ",slip," wrist error ",contact_error," webbing ",shoulder," settled ",settles)
	expect(bodies==20 and shoulder<.25 and shoulder>.02,"all variants and continuous shoulder attachment")
	expect(seat_checks==640 and seat_misses==0,"glove placement in %d sampled poses, misses %d"%[seat_checks,seat_misses])
	expect(slip<.003 and contact_error<.002,"weighted gloves hold their relative pose during changes of pace")
	expect(settles<.012,"secondary motion settles at rest")
	print("END failures=",failures)
	quit(1 if failures else 0)
