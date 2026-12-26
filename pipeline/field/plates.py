"""[FICTIONAL] Build distance-filtered base/opacity and XY/roughness/AO arrays.

Use the published opacity maps, not the opaque JPGs embedded in the glTF.
Filtering in linear premultiplied light avoids dark outlines on the wire.
"""
import cv2 as cv
import numpy as np
from fetch import LIB, WORK, SOURCES

MATERIALS = [name for name in SOURCES if name != 'modular_chainlink_fence']
MATERIALS[13:13] = ['modular_chainlink_fence_posts', 'modular_chainlink_fence_wire']
OUT = WORK / 'plates'
cv.setNumThreads(3)


def image(prefix, tag, color=True):
    path = prefix.parent / (prefix.name + '_' + tag + '_2k.' + ('png' if tag == 'alpha' else 'jpg'))
    data = cv.imread(str(path), cv.IMREAD_UNCHANGED)
    if data is None:
        raise FileNotFoundError(path)
    if color:
        data = data[..., 2::-1]
    elif data.ndim == 3:
        data = data[..., 0]
    return data.astype('f') / np.iinfo(data.dtype).max


def shrink(data, size):
    return cv.resize(data, (size, size), interpolation=cv.INTER_AREA)


def octets(data):
    return np.rint(np.clip(data, 0, 1) * 255).astype('u1').tobytes()


def rgba(rgb, alpha):
    return octets(np.dstack((rgb, alpha)))


def build(slot, name):
    parent = 'modular_chainlink_fence' if name.startswith('modular_chainlink') else name
    prefix = LIB / parent / 'textures' / name
    color = image(prefix, 'diff')
    if name.endswith('_wire') or slot in range(6, 11):
        alpha = image(prefix, 'alpha', False)
    else:
        alpha = np.ones(color.shape[:-1], 'f')
    assert color.shape == (2048, 2048, 3)
    projected=None
    if name=='rock_face_02':
        from sandstone import plates
        projected=plates(color,image(prefix,'nor_gl'),image(prefix,'arm'))
        color=projected[0]
    coverage = (alpha > .47).mean()
    straight = np.maximum(color, .002) ** 2.2
    size = 2048
    with (OUT / ('paint%d.rgba' % slot)).open('wb') as stream:
        while True:
            a = alpha
            if 16 <= size < 2048 and coverage < .985:
                # Counter the disappearance of small shoots and chain links.
                cutoff = np.percentile(alpha, (1 - coverage) * 100)
                gain = np.clip(.47 / max(.05, cutoff), .89, 1.86)
                a = np.minimum(1., alpha * gain)
            stream.write(rgba(straight ** (1 / 2.2), a))
            if size == 1:
                break
            size //= 2
            w = alpha + .001
            straight = shrink(straight * w[..., None], size)
            alpha = shrink(alpha, size)
            straight /= (alpha + .001)[..., None]
    normal = 2 * image(prefix, 'nor_gl') - 1
    if (prefix.parent / (name + '_arm_2k.jpg')).exists():
        arm = image(prefix, 'arm')
        occlusion, rough = arm[..., 0], arm[..., 1]
    else:
        rough = image(prefix, 'rough', False)
        occlusion = np.ones_like(rough)
    if projected is not None:
        _,normal,rough,occlusion=projected
    # Length lost in the mip hierarchy becomes micro-roughness.
    with (OUT / ('detail%d.rgba' % slot)).open('wb') as stream:
        size = 1024
        while size:
            normal = shrink(normal, size)
            l = np.linalg.norm(normal, axis=-1)
            n = normal[..., :2] / np.maximum(l, .01)[..., None]
            rough, occlusion = shrink(rough, size), shrink(occlusion, size)
            gloss = np.sqrt(np.clip(rough ** 2 + .55 * np.maximum(0, 1-l), 0., 1.))
            stream.write(octets(np.dstack((.5 + n * .5, gloss, occlusion))))
            size //= 2
    print(slot, name, 'coverage %.3f' % coverage, flush=True)


if __name__ == '__main__':
    OUT.mkdir(parents=True, exist_ok=True)
    for i, material in enumerate(MATERIALS):
        build(i, material)
