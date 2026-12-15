extends SceneTree
# [FICTIONAL] Sample the live ground and debris in the same location as
# the soil replay. No camera, illumination, UI or combat effects are recorded.
const Field=preload("res://code/terrain.gd")
const Match=preload("res://code/match.gd")
const Book=preload("res://code/book.gd")
const Chips=preload("res://code/atmos/fragments.gd")
const OUT="res://.work/soil31/"
const STEPS=512

# The headless MultiMesh driver does not retain instance transforms.
# Record the original values at the same time as the real draw submission.
class Scatter extends Chips:
	var poses:Array[Transform3D]=[]
	var colors=PackedColorArray()
	func _put(mm:MultiMesh,i:int,pose:Transform3D,color:Color,trajectory:Color):
		poses.append(pose)
		colors.append(color)
		super._put(mm,i,pose,color,trajectory)

func _initialize(): call_deferred("capture")

func capture():
	Book.configure()
	var wide="wide" in OS.get_cmdline_user_args()
	var intact=wide or "intact" in OS.get_cmdline_user_args()
	var target=OUT+"wide/" if wide else (OUT+"intact/" if intact else OUT)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(target))
	var sim=Match.new()
	sim.setup({faction=0,region=0,weather=1,light=1,seed=17091,players=2,ffa=false})
	var terrain=Field.new()
	root.add_child(terrain)
	terrain.setup(sim)
	var front=-sim.starts[0].normalized()
	var p=sim.starts[0]+front*37.+front.orthogonal()*13.
	var base=terrain.height(p)
	var radius=4.
	if not intact: terrain.stamp(p,radius,.228*radius)
	var chips=Scatter.new()
	root.add_child(chips)
	chips.setup(terrain)
	if not intact: chips.scatter(p,radius,"earth",0.,2)
	var tag=Field._variant(Vector4(p.x,p.y,.25,.912))
	var surface=PackedFloat32Array()
	surface.resize((STEPS+1)*(STEPS+1)*6)
	var cursor=0
	for j in STEPS+1:
		for i in STEPS+1:
			var d=Vector2(i-STEPS*.5,j-STEPS*.5)/(16. if wide else 32.)
			var q=p+d
			var h=terrain.height(q)-base
			var shift=terrain._clods(q)
			var work=Field._form(d/radius,tag) if not intact and d.length_squared()<=radius*radius*2.34 else Color(0,0,0,0)
			surface[cursor]=h+.034*shift
			surface[cursor+1]=work.r*.912+work.b*.163*shift
			surface[cursor+2]=work.g
			surface[cursor+3]=work.a
			surface[cursor+4]=terrain.road(q)
			surface[cursor+5]=terrain.verge(q)
			cursor+=6
	FileAccess.open(target+"ground.bin",FileAccess.WRITE).store_buffer(surface.to_byte_array())
	if intact:
		var origin={center=[p.x,p.y],base=base,profile=tag,size=STEPS+1}
		FileAccess.open(target+"map.json",FileAccess.WRITE).store_string(JSON.stringify(origin))
		print("Intact ",origin)
		chips.free()
		terrain.free()
		quit()
		return
	var props=PackedFloat32Array()
	var piece=chips.patches[0]
	var mm=piece.node.multimesh
	for i in mm.instance_count:
		var t=chips.poses[i]
		var loc=t.origin+piece.node.position-Vector3(p.x,base,p.y)
		var c=chips.colors[i]
		for axis in [loc,t.basis.x,t.basis.y,t.basis.z,Vector3(c.r,c.g,c.b)]:
			props.append_array(PackedFloat32Array([axis.x,axis.y,axis.z]))
	var shapes=mm.mesh.surface_get_arrays(0)
	FileAccess.open(OUT+"chips.bin",FileAccess.WRITE).store_buffer(props.to_byte_array())
	FileAccess.open(OUT+"stone.bin",FileAccess.WRITE).store_buffer(shapes[Mesh.ARRAY_VERTEX].to_byte_array())
	FileAccess.open(OUT+"faces.bin",FileAccess.WRITE).store_buffer(shapes[Mesh.ARRAY_INDEX].to_byte_array())
	var meta={center=[p.x,p.y],base=base,profile=tag,size=STEPS+1}
	FileAccess.open(OUT+"map.json",FileAccess.WRITE).store_string(JSON.stringify(meta))
	print("Measured ",meta,"   debris ",mm.instance_count,"   first ",chips.poses[0])
	chips.free()
	terrain.free()
	quit()
