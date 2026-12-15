extends RefCounted
# [FICTIONAL] Productive gardens, service courts and fuel stores. Sample
# plots in road coordinates. Cardinal walls share the street survey, but
# the choice of use and stock has a separate repeatable random stream.
const PITCH=2.84
const GARDEN=0
const TIMBER=1
const PARKING=2
const PATIO=3
const SNOW=4
const BARN=5
const GOODS=6
var rng=RandomNumberGenerator.new()
var street
var stock
var district=0

func survey(source,items):
	street=source
	stock=items
	district=source._region
	rng.seed=int(source._game.cfg.seed)*76147+4351+district*701
	for site in source._addresses:
		if district==PARKING and _parking(site): continue
		if rng.randf()>[.78,.65,.82,.91,.73][district] and site.key!="works": continue
		var use=district
		if district==GARDEN and (site.key in ["works","byre"] or rng.randf()<.28): use=BARN
		if district==PARKING or (site.key=="works" and use!=BARN): use=GOODS
		var flip=-1 if rng.randf()<.5 else 1
		var sides=[0,flip,-flip] if rng.randf()<.71 else [flip,-flip,0]
		for side in sides:
			if _fit(site,use,side): break
	_paint(source._land)

func _test(center:Vector2,span:Vector2,front:Vector2,margin:float,road:float) -> Rect2:
	var ext=street._extent(span,front)
	var area=Rect2(center-ext*.5,ext)
	if not street._free(area.grow(margin)) or not street._verge(area,road): return Rect2()
	if street._village.furniture.overlaps(area.grow(.29)): return Rect2()
	# The hard surfaces follow the grade. Limit the pitch to keep the
	# stacked goods and their feet on the same support.
	var low=INF
	var high=-INF
	for x in [-.5,0.,.5]:
		for y in [-.5,0.,.5]:
			var h=street._land.height(center+ext*Vector2(x,y))
			low=minf(h,low)
			high=maxf(h,high)
	if high-low>.094*span.length(): return Rect2()
	return area

func _reserve(site,area:Rect2,span:Vector2,front:Vector2,use:int,lines=0):
	street._parcels.append(area.grow(.34))
	stock.clearings.append(area)
	var across=Vector2(-front.y,front.x)
	var plot={key=site.key,use=use,owner=site.center,box=area,p=area.get_center(),width=span.x,depth=span.y,
		side=across,back=-front,yaw=atan2(-front.x,-front.y),lines=lines,dye=rng.randf(),items=[]}
	stock.plots.append(plot)
	return plot

func _fit(site,use:int,side:int) -> bool:
	var toward=site.front if side==0 else -site.across*side
	var span=site.size if side==0 else Vector2(site.size.y,site.size.x)
	# The rear tends to be wider. Narrow strips can still fit a garden,
	# but a logging stack needs room to take an entire length of trunk.
	var minimum=[Vector2(4.53,4.39),Vector2(5.46,5.56),Vector2.ZERO,Vector2(6.28,5.11),
		Vector2(4.92,4.036),Vector2(5.09,3.28),Vector2(4.03,3.28)][use]
	var along=Vector2(-toward.y,toward.x)
	var origin=site.center-toward*(span.y*.5)
	for attempt in 2:
		var dims=minimum
		if attempt==0:
			dims.x+=rng.randf_range(.56,maxf(.71,span.x-minimum.x+1.91))
			dims.y+=rng.randf_range(.71,4.72 if side==0 else 1.63)
		var retreat=3.46 if not attempt else 1.55
		var center=origin-toward*(retreat+dims.y*.5)+along*rng.randf_range(-.164,.164)*span.x
		var rect=_test(center,dims,toward,.29,2.41)
		if not rect.has_area(): continue
		var plot=_reserve(site,rect,dims,toward,use)
		_fill(plot)
		if use==PATIO or (use in [GARDEN,SNOW,BARN] and rng.randf()<.61): _enclose(plot)
		return true
	return false

func _enclose(plot):
	var base=plot.p+plot.back*(plot.depth*.5-.19)
	var across=plot.side*(plot.width*.5-.19)
	var stone=plot.use==PATIO or (plot.use==GARDEN and plot.dye>.86)
	var height=rng.randf_range(.91,1.52) if plot.use==PATIO else rng.randf_range(.53,.936)
	street._border(base-across,base+across,height,stone)
	for s in [-1.,1.]:
		if plot.use!=PATIO and rng.randf()<.41: continue
		var end=base+across*s
		var length=(plot.depth-.38)*(rng.randf_range(.63,1.) if s>0 else 1.)
		street._border(end,end-plot.back*length,height*rng.randf_range(.8,1.04),stone)
	if plot.use==PATIO:
		var turn=base-across-plot.back*(plot.depth-.38)
		street._border(turn,turn+plot.side*(plot.width*rng.randf_range(.41,.67)),height*.61,true)

func _slot(plot,key:String,x:float,z:float,quarter:int=0,variation:float=.0):
	var spot=plot.p+plot.side*x+plot.back*z
	var yaw=plot.yaw+quarter*PI*.5+rng.randf_range(-variation,variation)
	var item=stock.install(street._village,key,spot,yaw,plot.box.grow(-.18))
	if item: plot.items.append(item)
	return item

func _fill(plot):
	var w=plot.width*.5
	var d=plot.depth*.5
	var s=1 if rng.randf()<.5 else -1
	match plot.use:
		GARDEN:
			var n=clampi(floori((plot.depth-.38)/1.96),2,4)
			var m=2 if w>4.18 else 1
			for i in m:
				for j in n:
					var a=(i-.5*(m-1))*3.976
					var z=(j-.5*(n-1))*1.939
					_slot(plot,"greens",a,z,2 if (i+j)%2 else 0,.029)
			if w>3.88 and m==1: _slot(plot,"pots",s*(w-.981),d-1.53,1,.053)
		BARN:
			var n=clampi(floori((plot.depth-.49)/1.947),1,4)
			for j in n:
				_slot(plot,"silage" if plot.dye<.33 or j>1 else "bales",
					s*(w-2.64),(j-.5*(n-1))*1.94,0,.029)
			if w>4.22: _slot(plot,"skids",-s*(w-1.73),d-1.08,0,.038)
		TIMBER:
			_slot(plot,"rounds",s*(w-2.63),d-2.743,0,.044)
			if w>3.76: _slot(plot,"shelter" if plot.dye<.63 else "rounds",-s*(w-1.793),d-2.391,s)
			if d>3.697: _slot(plot,"reels",s*(w-2.13),-d+1.136,0,.113)
		PATIO:
			_slot(plot,"canopy",s*(w-3.12),d-2.103)
			_slot(plot,"pots",s*(w-1.624),-d+.948,0,.089)
			if w>4.131: _slot(plot,"pots",-s*(w-.97),d-1.84,s,.086)
		SNOW:
			_slot(plot,"shelter" if plot.dye<.46 else "store",s*(w-2.414),d-1.98)
			if d>2.96: _slot(plot,"reels" if plot.dye<.411 else "skids",s*(w-2.43),-d+1.153,0,.132)
			if w>4.123: _slot(plot,"shelter",-s*(w-1.42),d-2.241,-s)
		GOODS:
			_slot(plot,"hopper" if plot.dye<.69 else "skids",s*(w-1.934),d-1.264,0,.06)
			if w>3.17: _slot(plot,"skids" if plot.dye<.57 else "reels",-s*(w-1.859),d-1.246,0,.071)
			if d>2.24: _slot(plot,"skids",s*(w-1.94),-d+1.093,0,.06)

func _parking(site) -> bool:
	if rng.randf()>.836: return false
	var flip=1 if rng.randf()<.5 else -1
	for side in [flip,-flip]:
		# Frontage beside the house, with the unpainted aisle facing the road.
		# No new car or wheel stop can encroach on a walk or its kerb ramp.
		for n in range(rng.randi_range(3,5),1,-1):
			var span=Vector2(n*PITCH+.84,7.69)
			var center=site.center+site.across*side*((site.size.x+span.x)*.5+1.6)
			var lane=Geometry2D.get_closest_point_to_segment(center,site.a,site.b)
			var distance=(lane-center).dot(site.front)
			var shift=distance-(3.5 if site.main else 2.7)-span.y*.5-2.55
			center+=site.front*shift
			var rect=_test(center,span,site.front,.21,1.91)
			if not rect.has_area(): continue
			var apron=center+site.front*span.y*.5
			if street._land.verge(apron)>4.05: continue
			var plot=_reserve(site,rect,span,site.front,PARKING,n)
			var vacant=rng.randi_range(0,n-1)
			var previous=""
			for i in n:
				var x=(float(i)-.5*(n-1))*PITCH
				var key=["wagon","saloon","van"][rng.randi_range(0,2)]
				if key==previous and plot.dye<.879: key="saloon" if key=="van" else "wagon" if key=="saloon" else "van"
				var box=street._extent(street._village.plot(key),site.front)
				var spot=center+plot.side*(x+rng.randf_range(-.144,.144))+plot.back*.542
				var space=Rect2(spot-box*.5,box)
				_slot(plot,"stops",x,3.328)
				if i==vacant or (n>2 and rng.randf()<.27) or not rect.encloses(space): continue
				previous=key
				var reverse=rng.randf()<.389
				var facing=-site.front if reverse else site.front
				var vehicle=street._village.furnish(key,spot,plot.yaw+(PI if reverse else 0.),street._land.height(spot),277.)
				street._village.register_lot(vehicle,space,facing,true)
			return true
	return false

func _paint(field):
	# A two-texel record for each occupied patch in a 16 m map cell.
	# Keep this out of the road and bench table. CPU contact heights stay
	# identical and a hole will cut all the markings in the terrain pass.
	if stock.plots.is_empty(): return
	var cells={}
	var n=0
	for plot in stock.plots:
		var area:Rect2=plot.box.grow(4.3 if plot.use==PARKING else 2.1)
		var a=Vector2i((area.position/16.).floor())+Vector2i(64,64)
		var b=Vector2i((area.end/16.).floor())+Vector2i(64,64)
		for z in range(maxi(0,a.y),mini(127,b.y)+1):
			for x in range(maxi(0,a.x),mini(127,b.x)+1):
				var i=x+z*128
				if not cells.has(i): cells[i]=[]
				cells[i].append(plot)
				n+=1
	var offset=16384
	var data=Image.create(256,ceili((offset+n*2)/256.),false,Image.FORMAT_RGBAF)
	data.fill(Color(0,0,0,0))
	for i in cells:
		data.set_pixel(i&255,i>>8,Color(offset,offset+2*cells[i].size(),0.,0.))
		for plot in cells[i]:
			data.set_pixel(offset&255,offset>>8,Color(plot.p.x,plot.p.y,plot.width*.5,plot.depth*.5))
			offset+=1
			data.set_pixel(offset&255,offset>>8,Color(plot.back.x,plot.back.y,plot.use+plot.dye*.99,plot.lines))
			offset+=1
	field._surface.set_shader_parameter(&"gardens",ImageTexture.create_from_image(data))
	field._surface.set_shader_parameter(&"has_gardens",true)
