extends RefCounted
# [FICTIONAL] Procedural world, surface response and animation use authored game values.

# Local memory for crushed stems. Each texel holds the time of recovery in
# field seconds. Moving the lens copies only the overlap, never wraps an old
# footprint into a different field or requires a per-frame decay pass.
const SIZE = 256
const SCALE = 5.
const HOP = 32
const HALF = Vector2i(SIZE/2,SIZE/2)
var _data = Image.create(SIZE,SIZE,false,Image.FORMAT_RF)
var _scratch = Image.create(SIZE,SIZE,false,Image.FORMAT_RF)
var _image = ImageTexture.create_from_image(_data)
var _origin = -HALF
var _layers
var _dirty = false
var _until = 0.
var _now = 0.
var active = false

func bind(sod):
	_layers = sod.layers
	for layer in _layers:
		layer.mat.set_shader_parameter("pressed",_image)
	_mapping()

func _mapping():
	var coords = Vector3(_origin.x/SCALE,_origin.y/SCALE,SCALE/SIZE)
	for layer in _layers:
		layer.mat.set_shader_parameter("press_map",coords)

func clear():
	active = false
	if _until > 0.:
		_data.fill(Color.BLACK)
		_image.update(_data)
		_until = 0.
		_dirty = false

func begin(eye:Vector3, clock:float, quality:int):
	_now = clock
	active = quality>0 and eye.y < 35.
	if not active: return
	var k = Vector2i((Vector2(eye.x,eye.z)*(SCALE/HOP)).round())*HOP-HALF
	if k == _origin: return
	if _until>_now:
		var delta = k-_origin
		_scratch.fill(Color.BLACK)
		if absi(delta.x)<SIZE and absi(delta.y)<SIZE:
			var kept = Rect2i(delta.max(Vector2i.ZERO),Vector2i.ONE*SIZE-delta.abs())
			_scratch.blit_rect(_data,kept,kept.position-delta)
		var old = _data
		_data = _scratch
		_scratch = old
		_dirty = true
	_origin = k
	_mapping()

func tread(point:Vector2, radius:int, recovery:float):
	var p = Vector2i((point*SCALE).floor())-_origin
	if p.x<radius or p.y<radius or p.x>=SIZE-radius or p.y>=SIZE-radius: return
	var end = _now+recovery
	if _data.get_pixelv(p).r > end-.34: return
	var stamp = Rect2i(p-Vector2i.ONE*radius,Vector2i.ONE*(2*radius+1))
	_data.fill_rect(stamp,Color(end,0.,0.))
	_dirty = true
	_until = maxf(_until,end)

func wheel(a:Vector2,b:Vector2,narrow:bool):
	var count = maxi(1,ceili(a.distance_to(b)/.29))
	for i in count+1:
		tread(a.lerp(b,float(i)/count),1 if narrow else 2,12.)

func publish():
	if _dirty:
		_image.update(_data)
		_dirty = false
