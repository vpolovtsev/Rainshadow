extends RefCounted
# [FICTIONAL] Perspective shared by soft volumes. Use distances to the
# side planes so a cloud stays visible as its center leaves the frame.
var eye:Vector3
var axis:Basis
var aperture:Vector2
var pad:Vector2


func update(camera):
	eye=camera.global_position
	axis=camera.global_basis.transposed()
	var half_angle=tan(deg_to_rad(camera.fov)*.5)
	var ratio=camera.get_viewport().get_visible_rect().size.aspect()
	aperture=Vector2(half_angle*ratio,half_angle)
	if camera.keep_aspect==Camera3D.KEEP_WIDTH: aperture/=ratio
	pad=Vector2(sqrt(1.+aperture.x*aperture.x),sqrt(1.+aperture.y*aperture.y))


func local(at:Vector3) -> Vector3:
	return axis*(at-eye)


func edge(point:Vector3) -> float:
	var margin=(-aperture*point.z-Vector2(point.x,point.y).abs())/pad
	return minf(margin.x,margin.y)
