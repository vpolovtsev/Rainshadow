extends SceneTree
# [FICTIONAL] Exercise the actual procedural rigs without a display.
const Match = preload("res://code/match.gd")
const Book = preload("res://code/book.gd")
const People = preload("res://code/people.gd")
const Column = preload("res://code/column.gd")
const Props = preload("res://code/fieldwork.gd")
var failures = 0

func expect(ok,label):
	if not ok: failures += 1
	print("PASS " if ok else "FAIL ",label)

func height(v:Vector2):
	return sin(v.x*1.45)*.038+cos(v.y*2.12)*.033

func _initialize():
	call_deferred("exercise")

func exercise():
	var game = Match.new()
	Book.configure()
	game.setup({faction=0,region=0,weather=1,light=1,seed=17091,players=2,ffa=false})
	var player = game.players[0]
	var people = People.new()
	var vehicles = Column.new()
	var persons=0
	var models=0
	var finite=true
	for f in 4:
		player.faction = f
		for design in [0,1,10,11,12,-1,2,3,9,13,14,15]:
			var e = game.create(player,maxi(0,design),false,Vector2.ZERO,0.)
			var artist = people if e.kind<=1 else vehicles
			if design<0:
				e.design = -1
				e.spec = {count=2}
				e.count = 2
			var model = artist.spawn(e)
			root.add_child(model)
			for i in 18:
				e.yaw = .04*i
				e.pos = Vector2(0.,-.089*i)
				e.vel = Vector2(0.,-2.67)
				model.position = Vector3(e.pos.x,height(e.pos),e.pos.y)
				model.rotation.y = e.yaw
				artist.pose(model,e,self,1./30.,i/30.,5.)
			for child in model.get_children():
				if child.has_meta("member"):
					persons+=1
					finite = finite and child.gear.model.transform.is_finite()
					finite = finite and child.gear.model.get_parent().get_bone_idx()==child.bones[2]
					for bone in child.bones:
						finite = finite and child.rig.get_bone_global_pose(bone).is_finite()
			if e.kind>1:
				models+=1
				finite = finite and model.body.global_transform.is_finite()
				if design>=13:
					finite = finite and model.body.mesh!=vehicles._fleet[90+f].shell
			model.free()
	expect(persons==80 and models==24,"80 crew and infantry actors plus 24 vehicle designs")
	expect(finite,"finite articulated poses, attachments and distinct vehicles")
	for key in ["carry0","carry1","carry2","carry3","mallet","helmet","timber","vest","aid","toolbox"]:
		var m = Props.mesh(key)
		expect(m.get_surface_count()==1 and m.get_aabb().size.y>.01,"geometry "+key)
	quit(failures)
