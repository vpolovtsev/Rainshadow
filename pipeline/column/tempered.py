"""[FICTIONAL] Dented, pitted steel for the close wreck pass.
Original CC0 photography and channel details in reference/loss/SOURCES.txt.
"""
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

from source import ART, ROOT


def metal(originals=ROOT/'reference/loss/materials', out=ART):
    def read(a, channel):
        name = originals/(a+'_'+channel+'_2k.jpg')
        data = np.asarray(Image.open(name),'f')/255.
        assert data.shape[:2] == (2048,2048)
        if channel in ('disp','rough') and data.ndim==3:
            data = data[:,:,0]
        return data
    def low(a,r):
        return gaussian_filter(a,r,mode='wrap')
    def unit(a):
        return np.clip((a-a.mean()) / max(a.std(),.001),-3.,3.)
    coarse = 'rust_coarse_01'
    plate = 'metal_plate_02'
    flakes = 'rusty_metal_04'
    colour = read(flakes,'diff')
    pale = unit(colour[:,:,2]-.631*colour[:,:,0])
    shade = unit(read(plate,'diff')[:,:,0])
    skin = unit(read(coarse,'diff')[:,:,0])
    pitted = unit(read(plate,'disp'))
    worn = unit(read(coarse,'disp'))
    chips = unit(read(flakes,'disp'))
    # Keep deep speckles of the coarse iron underneath larger flaked islands.
    # Temper the straight seams on the plate by discarding the lowest band.
    bare = np.clip(.523+.341*pale+.036*skin+.041*chips,.0,1.)
    grit = unit(.441*unit(read(plate,'rough'))-.453*shade+.287*worn+.303*skin)
    rough = .41*unit(read(flakes,'rough'))+.29*unit(read(coarse,'rough'))
    high = shade-low(shade,4.1)
    film = unit(.481*skin+.382*high+.432*grit+.187*pitted+.21*chips)
    patch = .479+.128*film-.071*rough+.047*low(grit,3.3)
    # Two local slopes, fine iron and oxide masks. They use the same
    # registered coordinates on the intact body, sleeves and loose parts.
    slope = np.zeros((2048,2048,2),'f')
    for a,weight in [(plate,1.144),(coarse,1.218),(flakes,1.352)]:
        slope += (read(a,'nor_gl')[:,:,:2]-.5)*weight
    dy,dx = np.gradient(low(bare+.043*worn+.043*chips,.96))
    slope -= .852*np.stack([dx,-dy],axis=-1)
    tex = np.dstack([.502+slope, patch, bare])
    data = np.clip(np.rint(tex*255.),0,255).astype('uint8')
    Image.fromarray(data).save(out/'tempered.png',compress_level=7)


if __name__ == '__main__':
    metal()
