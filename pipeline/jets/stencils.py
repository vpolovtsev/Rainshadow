"""[FICTIONAL] Low visibility insignia, invented airframe IDs and hand lettering."""
import cv2
from airchart import *
from markings import Writer,INK,MILK,YELLOW,RED,GREEN
from rivets import SPARS,DIMS

DULL=(54,61,63)
PALE=(178,182,175)
OCHRE=(198,146,63)
CADMIUM=(181,35,26)
RUST=(132,50,37)


class Transfers(Writer):
    def __init__(self,name,index,w,h):
        self.name,self.index=name,index
        self.im=np.zeros((h,w,4),'uint8')
        self.turn=None
        self.base,b,self.top,d=axes(name,index)
        self.dx=(w-2*INSET)/(b-self.base)
        self.dy=(h-2*INSET)/abs(self.top-d)
        self.direction=np.sign(d-self.top)
        self.right=1 if self.dx>0 else -1

    def pts(self,p):
        v=np.asarray(p)
        if self.turn is not None:
            u=v-self.turn
            v=self.turn+np.stack((-u[...,1],u[...,0]),axis=-1)
        return np.round((v-[self.base,self.top])*[self.dx,self.dy*self.direction]+INSET).astype('i')

    def stars(self,z,y,r,faint=False):
        bar=(79,87,91) if faint else DULL
        low=(133,144,147) if faint else PALE
        self.rect(z,y,r*3.78,r*.796,bar)
        self.rect(z,y,r*3.626,r*.638,low)
        self.rect(z,y,r*3.626,r*.172,bar)
        self.oval(z,y,r,bar)
        self.star(z,y,r*.88,low)

    def red(self,z,y,r):
        self.star(z,y,r,RUST)
        self.star(z,y,r*.944,(224,222,203))
        self.star(z,y,r*.807,CADMIUM)

    def rings(self,z,y,r):
        for t,c in [(1.,INK),(.954,GREEN),(.719,MILK),(.388,CADMIUM)]:
            self.oval(z,y,r*t,c)

    def bars(self,z,y,r):
        self.rect(z,y,r*3.46,r*.755,YELLOW)
        self.star(z,y,r,YELLOW)
        self.rect(z,y,r*3.343,r*.591,CADMIUM)
        self.star(z,y,r*.873,CADMIUM)
        for s in (-1,1):
            self.line([(z+s*.049*r,y+.199*r),(z+s*.159*r,y-.112*r),
                       (z+s*.248*r,y-.224*r)],YELLOW,2)
        self.rect(z,y-.083*r,r*.131,r*.031,YELLOW)

    def ejection(self,z,y,w):
        for t,col in ((1.,MILK),(.89,CADMIUM),(.697,MILK),(.53,RUST)):
            self.poly(np.array([[-1.,.557],[1.,.557],[0.,-1.]])*w*t+[z,y],col)
        self.text(z,y+.043*w,'DANGER',w*.246,MILK,1.)

    def rescue_label(self,z,y,c):
        self.poly(np.array([[-.246,0.],[-.139,.061],[-.139,.033],[.152,.033],
                  [.152,-.033],[-.139,-.033],[-.139,-.061]])+[z,y],c)
        self.text(z,y,'RESCUE',.044,INK)
        self.tab(z+.411,y,.309,DULL)

    def falcon(self):
        self.text(6.143,2.23,'SP',.449,DULL,1.19,.008,-.051*self.right)
        self.text(5.789,1.675,'428',.289,DULL,1.186)
        z=5.308 if self.index else 6.248
        self.text(z,1.747,'AF',.111,DULL,1.197)
        self.text(z,1.607,'91',.111,DULL,1.09)
        self.text(5.642,1.347,'FALCONS',.079,DULL,1.236)
        self.rect(6.852,3.013,2.143,.198,(60,68,81))
        self.rect(6.852,2.901,2.143,.034,OCHRE)
        self.text(6.778,3.012,'RAVENS',.091,PALE,1.228)
        self.stars(-1.748,.314,.193)
        self.ejection(-2.692,.384,.133)
        self.rescue_label(-4.188,.191,OCHRE)
        self.text(-4.974,.177,'428',.119,DULL,1.096)
        self.text(-3.717,.349,'WARNING',.053,DULL,1.094)
        self.line([(-2.853,-.427),(-2.822,-.686),(-2.709,-.79)],RUST,5)

    def chengdu(self):
        self.text(6.104,2.054,'61732',.269,(200,163,89),1.159,.0,-.078*self.right)
        self.bars(3.677,.227,.279)
        self.rect(7.063,3.132,1.42,.051,DULL)
        self.rect(7.065,3.086,1.421,.024,PALE)
        self.ejection(-3.786,.472,.094)
        self.rect(-4.91,.111,.584,.069,(158,138,91))
        for i in range(3):
            self.rect(-5.121+.193*i,.109,.158,.041,(213,185,122))
        self.tab(-4.121,.031,.184,DULL)
        self.line([(-2.431,-.573),(-2.543,-.73),(-2.615,-.877)],RUST,4)
        self.text(-6.167,.121,'32',.143,DULL,.894)

    def flanker(self):
        self.text(-6.211,.016,'46',.471,(217,214,196),1.178,.031,-.077*self.right)
        self.text(-6.211,.016,'46',.428,(163,45,35),1.188,.031,-.08*self.right)
        self.red(6.483,1.874,.641)
        self.text(6.219,1.034,'RF-91247',.167,DULL,1.236)
        self.text(5.777,.781,'46',.132,MILK)
        for d,col in [(0.,(232,229,214)),(-.074,(46,77,125)),(-.148,CADMIUM)]:
            self.rect(6.848+d*.576,2.935+d,.896,.076,col)
        self.rect(1.934,-.627,1.396,.062,RUST)
        self.ejection(-4.276,.447,.104)
        self.tab(-5.212,.308,.189,PALE)
        self.text(-.119,-.525,'46',.108,PALE)

    def phantom(self):
        self.text(-1.467,.217,'IRIAF',.257,(45,40,31),1.216)
        self.rings(3.051,.144,.276)
        self.text(7.513,1.994,'3-6845',.192,INK,1.226,.0,-.063*self.right)
        self.text(7.476,1.748,'IRIAF',.094,INK,.901)
        for d,col in ((.083,GREEN),(.0,MILK),(-.083,CADMIUM)):
            self.rect(8.43+d*.499,2.654+d,.859,.084,col)
        self.rescue_label(-5.261,-.118,YELLOW)
        self.ejection(-4.676,.151,.126)
        self.ejection(-3.261,.258,.113)
        self.text(-6.628,-.211,'845',.152,INK,1.139)
        self.line([(-3.821,.359),(-3.663,-.331),(-3.295,-.339)],RUST,4)

    def wing(self):
        x0,x1,z0,z1,z2,z3=SPARS[self.name]
        for s in (-1,1):
            if self.name=='falcon':
                if (self.index==2)==(s<0):
                    self.turn=(2.481,s*3.484)
                    self.stars(2.481,s*3.484,.379,True)
            elif self.name=='chengdu':
                self.turn=(3.544,s*3.157)
                self.bars(*self.turn,.492)
            elif self.name=='flanker':
                self.turn=(4.318,s*5.41)
                self.red(*self.turn,.791)
            else:
                self.rings(2.493,s*4.684,.463)
            self.turn=None
            # Narrow walkway bands wrap around the root of each wing.
            tone=(73,77,76) if self.name!='phantom' else (60,50,38)
            if self.index==2:
                width=[.297,.268,.274,.215][NAMES.index(self.name)]
                self.line([(z0+.357,s*(x0+.075)),(z0+1.015,s*(x0+width)),
                           (z2-.584,s*(x0+width)),(z2-.341,s*(x0+.084))],tone,2)
                for i in range(3):
                    self.line([(z0+1.081+i*.312,s*(x0+.063)),(z0+1.233+i*.312,s*(x0+.199))],tone,1)
                if not self.name=='chengdu':
                    for u in (.439,.72,.855):
                        endpoint=(z2+(z3-z2)*u-.182,s*(x0+(x1-x0)*u))
                        self.rect(*endpoint,.061,.121,tone)
            self.line([(z0+.073,s*x0),(z1+.057,s*x1)],(113,111,102),3)
        if self.name=='falcon' and self.index==2:
            for s in (-1,1):
                self.line([(-.191,s*.199),(.336,s*.199),(.611,0.)],PALE,4)
            for j in range(4):
                self.rect(.671+j*.228,0.,.107,.034,MILK)

    def draw(self):
        if self.index<2:
            getattr(self,self.name)()
            n,a,b,r,t,f,g=DIMS[self.name]
            for z,y in [(n+.233,-.086),(b-.197,.199),(b+.498,.291),(r+.347,.157),
                        (t-.391,.277),(t+.421,.359),(f+.296,.667),(g-.201,1.278)]:
                self.tab(z,y,.112,PALE if self.name=='flanker' else DULL)
            for z in (n+.244,b-.082,r+.148,t+.057):
                self.notch(z,-.231,RED)
        elif self.index<4:
            self.wing()
        return self.im
