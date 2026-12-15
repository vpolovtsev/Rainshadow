extends SceneTree
# [FICTIONAL] Empty car bodywork, glazing, wheel fit and visible aftermath.
const Hamlet=preload("res://code/hamlet.gd")
const Match=preload("res://code/match.gd")
var failures=0
var hollow=0.
var earth_revision=0

func height(p:Vector2):
	return .013*p.x-.028*p.y+.049*sin(.96*p.y+.14)*cos(.54*p.x)-hollow

func check(value,label):
	if not value: failures+=1
	print("PASS " if value else "FAIL ",label)

func _initialize(): call_deferred("exercise")

func exercise():
	var g=Match.new()
	g.setup({faction=0,region=2,weather=2,light=1,seed=17091,players=2,ffa=false})
	var street=Hamlet.new()
	root.add_child(street)
	street._sim=g
	street._terrain=self
	street.footing.setup(self)
	var fleet=street.parking
	var spans=[]
	var x=-17.
	for key in ["saloon","wagon","van"]:
		var at=Vector2(x,43.)
		var node=street.furnish(key,at,.718,height(at),277.)
		var mesh=node.mesh
		var size=mesh.get_meta("plot")
		street.register_lot(node,Rect2(at-size*.5,size),Vector2.UP,true)
		check(mesh.get_meta("bodywork") and mesh.get_surface_count()==2 and
			node.get_surface_override_material(0)==fleet.paint and node.get_surface_override_material(1)==fleet.windows,
			"paint and transparent glazing on "+key)
		var lods=mesh.get_meta("levels")
		var count=mesh.surface_get_array_index_len(0)/3
		check(lods.size()>=3 and lods.back()<count*.19 and count<36000,"street detail levels for "+key)
		var span=mesh.get_aabb()
		var van=key=="van"
		check(size.is_equal_approx(Vector2(1.94,4.78) if van else Vector2(1.73,4.57)) and
			maxf(-span.position.z,span.end.z)<=size.y*.5+.001,"street footprint for "+key)
		var glass=mesh.surface_get_arrays(1)
		var ext=AABB(glass[Mesh.ARRAY_VERTEX][0],Vector3.ZERO)
		var skin=mesh.surface_get_arrays(0)
		var wheel_groups=[]
		for tag in skin[Mesh.ARRAY_TEX_UV2]:
			if tag.x>4.5 and not int(tag.x) in wheel_groups: wheel_groups.append(int(tag.x))
		check(wheel_groups.size()==4,"all four road contacts on "+key)
		for p in glass[Mesh.ARRAY_VERTEX]: ext=ext.expand(p)
		spans.append(ext)
		var panes=mesh.get_meta(&"car_panes")
		check(panes.size()==(7 if van else (8 if key=="wagon" else 6)),"glass release charts for "+key)
		var ride=node.get_instance_shader_parameter("suspension")
		var max_gap=.0
		for i in 4:
			var z0=-1.46 if van else -1.36
			var z1=1.49 if van else 1.32
			var pos=node.to_global(Vector3((.837 if van else .743)*(1. if i%2 else -1.),ride[i],z0 if i<2 else z1))
			max_gap=maxf(max_gap,absf(pos.y-height(Vector2(pos.x,pos.z))))
		check(max_gap<.011,"four corner offsets meet a curved street on %s (%.4f)"%[key,max_gap])
		var n=street._lots.back().key
		var contact=street._lots.back().contact
		var prior=node.transform
		street.clock=4.7
		hollow+=.23
		earth_revision+=1
		var quiet=key=="wagon"
		var shot=node.to_global(Vector3(.81,.54,-1.043))
		var cuts={}
		cuts[n]={center=at,gone=true}
		street.impact(Vector2(shot.x,shot.z),2.5,quiet,cuts)
		var shell=fleet.shells.values().back()
		var shards=street.glazing.active
		check(shards.is_empty() if quiet else shards.size()==1 and shards[0].count>4 and shards[0].count<=88,
			"chip budget and visibility on "+key)
		street.glazing.update(12.)
		check(shards.is_empty(),"window fragments retire on "+key)
		var dent=shell.get_meta(&"fold")
		check(dent.x>.69 and dent.y<-.89 and dent.w>.66 and
			contact.get_parent()==shell and node.is_queued_for_deletion(),"local fold and transferred ground shadow on "+key)
		if quiet:
			check(fleet.moving.is_empty() and dent.z<2. and shell.position.y<prior.origin.y-.19,
				"unobserved damage starts at rest")
		else:
			fleet.update(4.82,.37)
			var changed=shell.transform
			fleet.update(4.82,.37)
			check(changed!=prior and shell.transform==changed,"live settling and paused pose for "+key)
		fleet.update(6.,.92)
		check(fleet.moving.is_empty() and shell.transform.is_equal_approx(fleet.stance(shell).pose),
			"settled state on "+key)
		var old=shell.position.y
		hollow+=.121
		fleet.settle(at,2.,7.,false)
		fleet.update(8.,.19)
		check(is_equal_approx(old-.121,shell.position.y),"remaining body follows later cuts on "+key)
		street.footing.update(8.)
		street.footing.clear_plot(at,Vector2(9.,8.),.0)
		await process_frame
		check(fleet.shells.is_empty() and street.footing.current.is_empty(),"new foundations remove old steel on "+key)
		x+=17.
	check(spans[1].end.z>spans[0].end.z+.42 and spans[2].end.y>spans[1].end.y+.38,
		"separate short trunk, long estate and high-roof cabin")
	street.free()
	print("END failures=",failures)
	quit(1 if failures else 0)
