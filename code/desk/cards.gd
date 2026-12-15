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

static func prepare():
	if texture: return
	var image = Image.new()
	var code = image.load_png_from_buffer(FileAccess.get_file_as_bytes("res://assets/cards.bin"))
	if code!=OK or image.get_size()!=Vector2i(2000,1024):
		push_error("Missing catalogue. Rebuild assets/cards.bin with pipeline/cards/atlas.py.")
		return
	image.generate_mipmaps()
	texture = ImageTexture.create_from_image(image)

static func frame(design:int,faction:int,building=false):
	var k = FORCES*ROLES+design if building else faction*ROLES+design
	return Rect2(Vector2(k%10,k/10)*PITCH+Vector2(4.,4.),TILE)

static func draw(panel:Control,area:Rect2,design:int,faction:int,building=false,available=true):
	if not texture: return
	var color = Color.WHITE if available else Color(.77,.8,.82,.82)
	panel.draw_texture_rect_region(texture,area,frame(design,faction,building),color,false,true)
