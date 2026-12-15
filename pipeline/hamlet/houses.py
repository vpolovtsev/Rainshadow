# [FICTIONAL] Building dimensions, staging, foliage and lighting are artistic choices.
"""Courtyards and conversions: walls are cut into actual window/door returns.
One opaque draw per intact structure. Floors, shell, glass, roofing, details and
scaffolding are independently scheduled by the construction shader.
"""
from fabric import *
import coverings
import garden


class Building(Fabric):
    def __init__(self, seed, w, d, masonry, paint, trim, levels=1, role=-1):
        super().__init__(seed, True)
        self.w, self.d = w, d
        self.m, self.paint, self.trim = masonry, paint, trim
        self.levels, self.role = levels, role
        self.h = 2.98
        self.top = .29+self.h*levels
        self.bays = 0
        self.joinery = Random(seed+561)

    def sides(self):
        w,d = self.w, self.d
        return [(0,-d/2,w,0), (w/2,0,d,pi/2), (0,d/2,w,pi), (-w/2,0,d,-pi/2)]

    def deck(self):
        self.box(0,-.57,0,self.w+.08,1.54,self.d+.08,STONE,(.7,.7,.67),FOOTING,bottom=False)
        with self.at(stage=.07,fx=FOOTING):
            self.box(0,.235,0,self.w+.15,.11,self.d+.15,STONE,WHITE)
            # A recessed damp course, projecting capstones and the short dark
            # castings of the air bricks keep the floor visually tied to grade.
            for side,(x,z,w,t) in enumerate(self.sides()):
                with self.at(x,0,z,t):
                    self.box(0,.177,-.066,w+.114,.034,.065,TAR,OIL)
                    if self.m!=IRON:
                        n = round(w/1.27)
                        for i in range(n):
                            shade = self.joinery.uniform(.734,.951)
                            lo,hi = w*(i/n-.5)+.0065,w*((i+1)/n-.5)-.0065
                            if side==0:
                                # Stop the skirting at the door jambs.
                                if hi<0:
                                    hi = min(-.77,hi)
                                elif lo>0:
                                    lo = max(.77,lo)
                                else:
                                    continue
                            if hi>lo:
                                self.box((lo+hi)*.5,.351,-.035,hi-lo,.121,.097,
                                         STONE,dark(WHITE,shade),bottom=False)
                        if side!=0:
                            for edge in (-.292,.294):
                                self.front(w*edge-.199,.224,w*edge+.199,.373,-.089,SHUTTER,OIL)
        for k in range(1,self.levels):
            with self.at(stage=.15+.5*k/self.levels):
                self.box(0,.2+self.h*k,0,self.w+.045,.18,self.d+.045,STONE,WHITE)

    def opening(self, x, y, w, h, tone):
        a,b = x-w/2,x+w/2
        d = .25
        # Limewash in the jambs, hard shadow below the header.
        for j in [a,b]:
            self.face([(j,y,0),(j,y,d),(j,y+h,d),(j,y+h,0)],STONE,tone,
                      shade=[.86,.42,.34,.68],both=True)
        for l in [y,y+h]:
            self.face([(a,l,0),(b,l,0),(b,l,d),(a,l,d)],STONE,tone,
                      shade=[.95,.95,.44,.44],both=True)

    def glazing(self,k=0):
        # The integer part is a stable bay key for the parallax dressing.
        # Both triangles and both halves of a breached pane keep that key.
        u,v = (k%4)*.25,(k//4)*.5+self.bays
        self.bays += 1
        return u+.006,v+.009,u+.244,v+.491

    def window(self, x, y, w, h, ornate=False):
        a,b = x-w/2,x+w/2
        self.opening(x,y,w,h,WHITE)
        k = self.r.choice((0,0,1,2,3,4,5,6))
        fx = LIT if self.r.random()<.31 else GLAZE
        color = (.72,.77,.8) if k else (.84,.87,.89)
        # Glass sits 17 cm inside the masonry, not on top of the wall.
        with self.at(stage=max(.7,self.stage+.04)):
            self.front(a,y,b,y+h,.17,PANE,color,self.glazing(k),fx,[.93,.93,.64,.64],True)
            # Outer bead, overlapping sash rails, and an inset dark putty line.
            # Taller fanlights on the old civic bays; less divided rural glass.
            width = .061 if not ornate else .072
            trim = dark(self.trim,self.joinery.uniform(.836,1.037))
            transom = .687 if ornate else (.753 if self.m in (OAK,STONE) else .541)
            joint = y+h*transom
            with self.at(fx=SASH):
                self.box(x,y+h-.045,.102,w,.071,.086,LIME,trim)
                self.box(x,y+.049,.105,w,.094,.084,LIME,dark(trim,.76))
                for edge in [a,b]:
                    self.box(edge,y+h/2,.115,width,h,.14,LIME,trim)
                self.box(x,joint,.094,w,.066,.092,LIME,trim)
                self.box(x,joint-.04,.141,w,.023,.044,LIME,dark(trim,.59))
                self.box(x,y+.025,.043,w+.047,.049,.066,LIME,trim)
                if w>1.04:
                    line = h if ornate or self.m==OAK else h*transom
                    self.box(x,y+line*.5,.116,.047,line,.084,LIME,trim)
                if ornate and w>1.04:
                    for s in (-1,1):
                        self.box(x+w*.238*s,joint+(h*(1.-transom))*.5,.129,.023,h*(1.-transom),.048,LIME,trim)
                if self.joinery.random()<.67:
                    self.box(x+.086,joint-.019,.039,.097,.032,.034,RUST,(.67,.54,.34),METAL)
            self.box(x,y-.058,-.023,w+.214,.089,.374,STONE,(.74,.71,.65))
            self.box(x,y-.018,-.115,w+.242,.045,.219,STONE,dark(trim,.91))
            if y>3.5 and self.joinery.random()<.26:
                # A few herb pots tucked into the corner of a projecting sill.
                with self.at(x+w*self.joinery.choice([-.31,.31]),y+.007,-.117):
                    garden.sill(self,self.joinery)
            self.box(x,y+h+.061,-.02,w+.181,.124,.169,STONE,WHITE if ornate else self.trim)
            if ornate:
                for i in [-1,1]:
                    self.box(x+i*(w*.5+.04),y+h-.043,-.049,.18,.17,.10,STONE,WHITE)
                self.arch(x,y+h+.093,w+.187)
            elif self.m==LIME and self.r.random()<.36:
                for i in [-1,1]:
                    self.box(x+i*w*.745,y+h*.5,-.052,w*.46,h,.086,OAK,self.trim)
                    for j in (.16,.84):
                        self.box(x+i*w*.745,y+h*j,-.106,w*.49,.06,.04,LIME,OIL)

    def arch(self,x,y,width):
        # Radial red brick and a projecting keystone traced from urban_street_03.
        # The masonry is continuous around it, with no baked duplicate window.
        def block(q,lift,z):
            return (x+(q-.5)*(width+lift*.34),y+.124*sin(q*pi)+lift,z)
        self.front(x-width*.5,y,x+width*.5,y+.134,-.045,STONE,(.78,.74,.695))
        for i in range(11):
            a,b = i/11+.003,(i+1)/11-.003
            z = -.139 if i==5 else -.083
            h = .264 if i==5 else .183
            tint = WHITE if i==5 else dark((.735,.394,.283),self.r.uniform(.81,1))
            self.face([block(a,0,z),block(b,0,z),block(b,h,z),block(a,h,z)],LIME,tint,
                      shade=(.76,.76,1.,1.))
            self.face([block(a,h,z),block(b,h,z),block(b,h,.003),block(a,h,.003)],STONE,tint)
        self.box(x,y+.392,-.098,.21,.038,.145,STONE,WHITE)

    def pair(self,x,y,width,height):
        # Rebuild the two offset bays of the reference in actual running bond.
        a,b = x-width*.5,x+width*.5
        y0,y1 = y+.181*height,y+.695*height
        def patch(l,low,r,high):
            self.front(l,low,r,high,0,BRICK,(.834,.835,.806),fx=FACADE,both=True)
        patch(a,y,b,y0)
        patch(a,y1,b,y+height)
        last = a
        for u in (.281,.719):
            mid = a+u*width
            w = min(1.167,width*.264)
            patch(last,y0,mid-w*.5,y1)
            self.window(mid,y0,w,y1-y0,True)
            last = mid+w*.5
        patch(last,y0,b,y1)
        # Use the dentil band of the original without repeating its jambs.
        self.front(a,y-.041,b,y+.152,-.071,OLD,(.78,.776,.746),(.014,.916,.987,.977))
        self.box(x,y+.174,-.056,width,.068,.214,STONE,WHITE)
        self.box(x,y-.072,-.046,width,.09,.177,STONE,(.88,.873,.813))

    def door(self, x, y, w, h):
        self.opening(x,y,w,h,WHITE)
        a,b = x-w*.5,x+w*.5
        with self.at(stage=.81):
            for edge in [a,b]:
                self.box(edge,y+h*.5,.04,.125,h,.20,LIME,self.trim)
            self.box(x,y+h+.065,.01,w+.23,.18,.22,STONE,WHITE)
            self.box(x,y+.018,-.08,w+.1,.095,.49,STONE,WHITE)
            # The whole leaf swings inward. Keep the dark return behind
            # the outermost sweep and give each house its own hinge.
            self.front(a,y,b,y+h,1.82,ROOM,(.49,.48,.46),(.014,.51,.94,.99),both=True)
            with self.at(a+.065,y,.083,.054 if self.role!=-1 else .019,fx=LEAF):
                self.hinge = (-self.origin[0], self.origin[2])
                leaf = w-.13
                self.box(leaf*.5,h*.5,0,leaf,h,.075,OAK,dark(self.trim,.685))
                for i in (.276,.724):
                    self.box(leaf*i,h*.255,-.044,leaf*.362,h*.368,.03,OAK,dark(self.trim,.84))
                    self.box(leaf*i,h*.255,-.058,leaf*.298,h*.31,.038,OAK,dark(self.trim,.61))
                self.box(leaf*.5,h*.417,-.089,.383,.061,.052,RUST,RAIL)
                self.front(leaf*.125,h*.52,leaf*.875,h*.911,-.041,PANE,WHITE,self.glazing(),LIGHT_PANEL)
                self.box(leaf*.5,h*.71,-.071,.041,h*.42,.039,LIME,self.trim)
                self.box(leaf*.5,h*.73,-.071,leaf*.79,.043,.04,LIME,self.trim)
                self.box(leaf-.1,.99,-.075,.068,.22,.06,RUST)
                self.rod((leaf-.24,1.03,-.111),(leaf-.087,1.03,-.111),.021,LIME,ZINC,fx=LEAF)
            self.box(x,-.104,-.32,w+.34,.748,.59,STONE,fx=FOOTING,bottom=False)
            self.box(x,-.192,-.72,w+.52,.674,.34,PAVER,fx=FOOTING,bottom=False)
            self.box(b+.26,y+1.92,-.08,.16,.21,.17,LIME,BLACK)
            self.box(b+.26,y+1.92,-.156,.126,.15,.067,LIME,WHITE,BULB)

    def facade(self, width, level, side, historic=False):
        y = level*self.h+.29
        h = self.h
        n = max(2,round(width/2.42))
        if side==0 and n%2==0:
            n += 1
        if historic and level>0 and side%2==0:
            n = round(width/3.82)
        bay = width/n
        for i in range(n):
            a,b = i*bay-width/2,(i+1)*bay-width/2
            x = (a+b)*.5
            door = side==0 and level==0 and i==n//2
            with self.at(stage=.15+.49*(level+.24+.41*i/n)/self.levels+side*.012):
                if historic and level>0 and side%2==0:
                    self.pair(x,y,bay,h)
                    continue
                # Inside wall offset is deliberately behind the glass line.
                w = min(1.24,bay*.595) if not door else min(1.45,bay*.68)
                sill = 0 if door else (.92 if level==0 else .82)
                high = 2.28 if door else 2.35
                if self.m==OAK:
                    high -= .11
                def wall(left,low,right,top):
                    # Continuous exposure, rather than a rectangle of extra
                    # light below every opening in a plaster elevation.
                    self.front(left,y+low,right,y+top,0,self.m,dark(self.paint,.876),fx=FACADE,both=True)
                if side%2 and i%3==0:
                    wall(a,0,b,h)
                    continue
                wall(a,0,x-w/2,h)
                wall(x+w/2,0,b,h)
                wall(x-w/2,0,x+w/2,sill)
                wall(x-w/2,high,x+w/2,h)
                if door:
                    self.door(x,y,w,high)
                else:
                    self.window(x,y+sill,w,high-sill,historic)

    def drain(self, width, height, sign=1):
        x = sign*(width*.5-.29)
        self.rod((x,.2,-.097),(x,height-.32,-.097),.058,LIME,ZINC,8,fx=METAL)
        self.rod((x,height-.32,-.097),(x,height-.132,-.415),.059,LIME,ZINC,8,fx=METAL)
        self.rod((x,height-.256,-.415),(x,height-.12,-.415),.074,RUST,RAIL,8,end=.108)
        self.rod((x,.21,-.097),(x,.13,-.26),.061,LIME,RAIL,7)
        for y in range(1,int(height),2):
            self.box(x,y,-.105,.17,.047,.16,RUST)

    def balcony(self,width,y):
        self.box(0,y-.08,-.5,width,.17,1.20,STONE)
        for z in (-.97,-.06):
            self.rod((-width/2,y+.94,z),(width/2,y+.94,z),.037,LIME,OIL,5)
        for i in range(1+int(width/.26)):
            self.box(width*(i/int(width/.26)-.5),y+.47,-.97,.026,.96,.029,LIME,OIL)
        for side in (-width/2,width/2):
            self.box(side,y+.93,-.51,.05,.049,1.,LIME,OIL)
            for i in range(3):
                self.box(side,y+.476,-.271-i*.233,.025,.952,.026,LIME,OIL)
        position = self.r.uniform(-.341,.354)*width
        if self.r.random()<.612:
            with self.at(position,y+.63,-.869):
                garden.boxwood(self,1.166,.213,.243)
            for s in (-1,1):
                self.box(position+s*.391,y+.746,-.868,.039,.274,.308,LIME,OIL)
        else:
            with self.at(position,y,-.58,self.r.uniform(-.34,.395)):
                self.box(0,.434,0,.469,.053,.477,OAK,WHITE)
                for i in (-1,1):
                    self.box(i*.212,.439,.211,.043,.88,.047,RUST)
                    self.box(i*.212,.232,-.211,.039,.446,.042,RUST)
                for i in range(3):
                    self.box(0,.658+i*.085,.218,.459,.069,.054,OAK,WHITE)
        if self.r.random()<.674:
            x = -position*.79
            tint = self.r.choice([WHITE,STEEL,(.681,.538,.415)])
            for k in range(7):
                def drape(u,t):
                    return x+.752*u,y+.954-t*(.61+.036*sin(u*7.)),-1.021-.041*sin(16.*u)-t*.038
                a,c = k/7,(k+1)/7
                self.face([drape(a,1.),drape(c,1.),drape(c,0.),drape(a,0.)],LIME,tint,both=True)

    def hvac(self, x,y,z):
        with self.at(x,y,z,stage=.91):
            self.box(0,0,0,1.12,.73,.49,LIME,(.73,.72,.65))
            self.front(-.11,-.26,.46,.26,-.249,PANE,WHITE,(.758,.51,.99,.995))
            self.rod((-.25,0,-.241),(-.25,0,-.28),.239,RUST,BLACK,14)
            self.rod((-.25,0,-.278),(-.25,0,-.305),.071,LIME,ZINC,10)
            for i in range(-3,4):
                self.box(-.25+.055*i,0,-.292,.011,.38,.012,LIME,ZINC)
            for i in [-1,1]:
                self.box(.38*i,-.39,.03,.05,.06,.58,RUST)

    def canopy(self,width,length,y):
        for x in (-width/2+.1,width/2-.1):
            self.box(x,y*.5,-length+.14,.12,y,.12,OAK,self.trim)
            self.box(x,-.124,-length+.14,.22,1.018,.22,STONE,fx=FOOTING,bottom=False)
            self.beam((x,y-.7,-length+.13),(x,y,-length+.87),.09,.1,OAK,self.trim)
        self.box(0,y,-length*.5,width+.29,.14,length+.16,OAK,self.trim)
        self.face([(-width/2-.19,y+.08,-length-.12),(width/2+.19,y+.08,-length-.12),
                   (width/2+.19,y+.29,.01),(-width/2-.19,y+.29,.01)],IRON,WHITE,both=True)
        self.box(0,y+.06,-length-.12,width+.46,.17,.09,LIME,RAIL)

    def roof(self, finish, rise, stack=True):
        self.rise = rise
        with self.at(stage=.67):
            self.box(0,self.top-.065,0,self.w+.28,.14,self.d+.34,OAK,dark(self.trim,.63))
        if rise<=0:
            coverings.flat(self,self.top,self.w,self.d,finish)
        else:
            coverings.pitched(self,finish,rise,stack)

    def scaffold(self):
        for x,z,w,t in self.sides():
            with self.at(x,0,z,t,.014,TEMP):
                count = round(w/2.55)
                low = self.top*.74
                for i in range(count+1):
                    a = w*(i/count-.5)
                    self.rod((a,-.09,-.25),(a,self.top+.18,-.25),.045,RUST,WHITE,5)
                    if i:
                        self.rod((a-w/count,.26,-.27),(a,low,-.27),.038,LIME,ZINC,5)
                self.box(0,low,-.26,w,.075,.48,OAK)
                self.box(0,low+.71,-.38,w,.065,.06,LIME,GOLD)

    def rooms(self):
        for i in range(self.levels):
            y = .29+i*self.h
            with self.at(stage=.48+i*.32/self.levels):
                self.front(-self.w/2,y,self.w/2,y+self.h,self.d*.43,ROOM,(.45,.46,.46),(.01,.505,.99,.99))
                for x in (-.27*self.w,.29*self.w):
                    self.box(x,y+.53,.19*self.d,1.5,1.04,.55,OAK,RAIL)
                    self.box(x,y+1.07,.19*self.d,1.59,.09,.62,OAK)
                for sign in (-1,1):
                    x = self.w*.156*sign
                    self.box(x,y+self.h*.495,self.d*.227,.138,self.h,.413*self.d,LIME,(.585,.536,.454))
                    self.box(x,y+self.h-.099,self.d*.224,.253,.167,.422*self.d,OAK,RAIL)
                    self.box(x,y+.118,self.d*.223,.216,.184,.421*self.d,OAK,RAIL)
                self.box(0,y+self.h-.172,self.d*.213,1.178,.065,.182,LIME,ZINC)
                for j in range(6):
                    self.box((j/5-.5)*self.w*.931,y+self.h-.131,self.d*.213,.098,.125,self.d*.42,OAK,RAIL)

    def dormer(self, finish):
        # Projecting attic, stone sills and folded sheet flashing. Side cheeks
        # intersect the existing slate slope rather than hovering above it.
        self.box(0,.44,1.02,1.78,1.34,2.04,IRON,(.56,.58,.58))
        self.front(-.641,.088,.641,.978,-.026,PANE,(.71,.75,.81),self.glazing(),GLAZE)
        for x in [-.67,0,.67]:
            self.box(x,.54,-.063,.079,.92,.102,LIME,self.trim)
        self.box(0,.57,-.072,1.38,.056,.089,LIME,self.trim)
        self.box(0,.025,-.12,1.96,.132,.26,RUST)
        self.box(0,1.026,-.11,2.04,.119,.26,OAK)
        self.face([(-.89,1.09,0),(.89,1.09,0),(0,1.52,0)],OAK,WHITE)
        for i in [-1,1]:
            self.face([(0,1.51,-.24),(i,1.075,-.24),(i,1.075,2.21),(0,1.51,2.21)],finish,
                      uv=[(0,0),(0,.91),(1.47,.91),(1.47,0)],both=True)
            self.beam((0,1.51,-.25),(i,1.075,-.25),.129,.105,LIME,self.trim)

    def service_entry(self,w):
        self.hvac(w*.28,.82,-.32)
        self.rod((w*.28,.41,-.14),(w*.28,.12,-.14),.036,RUST,BLACK)
        # Shallow yard bench with seat slats and a discoloured notice case.
        for x in (-.78,.78):
            self.box(x,.165,-.43,.14,.49,.2,LIME,RAIL)
            self.box(x,.402,-.43,.078,.071,.49,LIME,BLACK)
        for z in [-.64,-.51,-.38,-.25]:
            self.box(0,.464,z,1.97,.072,.108,OAK)
        self.box(-w*.31,1.36,-.17,.92,.77,.127,RUST)
        for i in range(3):
            self.box(-w*.31+.249*(i-1),1.413+i*.021,-.247,.208,.33,.032,LIME,WHITE)

    def house(self, finish, rise, historic=False, awning=False):
        self.deck()
        for j,(x,z,w,t) in enumerate(self.sides()):
            with self.at(x,0,z,t):
                for k in range(self.levels):
                    self.facade(w,k,j,historic)
                    if k>0 and j==0 and self.role<0 and not historic and self.m!=BRICK:
                        with self.at(stage=.89):
                            self.balcony(w*.68,.29+k*self.h)
                with self.at(stage=.91):
                    if self.role<0:
                        garden.threshold(self,w,j,awning)
                    if j%2==0:
                        self.drain(w,self.top,1 if j==0 else -1)
                    if j==0:
                        if self.role!=-1:
                            y = 2.88
                            self.canopy(w*(.34 if self.role==0 else .85),1.53,y-.13)
                            self.label(0,y-.086,-1.703,2.279,self.role)
                            self.box(-w*.5+.312,1.98,-.086,.284,1.231,.114,LIME,WHITE,FLAG)
                            self.box(.0,y-.26,-1.22,.5,.09,.14,LIME,GOLD,ACTIVITY)
                        elif awning:
                            self.canopy(w*.57,1.36,2.74)
                            self.label(0,2.75,-1.53,2.13,self.r.choice([4,6,7,8,13]))
                        else:
                            self.canopy(1.85,.98,2.77)
                    elif j==2 and self.role>=0:
                        self.service_entry(w)
                    elif j==1 and self.m not in (OAK,BRICK):
                        self.hvac(-w*.32,1.99,-.24)
                if self.m==OAK:
                    with self.at(stage=.79):
                        for x1 in (-w/2,w/2):
                            self.box(x1,.5*self.top,-.065,.18,self.top,.125,LIME,self.trim)
        self.rooms()
        self.roof(finish,rise,stack=self.role!=1)
        if finish==SLATE and rise>=2.35:
            with self.at(stage=.913):
                for x in (-self.w*.214,self.w*.214):
                    with self.at(x,self.top+rise*.342,-self.d*.354):
                        self.dormer(finish)
                if self.role==0:
                    with self.at(0,self.top+rise*.342,self.d*.354,pi):
                        self.dormer(finish)
        if self.role>=0:
            self.scaffold()
            with self.at(self.w*.38,self.top+rise-.1,0,stage=.96):
                self.rod((0,-.31,0),(0,3.21,0),.063,LIME,RAIL,9,end=.033)
                self.rod((-.094,.048,0),(-.045,3.184,0),.011,LIME,WHITE,4)
                for i in range(16):
                    for j in range(6):
                        uv = [(i/16,(j+1)/6),((i+1)/16,(j+1)/6),((i+1)/16,j/6),(i/16,j/6)]
                        self.face([(1.434*u,3.14-.806*v-.081*u,.036*sin(u*9+v*1.66)*u) for u,v in uv],
                                  LIME,WHITE,uv,BANNER,both=True)
                self.rod((0,3.18,0),(0,3.31,0),.064,LIME,GOLD,8,fx=METAL)
