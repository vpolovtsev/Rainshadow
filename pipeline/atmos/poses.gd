extends SceneTree
# [FICTIONAL] Exact presentation schedules and translucent draw packets for
# the optional offline inspection film. This does not launch the renderer.
const Clouds=preload("res://code/atmos/billows.gd")
const Panels=preload("res://code/hamlet/pieces.gd")
const OUT="res://.work/plumes38/"
func _initialize(): call_deferred("sample_frames")

func height(_xz): return 0.

func sample_frames():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var stage=Node3D.new()
	root.add_child(stage)
	var camera=Camera3D.new()
	stage.add_child(camera)
	var library=Panels.new()
	library.prime("station1")
	var site=MeshInstance3D.new()
	site.mesh=load("res://assets/structures/station1.res")
	stage.add_child(site)
	var ink=Clouds.new()
	ink.bind(stage,self,1)
	ink.level(1)
	library.released.connect(ink.collapse)
	var data=[]
	var count=0
	var peak=0
	for i in 168:
		var time=i/24.
		camera.position=Vector3(-.65+.097*time,.37+.019*time,-1.)*13.
		camera.look_at(Vector3.ZERO)
		if i==24 or i==90:
			var when=1. if i==24 else 3.72
			library.release(site,when,library.FRONT if i==24 else library.BACK,1.,-1.,.65)
			print("Frame ",i," scheduled ",ink.plumes.size()," sampled rows ",ink.touch.size())
		ink.draw(time,camera)
		var samples=[]
		for p in ink.visible:
			var v=p.position
			var color=p.packet
			samples.append([-v.x,v.z,v.y,p.size.x,p.size.y,color.r,color.g,color.b,color.a])
		count+=samples.size()
		peak=maxi(peak,samples.size())
		data.append(samples)
	var file=FileAccess.open(OUT+"dust.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()
	print("Sampled frames ",data.size()," particles ",count," peak ",peak)
	ink.clear()
	stage.free()
	quit(0 if count>300 and peak>6 else 1)
