extends RefCounted
# [FICTIONAL] Presentation only. The format, aperture and shutter fractions
# describe three artistic ways of photographing the same simulated frame.
enum { CLEAR, FIELD, CINEMA }
const NAMES=["Clear","Field","Cinema"]
const FORMAT_HEIGHT=[0.,.0135,.021]
const F_STOP=[1.,5.6,2.8]
const MAX_RADIUS=[0.,.0034,.0075]
const SHUTTER_FRACTION=[0.,.20,.46]
const MAX_TRAVEL=[0.,.0034,.009]

static func saved(value) -> int:
	return value if typeof(value)==TYPE_INT and value in [CLEAR,FIELD,CINEMA] else FIELD

# Radius on the output at infinity from a thin lens focused on the subject.
# Use vertical FOV and sensor height together so framing survives a resize.
static func radius(profile:int,quality:int,height:float,angle:float,plane:float,pitch:float) -> float:
	if profile==CLEAR or quality<=0 or height<=0. or pitch>=.51 or plane>=50.: return .0
	var format_y:float=FORMAT_HEIGHT[profile]
	var focal=.5*format_y/tan(deg_to_rad(clampf(angle,1.,175.))*.5)
	var r=height*focal*focal/(2.*format_y*float(F_STOP[profile])*maxf(.02,plane-focal))
	r=minf(r,height*MAX_RADIUS[profile])
	# Ease into a sharp command view. Retire the pass below visible radii.
	r*=(1.-smoothstep(.34,.51,pitch))*(1.-smoothstep(28.,50.,plane))
	return r*smoothstep(.32,.86,r)

static func apply(lens:CameraAttributesPractical,r:float,plane:float):
	var active=r>.12
	if lens.dof_blur_far_enabled!=active:
		lens.dof_blur_far_enabled=active
		lens.dof_blur_near_enabled=active
	if not active: return
	# The far side follows inverse distance. A bounded foreground ramp
	# avoids large halos when leaves or hands pass next to the lens.
	lens.dof_blur_far_distance=plane*1.08
	lens.dof_blur_far_transition=-1.
	lens.dof_blur_near_distance=plane*.87
	lens.dof_blur_near_transition=plane*.53
	lens.dof_blur_amount=r/64.

static func parameters(profile:int) -> PackedByteArray:
	return PackedFloat32Array([0.,SHUTTER_FRACTION[profile],MAX_TRAVEL[profile],0.]).to_byte_array()
