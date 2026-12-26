"""Trace the actual command panel on the dummy display. Optional Pillow previews
are approximate rasterizations, useful for composition when no GPU display is free.
[FICTIONAL] Only the private test copy is instrumented. No files in code/ change.
"""
import json
import os
from pathlib import Path
import re
import subprocess
import sys

root = Path(__file__).resolve().parents[1]
scratch = root / '.work'
qa = scratch / 'panel-layout'
qa.mkdir(parents=True, exist_ok=True)
env = dict(os.environ, TEMP=str(scratch), TMP=str(scratch), APPDATA=str(scratch / 'profile'),
           LOCALAPPDATA=str(scratch / 'profile'))
trace = r'''
var trace = []
var too_long = {}
func qa_draw_rect(box:Rect2,col:Color):
	trace.append(["r",box.position.x,box.position.y,box.size.x,box.size.y,col.to_html()])
func qa_draw_circle(p,r,col,_solid=true,_width=-1.,_aa=false):
	trace.append(["o",p.x,p.y,r,col.to_html()])
func qa_draw_polyline(poly,col,width,_aa):
	var path = []
	for p in poly: path.append([p.x,p.y])
	trace.append(["l",path,col.to_html(),width])
func qa_draw_texture_rect(_texture,_box,_tile,_color): pass
func qa_draw_colored_polygon(poly,col):
	var path=[]
	for p in poly: path.append([p.x,p.y])
	trace.append(["p",path,col.to_html()])
func qa_frame(bounds:Rect2,design,dpi,tint):
	trace.append(["f",bounds.position.x,bounds.position.y,bounds.size.x,bounds.size.y,design,dpi,tint.to_html()])
func qa_draw_texture_rect_region(texture,box:Rect2,uv:Rect2,col:Color,_transpose,_clip):
	var sheet="b" if texture==Art.badges else ("s" if texture==Art.subjects else "c")
	trace.append([sheet,box.position.x,box.position.y,box.size.x,box.size.y,uv.position.x,uv.position.y,uv.size.x,uv.size.y,col.to_html()])
func qa_draw_string(font,pos,text,align,w,sz,color):
	var length=font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x
	if length>w+.5:
		too_long[text]=maxf(too_long.get(text,0.),(length-w)/density)
	var x=pos.x
	if align==HORIZONTAL_ALIGNMENT_RIGHT: x+=w-length
	if align==HORIZONTAL_ALIGNMENT_CENTER: x+=(w-length)/2
	trace.append(["t",x,pos.y,text,sz,color.to_html(),2 if font==DISPLAY else int(font==MONO)])
'''
patches=['ink','cards','income','illustration','roster','station','panel']
for name in patches:
    source=(root/'code/desk'/f'{name}.gd').read_text(encoding='utf-8-sig')
    for patch in patches:
        source=source.replace(f'res://code/desk/{patch}.gd',f'res://.work/panel-layout/{patch}.gd')
    if name=='illustration':
        source=source[:source.index('\tif not panels: prepare()')]
        source+='\tpanel.qa_frame(bounds,design,density,tint)\n'
    source=re.sub(r'\b(draw_(?:rect|string|polyline|circle|colored_polygon|texture_rect|texture_rect_region))\(',r'qa_\1(',source)
    if name=='ink':
        source+=trace
    (qa/f'{name}.gd').write_text(source,encoding='utf8')

exercise = r'''
extends SceneTree
const Book=preload("res://code/book.gd")
const Match=preload("res://code/match.gd")
const Desk=preload("res://.work/panel-layout/panel.gd")
var panel
var state
var sim
var scenes={}
func height(_p): return 0.
func road(_p): return 0.
func _initialize(): call_deferred("run")
var total=0
func draw_one(tag,ids=[],palette=false,tool="select",blueprint=-1):
	state.ids=ids
	state.tool=tool
	state.blueprint=blueprint
	panel.refresh(state)
	panel.palette=palette
	panel.trace=[]
	panel._draw()
	total+=1
	var keys=panel._keys
	var bounds=Rect2(Vector2.ZERO,panel.size)
	for i in keys._count:
		var target=keys._keys[i]
		var rect=target.area
		if not rect.has_area() or not bounds.encloses(rect):
			panel.too_long["outside display "+target.command]=1
		if rect.intersects(panel._map.get_rect()):
			panel.too_long["over map "+target.command]=1
		if keys._at(rect.get_center())!=i:
			panel.too_long["unreachable "+target.command]=1
		for j in i:
			if rect.intersects(keys._keys[j].area):
				panel.too_long["overlap "+target.command+" and "+keys._keys[j].command]=1
	if keys._has_point(panel._map.get_rect().get_center()):
		panel.too_long["covered map"]=1
	if not keys._has_point(panel._left.position*panel.density+Vector2.ONE*2.):
		panel.too_long["open casing"]=1
	if tag!="": scenes[tag]=panel.trace
func inspect_history(extreme):
	var g=Match.new()
	g.setup({faction=0,region=0,weather=1,light=1,seed=17091,players=2,ffa=false})
	var player=g.players[0]
	var panel_view=panel.ledger
	var unit=g.entities[3]
	var opposing=g.entities[7]
	var home=opposing.pos
	var axis=-g.starts[0].normalized()
	var push=axis*291.+axis.orthogonal()*84.
	for s in 64:
		unit.pos=g.starts[0]+push*clampf((s+2.)*.021+.12*sin(s*.3),.1,1.)
		opposing.pos=g.starts[0]+push*.49 if s>53 else home
		g.front.update(g)
		for i in 30: g.earnings.deposit(player,player.income/30.)
		if s not in [51,63]: continue
		panel_view.show()
		panel_view.refresh(g)
		panel_view.area=s==63
		panel_view.pointer=Vector2(277.,148.) if s==63 else Vector2(-1,-1)
		panel_view.trace=[]
		if extreme:
			player.hectares=211.12
			player.income=21112.49
			g.earnings.received=1266749.4
		panel_view._draw()
		if not extreme and panel.density==1.:
			scenes["pockets" if s==63 else "income"]=panel_view.trace
		panel.too_long.merge(panel_view.too_long,true)
		panel_view.reset()
func run():
	Book.configure()
	panel=Desk.new()
	root.add_child(panel)
	panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	for extreme in [false,true]:
		if extreme:
			for list in Book.roster+[Book.BUILDINGS]:
				for item in list:
					for field in ["hp","cost","time","armor_front","armor_side","armor_back","damage","penetration","sight","reach"]:
						if item.has(field): item[field]=Book.LIMITS[field][1]
			Book.rate=100.
			for name in ["fortification_price","kit_price","radio_price","repair_price","survey_price","relay_price","kit_strength_bonus","kit_health_bonus","radio_view_bonus","survey_view_bonus","foot_smoke_cooldown","tank_smoke_cooldown"]:
				Book.rules[name]=Book.LIMITS[name][1]
		for f in 4:
			sim=Match.new()
			sim.setup({faction=f,region=0,weather=1,light=1,seed=17091,players=2,ffa=false})
			state={cfg=sim.cfg,gfx={fps=false},sim=sim,terrain=self,ids=[],speed=2,message="",tool="select",blueprint=-1,yaw=0.,center=sim.starts[0],span=73.,hour=11.,fps=60.,orbit=false}
			sim.players[0].credits=1000000 if extreme else 950
			if extreme: sim.players[0].income=30000.
			var sites=[]
			var members=[]
			for i in 9: sites.append(sim.create(sim.players[0],i,true,Vector2.ZERO,0.))
			for k in 16: members.append(sim.create(sim.players[0],k,false,Vector2.ZERO,0.))
			for resolution in [Vector2(1280,720),Vector2(1600,900),Vector2(1920,1080),Vector2(2560,1440),Vector2(3840,2160),Vector2(1366,768),Vector2(3440,1440),Vector2(1024,768)]:
				panel.size=resolution
				panel._layout()
				if f==0: inspect_history(extreme)
				var keep=resolution.x==1280 and f==0 and not extreme
				state.groups={1:[members[0].id]}
				draw_one("")
				panel.toggle_chart()
				draw_one("expanded" if keep else "",[members[0].id])
				panel.toggle_chart()
				state.orbit=true
				draw_one("orbital" if keep else "")
				for phase in ["fabricating","ready","transit","blocked","interrupted","launch","active"]:
					sim.orbit.phase=phase
					sim.orbit.team=0
					sim.orbit.kind=1
					draw_one("")
				sim.orbit.phase="idle"
				sim.orbit.team=-1
				sim.orbit.kind=-1
				state.orbit=false
				draw_one("blueprints" if keep else "",[],true)
				for i in 9:
					var site=sites[i]
					if i>0: draw_one("",[],false,"build",i)
					var preview=["","barracks","motor","flight","","","","",""][i]
					site.queue=[]
					if i in [1,2,3]:
						for k in panel._catalogue[i]:
							if site.queue.size()<5: site.queue.append(k)
						site.produced=.3
					draw_one(preview if keep else "",[site.id])
					if i in [1,2,3]:
						site.queue=[]
						for j in panel._keys._count:
							var key=panel._keys._keys[j]
							if key.command=="train":
								panel._keys._pointer=key.area.get_center()
								draw_one("offer" if keep and key.value==2 else "",[site.id])
						panel._keys._pointer=Vector2.INF
				for k in 16:
					var unit=members[k]
					draw_one("scouts" if k==10 and keep else "",[unit.id])
					draw_one("",[unit.id,members[(k+1)%16].id])
				members[0].alert_tick=sim.tick
				members[0].canister_due=sim.tick+30*Book.rules.foot_smoke_cooldown
				draw_one("danger" if keep else "",[members[0].id])
				members[0].erase("alert_tick")
				members[0].erase("canister_due")
				var crew=members[11]
				crew.room=sites[1].id
				sim.quarters.rooms[crew.room].occupant=crew.id
				draw_one("quarters" if keep else "",[crew.id])
				draw_one("",[sites[1].id])
				crew.room=0
				sim.quarters.rooms[sites[1].id].occupant=0
			panel.clear_field()
	print("Panel states ",total,". Width or input bounds ",panel.too_long)
	var f=FileAccess.open("res://.work/panel-layout/trace.json",FileAccess.WRITE)
	f.store_string(JSON.stringify(scenes))
	f.close()
	var count=panel.too_long.size()
	panel.free()
	print("END failures=",count)
	quit(int(count>0))
'''
(qa/'trace.gd').write_text(exercise,encoding='utf8')
result=subprocess.run([str(root/'runtime/Godot_v4.8-stable_win64_console.exe'),'--headless','--quit-after','3',
                       '--accessibility-driver','dummy','--path',str(root),'--script','res://.work/panel-layout/trace.gd'],
                      cwd=root,env=env,creationflags=subprocess.CREATE_NO_WINDOW,timeout=90,capture_output=True)
report=(result.stdout+result.stderr).decode('utf8',errors='replace')
print(report[:2100].replace('\r',''))
if 'END failures=' not in report or 'ERROR:' in report:
    sys.exit(1)
if '--proof' in sys.argv:
    from PIL import Image, ImageDraw, ImageFont, ImageChops
    from functools import lru_cache
    @lru_cache(maxsize=32)
    def face(size, font):
        return ImageFont.truetype(str(root/'ui'/['sans.ttf','mono.ttf','BarlowCondensed-Bold.ttf'][font]),size)
    images={'c':Image.open(root/'assets/cards.bin').convert('RGBA'),
            's':Image.open(root/'assets/desk/subjects.bin').convert('RGBA'),
            'b':Image.open(root/'assets/desk/badges.bin').convert('RGBA')}
    plates=Image.open(root/'assets/desk/panels.bin').convert('RGBA')

    @lru_cache(maxsize=80)
    def nine(design,w,h,dpi):
        img=Image.new('RGBA',(w,h))
        m=round(min(15 if design in (0,1,3) else 6.25,.48*w/dpi,.48*h/dpi)*dpi)
        rim=round(m*4/dpi)
        ax,ay=(design%4)*656+8,(design//4)*368+8
        px,py=[0,m,w-m,w],[0,m,h-m,h]
        u,v=[0,rim,640-rim,640],[0,rim,352-rim,352]
        for i in range(3):
            for j in range(3):
                part=plates.crop((ax+u[i],ay+v[j],ax+u[i+1],ay+v[j+1]))
                width,height=px[i+1]-px[i],py[j+1]-py[j]
                if width<=0 or height<=0: continue
                img.paste(part.resize((width,height),Image.Resampling.LANCZOS),(px[i],py[j]))
        return img
    for key, commands in json.loads((qa/'trace.json').read_text(encoding='utf8')).items():
        canvas=Image.new('RGB',(1280,720),'#42493b')
        d=ImageDraw.Draw(canvas,'RGBA')
        for op,*args in commands:
            if op=='t':
                x,y,text,size,color,mono=args
                d.text((x,y),text,font=face(size,mono),fill='#'+color,anchor='ls')
            elif op=='o':
                x,y,r,color=args
                d.ellipse((x-r,y-r,x+r,y+r),fill='#'+color)
            elif op=='r':
                x,y,w,h,color=args
                if w>=1 and h>=1: d.rectangle((x,y,x+w-1,y+h-1),fill='#'+color)
            elif op=='l':
                points,color,width=args
                d.line([tuple(p) for p in points],fill='#'+color,width=round(width))
            elif op=='p':
                points,color=args
                d.polygon([tuple(p) for p in points],fill='#'+color)
            elif op=='f':
                x,y,w,h,design,dpi,tint=args
                img=nine(design,int(w),int(h),dpi)
                canvas.paste(img,(int(x),int(y)),img)
            elif op in images:
                x,y,w,h,u,v,s,t,mult=args
                card=images[op].crop((u,v,u+s,v+t)).resize((int(w),int(h)),Image.Resampling.LANCZOS)
                card=ImageChops.multiply(card, Image.new('RGBA',card.size,'#'+mult))
                canvas.paste(card,(int(x),int(y)),card)
        if key in ('income','pockets'):
            canvas.crop((0,0,408,273)).save(qa/(key+'.png'))
            continue
        canvas.save(qa/(key+'.png'))
sys.exit(result.returncode)
