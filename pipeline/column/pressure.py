"""[FICTIONAL] Recover the body deformation from the actual BC7 lookup mip.
Run tests/bodywork.gd and pipeline/column/siding.gd before this script.
"""
from pathlib import Path
import os
os.environ['OPENCV_IO_ENABLE_OPENEXR']='1'
import json
import cv2
import numpy as np
import damage

WORK=damage.ROOT/'.work'
damage.DATA=WORK/'cards/panels'
LOOKUP=np.fromfile(WORK/'creases-lod2.rgba','u1').reshape(16,128,128,4)

def sample(image,coord):
    u,v=np.clip(coord*128.-.5,0.,126.99999).T
    x=u.astype('i')
    y=v.astype('i')
    u,v=u-x,v-y
    return ((1.-u)*((1.-v)*image[y,x]+v*image[y+1,x])+
            u*((1.-v)*image[y,x+1]+v*image[y+1,x+1]))

def folds(p,state):
    result=np.zeros_like(p)
    for i,mark in enumerate(state['marks']):
        if not mark[3]: continue
        span=1.29*mark[3]
        delta=p-mark[:3]
        close=np.sum(delta**2,axis=1)<.5*span**2
        if not np.any(close): continue
        delta=delta[close]/span
        side=np.array([-1. if mark[0]<0 else 1.,np.clip((mark[1]-1.25)*.56,-.23,.62),mark[2]*.12])
        side/=np.linalg.norm(side)
        along=np.array([-side[2],0,side[0]])
        along/=np.linalg.norm(along)
        chart=delta@np.array([along,np.cross(along,side)]).T
        amplitude=(1.-damage.smooth(.149,.47,abs(delta@side)))*(np.sum(chart**2,axis=1)<=.25)
        tile=(int(state['seed']*17+.125)+i*5)&15
        channel=sample(LOOKUP[tile,:,:,0],chart+.5)
        result[close]+=side*((channel-128)/744.*span*amplitude)[:,None]
    result/=np.sqrt(1.+np.sum(result**2,axis=1,keepdims=True)*6.)
    if state['loss']>=.999: result+=sag(p,state)
    return result

def sag(p,state):
    """[FICTIONAL] Two local rail creases and one fold at the cab."""
    x,y,z=p.T
    seed=state['seed']
    marks=state['marks']
    cab=state['cab']
    bias,skew=np.sin(seed*1.72),np.cos(seed*3.36)
    high=damage.smooth(.18,2.43,y)
    edge=damage.smooth(.54,1.15,abs(x))
    seam=z-marks[0][2]+.18*(y-1.4)+.18*skew*x
    other=z-marks[3][2]-.25*(y-1.4)-.28*bias*x
    bend=np.maximum(0.,1.-abs(seam)*1.47)*(.131+.029*bias)+.082*np.maximum(0.,1.-abs(other)*2.14)
    settle=.071+.021*x*bias+.036*np.clip(z*.44,-1.,1.)*skew
    d=np.stack([(.028*skew-.56*np.sign(x)*edge*bend)*high,
                -high*(settle+bend),.036*high*bias*edge],axis=1)
    top=damage.smooth(cab[1]-.71,cab[1]+.35,y)
    bias=np.sin(seed*2.05)
    side=damage.smooth(.32,.91,abs(x))
    local=z-cab[2]
    crease=abs(local+.268*x+.29*bias)
    pinch=1.-damage.smooth(.014,.243,crease)
    crush=top*(1.-damage.smooth(.045,1.24,crease))
    pull=top*(1.-damage.smooth(1.1,1.85,abs(local)))
    d[:,0]-=np.sign(x)*side*(.084*crush+.059*pinch*top)
    d[:,1]+=-.165*crush-.065*pinch*top+.018*side*pull*bias
    d[:,2]+=.063*pull*(.46*np.sign(x)+.54*bias)
    return d

def template(shader):
    before=Path(__file__).with_name('creases.osl').read_text(encoding='utf-8-sig')
    window=Path(__file__).with_name('window.osl').read_text(encoding='utf-8-sig')
    wheel=Path(__file__).with_name('wheel.osl').read_text(encoding='utf-8-sig')
    a=shader.index('        if (pane && UV0')
    b=shader.index('    Pigment=albedo;',a)
    shader=shader[:a]+"""        if (pane) {
            vehicle_window(Windows,floor(255.*WindowID+.5),Tint,UV0,A0,A1,A2,A3,
                W0,W1,W2,W3,Seed,Loss,albedo,roughness,Height);
        }
    }
"""+shader[b:]
    shader=shader.replace('shader Studie(',window+wheel+'''shader Coating(
    float Tyre=0.,float WheelAge=0.,color Enamel=color(.18),string Trees="",
    string Windows="",float WindowID=1.,
    string Layer0="",string Layer1="",string Layer2="",string Layer3="",
    float Rigid=0.,
    vector ToEye=vector(1.,0.,0.), vector Triangle=vector(1.,0.,0.),
    output normal Folded=N,''')
    shader=shader.replace('    vector w=vector(pow(','''
    if (Tyre>.5) {
        dry_wheel(Local,Tint,Enamel,WheelAge,Loss,Detail,Pigment,Roughness,Metal,Height);
        Folded=N;
        return;
    }
    vector w=vector(pow(''')
    shader=shader.replace('        Height=.5;', '''        Height=.5;
        vector view=normalize(ToEye);
        vector sky=reflect(-view,N);
        color branches=texture(Trees,sky[0]*.78+sky[1]*.63+.087*Local[0]+.07*Local[2],
                                .495-.605*sky[2],"wrap","periodic");
        float edge=pow(1.-clamp(dot(view,N),0.,1.),4.);
        float sealing=smoothstep(.024,.068,min(min(UV0[0],1.-UV0[0]),min(mod(UV0[1],1.),1.-mod(UV0[1],1.))));
        float haze=clamp(.65-UV0[1]*.27,.0,.55);
        albedo=mix(color(.012,.012,.01),albedo*(.61+.52*haze)+branches*(.078+.27*edge),sealing);''')
    body="""
    Folded=N;
    if (loss>0. && !pane && Rigid<.5) {
        vector axis=normalize(Facing);
        if (dot(studio_axis(axis),vector(N))<0.) axis=-axis;
        vector roll=vector(0.);
        float wornout=0.;
        float depth=0.;
        read_panel(Local,axis,A0,W0,Layer0,roll,wornout,depth);
        read_panel(Local,axis,A1,W1,Layer1,roll,wornout,depth);
        read_panel(Local,axis,A2,W2,Layer2,roll,wornout,depth);
        read_panel(Local,axis,A3,W3,Layer3,roll,wornout,depth);
        roll-=axis*dot(axis,roll);
        float dull=smoothstep(.76,.998,loss);
        vector axis_view=normalize(ToEye);
        vector sheet=normalize(Triangle);
        if (dot(sheet,axis_view)<0.) sheet=-sheet;
        vector turned=normalize(vector(N)-studio_axis(roll)*(.94-.33*dull));
        float diff=smoothstep(.047,.43,dot(turned,sheet))*smoothstep(.017,.136,dot(turned,axis_view));
        vector surface_n=normalize(sheet+.08*axis_view);
        Folded=normal(normalize(mix(surface_n,turned,diff)));
        if (wornout>.012) {
            float bare=smoothstep(.46,.823,wornout);
            float worn=smoothstep(.038,.406,wornout);
            float heat=dull*smoothstep(.26,.83,grit+.31*depth);
            color primer=mix(color(.253,.219,.163),color(.419,.419,.391),grit);
            color metal=mix(color(.148,.147,.137),color(.384,.387,.382),grit);
            color finish=mix(primer,metal,bare);
            finish=mix(finish,color(.142,.061,.029),heat*.85);
            finish*=1.-.48*depth;
            albedo=mix(albedo,finish,worn*(.93-.39*dull));
            roughness=mix(roughness,.74-.431*bare+.09*grit+.13*heat,worn);
            metallic=mix(metallic,.068+.86*bare*(1.-.78*heat),worn);
        }
    }
"""
    return before+shader.replace('    Pigment=albedo;',body+'    Pigment=albedo;')

if __name__=='__main__':
    cv2.setNumThreads(1)
    damage.compile_fields(template)
    data=damage.DATA
    trees=cv2.imread(str(damage.DIR/'treeline.png'),cv2.IMREAD_COLOR).astype('f')/255.
    linear=np.where(trees<.04045,trees/12.92,((trees+.055)/1.055)**2.4)
    assert cv2.imwrite(str(data/'Trees.exr'),linear)
    glass=np.fromfile(WORK/'cab-lights.rgba','u1').reshape(16,512,512,4)
    for i,slot in enumerate(glass):
        assert cv2.imwrite(str(data/f'Pane{i:02d}.exr'),slot[:,:,[2,1,0,3]].astype('f')/255.)
    textures=np.fromfile(WORK/'creases.rgba','u1').reshape(16,512,512,4)
    for i,slot in enumerate(textures):
        assert cv2.imwrite(str(data/f'Fold{i:02d}.exr'),slot[:,:,[2,1,0,3]].astype('f')/255.)
    for k,state in enumerate(json.loads((data/'pose.json').read_text())):
        damage.batch(k,state,folds)
