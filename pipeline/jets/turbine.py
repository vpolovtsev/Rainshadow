"""[FICTIONAL] Aft cowlings. All petal counts, gaps and colours are artwork.

Each exhaust has a recessed liner and a dark set of rings behind it. The
overlapping strips have different contours on the inside and outside. Keep
their metal material separate so the skin's camouflage cannot cover them.
"""
from carrier import *
from metalwork import X,UP,Z,INK,WHITE,cover,curved,hose,tube,pod

# Visual mounting points measured from the four GLBs. Left/right pairs
# share a positive half spacing. No internal dynamics are modelled here.
PIPES={
  'falcon':(.0,-.089,5.91,7.298,.587,17),
  'chengdu':(.0,.026,6.476,8.056,.642,18),
  'flanker':(1.156,-.407,8.032,9.311,.603,20),
  'phantom':(.591,-.248,4.217,5.909,.635,16)
}
COLOUR=[
    ['8e8c85','666359','635f5a','b3aea0','837b72'],
    ['817f7e','565c60','3b3833','9b9385','646362'],
    ['777677','635e53','5e5b58','787471','6d645b'],
    ['5f5b59','756659','3c3b3a','857c6e','5e5046']
]


def nozzle(m,side):
    t=m.alloy
    x,y,a,b,r,n=PIPES[m.name]
    k=NAMES.index(m.name)
    rng=np.random.default_rng(995+31*k+side)
    mid=np.array([x*side,y,a])
    length=b-a
    frame=axis([0.,0.,0.],Z)
    def band(rows,color,steps=0):
        tube(t,mid,frame,[(u*length,v*r) for u,v in rows],color,n=steps or n*3)
    col=[rgb(v) for v in COLOUR[k]]
    # Recessed inner cone, low-value shadow and several angled ring lips
    # catch the light from different positions as the camera passes aft.
    # The Phantom retains a sloped thermal shield across the roots of
    # both pipes. Seat its liners just outside that bulkhead.
    def liner(u):return .34+.66*u if k==3 else u
    def inner(rows,shade):band([(liner(u),v) for u,v in rows],shade)
    inner([(.163,.725),(.241,.772),(.999,.751)],rgb('312d2b'))
    inner([(.201,.737),(.188,.643),(.169,.225),(.158,.0001)],rgb('151617'))
    for j in range(6):
        z=.244+j*.067
        inner([(z,.761),(z+.002,.725),(z+.014,.724),(z+.02,.769)],rgb('393531')*(.71+.09*j))
    for rad in (.241,.49,.665):
        inner([(.196,rad+.016),(.22,rad+.016),(.22,rad),(.194,rad)],RIM*.647)
    for j in range(13):
        v=np.cos(j*np.pi*2/13)*X+np.sin(j*np.pi*2/13)*UP
        t.pin(mid+Z*length*liner(.203)+v*r*.199,mid+Z*length*liner(.203)+v*r*.697,.009,FRAME,5)
    # An unbroken band behind the front ring mates to the retained body.
    band([(-.041,1.008),(.039,1.026),(.282,.997),(.531,.946),(.734,.877),
          (.994,.813),(.999,.751)],col[1]*.717)
    band([(.0,1.023),(.008,1.037),(.152,1.032),(.161,1.017)],col[0])
    band([(.157,1.018),(.159,1.041),(.179,1.041),(.181,1.019)],col[2])
    for j in range(n):
        angle=(j+.5)*np.pi*2./n
        def point(u,radius,off):
            q=angle+off*2.*np.pi/n
            return mid+Z*length*u+r*radius*(np.cos(q)*X+np.sin(q)*UP)
        def petal(rows,shade,inner=False):
            # Split across radius and edge. A thin knife lip glints at the
            # end, then returns down to the darker channel between strips.
            seq=[[point(u,radius+i,d*width) for d,i in
                  [(-1.,-.01),(-.903,.0),(.0,.005),(.903,.0),(1.,-.01)]]
                  for u,radius,width in rows]
            curved(t,seq,shade,loop=False,invert=inner)
        heat=rng.uniform(.815,1.13)*np.array([rng.uniform(.944,1.077),1.,rng.uniform(.914,1.132)])
        # Blue-grey shoulders are strongest on the J-10 and Su-27.
        mix=[.12,.65,.37,.053][k]
        shade=col[0]*(1.-mix)+rgb('536c78')*mix
        petal([(.176,1.022,.481),(.193,1.024,.483),(.471,.982,.472),
               (.497,.965,.393)],shade*heat)
        edge=[.389,.47,.383,.614][k]
        end=[.875,.803,.861,.807][k]
        tip=1.-.013*(j%2)
        outer=col[2] if k else col[0]
        petal([(edge,.99,.45),(edge+.057,.982,.483),(.768,.914,.499),
               (tip-.015,end+.015,.464),(tip,end,.421),(tip,.784,.388)],outer*heat)
        petal([(.56,.728,.512),(.76,.745,.51),(.973,.766,.49),(tip,.785,.401)],
              col[3]*heat*.754,True)
        for u,sz in ((.207,1.022),(.458,.991),(.806,.903),(.976,end+.023)):
            a0=point(u,sz,-.262)
            b0=point(u,sz,.262)
            t.pin(a0,b0,.0066,FRAME,6)
        # Parallel ribs inside the end. Different depth and width under
        # the inner layer keeps the ring readable from an oblique view.
        for off in (-.322,.346):
            t.pin(point(.574,.721,off),point(.952,.765,off),.0063,col[1]*.51,5)
        p=point(.584 if k!=3 else .682,.97 if k!=3 else .945,.0)
        e=point(.761,.913,.0)
        if k in (1,3) or j%3==0:
            t.pin(p,e,.012,rgb('716c68'),7)
            t.pin(p,p+Z*.057,.021,col[1],7)
    if m.name=='flanker':
        for j in range(5):
            u=(-1.78+float(j)*.31)/length
            radius=1.146-.117*(j/5)
            band([(u,radius-.016),(u+.009,radius+.009),(u+.024,radius+.009),(u+.028,radius-.024)],col[4])


def install(m):
    for s in ((-1,1) if PIPES[m.name][0] else (0,)):nozzle(m,s)
