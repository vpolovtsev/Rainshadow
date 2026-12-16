extends RefCounted
# [FICTIONAL] Native presentation. Keep the 3D buffer at the output size.
# Fast uses a single screen pass and remembers the detailed profile.
enum { EDGES, TEMPORAL, FIDELITY }
const DEFAULT=TEMPORAL
const TITLES=["MSAA","TAA","FSR 2"]
const HINTS=["Sample geometry edges without frame history.",
	"Accumulate detail between frames to steady foliage and highlights.",
	"Reconstruct at native resolution. Uses more GPU time and memory."]

static func saved(value) -> int:
	return value if typeof(value)==TYPE_INT and value in [EDGES,TEMPORAL,FIDELITY] else DEFAULT

static func label(level:int,mode:int) -> String:
	if level==0: return "FXAA"
	if mode==EDGES: return "2× MSAA" if level==1 else "4× MSAA"
	return TITLES[mode]

static func apply(port:Viewport,level:int,mode:int):
	var temporal=level>0 and mode==TEMPORAL
	var fidelity=level>0 and mode==FIDELITY
	var msaa=Viewport.MSAA_DISABLED
	if level>0 and mode==EDGES:
		msaa=Viewport.MSAA_2X if level==1 else Viewport.MSAA_4X
	# The engine validates the pair after each setter. Release TAA
	# before enabling FSR 2, and release FSR 2 before enabling TAA.
	if not temporal and port.use_taa: port.use_taa=false
	port.scaling_3d_scale=1.
	port.msaa_3d=msaa
	port.screen_space_aa=Viewport.SCREEN_SPACE_AA_FXAA if level==0 else Viewport.SCREEN_SPACE_AA_DISABLED
	port.scaling_3d_mode=Viewport.SCALING_3D_MODE_FSR2 if fidelity else Viewport.SCALING_3D_MODE_BILINEAR
	if temporal and not port.use_taa: port.use_taa=true
	# Godot offsets texture LOD by -0.5 during TAA. Counter the strongest
	# bias on fine meshes, retaining the detailed level near the camera.
	port.texture_mipmap_bias=.375 if temporal else .0
	port.fsr_sharpness=.873 if fidelity else .2
	port.use_debanding=false

static func matches(port:Viewport,level:int,mode:int) -> bool:
	return port.scaling_3d_scale==1. and int(port.msaa_3d)==(level if mode==EDGES else 0) and \
		(port.screen_space_aa==Viewport.SCREEN_SPACE_AA_FXAA)==(level==0) and \
		port.use_taa==(level>0 and mode==TEMPORAL) and \
		(port.scaling_3d_mode==Viewport.SCALING_3D_MODE_FSR2)==(level>0 and mode==FIDELITY)
