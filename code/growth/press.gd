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
# [FICTIONAL] Two near-field downdrafts, selected by apparent strength.
# Only materials in this sod patch receive them. A quiet field sends no
# updates, and a settling pulse never writes to the footprint texture.
var wake=[Vector4.ZERO,Vector4.ZERO]
var draw=[Vector4.ZERO,Vector4.ZERO]
var priority=Vector2.ZERO
var _duration=.0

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
	for i in 2: _set_wake(i,Vector4.ZERO)
	priority=Vector2.ZERO
	if _until > 0.:
		_data.fill(Color.BLACK)
		_image.update(_data)
		_until = 0.
		_dirty = false

func begin(eye:Vector3, clock:float, quality:int):
	_duration=clampf(clock-_now,.0,.23)
	priority=Vector2.ZERO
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

func rotor(hub:Vector3,radius:float,power:float,d2:float):
	if not active or d2>72.*72. or power<.003: return
	var score=power/(d2+106.)
	if score<=priority.y: return
	var k=0 if score>priority.x else 1
	if k==0:
		draw[1]=draw[0]
		priority.y=priority.x
	draw[k]=Vector4(hub.x,hub.z,radius,power)
	priority[k]=score


func _set_wake(i:int,value:Vector4):
	if wake[i].is_equal_approx(value): return
	wake[i]=value
	if _layers!=null:
		for layer in _layers:
			layer.mat.set_shader_parameter(&"downdraft_a" if i==0 else &"downdraft_b",value)


func publish():
	for k in 2:
		if priority[k]>.0:
			_set_wake(k,draw[k])
		elif wake[k].w>.0:
			var fade=wake[k]
			if k==1 and priority.x>.0 and Vector2(fade.x,fade.y).distance_squared_to(Vector2(draw[0].x,draw[0].y))<9.:
				_set_wake(k,Vector4.ZERO)
				continue
			fade.w*=exp(-9.*_duration)
			_set_wake(k,fade if fade.w>.008 else Vector4.ZERO)
	if _dirty:
		_image.update(_data)
		_dirty = false
