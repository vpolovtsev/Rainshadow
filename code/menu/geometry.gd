extends RefCounted
# [FICTIONAL] Project the opening formation into the clear portion of the
# deployment view, even when the scale cap leaves a wider stage at 4K.
const SETUP=436
const PAD=18

static func scale_at(screen:Vector2):
	return minf(clampf(minf(screen.x/1440.,screen.y/810.),1.,2.5),minf(screen.x/1280.,screen.y/720.))


static func framing(screen:Vector2,distance:float):
	var covered=(SETUP+PAD)*scale_at(screen)/screen.x
	var stage=16.73/(1.-covered)
	var fov=rad_to_deg(2.*atan(stage/(2.*distance*screen.aspect())))
	return Vector2(clampf(fov,18.,41.),stage*covered*.5-.083)
