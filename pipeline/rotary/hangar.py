"""[FICTIONAL] Split the downloaded shells into art materials and moving joints."""
import numpy as np
from airframes import (Frame, pieces, PANES, ROTATING, LIBRARY, TAIL, RIM,
                       PIT, FRAME, BRIGHT, rgb, RUBBER, CASTING, PRISM, LENS)

# These are material indices on credited GLBs in reference/rotary. Keep
# exterior paint separate from wheel rubber, interior and machined trim.
TRIM={
    'apache':{2:'41403b',3:'393937',6:'525148',7:'999586',17:'343333',22:'4c4c47',27:'656052'},
    'cobra': {2:'a4a093',3:'312f2a',4:'686043',25:'263835',26:'253226',5:'4c4a42',6:'595858',7:'54514c',8:'424341',9:'505050',10:'252421',
        21:'5d5951',22:'aca99e',23:'862b1d',24:'3c3327',27:'373739',28:'c4882b',
        29:'615843',31:'aba491',33:'982d24',34:'343331',35:'b47b26',
        36:'4a4a47',37:'3a372c',39:'212220',44:'766037',45:'353537',47:'594e33',
        48:'333432',50:'1b1c1e',51:'655f58'},
    'hind':{4:'444743',8:'565040',9:'433c32',10:'46463e',13:'555856',
        14:'53554f',15:'424442',18:'71736e',19:'ccc9c0',22:'47483e',24:'c63521',
        25:'98968b',26:'af7125',27:'79766d',30:'44463d',34:'363632',
        35:'32302a',36:'625d56',37:'666962',40:'585453',42:'7a746c',54:'a72f23',55:'236a41'},
}


def fit(name,library=LIBRARY):
    import booths, transmission
    frame=donors(name,library)
    booths.fit(frame)
    transmission.detail(frame)
    return frame


def donors(name,library=LIBRARY):
    if name=='storm':
        from changhe import build
        return build()
    frame=Frame(name)
    colours={slot:rgb(v) for slot,v in TRIM[name].items()}
    for i,p,_ in pieces(name,library):
        if i in PANES[name]:
            frame.glass.donor(p,LENS,PRISM)
            continue
        if i in ROTATING[name] or i in TAIL[name]:
            if name=='cobra' and i in ROTATING[name]:
                p.position[:,1]-=.297
            joint=frame.hub if i in ROTATING[name] else frame.tail
            joint.donor(p,colours.get(p.material,RIM),CASTING)
            continue
        if name=='apache' and (92<=i<=110 or i==153):
            frame.cabin.donor(p,PIT*(1.41 if i in (108,109) else .872))
            continue
        if name=='cobra':
            if p.material==40:
                frame.cabin.donor(p,PIT)
                continue
            if len(p.faces)>290 and np.ptp(p.position,axis=0).max()<.195:
                from metalwork import pod
                lo,hi=p.position.min(0),p.position.max(0)
                pod(frame.cabin,(lo+hi)*.5,(hi-lo)*.5,
                    colours.get(p.material,RIM),n=8,steps=4)
                continue
        c=colours.get(p.material)
        if c is not None:
            frame.trim.donor(p,c,CASTING)
            continue
        frame.skin.donor(p,np.ones(3))
    import seals
    seals.finish(frame)
    if name=='cobra':
        import tehran
        tehran.fit(frame)
    if name=='apache':
        import longbow
        longbow.fit(frame,library)
    if name=='hind':
        import krokodil
        krokodil.fit(frame,library)
    return frame
