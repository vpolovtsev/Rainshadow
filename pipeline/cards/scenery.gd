extends RefCounted
# [FICTIONAL] Source-only scenery contact sheet. Each card is one frame
# from a real matching field with the ordinary Sandbox camera and lighting.
# Output stays in a fresh capture folder until an artist accepts the sheet.
const Catalog=preload("res://code/hamlet/scenery.gd")
const CARD=Vector2i(192,120)
const PITCH=Vector2i(200,128)
const PAD=Vector2i(4,4)
const SIZE=Vector2i(1200,1024)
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
	if lab.props.yards: subject=game.hamlet.yards.items.back().node
	var bounds=subject.global_transform*subject.mesh.get_aabb()
	var height=bounds.end.y-game.terrain.height(point)
	var width=maxf(plot.size.x,plot.size.y)
	var distance=maxf(height*4.35,width*(2.89 if car or cover else 3.66))
	var bearing=yaw-PI+(.94 if car else (1.023 if cover else .614))
	game.growth.stands.cut(plot.grow(distance+7.))
	var tilt=.232 if car or cover else .264
	if lab.props.yards:
		tilt=.572 if key in ["greens","pots","stops","rounds","reels"] else .311
		if key in ["greens","bales","silage","stops","shelter","canopy","skids"]: bearing=yaw-PI+.437
	rig._district_view(point,height*.5,distance,bearing,tilt)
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

func _street(lab,key:String,at:Vector2,yaw:float):
	var reason=lab.place(game.sim,at,yaw)
	rig.check(reason.is_empty(),"Street card "+key+" "+reason)
	if not reason.is_empty(): return
	var props=game.hamlet.furniture
	var subject=props.items[props._id].node
	var p=Vector2(subject.position.x,subject.position.z)
	var zone=lab.footprint(at,yaw).grow(4.)
	game.growth.clear_lot(zone)
	game.growth.stands.cut(zone.grow(11.))
	var h=subject.mesh.get_aabb().end.y
	var spread=1.04
	var angle=.54
	var aim=h*.56
	var tilt=.19
	if key in Catalog.Furniture.HEADS:
		spread=2.07 if key=="linetwin" else 1.885
		aim=h-.648
		angle=.48
		tilt=-.333
	elif key in ["light","dual"]:
		p+=Vector2.UP.rotated(-yaw)*(.86 if key=="light" else 0.)
		aim=h-.465
		spread=3.06 if key=="dual" else 2.23
		angle=1.248
		tilt=-.324
	elif key=="lantern":
		spread=1.47
		aim=h-.671
		angle=.76
		tilt=-.219
	elif key=="stake":
		spread=1.386
		aim=h-.638
		angle=.72
		tilt=.142
	elif key=="sign9":
		spread=1.536
		aim=h-.553
		angle=.454
		tilt=-.063
	elif key=="rail":
		spread=1.34
		angle=.484
	elif key=="waystone":
		spread=.902
	elif key in ["guide","bollard"]:
		spread=1.135
	rig._district_view(p,aim,spread*3.91,yaw-PI+angle,tilt)
	await rig.draw(10)
	var full=rig.viewport.get_texture().get_image()
	var size=Vector2i(8,5)*(full.get_height()/8)
	var frame=full.get_region(Rect2i((full.get_size()-size)/2,size))
	var code=frame.save_png(rig.base.path_join(key+".png"))
	rig.check(code==OK,"Street detail "+key+" "+str(size))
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
		lab.category=lab.YARDS
		for i in lab.props.slots.size():
			if [0,0,0,1,1,2,2,2,3,3,4,4][i]!=region: continue
			lab.props.choice=i
			var point=_site(lab,used,PI*.5)
			if not point.is_finite():
				rig.check(false,"Missing yard detail "+lab.title())
				continue
			used.append(point)
			await _frame(lab,lab.props.chosen(),point,PI*.5)
		if region!=0: continue
		lab.category=lab.STREETS
		for i in lab.props.slots.size():
			lab.props.choice=i
			var point=_site(lab,used,PI*.5)
			if not point.is_finite():
				rig.check(false,"Missing street detail "+lab.title())
				continue
			used.append(point)
			await _street(lab,lab.props.chosen(),point,PI*.5)
	var ready=completed.size()==Catalog.EXTRAS.size()+Catalog.CIVIC.size()+Catalog.STREET.size()+Catalog.Yards.KEYS.size()
	rig.check(ready,"All scenery cards captured")
	if ready:
		var data=FileAccess.open(rig.base.path_join("scenery.bin"),FileAccess.WRITE)
		data.store_buffer(sheet.save_png_to_buffer())
		data.close()
		rig.check(sheet.save_png(rig.base.path_join("scenery.png"))==OK,"Padded scenery contact sheet")
	game.cfg=original
	await game._load_field(true)
	await rig.draw(4)
