extends RefCounted
# [FICTIONAL] Profiles for the artist meshes. The two members must match
# the rod endpoints in cab.py and the timing maps from sweep.py.
const SETTINGS={
	91:[Vector4(1.728,-1.359,.395,.910),Vector4(.724,.618,.0,.0)],
	92:[Vector4(2.152,-3.237,.413,1.052),Vector4(.918,.750,.041,1.)],
	93:[Vector4(1.994,-2.460,.296,.875),Vector4(.898,.774,.0,2.)],
	130:[Vector4(1.966,-1.118,1.224,.734),Vector4(.724,.618,.0,.0)],
	131:[Vector4(1.48,-1.103,.831,.859),Vector4(.724,.618,.0,.0)],
	132:[Vector4(1.686,-.918,.329,.939),Vector4(.724,.618,.0,.0)],
	133:[Vector4(1.948,-1.908,.897,.858),Vector4(.724,.618,.0,.0)],
	140:[Vector4(2.926,-3.764,.414,.493),Vector4(.724,.618,.0,.0)],
	141:[Vector4(2.226,-6.037,.19,1.357),Vector4(.918,.750,.0,1.)],
	142:[Vector4(2.36,-2.246,.255,.901),Vector4(.898,.774,.061,2.)],
	143:[Vector4(2.093,-4.817,.117,1.098),Vector4(.918,.750,.0,1.)],
}
# [FICTIONAL] Translate in X, stretch in Y, then use the recorded width
# and slope of the original wipe. Negative Y hangs a blade from the roof.
const FIT={
	130:Vector4(.0,.519,.91,.395),131:Vector4(.0,.442,.91,.395),
	132:Vector4(.0,.596,.91,.395),133:Vector4(.0,.6,.91,.395),
	140:Vector4(.254,-.63,.91,.395),141:Vector4(.0,1.304,1.052,.413),
	142:Vector4(.0,.94,.875,.296),143:Vector4(.0,1.324,1.052,.413),
}
# Local centre of the positive-x light. Mirror around the centre post.
const CENTERS={
	90:Vector3(.51,1.638,-.886),91:Vector3(.49,1.924,-1.28),
	92:Vector3(.52,2.455,-3.091),93:Vector3(.46,2.261,-2.381),
	130:Vector3(.457,2.142,-.903),131:Vector3(.513,1.629,-.979),
	132:Vector3(.489,1.893,-.85),133:Vector3(.421,2.152,-1.725),
	140:Vector3(.507,2.727,-3.743),141:Vector3(.672,2.681,-5.932),
	142:Vector3(.461,2.6,-2.142),143:Vector3(.553,2.562,-4.754)
}
static var atlas:ImageTexture

static func fit(mat:ShaderMaterial,source:int,glass:bool):
	if not SETTINGS.has(source): return
	var spec=SETTINGS[source]
	mat.set_shader_parameter(&"washer",spec[0])
	mat.set_shader_parameter(&"linkage",spec[1])
	if FIT.has(source): mat.set_shader_parameter(&"blade_fit",FIT[source])
	if glass:
		if source==141: mat.set_shader_parameter(&"pane_span",14.)
		if not atlas:
			atlas=ImageTexture.create_from_image(preload("res://assets/units/column/rain.res"))
		mat.set_shader_parameter(&"passes",atlas)
