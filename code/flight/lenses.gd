extends RefCounted
# [FICTIONAL] Moving camera mounts on an aircraft in the unit viewer.
# All stations share the actual pose and clock. No duplicated preview rigs.
const Jets=preload("res://code/flight/jet_lenses.gd")
const GROUP=[0,1,1,3,3,3,3,7,7,9,9]
const NEXT=[0,2,1,4,5,6,3,8,7,10,9]
const LABELS=["","PILOT","OBSERVER","REAR SEAT","FRONT SEAT","REAR GRIPS","FRONT GRIPS","ROTOR HEAD","TAIL HUB","GROUND","TOWER"]
const START=[.0,.041,.017,.0,.0,.14,.14,.134,.066,.0,.0]

static func controls(v):
	var point=v.aviation
	var group=GROUP[point]
	var actions=[v.windscreen_key,v.lamp_key,v.tyre_key,v.action_key]
	var labels=["Whole" if group==1 else "Crew","Whole" if group==3 else "Inside","Whole" if group==7 else "Hubs","Next" if point else "Damage"]
	var hints=["W","L","Y","R" if point else "D"]
	var tips=["Look in through the canopy. R changes seats.",
		"Follow the pilot from inside. R cycles faces and controls.",
		"Follow the rotor head. R changes to the tail.",
		"Change station without restarting." if point else "Inspect the next stage of damage."]
	if v.role==7:
		labels[2]="Whole" if group==7 else "Tail"
		tips[0]="See the crew through the canopy. R changes position."
		tips[2]="Follow the exhaust. R changes to the wing and tail."
	for i in actions.size():
		var button=actions[i]
		button.visible=true
		button.caption=labels[i]
		button.hint=hints[i]
		button.tooltip_text=tips[i]
		button.accessibility_name=button.caption
	v.help.visible=false
	if point:
		var text=Jets.label(v.faction,point) if v.role==7 else LABELS[point]
		v.panel.fit_line(v.pace_line,text+"   R  NEXT   D  DAMAGE   F3  CLEAN")


static func select(v,mode:int,cycle=false):
	var cam=v.game.camera
	var old=v.aviation
	var target=NEXT[old] if cycle else (0 if GROUP[old]==mode else mode)
	if not old:
		v.exterior=Vector3(v.theta,v.zoom,cam.elevation)
		v.glass_hint=v.pace_line.text
	v.aviation=target
	if target:
		v.theta=.0
		v.zoom=1.
		v.seat_turn=Vector2.ZERO
		v.seat_zoom=1.
		cam.elevation=START[target]
		cam.follow_min=.481
	else:
		v.theta=v.exterior.x
		v.zoom=v.exterior.y
		cam.elevation=v.exterior.z
		cam.follow_min=1.66
		if v.preview_wear>0: v._condition_line()
		else: v.panel.fit_line(v.pace_line,v.glass_hint)
	v._glass_controls()
	cam.cut()
	v._reframe=true


static func lens(v,cam):
	if v.role==7:
		Jets.lens(v,cam)
		return
	var point=v.aviation
	var craft=v.model
	if point>=9:
		_observer(v,cam,point==10)
		return
	if craft.pilots.size()<2: return
	var style=v.faction
	var index=1 if point in [2,4,6] else 0
	var d=craft.pilots[index]
	var side=-1. if index else 1.
	var mark=d.hips+Vector3(.0,.582,-.109)*d.size
	var base=side*1.817
	var range_m=4.49
	var gain=1.174
	var width=2.29
	var theta=v.theta
	var el=cam.elevation
	if point>=7:
		var tail=point==8
		mark=craft.fin.position if tail else craft.crown.position
		if tail:
			base=signf(mark.x)*1.267
			range_m=3.141
			width=1.91
		else:
			base=2.389
			range_m=4.52
			width=[3.93,3.312,3.257,3.728][style]
			if style==0: mark.y+=.348
		gain=1.019
	elif point>=3:
		# Keep the camera in front of the helmet but behind the panel.
		# Constrain the orbit to the actual inside of the canopy.
		theta=v.seat_turn.x
		el=START[point]+v.seat_turn.y
		if point>=5:
			mark=d.hips+Vector3(-.067,.209,-.385)*d.size
			base=side*.082
			el=1.294+v.seat_turn.y
			range_m=.487*d.size
			width=.983*d.size
		else:
			mark=d.hips+Vector3(.0,.794,-.068)*d.size
			base=side*2.368
			range_m=(.304 if style==3 and index else .403)*d.size
			el=-.118+v.seat_turn.y
			width=.977*d.size
		gain=[1.293,1.427,1.45,1.39][style]
	if not v.clean:
		mark-=Vector3(cos(base+theta),.0,-sin(base+theta))*width*.107
	var polar=base+theta
	var offset=Vector3(sin(polar)*cos(el),sin(el),cos(polar)*cos(el))
	var zoom=v.seat_zoom if GROUP[point]==3 else v.zoom
	# Reframe by changing focal length. Do not push through the windshield.
	cam.mounted(craft.body.global_transform,mark+range_m*offset,mark,width*zoom,gain)


static func _observer(v,cam,raised:bool):
	# A fixed world-space perch catches the approach and departure.
	# Orbit changes the position of the tripod, the wheel changes the lens.
	var pivot=v.model.rehearsal.pad if v.lifting else v._start
	var angle=(.721 if v.lifting else -2.573)+v.theta
	var lateral=cos(angle)*v._right+sin(angle)*v._forward
	var p=pivot+lateral*(29.316 if raised else 22.184)
	var level=cam.elevation
	var y=(9.554 if raised else 1.703)+maxf(-1.24,8.62*level)
	var eye=Vector3(p.x,v.game.terrain.height(p)+y,p.y)
	var mark=v.model.body.to_global(Vector3(.0,.453,.221))
	var axis=eye.direction_to(mark)
	var right=axis.cross(Vector3.UP).normalized()
	var metres=mark.distance_to(eye)
	var range_bias=clampf(.168*(metres-23.),-1.,21.)
	var width=([17.22,16.313,19.742,17.83][v.faction]+range_bias)*v.zoom
	var clock=v.stream
	# Low-amplitude breathing and focus drift, tied to the viewer clock.
	var sway=.00181*sin(clock*2.61)+.00106*sin(clock*6.173+.37)
	var lead=axis.cross(right)
	mark+=right*width*(sway-(.106 if not v.clean else .0))
	mark+=lead*width*(.0031*sin(clock*1.41+.848)+.0012*sin(clock*5.23))
	cam.mounted(Transform3D.IDENTITY,eye,mark,width,.991)
