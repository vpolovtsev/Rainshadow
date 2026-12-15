extends RefCounted
# [FICTIONAL] Profiles for the artist meshes. The two members must match
# the rod endpoints in cab.py and the timing maps from sweep.py.
const SETTINGS={
	91:[Vector4(1.728,-1.359,.395,.910),Vector4(.724,.618,.0,.0)],
	92:[Vector4(2.152,-3.237,.413,1.052),Vector4(.918,.750,.041,1.)],
	93:[Vector4(1.994,-2.460,.296,.875),Vector4(.898,.774,.0,2.)],
}
# Local centre of the positive-x light. Mirror around the centre post.
const CENTERS={
	90:Vector3(.51,1.638,-.886),91:Vector3(.49,1.924,-1.28),
	92:Vector3(.52,2.455,-3.091),93:Vector3(.46,2.261,-2.381)
}
static var atlas:ImageTexture

static func fit(mat:ShaderMaterial,source:int,glass:bool):
	if not SETTINGS.has(source): return
	var spec=SETTINGS[source]
	mat.set_shader_parameter(&"washer",spec[0])
	mat.set_shader_parameter(&"linkage",spec[1])
	if glass:
		if not atlas:
			atlas=ImageTexture.create_from_image(preload("res://assets/units/column/rain.res"))
		mat.set_shader_parameter(&"passes",atlas)
