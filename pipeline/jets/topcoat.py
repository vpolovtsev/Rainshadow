"""[FICTIONAL] Airframe paint mixed in body space and held in the bind pose."""
from airchart import *
from pigment import Lacquer,mix,smooth,gaussian
from rivets import DIMS
from turbine import PIPES

PAINT={
    'falcon':[152,159,163],
    'chengdu':[153,163,169],
    'flanker':[123,161,185],
    'phantom':[196,166,123]
}


class Coat(Lacquer):
    def __init__(self,name):
        self.name=name
        self.rng=np.random.default_rng(60857+NAMES.index(name)*366)
        self.volumes=self.rng.normal(size=(6,56,56,56)).astype('f')

    def color(self,x,y,z,index):
        h,w=x.shape
        grid=tuple(a[::3,::3] for a in (x,y,z))
        def cloud(scale,layer):
            return cv2.resize(self.sample(grid,scale,layer),(w,h),interpolation=cv2.INTER_CUBIC)
        motif=cloud(.494,0)
        mottling=cloud(1.19,1)
        patches=cloud(3.17,2)
        grit=cloud(8.541,3)
        fleck=cloud(21.,4)
        secondary=cloud(.54,5)
        large=motif+.193*mottling+.041*patches+.027*grit
        small=mottling*.586+patches*.36+grit*.24+fleck*.209
        pigment=np.full((h,w,3),PAINT[self.name],'f')
        nose,fore,aft,root,end,fin,tip=DIMS[self.name]
        a=abs(x)
        bare=np.zeros((h,w),'f')
        radome=z-nose+grit*.004
        if self.name=='falcon':
            top=smooth(y,.077,.132) if index!=2 else np.ones_like(y)
            wing=smooth(a,.46,.77)*smooth(y,-.106,.071) if index<4 else .0
            line=smooth(z-.278*y+.327*abs(x),-3.02,-2.943)
            shade=np.maximum(top,wing)*line
            mix(pigment,shade,[91,101,111])
            mix(pigment,smooth(y,.911,.987),[133,143,150])
            mix(pigment,smooth(y,-.198,-.36),[171,175,171])
            mix(pigment,smooth(y,.267,.37)*smooth(z,-3.256,-3.364),[78,85,91])
            mix(pigment,smooth(radome,.0,-.022),[114,120,120])
            mix(pigment,smooth(y,3.121,3.14),[68,75,84])
            # Tanks below the wing, subdued radome and thin reinforcing rim.
            mix(pigment,smooth(a,1.329,1.491)*smooth(y,-.327,-.353),[158,164,162])
            mix(pigment,smooth(abs(radome),.014,.007),[66,66,64])
            bare=smooth(z,5.378,5.427)*smooth(a,.694,.55)*smooth(y,.456,.377)
        elif self.name=='chengdu':
            top=smooth(y,-.345,-.187) if index!=2 else np.ones_like(y)
            mix(pigment,top*.594,[133,144,155])
            mix(pigment,smooth(y,-.654,-.78)*.584,[184,190,188])
            mix(pigment,smooth(y,.196,.411)*smooth(z,-4.895,-5.16),[99,106,109])
            mix(pigment,smooth(radome,.0,-.018),[80,85,87])
            mix(pigment,smooth(y,3.114,3.152),[80,89,94])
            mix(pigment,smooth(y,.67,1.174)*smooth(z,7.341,7.411),[113,118,122])
            bare=smooth(z,5.521,5.614)*smooth(a,.719,.634)*smooth(y,.763,.641)
        elif self.name=='flanker':
            # Wrapped blue-grey fields, pale belly and contrasting aerial
            # covers. Keep the leading edges and exhaust decks unpainted.
            mix(pigment,smooth(large,-.199,-.33),[86,119,150])
            mix(pigment,smooth(secondary+.164*small,.447,.542),[166,186,194])
            side=np.interp(z,[-11.,-6.,-3.91,-1.67,1.,6.94,11.],
                           [-.507,-.358,-.143,-.061,.015,-.086,-.003]).astype('f')
            lower=smooth(y-side-.031*mottling,-.035,-.119)
            if index==3:lower=np.maximum(lower,smooth(a,1.892,2.241))
            if index==2:lower*=smooth(a,2.329,1.543)
            mix(pigment,lower,[157,188,202])
            mix(pigment,smooth(radome,.023,-.004),[204,201,180])
            mix(pigment,smooth(y,2.982,3.007),[212,208,191])
            mix(pigment,smooth(z,9.611,9.673),[185,189,182])
            bare=smooth(z,4.732+abs(a-1.156)*.68,4.781+abs(a-1.156)*.68)
            bare*=smooth(abs(a-1.156),.716,.627)*smooth(y,.387,.233)
        else:
            # Large three-colour patches continue under the cheek intakes.
            mix(pigment,smooth(large,.181,.273),[125,86,59])
            mix(pigment,smooth(secondary-.189*large+.053*small,.197,.297),[83,91,71])
            seam=np.interp(z,[-9.,-6.,-4.,-2.61,2.45,4.158,6.428,8.],
                           [-.732,-.683,-.699,-.588,-.426,-.236,.162,.421]).astype('f')
            low=smooth(y-seam+.029*patches,.039,-.027)
            if index==2:low*=smooth(a,1.891,1.271)
            if index==3:low=np.maximum(low,smooth(a,1.235,1.424)*smooth(z,5.087,4.491))
            mix(pigment,low,[179,181,169])
            mix(pigment,smooth(radome,.035,-.032),[41,42,41])
            mix(pigment,smooth(y,.144,.382)*smooth(z,-5.596,-6.21),[52,55,46])
            bare=smooth(z,4.122,4.189)*smooth(y,.436,.267)*smooth(a,1.303,1.139)
        # Deliberately small value changes across unpainted hot metal.
        heat=np.sin(z*13.51+y*.481+grit*.044)*6.+np.cos(z*24.918)*3.
        value=108.+heat+small*4.73
        hot=np.stack((value+4.*secondary,value,value+.81*heat),axis=2)
        mix(pigment,bare,hot)
        pigment+=(2.81*small+2.14*secondary+1.17*patches)[...,None]
        return pigment,small,bare

    def exhaust(self,x,y,z):
        p,h,start,end,r,n=PIPES[self.name]
        a=np.sqrt((abs(x)-p)**2+(y-h)**2)
        shadow=gaussian(a-r,z-start,.283,1.293)
        if self.name=='phantom':
            shadow+=smooth(z,end-1.56,end)*smooth(y,.491,-.164)*smooth(abs(x),1.41,.57)
        return shadow.clip(0.,1.)
