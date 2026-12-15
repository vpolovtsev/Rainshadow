extends RefCounted
# [FICTIONAL] Both the tiny ground relief and the high-resolution surface
# imprint come from one game sole. Positive Z is the heel, X faces right.
const Watermark=preload("res://code/terrain/sole.gdshader")
const WIDTH=.21
const LENGTH=.42
const PITCH=128
const STRIDE=PITCH*PITCH*2
static var _filter:PackedByteArray
static var _detail:ShaderMaterial
var center:Vector2
var across:Vector2
var along:Vector2
var scale:float
var load_factor:float
var softness:float
var side:float
var first:Vector2i
var limit:Vector2i
var pose:Transform3D
var finish:float
var strength:float

static func material():
	if _detail: return _detail
	var raw=FileAccess.get_file_as_bytes("res://assets/terrain/sole.bin")
	assert(raw.size()==STRIDE*6)
	_filter=raw.slice(STRIDE*4)
	var surface=Image.create_from_data(PITCH,2*PITCH,false,Image.FORMAT_RGBA8,raw.slice(0,STRIDE*4))
	surface.generate_mipmaps()
	_detail=ShaderMaterial.new()
	_detail.shader=Watermark
	_detail.set_shader_parameter(&"relief",ImageTexture.create_from_image(surface))
	_detail.render_priority=-2
	return _detail

# Align the outsole to the shoe last in pipeline/people/footwear.py. The
# animation anchor is beneath the ankle and the toe turns slightly outward.
func plant_leg(field,leg,size:float,climate:int):
	var ankle=Vector2(leg.contact.x,leg.contact.z)
	var bias=Vector2(.012*leg.side,-.031).rotated(-leg.contact_yaw)*size
	return plant(field,ankle+bias,leg.contact_yaw-.15*leg.side,leg.side,size,climate)

# Never generate traces for a hidden simulation identity. The caller supplies
# the actual observed contact. A raised edge must not go through a placed boot.
func plant(field,point:Vector2,yaw:float,sign_value:float,size:float,climate:int):
	center=point
	scale=clampf(size,.83,1.17)
	side=sign_value
	across=Vector2(cos(yaw),-sin(yaw))
	along=Vector2(-across.y,across.x)
	var snow=climate==3 or field._region==4
	var rain=climate==2
	softness=field.soft_ground(point)
	if snow: softness=.29+.71*softness
	if softness<.07: return false
	var pressure=.58 if snow else (.438 if rain else (.321 if field._region==3 else .167))
	load_factor=pressure*softness
	strength=softness*(.86 if snow else (.74 if rain else (.56 if field._region==3 else .39)))
	finish=2. if snow else (1. if rain else (3. if field._region==3 else 0.))
	var h=field.height(point)
	var dx=(field.height(point+across*.072)-field.height(point-across*.072))/.144
	var dz=(field.height(point+along*.124)-field.height(point-along*.124))/.248
	var basis=Basis(Vector3(across.x,dx,across.y),Vector3.UP,Vector3(along.x,dz,along.y))
	pose=Transform3D(basis.scaled_local(Vector3(WIDTH*scale,.24,LENGTH*scale)),Vector3(point.x,h,point.y))
	if _filter.is_empty(): material()
	field.ruts.impress(self)
	return true

func project(batch,now:float):
	batch.contacts[batch.cursor]=center
	batch.add(pose,Color(now,1./64.,finish,side*strength))

# A filtered footprint covers only a handful of texels. Share a read-only
# byte array between workers. Filter before rotation to keep a toe between
# texel centers and to make the two sides of a page boundary coincide.
func press(image:Image,offset:Vector2i,rate:int,pixels:int):
	var lo=first.max(offset)
	var hi=limit.min(offset+Vector2i.ONE*pixels)
	var inv=PITCH/(WIDTH*scale)
	for j in range(lo.y,hi.y):
		for i in range(lo.x,hi.x):
			var dp=(Vector2(i,j)+Vector2.ONE*.5)/rate-center
			var u=floori(dp.dot(across)*inv*side+.5*PITCH)
			var v=floori(dp.dot(along)*inv+PITCH)
			if u<0 or v<0 or u>=PITCH or v>=2*PITCH: continue
			var at=(v*PITCH+u)*2
			var floor_load=_filter[at]*(load_factor/255.)
			var rim=_filter[at+1]*(load_factor*1.54/255.)
			if floor_load+rim<.003: continue
			var x=i-offset.x
			var y=j-offset.y
			var old=image.get_pixel(x,y)
			var compression=maxf(floor_load,old.r)
			# Preserve deeper wheel tracks. Repeated steps cannot ratchet
			# the same spot down, and a heel can break an existing rim.
			var ridge=old.g
			if floor_load>old.r+.00391: ridge*=1.-smoothstep(.021,.169,floor_load)
			if old.r<=floor_load+.00391: ridge=maxf(ridge,rim*(1.-smoothstep(.021,.169,compression)))
			image.set_pixel(x,y,Color(compression,ridge,maxf(old.b,.51*floor_load),maxf(old.a,1.32*floor_load)))
