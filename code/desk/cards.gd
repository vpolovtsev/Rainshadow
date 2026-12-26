extends RefCounted
# [FICTIONAL] Card indices describe authored roster and building roles.
# A frame for every roster entry and every blueprint, generated from the
# live art and bind poses by pipeline/cards. Four pixels guard each edge.
const TILE = Vector2(192.,120.)
const PITCH = Vector2(200.,128.)
const FORCES = 4
const ROLES = 16
const SITES = 9
static var texture:ImageTexture
static var scenery:ImageTexture
static var cover:ImageTexture
const COVER=47

static func prepare():
	if texture: return
	var image = Image.new()
	var code = image.load_png_from_buffer(FileAccess.get_file_as_bytes("res://assets/cards.bin"))
	if code!=OK or image.get_size()!=Vector2i(2000,1024):
		push_error("Missing catalogue. Rebuild assets/cards.bin with pipeline/cards/atlas.py.")
		return
	image.generate_mipmaps()
	texture = ImageTexture.create_from_image(image)

# [FICTIONAL] Separate sheet of live scenery views. Only Sandbox users
# need to keep the second atlas in memory.
static func prepare_scenery():
	if scenery: return
	var image=Image.new()
	var code=image.load_png_from_buffer(FileAccess.get_file_as_bytes("res://assets/scenery.bin"))
	if code!=OK or image.get_size()!=Vector2i(1200,1024):
		push_error("Missing scenery. See design/SANDBOX.md to rebuild assets/scenery.bin.")
		return
	image.generate_mipmaps()
	scenery=ImageTexture.create_from_image(image)

static func scenery_frame(slot:int) -> Rect2:
	return Rect2(Vector2(slot%6,slot/6)*PITCH+Vector2(4.,4.),TILE)

static func draw_scenery(panel:Control,area:Rect2,slot:int):
	if slot>=COVER:
		if not cover:
			var image=Image.new()
			if image.load_png_from_buffer(FileAccess.get_file_as_bytes("res://assets/field/cards.bin"))!=OK or image.get_size()!=Vector2i(600,640):
				push_error("Missing cover sheet. Run pipeline/field/cards.py.")
				return
			image.generate_mipmaps()
			cover=ImageTexture.create_from_image(image)
		var idx=slot-COVER
		var tile=Rect2(Vector2(idx%3,idx/3)*PITCH+Vector2(4.,4.),TILE)
		panel.draw_texture_rect_region(cover,area,tile,Color.WHITE,false,true)
	elif scenery: panel.draw_texture_rect_region(scenery,area,scenery_frame(slot),Color.WHITE,false,true)

static func frame(design:int,faction:int,building=false):
	var k = FORCES*ROLES+design if building else faction*ROLES+design
	return Rect2(Vector2(k%10,k/10)*PITCH+Vector2(4.,4.),TILE)

static func draw(panel:Control,area:Rect2,design:int,faction:int,building=false,available=true):
	if not texture: return
	var color = Color.WHITE if available else Color(.77,.8,.82,.82)
	panel.draw_texture_rect_region(texture,area,frame(design,faction,building),color,false,true)
