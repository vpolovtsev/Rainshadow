extends SceneTree
# [FICTIONAL] Broken roof sheets, room edges, loose faces and stage changes.
const Hamlet=preload("res://code/hamlet.gd")
const Streets=preload("res://code/hamlet/streets.gd")
const Book=preload("res://code/book.gd")
var failures=0

func height(_p): return 0.
func expect(ok,label):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",label)

func _initialize(): call_deferred("exercise")

func exercise():
	Book.configure()
	var town=Hamlet.new()
	root.add_child(town)
	town._terrain=self
	town.footing.setup(self)
	town._material.shader=Hamlet.Masonry
	var keys=[]
	for set_of_keys in Streets.COLLECTIONS:
		for name in set_of_keys:
			if name not in keys: keys.append(name)
	for i in 4: keys.append("station%d"%i)
	var posts=0
	var walls=0
	var faces=0
	var rooms=0
	var functions={}
	var furnished=0
	for name in keys:
		var original=town._model(name)
		town.panels.prime(name)
		var shell=town.panels.openings.get(name)
		var cuts=town.panels.prepared[name]
		var info=shell.surface_get_arrays(0)
		var pts=info[Mesh.ARRAY_VERTEX]
		var material=info[Mesh.ARRAY_TEX_UV2]
		var depths={}
		var whole=original.get_meta(&"plot")==shell.get_meta(&"plot")
		whole=whole and original.get_meta(&"hinge",Vector2.ZERO)==shell.get_meta(&"hinge",Vector2.ZERO)
		var raw=0
		var plan=shell.get_meta(&"rooms",PackedStringArray())
		var interiors=0
		var fitted={}
		var finishes={}
		var sound=plan.size()>0 and plan.size()%3==0
		for label in plan:
			functions[label]=true
			if label.is_empty(): sound=false
		rooms+=plan.size()
		for i in pts.size():
			if not pts[i].is_finite() or pts[i].z<-.0001 or material[i].x>=16. or material[i].y==12.:
				whole=false
			if material[i].y==26.:
				depths[roundi(pts[i].z*40)]=true
				raw+=1
			if material[i].y>=27. and material[i].y<=31.:
				var tier=floori((pts[i].y-.244)/2.98)
				finishes[int(material[i].y)]=true
				fitted[tier]=fitted.get(tier,0)+1
				interiors+=1
				if pts[i].z<=.001 or material[i].x>=16.: sound=false
		for level in range(plan.size()/3):
			if fitted.get(level,0)<1000: sound=false
		sound=sound and finishes.has(28) and finishes.has(30) and finishes.has(31)
		sound=sound and shell.get_meta(&"room_vertices",0)==interiors
		furnished+=interiors
		var loose=cuts.surface_get_arrays(0)
		var moving=loose[Mesh.ARRAY_TEX_UV2]
		var front=false
		var back=false
		var exposed=false
		var falling={}
		for tag in moving:
			if tag.y>=27. and tag.y<=31.:
				if tag.x>=16.: sound=false
				falling[int(tag.y)]=true
			if tag.x>=16.: front=true
			elif tag.y==26.: exposed=true
			else: back=true
		for finish in finishes:
			if not falling.has(finish): sound=false
		expect(sound,name+" fitted rooms on each level and the falling rear pieces")
		whole=whole and front and back and exposed and raw==shell.get_meta(&"edge_vertices")
		expect(whole and depths.size()>12 and shell.get_meta(&"edge_walls")>0 and shell.get_meta(&"edge_beams")>0,name+" keeps the walk open, with a matching second release")
		posts+=shell.get_meta(&"edge_beams")
		walls+=shell.get_meta(&"edge_walls")
		faces+=raw
	print("Fitted rooms ",rooms," functions ",functions.size()," room vertices ",furnished)
	expect(rooms==108 and functions.size()==24,"every floor in all twenty-one open models")
	print("Open meshes ",keys.size()," exposed vertices ",faces," joists and hanging sections ",posts," wall returns ",walls)
	expect(keys.size()==21 and posts>300 and walls>320,"all civilian and production shells have a broken edge")
	for k in 4:
		var e={kind=k,faction=3,pos=Vector2.ZERO,yaw=.42,id=k+4,progress=1.,hp=100.,max_hp=100.,queue=[],produced=0.}
		var shell=town.spawn(e,true)
		town.add_child(shell)
		var intact=shell.mesh
		town.pose(shell,e,.008)
		e.hp=36.
		town.pose(shell,e,.008)
		expect(shell.mesh==intact and shell.wreck==null,"intact before the opening "+str(k))
		e.hp=31.
		town.pose(shell,e,.008)
		var changed=shell.mesh
		expect(changed!=intact and changed==town.panels.openings["station%d"%k] and shell.wreck.visible,"active room and front heap "+str(k))
		e.hp=100.
		town.pose(shell,e,.008)
		expect(shell.mesh==intact and not shell.wreck.visible,"restore intact room "+str(k))
		e.hp=23.
		town.pose(shell,e,.008)
		expect(changed==shell.mesh and shell.wreck.visible,"repeat preview reuses open shell "+str(k))
		shell.free()
	town.free()
	print("END failures=",failures)
	quit(failures)
