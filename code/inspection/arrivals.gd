extends "res://code/inspection/carriers.gd"
# [FICTIONAL] Inspect airborne loss on the same moving aircraft and terrain
# the player sees. All changes of state go through F4, D and play/pause.
var full=false
var filming=false
const FRAMES=[134,119,146,131,172,159,181,156]
const SUN=[15.91,10.41,14.58,17.12,12.11,16.48,8.94,11.71]

func _rest(label:String,angle:float,scale:float,height:float):
	v.theta=angle
	v.zoom=scale/21.66
	rig.game.camera.elevation=height
	v.descent.frame(v)
	v._reframe=true
	rig.game.camera.cut()
	await rig.draw(13)
	await rig.shot(label)


func _take_loss(code:int,field_camera:bool=false):
	var name="%d"%code
	var rotary=code>=80
	var take=code%10+(0 if rotary else 4)
	if filming: rig.game.set_hour(SUN[take])
	await rig.key(KEY_1+code%10)
	await rig.draw(6)
	v._rate(2)
	var lead=[20,94,28,175] if rotary else [16,51,114,137]
	await rig.draw(lead[code%10])
	v._rate(0)
	await _angle(-.95 if rotary else .72,32.17 if rotary else 39.81,.132)
	var ear=rig.game.atmos.mix
	var actor_id=v.actor.id
	rig.check(v.playback==0 and v.actor.air and v.role==code/10 and not v.wrecked,"Subject "+name)
	for i in 3: await rig.key(KEY_D)
	await rig.draw(6)
	await rig.shot(name+"-hit")
	var original=v.model.body.global_transform
	await rig.key(KEY_D)
	if not v.descent:
		rig.check(false,"Begin loss "+name)
		return
	var mark=v.model.descent
	if field_camera: await rig.key(KEY_C)
	await rig.draw(10)
	rig.check(v.wrecked and mark.frame==0 and original.is_equal_approx(v.model.body.global_transform),
		"Hold release pose "+name)
	if filming:
		var key="drop"+name
		v._rate(2)
		await rig.draw(3)
		rig.record("CONTACT %s after %d frames"%[key,mark.drop.steps-mark.frame/4])
		await rig._clip(key,FRAMES[take])
		v._rate(0)
		rig.check(mark.contact==4*mark.drop.steps and mark.alight,"Continuous flight into the ground "+name)
		await rig.key(KEY_D)
		await rig.draw(6)
		return
	if full:
		if v.clean: await rig.key(KEY_F3)
		await rig.draw(4)
		await rig.shot(name+"-controls")
		await rig.key(KEY_F3)
	await rig.key(KEY_SPACE)
	await rig.draw(maxi(3,mark.drop.steps/2))
	rig.check(not mark.contact and mark.frame>0,"Air under the body "+name)
	rig.check(ear.engines.any(func(o):return o.id==actor_id and o.descent==mark),"Run down in place "+name)
	await rig.shot(name+"-above")
	for i in 193:
		if mark.contact: break
		await rig.draw()
	rig.check(mark.contact==4*mark.drop.steps,"First touch "+name)
	await rig.shot(name+"-contact")
	await rig.draw(12)
	await rig.shot(name+"-dust")
	await rig.draw(32)
	await rig.shot(name+"-slide")
	for i in 587:
		if mark.finished: break
		await rig.draw()
	await rig.key(KEY_SPACE)
	await rig.draw(7)
	rig.check(mark.finished and mark.body.sleeping and v.playback==0,"All pieces still "+name)
	rig.check(not ear.engines.any(func(o):return o.id==actor_id),"Silent after loss "+name)
	rig.check(mark.alight and mark.hearth.point.distance_to(mark.body.point)<5.13,"Fire stays at the wreck "+name)
	await rig.shot(name+"-rest")
	print("Result ",name,"  mask ",mark.split.mask," loose ",mark.scatter.parts.size()," travel ",mark.body.scrape_length)
	if field_camera: await rig.key(KEY_C)
	await _rest(name+"-wreck",2.06,17.73 if rotary else 20.36,.312)
	await _rest(name+"-plan",.011,28.7 if rotary else 34.1,1.281)
	if not mark.scatter.parts.is_empty():
		await rig.key(KEY_Y)
		await rig.draw(12)
		rig.check(v.descent.piece==0,"Camera on a loose part "+name)
		await rig.shot(name+"-piece")
		await rig.key(KEY_C)
	var point=v.model.global_transform
	await rig.key(KEY_R)
	await rig.draw(5)
	var other=v.model.descent
	rig.check(other.frame==0 and not other.contact and other.drop.stop==mark.drop.stop,"Rewind loss "+name)
	await rig.key(KEY_SPACE)
	await rig.draw(3)
	rig.check(ear.engines.any(func(o):return o.id==actor_id and o.descent==other),"Engine on replay "+name)
	for j in 587:
		if other.finished: break
		await rig.draw()
	await rig.key(KEY_SPACE)
	rig.check(other.finished and point.is_equal_approx(v.model.global_transform),"Repeat to same resting place "+name)
	await rig.key(KEY_V)
	await rig.draw(4)
	rig.check(v.descent.vary==1 and not v.model.descent.finished and v.model.descent.drop.seed_value!=other.drop.seed_value,"Different loss "+name)
	await rig.key(KEY_SPACE)
	for j in 587:
		if v.model.descent.finished: break
		await rig.draw()
	await rig.key(KEY_SPACE)
	await _rest(name+"-other",2.06,17.73 if rotary else 20.36,.312)
	rig.check(not point.is_equal_approx(v.model.global_transform),"Second outcome "+name)
	await rig.key(KEY_D)
	await rig.draw(6)
	rig.check(not v.descent and not v.wrecked and v.preview_wear==0 and not v.model.retired,"Restore intact model "+name)


func run(test):
	rig=test
	await rig.choose("Unit viewer")
	await rig.draw(9)
	v=rig.game.studies
	if not v: return
	for i in 8: await rig.key(KEY_RIGHT)
	if not v.clean: await rig.key(KEY_F3)
	await rig.key(KEY_SPACE)
	if rig.game.gfx.night_vision: await rig.key(KEY_F7)
	filming="--motion" in rig.args
	full="--all" in rig.args or filming
	for k in ([80,81,82,83] if full else [80,82]):
		await _take_loss(k,k>=82)
	await rig.key(KEY_LEFT)
	for k in ([70,71,72,73] if full else [71]):
		await _take_loss(k,k==73)
	await rig.key(KEY_ESCAPE)
	await rig.draw(5)
