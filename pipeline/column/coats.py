"""[FICTIONAL] Photo-derived layered coating maps for the tracked bodies.
See reference/fleet/SOURCES.txt for originals. No network reads at build time.
"""
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
from source import REF, ART


def photo(name, kind):
    im = Image.open(REF/'coats'/(name+'_'+kind+'_2k.jpg'))
    return np.asarray(im, 'f')/255.


def feather(x, width):
    return gaussian_filter(x, width, mode='wrap')


def norm(x):
    return (x-np.mean(x))/max(.0001, np.std(x))


def finish(path=ART):
    # Retain long stains from the exposed sheet. Sample broken, lighter paint
    # on top. Signed channel slopes read in a triplanar basis in chassis.gdshaderinc.
    blue, rust = 'green_metal_rust', 'rusty_metal_06'
    colour = photo(blue, 'diff')
    exposed = photo(rust, 'diff')
    rough = photo(blue, 'rough')
    rub = photo(rust, 'rough')
    low = photo(blue, 'disp')
    rough_cut = photo(rust, 'disp')
    peeled = np.clip(4.1*(colour[:, :, 0]-colour[:, :, 1]+.039)+1.62*(rough-.5), 0., 1.)
    ochre = np.clip(1.88*(exposed[:, :, 0]-exposed[:, :, 2])-.253, 0., 1.)
    pigment = .56*norm(colour[:, :, 1])+.32*norm(exposed[:, :, 2])+.22*norm(rub)
    worn = .498+.096*pigment+.039*norm(low)-.29*peeled
    mottle = .498+.115*norm(feather(ochre, 6.))-.034*norm(feather(low, 4.))
    mask = np.clip(mottle+.077*norm(rough_cut)+.32*peeled, .04, .98)
    slopes = (photo(blue, 'nor_gl')[:, :, :2]-.502)*2.54
    slopes += (photo(rust, 'nor_gl')[:, :, :2]-.502)*1.346
    v, u = np.gradient(feather(rough_cut+.4*low, .81))
    slopes -= 1.42*np.stack([u, -v], -1)
    plate = np.dstack([slopes+.502, worn, mask])
    data = np.clip(np.rint(255*plate), 0, 255).astype('uint8')
    Image.fromarray(data).save(path/'workshop.png', compress_level=7)


def pixel(path=ART):
    # Geometric blocks stay registered to the vehicle through steering.
    # Build a repeatable wrap with real mip levels for oblique views.
    rng = np.random.default_rng(3410)
    width = 64
    cells = np.zeros((width, width), 'f')
    for _ in range(545):
        x, y = rng.integers(0, width, 2)
        a, b = rng.integers(1, 7, 2)
        cells[np.ix_((np.arange(a)+x) % width, (np.arange(b)+y) % width)] += rng.normal()
    cells = norm(cells+.33*norm(feather(cells, 2.)))
    # Four swatches observed on the parade and museum photographs.
    swatches = np.array([[51, 59, 43], [94, 105, 62], [116, 124, 62], [159, 133, 94]], dtype='u1')
    painted = swatches[np.searchsorted([-.788, .008, .772], cells)]
    Image.fromarray(painted).resize((1024, 1024), Image.Resampling.NEAREST).save(path/'blocks.png')


def log_sheet(path=ART):
    from scipy.ndimage import map_coordinates
    # [FICTIONAL] Two cut faces below the repeating stem. Fit each
    # photographed silhouette radially and extend the last ring into the
    # gutter so mips do not pick up the matte in the original scans.
    source=REF/'coats'
    y,x=np.indices((512,512),dtype='f')-255.5
    theta=np.arctan2(y,x)
    radius=np.clip(np.hypot(x,y)/231.,0.,1.)
    faces=[]
    for key in ('TreeEnd002','TreeEnd003'):
        opacity=np.asarray(Image.open(source/(key+'_1K-JPG_Opacity.jpg')).convert('L'))
        image=np.asarray(Image.open(source/(key+'_1K-JPG_Color.jpg')).convert('RGB'))
        assert image.shape[:2]==opacity.shape==(1024,1024)
        phi=np.linspace(-np.pi,np.pi,1537)
        ray=np.arange(710)
        uv=np.stack((np.sin(phi),np.cos(phi)))[:,:,None]*ray+511.5
        silhouette=map_coordinates(opacity,uv,order=1,mode='constant')>220
        edge=gaussian_filter((silhouette*ray).max(axis=1).astype('f'),5.,mode='wrap')-11.
        assert edge.min()>310.
        sample=np.interp(theta,phi,edge)*radius
        plane=np.stack((np.sin(theta),np.cos(theta)))*sample+511.5
        cut=np.stack([map_coordinates(ch,plane,order=1) for ch in image.transpose(2,0,1)],axis=-1)
        faces.append(cut)
    bark=Image.open(source/'bark_brown_02_diff_1k.jpg').convert('RGB').transpose(Image.Transpose.TRANSPOSE)
    sheet=np.asarray(bark.resize((1024,512),Image.Resampling.LANCZOS))
    Image.fromarray(np.vstack([sheet,np.hstack(faces)])).save(path/'log.png')


if __name__ == '__main__':
    finish()
    pixel()
    log_sheet()
