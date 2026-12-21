"""[FICTIONAL] Fuselage stations and wing planforms measured from art meshes.

Contours follow each skin rather than a generic cell texture. The same local
curve is used at the join between elevation strips and top or belly charts.
"""
from airchart import *

# nose joint, forward and aft cockpit sill, root, tail, fin base and tip
DIMS={
 'falcon':(-5.412,-4.568,-2.14,-.235,3.552,3.981,6.357),
 'chengdu':(-6.395,-5.338,-2.575,-1.044,5.021,3.337,7.045),
 'flanker':(-7.613,-6.918,-3.29,-.083,5.944,4.14,6.91),
 'phantom':(-8.038,-5.995,-2.324,-2.438,4.083,4.538,8.31)
}
SPARS={
 # wing root and tip x, leading and trailing edges at root and tip
 'falcon':(1.159,4.661,-.367,2.35,3.57,3.583),
 'chengdu':(.85,4.725,-.983,4.123,5.09,5.068),
 'flanker':(2.118,7.261,-.219,4.754,4.46,6.332),
 'phantom':(1.387,5.973,-2.465,3.349,3.139,4.791)
}
TAIL={
 'falcon':(1.201,2.96,4.641,6.138,7.144,6.941),
 'chengdu':(.802,2.21,-3.439,-1.351,-1.393,-.884),
 'flanker':(1.803,4.824,5.638,8.519,7.672,9.027),
 'phantom':(.313,2.685,6.797,8.812,8.664,9.57)
}
HEIGHT={'falcon':.053,'chengdu':-.498,'flanker':-.033,'phantom':-.361}
COVERS={
 'falcon':[
  (-4.571,.066,.669,.289,0),(-3.98,.224,.196,.147,0),(-3.64,.117,.369,.194,0),
  (-2.842,.293,.441,.183,0),(-2.522,.272,.13,.213,3),(-2.28,.08,.296,.15,0),
  (-1.646,-.372,.31,.137,4),(-1.303,.284,.544,.237,0),(-.42,-.229,.352,.171,4),
  (.33,.143,.519,.221,0),(1.973,-.341,.403,.222,0),(3.344,.331,.791,.307,0),
  (3.943,.235,.279,.184,6),(5.183,.223,.316,.141,0),(5.012,1.29,.152,.119,0)],
 'chengdu':[
  (-5.98,-.023,.387,.182,0),(-5.22,.071,.317,.24,0),(-4.159,.159,.389,.231,0),
  (-3.114,.059,.313,.137,4),(-2.77,-.292,.195,.121,0),(-2.09,-.525,.319,.188,5),
  (-1.616,.121,.374,.17,0),(-1.442,.546,.176,.178,0),(-.811,.211,.382,.198,0),
  (-.242,.136,.459,.225,6),(.193,.204,.323,.294,0),(1.251,.096,.669,.651,0),
  (2.391,.252,.578,.318,0),(3.749,.414,.41,.258,5),(5.159,.074,.582,.245,0),
  (5.812,.174,.148,.336,8),(6.996,1.779,.271,.167,0)],
 'flanker':[
  (-6.669,-.369,.508,.164,0),(-5.463,-.379,.478,.241,0),(-4.971,.351,.52,.169,0),
  (-4.511,-.297,.329,.252,0),(-3.39,.391,.518,.216,0),(-2.758,.447,.357,.158,0),
  (-2.272,.28,.271,.169,4),(-1.913,.433,.193,.119,0),(-1.078,.253,.428,.178,0),
  (.49,-.693,.618,.44,0),(.993,-.551,.237,.347,7),(2.927,-.652,.529,.348,0),
  (4.306,-.557,.441,.21,0),(4.91,-.569,.449,.211,6),(5.866,1.111,.316,.334,0),
  (6.113,1.671,.194,.117,0),(6.586,-.544,.209,.27,0)],
 'phantom':[
  (-7.529,-.582,.352,.22,0),(-6.989,-.455,.419,.231,0),(-6.614,-.534,.17,.149,0),
  (-6.054,-.393,.582,.199,0),(-5.481,-.413,.367,.346,0),(-4.648,-.146,.465,.371,0),
  (-4.113,-.434,.249,.17,3),(-3.367,.149,.414,.308,0),(-2.447,.137,.45,.314,0),
  (-.776,.206,.262,.261,5),(-.512,.203,.119,.181,0),(.149,.268,.311,.288,0),
  (.836,-.039,.359,.236,0),(1.75,.513,.341,.163,0),(2.461,.447,.316,.139,3),
  (3.871,.151,.639,.291,0),(5.218,.694,.276,.159,0),(7.613,1.461,.341,.189,0)]
}


class Lines(Joints):
    def stations(self,side):
        nose,fore,aft,root,end,fin,crown=DIMS[self.name]
        stations=[nose,nose+.077,fore-.199,fore+.105,aft-.21,aft+.043,
                  aft+.393,(root+aft)*.5,root-.104,root+.272]
        stations+=list(np.linspace(root+.86,end-.29,6))
        stations+=[end+.164,end+.457,fin+1.477,fin+2.075,fin+2.514,fin+2.93,fin+3.514]
        limit=[-1.75,1.34] if side else [-1.153,1.153]
        for i,z in enumerate(stations):
            self.stage([(z,limit[0]),(z,limit[1])],.93 if i in (0,5,8,16) else .522,
                       .076 if i%3 else .056,2 if i%6==0 else 1,i in (0,5,8,16))

    def side(self):
        self.stations(True)
        nose,fore,aft,root,end,fin,tip=DIMS[self.name]
        k=NAMES.index(self.name)
        self.stage([(nose,.052),(fore,.04),(aft,.122),(root+.207,.204),
                    (fin-.393,.22),(fin+.551,.097),(tip+.36,.034)],.693,.059,1,True)
        self.stage([(nose,-.296),(fore,-.281),(aft,-.316),(root,-.611),
                    (end,-.531),(tip+.336,-.448)],.74,.091,1)
        self.stage([(fore,.319),(aft,.452),(root,.497),(fin-.195,.454),(tip+.27,.532)],.47,.117,1)
        # Fin leading edge, ribs, access and hinge line.
        top=[3.302,3.526,3.50,3.184][k]
        base=[1.123,1.18,.421,1.25][k]
        z0=[5.632,6.979,6.412,8.117][k]
        z1=[7.035,7.748,7.403,8.701][k]
        for t in (.0,.069,.318,.514,.796,.861,.913):
            x=fin+(tip-fin)*t
            y=base+(top-base)*t
            self.stage([(x,y),(z0+(z1-z0)*t,y),(tip+1.531,y+.033)],.661,.065,1,t==.069)
        for ratio in (.18,.271,.691,.941,1.):
            self.stage([(fin+(z0-fin)*ratio,base),(tip+(z1-tip)*ratio,top)],
                       .497 if ratio<1. else .98,.072,2,ratio==1.)
        for z,y,w,h,n in COVERS[self.name]:
            self.access(z,y,w,h,vent=n)
        for z,y,r in [(nose+.324,.166,.067),(fore+.373,.153,.057),
                      (aft-.042,-.111,.063),(root+.041,.328,.101),
                      (fin-.44,.384,.116),(tip-.486,base+.113,.043)]:
            self.disk(z,y,r,True)

    def spar(self,s,shape,minor=False):
        x0,x1,z0,z1,z2,z3=shape
        def pt(a,b):
            start=z0+(z1-z0)*a
            stop=z2+(z3-z2)*a
            return [start+(stop-start)*b,(x0+(x1-x0)*a)*s]
        for a in ([.125,.416,.851] if minor else [.045,.196,.258,.377,.436,.577,.69,.766,.931]):
            self.stage([pt(a,.016),pt(a,.849),pt(a,1.)],.527,.071,1,a==.196)
        for b in ([.116,.791] if minor else [.021,.078,.163,.243,.449,.642,.768,.822,.933]):
            self.stage([pt(.0,b),pt(.311,b),pt(.74,b),pt(1.,b)],.661,.067,1,b in (.078,.822))
        for a,b in ([(.247,.411)] if minor else [(.082,.277),(.251,.326),(.411,.301),
                   (.443,.531),(.767,.472),(.805,.472),(.524,.341),(.598,.485)]):
            self.disk(*pt(a,b),.062 if a>.664 else .083,True)
        if minor:return
        for a0,a1,t in [(.081,.172,.231),(.293,.396,.307),(.52,.662,.206),(.732,.812,.326)]:
            poly=[pt(a0,t),pt(a1,t),pt(a1,.631),pt(a0,.631)]
            self.plate(poly,.491)

    def plan(self):
        self.stations(False)
        nose,fore,aft,root,end,fin,tip=DIMS[self.name]
        for s in (-1,1):
            self.spar(s,SPARS[self.name])
            self.spar(s,TAIL[self.name],True)
            for x in (.173,.421,.669,.805,1.146):
                self.stage([(nose,s*x*.373),(fore,x*s*.73),(aft,x*s),
                           (end,x*s*1.031),(tip,x*s*.741)],.482,.071,1,x==.669)
            if self.index==2:
                self.access(aft+.871,s*.317,.571,.264)
                self.access(aft+1.416,s*.364,.217,.144,vent=3)
                self.access(fin-.871,.241*s,.45,.219)
                self.disk(end-.796,.497*s,.119,True)
                self.disk(fin+.635,.586*s,.08)
                self.stage([(nose,s*.04),(fore,s*.257),(aft,s*.328)],.652,.064,1)
            else:
                for a in (.332,.674,1.137):
                    self.access(end*.519+a,s*a,.77,.344)
                self.access(aft+.171,s*.191,.644,.291)
                self.access(root+1.241,.315*s,.451,.241,vent=5)
                self.disk(root-.021,.324*s,.151,True)
        if self.name=='flanker' and self.index==2:
            self.plate([(-2.855,-.39),(-2.855,.39),(-2.168,.846),(-.144,.781),
                        (.497,.452),(.497,-.452),(-.144,-.781),(-2.168,-.846)])
        if self.name=='falcon' and self.index==2:
            self.access(.128,0.,1.166,.579,.154)
            self.disk(.116,.0,.124,True)

    def ends(self):
        for y in (-.575,-.374,.034,.313,.651,1.04):
            self.stage([(-2.,y),(2.,y)],.44,.099,1)
        for x in (.0,.435,-.435,1.068,-1.068):
            self.stage([(x,-1.24),(x,1.112)],.446,.084,1)

    def draw(self):
        if self.index<2:self.side()
        elif self.index<4:self.plan()
        else:self.ends()
        return self
