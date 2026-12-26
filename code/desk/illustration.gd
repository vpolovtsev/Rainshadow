extends RefCounted
# [FICTIONAL] Name and appearance follow the design, independent of the
# shared chassis. The model poses are studio renders of the game assets.

enum { SHELL, HEADER, WELL, CHART, KEY, DULL, OVER, ACTIVE, PORTRAIT, SELECTED, COMMIT, DOWN }
static var fields:ImageTexture
static var panels:ImageTexture
static var subjects:ImageTexture
static var badges:ImageTexture


static func _stock(path:String,size:Vector2i):
	var source=Image.new()
	if source.load_png_from_buffer(FileAccess.get_file_as_bytes(path))!=OK or source.get_size()!=size:
		push_error("Invalid interface art in "+path)
		return null
	source.fix_alpha_edges()
	source.generate_mipmaps()
	return ImageTexture.create_from_image(source)


static func prepare():
	if not badges: badges=_stock("res://assets/desk/badges.bin",Vector2i(1024,256))
	if not panels: panels=_stock("res://assets/desk/panels.bin",Vector2i(2624,1104))
	if not subjects: subjects=_stock("res://assets/desk/subjects.bin",Vector2i(3200,2560))


static func landscape(panel:CanvasItem,bounds:Rect2,region:int):
	if not fields: fields=_stock("res://assets/desk/fields.bin",Vector2i(1680,192))
	if fields:
		var src=Rect2(region*336+8,8,320,176)
		var cut=src.size
		if bounds.size.aspect()>cut.aspect(): cut.y=cut.x/bounds.size.aspect()
		else: cut.x=cut.y*bounds.size.aspect()
		src.position+=(src.size-cut)*.5
		src.size=cut
		panel.draw_texture_rect_region(fields,bounds,src,Color.WHITE,false,true)


static func badge(panel:CanvasItem,bounds:Rect2,faction:int):
	if not badges: prepare()
	if badges:
		panel.draw_texture_rect_region(badges,bounds,Rect2(faction*256,0,256,256),Color.WHITE,false,true)


static func frame(design:int,faction:int,building=false):
	var i=64+design if building else faction*16+design
	return Rect2(Vector2(i%8,i/8)*Vector2(400.,256.)+Vector2(8.,8.),Vector2(384.,240.))


static func portrait(panel:CanvasItem,area:Rect2,design:int,faction:int,building=false,
		tint=Color.WHITE,zoom=1.,shadow=true):
	if not subjects: prepare()
	if not subjects or area.size.y<=0.: return
	var src=frame(design,faction,building)
	# Fit the entire vertical axis of a chest-up silhouette. On narrow
	# badges, crop equally at the sides. Never distort the original pose.
	var aspect=area.size.aspect()
	var cut=src.size
	if aspect<cut.aspect(): cut.x=cut.y*aspect
	else: cut.y=cut.x/aspect
	cut/=maxf(1.,zoom)
	src.position+=Vector2(.5,.08 if not building and design in [0,1,10,11,12] else .53)*(src.size-cut)
	src.size=cut
	if shadow:
		var offset=maxf(1.,roundf(area.size.y*.027))
		var shade=Rect2(area.position+Vector2(offset,offset),area.size-Vector2(offset,offset))
		panel.draw_texture_rect_region(subjects,shade,src,Color(.019,.034,.042,.76*tint.a),false,true)
	panel.draw_texture_rect_region(subjects,area,src,tint,false,true)


# Draw in source texels so each mitre scales with the output density.
# Only the spans between those fixed metal ends stretch.
static func frame_piece(panel:CanvasItem,bounds:Rect2,design:int,density:float,tint=Color.WHITE):
	if not panels: prepare()
	if not panels or bounds.size.x<1 or bounds.size.y<1: return
	var unit=density*.25
	var dims=bounds.size/unit
	var rect=Rect2(Vector2.ZERO,dims)
	var source=Rect2(Vector2(design%4,design/4)*Vector2(656.,368.)+Vector2(8.,8.),Vector2(640.,352.))
	var rim=60. if design in [SHELL,HEADER,CHART] else 25.
	var margin=Vector2.ONE*minf(rim,minf(dims.x,dims.y)*.48)
	var rid=panel.get_canvas_item()
	RenderingServer.canvas_item_add_set_transform(rid,Transform2D(Vector2.RIGHT*unit,Vector2.DOWN*unit,bounds.position))
	RenderingServer.canvas_item_add_nine_patch(rid,rect,source,panels.get_rid(),margin,margin,
		RenderingServer.NINE_PATCH_STRETCH,RenderingServer.NINE_PATCH_STRETCH,true,tint)
	RenderingServer.canvas_item_add_set_transform(rid,Transform2D.IDENTITY)
