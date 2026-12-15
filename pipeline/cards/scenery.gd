extends RefCounted
# [FICTIONAL] Source-only scenery contact sheet. Each card is one frame
# from a real matching field with the ordinary Sandbox camera and lighting.
# Output stays in a fresh capture folder until an artist accepts the sheet.
const Catalog=preload("res://code/hamlet/scenery.gd")
const CARD=Vector2i(192,120)
const PITCH=Vector2i(200,128)
const PAD=Vector2i(4,4)
const SIZE=Vector2i(1200,512)
var sheet=Image.create(SIZE.x,SIZE.y,false,Image.FORMAT_RGB8)
var completed={}
var rig
var game

func _site(lab,used:Array,yaw:float) -> Vector2:
	# Leave a clear patch in front, behind and to each side of the frame.
	var choices=RandomNumberGenerator.new()
	choices.seed=6059+completed.size()
	for i in 3200:
		var p=Vector2(choices.randf_range(-325.,325.),choices.randf_range(-325.,325.))
		if game.terrain.verge(p)<15. or lab.blocked(game.sim,p,yaw)!="": continue
		var clear=true
		for box in game.sim.ground.houses:
			if box.grow(24.).has_point(p):
				clear=false
				break
		if not clear: continue
		for other in used:
			if p.distance_to(other)<48.: clear=false
		for home in game.sim.starts:
			if p.distance_to(home)<65.: clear=false
		if clear: return p
	return Vector2.INF

func _bounds(subject,floor_y:float) -> Rect2:
	var result=Rect2()
	var first=true
	var world=subject.global_transform
	for part in subject.mesh.get_surface_count():
		for vertex in subject.mesh.surface_get_arrays(part)[Mesh.ARRAY_VERTEX]:
			var world_point=world*vertex
			world_point.y=maxf(floor_y,world_point.y)
			var pixel=game.camera.unproject_position(world_point)
			if first:
				result=Rect2(pixel,Vector2.ZERO)
				first=false
			else: result=result.expand(pixel)
	return result

func _store(frame,slot:int):
	frame.convert(Image.FORMAT_RGB8)
	frame.resize(CARD.x,CARD.y,Image.INTERPOLATE_LANCZOS)
	var origin=Vector2i(slot%6,slot/6)*PITCH+PAD
	sheet.blit_rect(frame,Rect2i(Vector2i.ZERO,CARD),origin)
	# A four pixel guard keeps neighbouring views out of the mip levels.
	for x in range(-PAD.x,CARD.x+PAD.x):
		for y in range(-PAD.y,CARD.y+PAD.y):
			if x>=0 and x<CARD.x and y>=0 and y<CARD.y: continue
			var source=Vector2i(clampi(x,0,CARD.x-1),clampi(y,0,CARD.y-1))
			sheet.set_pixelv(origin+Vector2i(x,y),frame.get_pixelv(source))

func _frame(lab,key:String,point:Vector2,yaw:float):
	var reason=lab.place(game.sim,point,yaw)
	rig.check(reason.is_empty(),"Placed "+key+" "+reason)
	if not reason.is_empty(): return
	var plot=lab.footprint(point,yaw)
	game.growth.clear_lot(plot.grow(2.))
	game._obstacles()
	var cover=key in ["wall","hedge","picket"]
	var car=key in Catalog.Streets.CARS
	var subject=game.hamlet.borders.back().node if cover else game.hamlet._lots.back().node
	var bounds=subject.global_transform*subject.mesh.get_aabb()
	var height=bounds.end.y-game.terrain.height(point)
	var width=maxf(plot.size.x,plot.size.y)
	var distance=maxf(height*4.35,width*(2.89 if car or cover else 3.66))
	var bearing=yaw-PI+(.94 if car else (1.023 if cover else .614))
	game.growth.stands.cut(plot.grow(distance+7.))
	rig._district_view(point,height*.5,distance,bearing,.232 if car or cover else .264)
	await rig.draw(13)
	var projected=_bounds(subject,game.terrain.height(point)-.08)
	var extent=ceili(maxf(projected.size.x/8.,projected.size.y/5.)*(1.104 if car else 1.167))
	var size=Vector2i(8,5)*extent
	var crop=Rect2i(Vector2i((projected.get_center()-.5*Vector2(size)).round()),size)
	var full=rig.viewport.get_texture().get_image()
	if not Rect2i(Vector2i.ZERO,full.get_size()).encloses(crop):
		rig.check(false,"Tight frame "+key+" "+str(crop))
		return
	var frame=full.get_region(crop)
	var code=frame.save_png(rig.base.path_join(key+".png"))
	rig.check(code==OK,"Scenery "+key+" "+str(size)+" at "+str(point))
	_store(frame,Catalog.atlas(key))
	completed[key]=true

func render(review):
	rig=review
	game=rig.game
	var original=game.cfg.duplicate()
	for region in 5:
		game.cfg.region=region
		game.cfg.day_minutes=0
		await game._load_field(false,true)
		game.hidden=true
		var lab=game.sim.sandbox
		lab.hold(true)
		lab.category=lab.SCENERY
		await rig.draw(5)
		var used=[]
		for key in lab.props.slots:
			if completed.has(key): continue
			lab.props.choice=lab.props.slots.find(key)
			var yaw=PI*.5 if not key in Catalog.Streets.CARS else .0
			var point=_site(lab,used,yaw)
			if not point.is_finite():
				rig.check(false,"No open site for "+key)
				continue
			used.append(point)
			await _frame(lab,key,point,yaw)
	var ready=completed.size()==Catalog.EXTRAS.size()+Catalog.CIVIC.size()
	rig.check(ready,"All scenery cards captured")
	if ready:
		var data=FileAccess.open(rig.base.path_join("scenery.bin"),FileAccess.WRITE)
		data.store_buffer(sheet.save_png_to_buffer())
		data.close()
		rig.check(sheet.save_png(rig.base.path_join("scenery.png"))==OK,"Padded scenery contact sheet")
	game.cfg=original
	await game._load_field(true)
	await rig.draw(4)
