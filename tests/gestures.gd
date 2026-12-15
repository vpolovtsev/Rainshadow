extends SceneTree
# [FICTIONAL] Compare actual posed hands, folio, eye line and head in the game rig.
const People=preload("res://code/people.gd")
const Book=preload("res://code/book.gd")
var failures=0
func _initialize(): call_deferred("exercise")
func height(p): return p.x*.012+p.y*.019
func expect(ok,label):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",label)

# Test the skinned glove surface independently of the pose constraint.
# Express the vertices in the two sloped leaves of the open map.
const Glove=preload("res://tests/glove_points.gd")

func contact(actor,hands,paper,result):
	var poses={}
	var inverse=paper.affine_inverse()
	for side in 2:
		var tested=0
		var wrong=0
		var nearest=INF
		for weights in hands[side]:
			var p=Vector3.ZERO
			for influence in weights:
				var bone=influence[0]
				if not poses.has(bone): poses[bone]=inverse*actor.rig.get_bone_global_pose(bone)
				p+=(poses[bone]*influence[1])*influence[2]
			if absf(p.x)>.212 or absf(p.y)>.125: continue
			var distance=(p.z-(absf(p.x)-.11)*.116)*(1. if side==0 else -1.)
			nearest=minf(nearest,absf(distance))
			if distance<-.005: wrong+=1
			tested+=1
		result.count=minf(result.count,tested)
		result.gap=maxf(result.gap,nearest)
		result.wrong=maxf(result.wrong,wrong/float(maxi(1,tested)))

func exercise():
	Book.configure()
	var people=People.new()
	for f in 4:
		var e={id=f*103+153,design=10,kind=0,spec=Book.unit(10,f),count=1,yaw=0.,faction=f}
		var model=people.spawn(e)
		root.add_child(model)
		var actor=model.members[0]
		var rig=actor.rig
		var gear=actor.gear
		var points=Glove.gloves(actor)
		var check={count=INF,gap=0.,wrong=0.}
		var goal=Vector2.ZERO
		var speed=0.
		var previous
		var error=0.
		var delta=0.
		var view=0.
		var turn=0.
		var attention=0
		var forward=0
		var release=0.
		for i in 480:
			var t=i/30.
			speed=1.24 if t<4. else (0. if t<10. else 3.1)
			goal+=Vector2.UP*speed/30.
			actor.advance(goal,0.,speed,self,1./30.,12.8+t-actor.offset_time,3.)
			var paper=rig.get_bone_global_pose(actor.bones[2])*gear.model.transform
			if i%6==0: contact(actor,points,paper,check)
			var head=rig.get_bone_global_pose(actor.bones[4])
			var eyes=head*Vector3(0.,.061,-.08)
			var angle=rad_to_deg((-head.basis.z).angle_to(eyes.direction_to(paper.origin)))
			for j in 2:
				var wrist=rig.get_bone_global_pose(actor.bones[8+j*3]).origin
				var target=gear.GRIP[j]
				if j==0:
					target.x+=gear.focus*(.028+.019*sin((12.8+t)*2.87))
					target.y+=gear.focus*(.022+.009*cos((12.8+t)*5.21))
				error=maxf(error,wrist.distance_to(paper*target))
			if previous: turn=maxf(turn,rad_to_deg((-previous.basis.z).angle_to(-head.basis.z)))
			previous=head
			if gear.focus>.93:
				view=maxf(view,rad_to_deg(paper.basis.z.angle_to(paper.origin.direction_to(eyes))))
				delta=maxf(delta,angle)
				attention+=1
			elif gear.focus<.05 and angle>34.:
				forward+=1
			if t>11.: release=maxf(release,gear.focus)
			if i==230:
				var held=gear.model.transform
				actor.advance(goal,.1,speed,self,0.,t+3.,3.)
				expect(held==gear.model.transform,"paused pose "+str(f))
		print(Book.FACTIONS[f]," wrist gap ",error," head angle ",delta," paper angle ",view," max turn per frame ",turn," read ",attention," forward ",forward)
		print("Gloves on page ",check)
		expect(check.count>=10 and check.gap<.04 and check.wrong<.05,"glove surfaces stay close on opposite sides of the map")
		expect(error<.01,"both hands stay on the open cover")
		expect(attention>=70 and forward>100 and release<.26,"read, release and run")
		expect(view<26. and delta<32. and turn<18.,"paper faces the eyes, head lowers without snapping")
		model.free()
	print("END failures=",failures)
	quit(failures)
