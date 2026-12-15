extends SceneTree
# [FICTIONAL] The artist lens approximations should scale with framing and
# resolution and resolve to a sharp view in every presentation-only bypass.
const Lens=preload("res://code/optics.gd")
const Game=preload("res://code/rainshadow.gd")
var failures=0

func check(ok,what):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",what)

func _initialize():
	check(Game.DEFAULTS.optics==Lens.FIELD and Lens.saved(null)==1 and Lens.saved(-1)==1 and Lens.saved(3)==1 and Lens.saved(false)==1 and Lens.saved("2")==1,"Old or invalid preference takes the default")
	for k in 3:
		check(Lens.saved(k)==k,"Restore "+Lens.NAMES[k])
		var constants=Lens.parameters(k)
		check(constants.size()==16 and constants.decode_float(0)==0. and is_equal_approx(constants.decode_float(4),Lens.SHUTTER_FRACTION[k]) and is_equal_approx(constants.decode_float(8),Lens.MAX_TRAVEL[k]),"Aligned shutter constants for "+Lens.NAMES[k])
		var bypass=Lens.radius(k,0,2160.,24.,1.,.17)==.0
		bypass=bypass and Lens.radius(k,1,0.,24.,4.,.17)==.0
		bypass=bypass and Lens.radius(k,2,1080.,24.,3.,.52)==.0
		bypass=bypass and Lens.radius(k,1,2160.,24.,50.,.07)==.0
		check(bypass,"Fast, empty target, command and distant view "+Lens.NAMES[k])
		var stable=true
		for h in [720.,1080.,1440.,2160.,4320.]:
			var previous=INF
			for i in 601:
				var d=i*.1
				var r=Lens.radius(k,1,h,24.,d,.1)
				stable=stable and is_finite(r) and r>=.0 and r<=previous and r<=h*Lens.MAX_RADIUS[k]
				previous=r
		check(stable,"Radius stays bounded and falls with distance "+Lens.NAMES[k])
		var near=Lens.radius(k,1,1080.,24.,3.,.19)
		var far=Lens.radius(k,1,1080.,24.,10.6,.19)
		check(is_equal_approx(near*2.,Lens.radius(k,2,2160.,24.,3.,.19)),"Equal framing at 1080p and 2160p "+Lens.NAMES[k])
		print("Radius at 3 and 10.6 m ",near," / ",far)
		if k==Lens.CLEAR: check(near==0. and far==0. and constants.decode_float(4)==.0,"Clear bypasses both passes")
		if k==Lens.FIELD: check(near>2. and near<2.7 and far<.8,"Default keeps the street legible")
		if k==Lens.CINEMA: check(near>6. and far>1.7,"Aperture change visible")
	var attrs=CameraAttributesPractical.new()
	Lens.apply(attrs,2.0,4.)
	check(attrs.dof_blur_near_enabled and attrs.dof_blur_far_enabled and attrs.dof_blur_near_distance<4. and attrs.dof_blur_far_distance>4. and attrs.dof_blur_far_transition<0. and attrs.dof_blur_near_transition>0. and is_equal_approx(attrs.dof_blur_amount,2./64.),"Far inverse depth, bounded foreground, subject in focus")
	Lens.apply(attrs,.0,4.)
	check(not attrs.dof_blur_far_enabled and not attrs.dof_blur_near_enabled,"Release both blur passes together")
	print("END failures=",failures)
	quit(int(failures>0))
