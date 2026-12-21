"""[FICTIONAL] Sheet laps, fastener runs and inspection covers in each paint chart."""
import numpy as np
import cv2
from rake import LONG, INSET

# Stations are in the illustrated fuselage frame. Join circumferential
# panel lines across adjoining plans and elevations. Vary pitch with the
# assembly rather than laying a square tile over an entire helicopter.
STATION={
    'apache':[-6.05,-5.421,-5.096,-4.693,-4.067,-3.46,-2.976,-2.398,-1.983,
              -1.587,-.837,-.412,.246,.901,1.326,1.967,2.324,3.071,3.91,4.69,
              5.611,6.091,6.668,7.266,7.942,8.357],
    'storm':[-5.226,-4.892,-4.613,-4.129,-3.29,-2.805,-2.117,-1.567,-1.079,-.837,
             -.091,.467,.831,1.433,2.064,2.517,3.61,4.357,5.165,5.82,6.55,7.07],
    'hind':[-6.799,-6.419,-5.968,-5.613,-5.161,-4.467,-4.025,-3.829,-3.092,
            -2.73,-1.928,-1.337,-.648,-.201,.384,.813,1.418,2.146,2.879,3.688,
            4.49,5.218,5.819,6.443,7.082,7.568,8.205,8.884,9.586],
    'cobra':[-5.748,-5.344,-4.947,-4.501,-3.94,-3.342,-2.849,-2.428,-1.827,
             -1.349,-.831,-.672,-.218,.014,.547,1.037,1.546,2.194,2.864,3.447,
             4.126,4.861,5.257,5.864,6.216,6.982,7.318]
}
LONGERON={
    'apache': [[(-6.1,-.746),(-5.031,-.706),(-2.718,-.896),(-1.018,-.968),
                (1.232,-.809),(3.,-.582),(6.42,-.378),(7.926,-.423)],
               [(-6.08,-.18),(-5.11,-.207),(-3.91,-.166),(-2.731,-.052),(-.95,.094),
                (1.273,.012),(2.097,.154),(6.524,.217),(7.652,2.567)]],
    'storm': [[(-5.42,-1.179),(-4.31,-1.25),(-2.14,-1.291),(.745,-1.162),
               (2.349,-.769),(5.232,-.361),(6.732,-.212)],
              [(-5.431,-.767),(-4.901,-.676),(-3.221,-.396),(-1.47,-.133),
               (-.412,-.069),(2.135,-.121),(4.861,-.093),(6.349,-.04)]],
    'hind': [[(-7.121,-1.309),(-4.778,-1.287),(-1.339,-1.31),(.636,-1.216),
              (1.475,-.785),(2.614,-.366),(4.782,.018),(7.536,.244),(8.289,.62)],
             [(-6.662,-.977),(-5.453,-.507),(-4.13,-.291),(-3.642,-.042),
              (-.244,-.044),(1.343,.113),(3.971,.56),(6.76,.692),(8.34,1.748)]],
    'cobra':[[(-5.74,-.928),(-4.744,-1.182),(-3.545,-1.212),(-.748,-1.307),
              (1.394,-1.119),(3.892,-.965),(6.281,-.815),(7.356,-.72)],
             [(-5.257,-.514),(-4.104,-.421),(-2.731,-.238),(-1.78,-.165),
              (.941,-.319),(2.122,-.411),(5.812,-.432),(7.068,.489)]]
}


class Sheet:
    def __init__(self,name,index,w,h,rng):
        self.index=index
        self.name=name
        self.rng=rng
        self.lines=np.zeros((h,w),'uint8')
        self.heads=np.zeros_like(self.lines)
        self.pads=np.zeros_like(self.lines)
        self.vents=np.zeros_like(self.lines)
        a,b=LONG[name]
        if index<2:
            low,high=([b,a],[a,b])[index]
            c,d=3.35,-2.5
        elif index<4:
            low,high=a,b
            c,d=[(3.93,-3.93),(-3.93,3.93)][index-2]
        else:
            low,high=[(-3.93,3.93),(3.93,-3.93)][index-4]
            c,d=3.35,-2.5
        self.scale=np.array([(w-2*INSET)/(high-low),(h-2*INSET)/(d-c)])
        self.offset=np.array([low,c])

    def coords(self,v):
        return np.rint((np.array(v)-self.offset)*self.scale+INSET).astype('i')

    def stage(self,path,weight=.72,separation=.072,width=2.,double=False,level=0):
        pts=self.coords(path)
        if weight>0.:
            cv2.polylines(self.lines,[pts],False,round(235*weight),max(1,int(width)),cv2.LINE_AA)
        if not separation:
            return
        for a,b in zip(path,path[1:]):
            d=np.subtract(b,a)
            span=np.linalg.norm(d)
            if not span>.026:
                continue
            perp=np.array([-d[1],d[0]])/span
            for s in ((1.,-1.) if double else (1.,)):
                n=max(1,int(span/separation))
                loc=np.asarray(a)+d[None,:]*((np.arange(n)+.5)/n)[:,None]+perp*.021*s
                val=self.rng.integers(114,238,len(loc))
                for pt,h in zip(self.coords(loc),val):
                    cv2.circle(self.heads,tuple(pt),1+int(level),int(h),-1,cv2.LINE_AA)

    def access(self,x,y,w,h,c=.033,vent=0):
        c=min(c,w*.3,h*.3)
        p=np.array([[-w*.5+c,-h*.5],[w*.5-c,-h*.5],[w*.5,-h*.5+c],[w*.5,h*.5-c],
                    [w*.5-c,h*.5],[-w*.5+c,h*.5],[-w*.5,h*.5-c],[-w*.5,-h*.5+c]])+[x,y]
        cv2.fillPoly(self.pads,[self.coords(p)],int(self.rng.integers(32,167)),cv2.LINE_AA)
        self.stage(np.vstack([p,p[0]]),.98,.097 if min(w,h)>.156 else 0)
        if vent>0:
            for v in np.linspace(-h*.346,h*.346,vent):
                a,b=self.coords([(x-w*.371,y+v),(x+w*.371,y+v)])
                cv2.line(self.vents,a,b,218,max(2,int(h*abs(self.scale[1])*.416/vent)),cv2.LINE_AA)

    def side(self):
        lower,spine=LONGERON[self.name]
        for i,z in enumerate(STATION[self.name]):
            y0=np.interp(z,*np.asarray(lower).T)
            y1=np.interp(z,*np.asarray(spine).T)
            top=1.097 if z<2.21 else .58 if z<5.72 else 2.683
            k=self.rng.random()
            if k>.29:
                self.stage([(z,-1.887),(z,y0),(z,y1),(z,top)],.497+.323*k,
                           .062+.028*k,1. if k<.75 else 2.,k>.88)
            else:
                self.stage([(z,y0),(z,y1)],.338,.087,1.)
        self.stage(lower,.716,.092,2.,True)
        self.stage(spine,.773,.067,2.)
        for v,h in ((.042,.091),(.348,.073)):
            self.stage([(x,y+v) for x,y in lower],.27,h,1.)
        self.stage([(x,y+.287) for x,y in spine],.345,.091,1.)
        self.stage([(x,y-.075) for x,y in spine],.107,.104,1.)
        for z,y,w,h,count in COVERS[self.name]:
            self.access(z,y,w,h,vent=count)
        for j in range(6 if self.name=='cobra' else 14):
            z=self.rng.uniform(-4.969,1.733)
            y=self.rng.uniform(-1.177,1.131)
            self.access(z,y,self.rng.uniform(.066,.204),self.rng.uniform(.041,.111),.011)
        for x,y in ((7.098,1.116),(6.445,.427)):
            if self.name=='hind':
                x+=1.667
                y+=.311
            if self.name=='cobra':
                y-=.706
            self.stage([(x-.411,y-.86),(x+.498,y+.661)],.5,.048,2,True)

    def plan(self):
        for s in (-1.,1.):
            for i,z in enumerate(STATION[self.name]):
                self.stage([(z,s*.047),(z,s*(.832 if i%3 else 1.316))],.69,.128,1.)
            for w in (.042,.316,.648,.938,1.156):
                self.stage([(-5.194,w*s*.473),(-2.216,w*s),(.87,w*s),
                          (3.648,w*s*.558),(8.829,w*s*.348)],.587,.082,2.)
            for z in (-3.55,-2.41,.83,1.853,2.39):
                self.access(z,.299*s,.611,.339,vent=6 if z==.83 else 0)
            # Hinge-return strips on the short wing and tail planes.
            for z in (-1.653,-.891,-.744,-.228,.466,5.91,6.678):
                self.stage([(z,s*.869),(z+.25,s*3.399)],.762,.083,2.,z==-.228)
            for a in (1.381,1.871,2.169,2.776,2.967):
                self.stage([(-2.417,s*a),(.977,s*a)],.618,.081,1.)
            self.access(-.448,s*2.546,.28,.291,.033)
        self.access(.478,.018,.272,.301,.026,7)
        self.access(1.679,-.018,.828,.335,.046,5)

    def ends(self):
        for x in (-1.293,-.938,-.443,-.042,.076,.487,.876,1.118):
            self.stage([(x,-1.496),(x,.939)],.537,.085,1.)
        for y in (-.928,-.471,-.112,.083,.542,.716,1.459):
            self.stage([(-1.461,y),(1.505,y)],.748,.124,1.)


COVERS={
    'apache':[
        (-5.619,-.341,.241,.292,0),(-4.521,-.503,.239,.17,0),
        (-3.079,-.566,.473,.213,0),(-2.19,-.186,.261,.156,0),
        (-1.686,.838,.319,.209,5),(-1.392,-.345,.327,.437,0),
        (-1.146,-.294,.125,.253,0),(.139,.805,.319,.163,4),
        (.841,.506,.361,.312,0),(1.633,-.089,.372,.424,0),
        (1.938,-.047,.16,.23,0),(4.814,-.341,.348,.206,0),
        (6.706,.014,.23,.291,0),(7.261,.36,.382,.356,0)],
    'storm':[
        (-4.867,-.797,.392,.288,0),(-4.117,-.479,.57,.201,0),
        (-3.278,-.936,.293,.378,0),(-2.433,-.393,.347,.291,0),
        (-1.729,-.499,.568,.443,0),(-1.222,1.213,.258,.323,0),
        (-.693,1.533,.471,.181,6),(-.145,1.304,.34,.321,8),
        (.58,.793,.647,.389,0),(1.253,-.544,.481,.427,0),
        (1.891,-.344,.278,.313,0),(2.417,-.314,.498,.218,0),
        (4.19,-.197,.416,.207,0),(5.547,-.055,.285,.213,0),
        (6.411,.868,.361,.251,0),(6.933,1.462,.203,.239,0)],
    'hind':[
        (-6.345,-1.272,.269,.165,0),(-5.472,-1.107,.45,.193,0),
        (-4.767,-.554,.383,.219,0),(-4.176,-.548,.322,.203,0),
        (-3.525,.756,.207,.341,0),(-2.241,1.116,.736,.309,6),
        (-1.147,.795,.647,.321,0),(-.474,.743,.351,.345,5),
        (.13,1.067,.44,.284,0),(.523,.743,.384,.267,0),
        (1.108,.414,.556,.281,0),(1.042,-.316,.193,.266,0),
        (3.899,-.006,.244,.231,0),(6.239,.287,.453,.239,0),
        (7.412,.398,.367,.221,0),(9.357,2.173,.332,.292,0)],
    'cobra':[
        (-5.058,-.964,.337,.161,0),(-4.156,-1.284,.494,.147,0),
        (-3.492,-.686,.292,.338,0),(-2.883,-.994,.603,.404,0),
        (-2.229,-.817,.485,.492,0),(-1.762,.472,.241,.188,0),
        (-.765,.824,.482,.163,4),(-.147,.406,.246,.244,0),
        (.494,.277,.317,.328,0),(.782,-.506,.316,.29,0),
        (1.18,-.827,.393,.377,6),(1.696,-.691,.181,.27,0),
        (3.646,-.635,.269,.176,0),(5.744,-.552,.433,.211,0)]}
