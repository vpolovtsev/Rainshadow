"""[FICTIONAL] Street vehicles. Run python -B pipeline/hamlet/parked.py,
then use pack.gd -- parked. Reference notes in reference/kerb/SOURCES.txt.
"""
from pathlib import Path
from math import pi, tau, sqrt, sin, cos
import numpy as np
from scipy.interpolate import PchipInterpolator
from scipy.spatial.transform import Rotation

from coachwork import (
    Panels, PAINT, SEAL, RUBBER, METAL, LENS, LAMP, GLASS, FABRIC, PLATE, MIRROR, RIM,
    WHITE, BLACK, DARK, GREY, SILVER, AMBER, RED, BODY,
)

OUT=Path(__file__).resolve().parents[2]/'.work/kerb/objects'


def span(a,b,n):
    return np.linspace(a,b,n+1)


def mix(a,b,t):
    return (1.-t)*a+t*b


def smooth(a,b,x):
    u=max(0.,min(1.,(x-a)/(b-a)))
    return u*u*(3.-2.*u)


class Vehicle(Panels):
    def __init__(self, name):
        super().__init__()
        self.name=name
        van=self.van=name=='van'
        wagon=self.wagon=name=='wagon'
        self.plot=(1.94,4.78) if van else (1.73,4.57)
        self.wheels=(-1.46,1.49) if van else (-1.36,1.32)
        self.tyre=.343 if van else (.319 if wagon else .302)
        self.track=.837 if van else .743
        self.base=.235 if van else .184
        self.nose=-2.264 if van else -2.115
        self.tail=2.264 if van else (2.145 if wagon else 2.076)
        # Windshield foot, backlight foot, roof shoulders and crown.
        if van:
            self.cabin=(-1.684,2.22,-1.003,2.135)
            self.height=2.095
            sections=[(-2.264,.805,.762),(-2.121,.883,.829),(-1.78,.928,1.073),
                      (-1.56,.945,1.176),(-.90,.948,1.129),(.07,.951,1.111),
                      (1.59,.951,1.114),(2.12,.929,1.109),(2.264,.864,1.084)]
        elif wagon:
            self.cabin=(-1.323,2.066,-.462,1.811)
            self.height=1.494
            sections=[(-2.115,.71,.697),(-1.95,.819,.808),(-1.41,.847,.899),
                      (-.78,.841,.901),(.69,.85,.954),(1.51,.859,1.035),
                      (1.99,.813,1.037),(2.145,.734,.984)]
        else:
            self.cabin=(-1.221,1.484,-.425,.809)
            self.height=1.433
            sections=[(-2.115,.695,.702),(-1.914,.834,.806),(-1.388,.847,.881),
                      (-.584,.849,.898),(.47,.843,.933),(1.39,.856,.981),
                      (1.835,.811,1.016),(2.076,.727,.951)]
        rows=np.asarray(sections)
        self.outline=PchipInterpolator(rows[:,0],rows[:,1:],axis=0)
        self.zs=list(span(self.nose,self.tail,32))+list(rows[:,0])+list(self.cabin[:2])
        for z in self.wheels:
            a=self.tyre+.05
            for k in span(-pi/2,pi/2,16):
                self.zs.append(z+a*sin(k))
            for s in [-1,1]:
                self.zs.extend([z+s*(a+.019),z+s*(a+.044),z+s*(a+.078)])
        self.zs=sorted(set(round(z,5) for z in self.zs))

    def sill(self,z):
        d=min(abs(z-k) for k in self.wheels)
        r=self.tyre+.05
        center=self.tyre-.012
        if d<=r: return center+sqrt(max(0.,r*r-d*d))
        return mix(center,self.base,smooth(r,r+.037,d))

    def belt(self,z):
        return self.outline(z)[1]

    def wall(self,s,z,y,extra=.0):
        w,top=self.outline(z)
        # A small ogee along the doors. The lower return turns inward to
        # meet the sill. A flared lip follows the actual opening in the skin.
        band=top-y
        curve=.018*sin(pi*min(1.,max(0.,band/(top-self.base))))
        curve-=.081*(1.-smooth(self.base-.034,self.base+.113,y))
        curve-=.021*(1.-smooth(.0,.052,band))
        curve+=.011*smooth(.079,.142,band)*(1.-smooth(.143,.176,band))
        d=min(abs(z-k) for k in self.wheels)
        distance=sqrt(d*d+max(0.,y-self.tyre+.012)**2)-self.tyre
        arch=.036*(1.-smooth(.059,.139,distance))
        return np.array([s*(w+curve+arch+extra),y,z])

    def lip(self,z,t):
        # The centre of a bonnet extends farther forward than its corners.
        # Ease the crown to zero at the rails and match both lower panes.
        a,b,_,_=self.cabin
        curve=np.interp(z,[self.nose,a,b,self.tail],[-.031 if self.van else -.076,-.126,.065,.051])
        y=self.belt(z)
        w=self.wall(1.,z,y)[0]
        return np.array([t*w,y+.061*(1.-t*t),z+curve*(1.-t*t)])

    def roof(self,u,t):
        _,_,a,b=self.cabin
        bulge=.039*sin(pi*u)
        w=(.786 if self.van else .598)+bulge
        edge=self.height-(.038 if self.van else .079)*(2.*u-1.)**2
        y=edge+.054*(1.-t*t)
        return np.array([w*t,y,mix(a,b,u)+mix(-.076,.061,u)*(1.-t*t)])

    def cabin_point(self,u,v,t):
        # Both the pillar and the end pane share all four corner curves.
        z=mix(*self.cabin[:2],u)
        p=mix(self.lip(z,t),self.roof(u,t),v)
        p+=np.array([t*.034,.014,.053*(2.*u-1.)])*sin(pi*v)
        return p

    def sides(self,s):
        lower=[]
        for z in self.zs:
            width,top=self.outline(z)
            low=self.sill(z)
            y=[low,low+.022,mix(low+.022,top-.179,.22),mix(low+.022,top-.179,.62),top-.179,
               top-.154,top-.133,top-.071,top-.036,top]
            lower.append([self.wall(s,z,p) for p in y])
        self.grid(lower,(s,0.,0.),BODY,PAINT)
        line=lambda z:self.wall(s,z,self.sill(z))
        shade=[[line(z),line(z)-[s*.113,0.,0.]] for z in self.zs]
        self.grid(shade,(0.,-1.,0.),BLACK,SEAL)
        for h in self.wheels:
            ring=[]
            for k in span(-pi/2,pi/2,22):
                z=h+sin(k)*(self.tyre+.05)
                y=self.tyre-.012+cos(k)*(self.tyre+.05)
                p=self.wall(s,z,y,.002)
                edge=p+np.array([s*.009,.016*cos(k),.016*sin(k)])
                ring.append([p-[s*.194,0.,0.],p,edge,edge+[-s*.023,.024*cos(k),.024*sin(k)]])
            rings=np.asarray(ring)
            self.grid(rings[:,:2],(0.,-1.,0.),DARK,SEAL)
            self.grid(rings[:,1:],(s,0.,0.),'343335' if self.wagon else BODY,SEAL if self.wagon else PAINT)
            self.tube(rings[:,1],.006,'292724',RUBBER,5,False)
            self.box((s*(self.track-.177),self.tyre+.088,h),(.108,self.tyre+.21,self.tyre*2.28),DARK)
        # The side crease follows the belt, including the rear quarters.
        for depth,r,c,k in [(.135,.0053,'c4c2bb',PAINT),(.157,.0035,'838079',PAINT)]:
            path=[self.wall(s,z,self.belt(z)-depth,.004) for z in self.zs[2:-2:3]]
            self.tube(path,r,c,k,5)
        z0,z1=self.wheels[0]+self.tyre+.135,self.wheels[1]-self.tyre-.123
        for y,r,c,k in [(self.base+.053,.021,BLACK,SEAL),(.506 if self.van else .462,.022,'37393a' if self.van else 'cac8c2',SEAL if self.van else PAINT)]:
            self.tube([self.wall(s,z,y,.004) for z in span(z0,z1,8)],r,c,k,7)
        for z in ([-.971,.056,1.327] if self.van else ([-.923,.183,1.207] if self.wagon else [-.927,.186,1.172])):
            curve=[]
            for t in span(0.,1.,12):
                zz=z+(.059 if z<0 else -.071)*(1.-t)
                yy=mix(self.sill(zz)+.032,self.belt(zz),t)
                curve.append(self.wall(s,zz,yy,.004))
            self.tube(curve,.0048,DARK,SEAL,5,False)
        for z in ([-.076,.241] if self.van else [.024,1.059]):
            p=self.wall(s,z,self.belt(z)-.092,.008)
            self.box(p,(.032,.043,.159),BLACK,SEAL,.012)
            self.tube([p+[s*.012,.009,-.078],p+[s*.035,.017,-.041],
                       p+[s*.034,.017,.053],p+[s*.009,.004,.077]],.014,
                      BLACK if self.van else 'd8d5cb',SEAL if self.van else METAL,8)

    def glazing(self,fn,axis,windows,profile,cuts=8):
        # A patchwork in continuous cabin coordinates. Each pane is bounded
        # by its own rubber seal, with actual open space behind the glass.
        low,high=profile
        t=.012
        def sheet(left,right,start,end,color,kind,wide=1,up=1):
            if right-left<.00001 or end-start<.00001: return
            su=span(left,right,wide)
            sv=span(start,end,up)
            data=[[fn(u,v) for u in su] for v in sv]
            self.grid(data,axis,color,kind,[(u,v) for v in span(0.,1.,up) for u in span(0.,1.,wide)])
        last=0.
        for idx,(a,b) in enumerate(windows):
            if a>last:
                sheet(last,a,0.,1.,BODY if idx==0 or self.van else BLACK,
                      PAINT if idx==0 or self.van else SEAL,max(1,round((a-last)*12)),6)
            sheet(a,b,0.,low,BODY,PAINT,cuts,2)
            sheet(a,b,high,1.,BODY,PAINT,cuts,2)
            sheet(a,a+t,low,high,DARK,SEAL,1,5)
            sheet(b-t,b,low,high,DARK,SEAL,1,5)
            sheet(a+t,b-t,low,low+.027,DARK,SEAL,cuts)
            sheet(a+t,b-t,high-.024,high,DARK,SEAL,cuts)
            original=self.tag
            self.tag=original+idx*.1875
            sheet(a+t,b-t,low+.027,high-.024,'44525d',GLASS,cuts,5)
            self.tag=original
            for v,r in [(low,.009),(high,.007)]:
                self.tube([fn(u,v) for u in span(a,b,cuts)],r,BLACK,SEAL,6)
            for u in [a,b]:
                self.tube([fn(u,v) for v in span(low,high,5)],.0075,BLACK,SEAL,5)
            last=b
        sheet(last,1.,0.,1.,BODY,PAINT,max(2,round((1.-last)*18)),7)

    def canopy(self):
        a,b,c,d=self.cabin
        # Curved bonnet, tailgate apron and roof, with pressed stiffeners.
        for first,last in ((self.nose,a),(b,self.tail)):
            zs=[z for z in self.zs if first<=z<=last]
            self.patch(lambda t,z:self.lip(z,t),span(-1.,1.,16),zs,(0,1,0))
            self.tube([self.lip(first,u) for u in span(-1.,1.,18)],.005,'4b4c4d')
            for s in [-1,1]:
                self.tube([self.lip(z,.855*s)+[0.,.002,0.] for z in span(first,last,9)],.0065,'cac9c4',PAINT,6,False)
                self.tube([self.lip(z,.789*s) for z in span(first,last,9)],.0036,'5f5f5d',SEAL,5,False)
        self.patch(lambda t,u:self.roof(u,t),span(-1.,1.,14),span(.0,1.,15),(0,1,0))
        if self.van:
            for t in [-.71,-.36,.0,.36,.71]:
                self.tube([self.roof(u,t)-[0.,.008,0.] for u in span(.04,.95,12)],.026,BODY,PAINT,6)
        self.tag=1
        self.glazing(lambda u,v:self.cabin_point(0.,v,2.*u-1.),(0.,0.,-1.),
                     [(.022,.978)],(.047,.907),16)
        self.tag=2
        self.glazing(lambda u,v:self.cabin_point(1.,v,2.*u-1.),(0.,0.,1.),
                     [(.062,.474),(.526,.938)] if self.van else [(.074,.926)],
                     (.173,.817) if self.van else (.066,.897),12)
        self.tag=0
        for s in [-1,1]:
            side=lambda u,v:self.cabin_point(u,v,s)
            self.tag=3 if s>0 else 4
            panes=([(.043,.405),(.441,.704),(.733,.906)] if self.wagon else
                   ([(.048,.384),(.421,.705)] if self.van else [(.043,.51),(.554,.923)]))
            self.glazing(side,(s,0,0),panes,(.061,.811) if self.van else (.065,.937),6)
            if self.van:
                self.tube([side(u,.278) for u in span(.71,.974,9)],.018,'94918a',PAINT)
                for u in [.396,.732,.966]:
                    self.tube([side(u,v) for v in span(0.,.921,9)],.0055,DARK)
                self.tube([side(u,.84) for u in span(.046,.966,16)],.012,'b5b2ac',PAINT,7)
            else:
                self.tube([side(u,.049) for u in span(.045,panes[-1][1],12)],.009,'c2beb4',METAL)
            self.tag=0
            self.tube([self.roof(u,s*.964) for u in span(.015,.985,14)],.009,'37383a')
            if self.wagon:
                for u in [.099,.59,.875]:
                    p=self.roof(u,s*.822)
                    self.box(p+[0.,.031,0.],(.058,.071,.126),BLACK,SEAL,.022)
                self.tube([self.roof(u,s*.822)+[0.,.079-.048*(2.*u-1.)**6,0.] for u in span(.026,.947,19)],.023,'575b5c',METAL,8)
            # The back of the wing mirror is painted. The driver-facing
            # surface is inset into a dark gasket.
            p=side(.121,.181)
            tip=p+[s*(.172 if self.van else .166),.039,-.028]
            self.tube([p,tip],.032,BLACK,SEAL,7)
            self.box(tip,(.159,.245 if self.van else .118,.125),BLACK,SEAL,.047)
            self.box(tip-[0.,-.008,.044],(.182,.24 if self.van else .127,.116),'333738' if self.van else BODY,SEAL if self.van else PAINT,.052)
            self.box(tip+[0.,.001,.063],(.126,.191 if self.van else .084,.019),'464f54',MIRROR,.007)
            # Twin swept wipers lie on the curved windscreen.
            origin=self.cabin_point(0.,.088,s*.45)
            points=[self.cabin_point(0.,.146+t*.084,s*.412+t*.336)+[0.,.012,-.014] for t in span(-1.,1.,8)]
            self.tube([origin,points[4]-[0.,0.,.013]],.009,BLACK,SEAL,6)
            self.tube(points,.0131,DARK,RUBBER,7)
        if self.wagon:
            self.tube([self.cabin_point(1.,.177+.047*t,t)+[0.,.0,.022] for t in span(-.86,-.033,8)],.013,DARK)
            self.tube([self.cabin_point(1.,.076,-.042),self.cabin_point(1.,.204,-.285)+[0.,0.,.026]],.014,BLACK)

    def apron(self,end):
        # Curved front valance and rear deck. The colour bands and light
        # lenses ride the same surface as the bumper right round its corners.
        front=end<0
        z=self.nose if front else self.tail
        top=self.belt(z)
        def skin(t,v,offset=.0):
            arc=min(1.,abs(t))
            side=-1. if t<0. else 1.
            zz=z-end*max(0.,abs(t)-1.)*.636
            y=self.belt(zz)
            blend=mix(self.base,y,v)
            w=self.wall(side,zz,blend)[0]
            center=self.lip(zz,arc)
            swage=.019*sin(pi*v)+.029*sin(pi*smooth(.0,.605,v))
            turn=smooth(.894,1.104,abs(t))
            return np.array([w*arc+side*offset*turn,blend+(center[1]-y)*v,
                             center[2]+end*(swage*(1.-arc**4)+offset*(1.-turn))])
        normal=(0.,0.,end)
        profile=[self.base,self.base+.022,mix(self.base+.022,top-.179,.22),
                 mix(self.base+.022,top-.179,.62),top-.179,top-.154,top-.133,top-.071,top-.036,top]
        self.patch(skin,span(-1.,1.,24),[(y-self.base)/(top-self.base) for y in profile],normal)
        # Rolled bumper skin. Side returns hide the junction with the lower
        # wings and match the cooling recess and the lower rubber surround.
        skirt=[(.007,-.004),(.026,.018),(.071,.026),(.122,.024),(.211,.019),
               (.369,.022),(.442,.021),(.474,.014),(.482,-.004)]
        def cover(u,j):
            v,distance=skirt[j]
            fade=1.-smooth(1.043,1.384,abs(u))
            return skin(u,v,distance*fade+.002)
        seq=np.r_[span(-1.374,-1.,6)[:-1],span(-1.,1.,22),span(1.,1.374,6)[1:]]
        self.patch(cover,seq,range(len(skirt)),normal,'535357' if self.van else 'd9d8d4',SEAL if self.van else PAINT)
        for edge in [-1.,1.]:
            self.tube([skin(edge*t,.434,.024) for t in span(.902,1.324,9)],.008,BLACK)
            self.tube([skin(edge*t,.084,.033) for t in span(.879,1.319,11)],.017,'333435',RUBBER,7)
        def layer(t0,t1,v0,v1,c,k,offset,segments=6,slant=.0):
            self.patch(lambda u,v:skin(mix(t0,t1,u),mix(v0,v1,v)+u*slant,offset),
                       span(.0,1.,segments),[0.,.5,1.],normal,c,k)
        for v,radius,color,kind in [(.084,.033,'303233',RUBBER),(.434,.012,'333333',SEAL),(.402,.01,'cecbc3',PAINT)]:
            self.tube([skin(u,v,.019) for u in span(-.996,.996,22)],radius,color,kind,7)
        if front:
            layer(-.54,.54,.155,.337,DARK,SEAL,.032,12)
            for v in [.199,.249,.295]:
                self.tube([skin(u,v,.038) for u in span(-.5,.5,10)],.006,'484b4b')
            layer(-.439,.439,.538,.91,BLACK,SEAL,.012,14)
            for v in span(.581,.868,5):
                self.tube([skin(u,v,.017) for u in span(-.419,.419,12)],.009,'757678' if self.van else 'a5a49e',METAL)
            self.tube([skin(.074*cos(t),.733+.092*sin(t),.024) for t in span(0,tau,14)],.007,'cbc8be',METAL,6,False)
        else:
            layer(-.541,.541,.466,.499,'7e807e',METAL,.007,14)
            self.tube([skin(u,.93,.012) for u in span(-.867,.867,16)],.005,BLACK,SEAL)
        v=.378 if front else .631
        layer(-.336,.336,v-.115,v+.115,'282a2b',SEAL,.026)
        layer(-.319,.319,v-.093,v+.093,'c6c7bf' if front else 'e4d7bb',PLATE,.033)
        for s in [-1,1]:
            if front:
                def lamp(u,v,offset):
                    reach=1.17 if self.van else 1.302
                    # Wrap one continuous housing round the wing. The seals
                    # and both lenses use the same curvature and direction.
                    radius=(2.*v-1.)**2
                    t=mix(.471+radius*.05,reach-radius*.086,u)
                    lower=.539+.076*u+.124*u**2
                    upper=.889+.091*u-.131*u**3
                    return skin(s*t,mix(lower,upper,v),offset)
                for left,right,bottom,upper,c,k,d in [
                        (0.,1.,.0,1.,DARK,SEAL,.012),(.023,.977,.029,.964,'94948a',METAL,.019),
                        (.049,.721,.077,.92,'cdd9dc',LENS,.026),(.743,.942,.086,.913,AMBER,LAMP,.026)]:
                    self.patch(lambda u,v:lamp(mix(left,right,u),mix(bottom,upper,v),d+.004*sin(pi*v)),
                               span(.0,1.,15),span(.0,1.,6),normal,c,k)
                layer(.665*s,.869*s,.167,.305,BLACK,SEAL,.033,5,.009)
                if not self.van:
                    layer(.71*s,.821*s,.201,.271,'939795',LENS,.039,4,.0)
            else:
                def rear(u,v,offset):
                    t=mix(.589+.032*(2.*v-1.)**2,1.24-.056*(2.*v-1.)**2,u)
                    return skin(s*t,mix(.551+.046*u,.93+.014*u,v),offset)
                for low,high,c,k in [(.0,1.,DARK,SEAL),(.061,.395,RED,LAMP),
                                      (.414,.613,'d6ccc1',LAMP),(.628,.94,'95281f',LAMP)]:
                    border=.0 if k==SEAL else .034
                    self.patch(lambda u,v:rear(mix(border,1.-border,u),mix(low,high,v),.009 if k==SEAL else .02),
                               span(0.,1.,14),span(0.,1.,3),normal,c,k)
                if self.wagon or self.van:
                    # Wrap the tall lenses over the solid corner posts.
                    for low,high,c,k in [(.0,.877,BLACK,SEAL),(.03,.194,'ae2214',LAMP),
                                          (.202,.263,'e2b089',LAMP),(.27,.841,'ad1e16',LAMP)]:
                        width=.088 if k==SEAL else .068
                        def lens(t,v):
                            p=self.cabin_point(1.,v,s*(.966-t*width))
                            return p+[.009*s,.0,.02 if k==SEAL else .033]
                        self.patch(lens,span(0.,1.,4),span(low,high,8),normal,c,k)
        if not front and self.van:
            self.tube([self.cabin_point(1.,v,0.)+[0.,0.,.007] for v in span(0.,1.,9)],.008,DARK)
            self.box(self.cabin_point(1.,.082,.114)+[0.,0.,.02],(.154,.048,.046),BLACK,SEAL,.01)

    def wheel(self,s,z,axle):
        self.tag=5+axle*2+int(s>0)
        y=self.tyre-.012
        r=self.tyre
        w=.111 if self.van else .097
        angle=span(.0,tau,28)
        def ring(x,ratio):
            return np.array([(s*(self.track+x),max(-.013,y+r*ratio*sin(a)),z+r*ratio*cos(a)) for a in angle])
        def turn(profile,c,k):
            rows=[ring(*section) for section in profile]
            normals=[np.stack([np.full_like(angle,s*.73),sin_a,cos_a],axis=1)]*len(rows)
            self.grid(rows,normals,c,k,wrap=True)
        sin_a=np.sin(angle)
        cos_a=np.cos(angle)
        turn([(-w,.22),(-w,.83),(-.8*w,.965),(-w*.62,1.),(.58*w,1.),
              (.86*w,.962),(w,.889),(1.03*w,.798),(.89*w,.62)],'313031',RUBBER)
        # Sidewall bead, recessed dish, rim and a five- or six-spoke casting.
        for rr,c in [(.875,'464344'),(.686,'1b1919')]:
            turn([(w*.989,rr-.014),(w*1.044,rr),(w*.981,rr+.019)],c,RUBBER)
        turn([(.85*w,.619),(1.026*w,.612),(1.053*w,.548),(.476*w,.517)],'b0afa9',METAL)
        turn([(.48*w,.519),(.416*w,.377),(.437*w,.183),(.75*w,.001)],'383736',SEAL)
        turn([(.792*w,.199),(1.142*w,.186),(1.195*w,.117),(1.195*w,.001)],'7d7b73',RIM)
        count=8 if self.van else (6 if self.wagon else 5)
        for j in range(count):
            a=tau*j/count+.24+axle*.65
            def spoke(x,d,offset):
                return np.array([s*(self.track+x*w),y+r*d*cos(a)+offset*sin(a),z+r*d*sin(a)-offset*cos(a)])
            web=[]
            for depth,dist,width in [(1.03,.137,.031),(1.021,.217,.034),(.91,.344,.024),
                                     (.847,.462,.03),(.878,.581,.059)]:
                width*=.833 if self.van else 1.
                web.append([spoke(depth+dx,dist,width*off) for dx,off in [
                    (-.179,-.85),(-.033,-1.),(.0,-.77),(.014,.0),(.0,.77),(-.033,1.),(-.179,.85)]])
            self.grid(web,(s,0.,0.),'837f78' if self.van else 'abaeac',METAL)
            self.tube([spoke(1.109,.138,.018),spoke(1.207,.138,.018)],.009,'434445',RIM,5,True)
        self.tag=0

    def inside(self):
        # Let the opposite windows remain visible around the headrests.
        back=.81 if self.van else self.cabin[1]-.192
        fore=self.cabin[0]+.041
        self.box((.0,self.base+.101,.0),(self.track*1.93,.198,self.tail-self.nose-.117),DARK)
        self.box((.0,.505,(fore+back)*.5),(1.392,.321,back-fore),BLACK,FABRIC)
        self.box((.0,self.belt(fore)-.135,fore+.231),(1.527,.24,.509),'313435',SEAL,.071)
        if self.van:
            self.box((.0,1.24,.973),(1.603,1.494,.038),'434440',SEAL)
        else:
            self.box((.0,self.belt(back)-.049,back-.083),(1.405,.132,.577),'383739',FABRIC)
        for s in [-1,1]:
            for row,z in enumerate([-.015] if self.van else [-.009,.868]):
                x=s*(.408 if self.van else .371)
                y=.984 if self.van else .782
                c='494641' if self.wagon else '424445'
                self.box((x,y-.172,z-.14),(.553,.172,.516),c,FABRIC,.064)
                self.box((x,y+.064,z),(.54,.62,.13),c,FABRIC,.06,Rotation.from_euler('x',.149).as_matrix())
                for u in [-.084,.084]:
                    self.tube([(x+u,y+.352,z+.043),(x+u,y+.465,z+.043)],.009,'6b6861',METAL,5,False)
                self.box((x,y+.468-.024*row,z+.049),(.252,.159,.129),'363331',FABRIC,.059)
            self.box((s*.748,.641,(fore+back)*.5),(.075,.55,back-fore),'272929',SEAL)
        self.box((0.,self.height-.078,self.cabin[2]-.045),(.23,.069,.065),BLACK,SEAL,.022)
        p=np.array([-.371,self.belt(fore)+.03,fore+.601])
        self.tube([p+[.178*cos(a),.149*sin(a),-.083*sin(a)] for a in span(0.,tau,17)],.021,BLACK,SEAL,6,False)
        self.tube([p-[.146,0.,0.],p+[.146,0.,0.]],.031,BLACK)
        self.tube([p,p+[0.,-.154,-.218]],.045,BLACK)

    def build(self):
        self.canopy()
        self.inside()
        for s in [-1,1]:
            self.sides(s)
            self.apron(s)
            for i,z in enumerate(self.wheels):
                self.wheel(s,z,i)
        return self


def generate(folder=OUT):
    for name in ['saloon','wagon','van']:
        car=Vehicle(name).build()
        car.store(name,car.plot,folder)


if __name__=='__main__':
    generate()
