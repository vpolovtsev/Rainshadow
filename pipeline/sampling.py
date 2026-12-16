"""[FICTIONAL] Compare camera shimmer on a held field, using uncompressed crops.
Requires NumPy and OpenCV. All distances and profiles refer to game art.
"""
import argparse
import json
from pathlib import Path

import cv2
import numpy as np

MODES = ('edges', 'temporal', 'fidelity')


def sample(root, name):
    spec = json.loads((root / (name + '.json')).read_text(encoding='utf-8'))
    hold, w, h, f = (spec[k] for k in ('hold', 'width', 'height', 'focal'))
    basis = np.array(spec['frames'], dtype='f8').reshape(-1, 3, 3)
    source = root / (name + '.rgb')
    if not 3 <= hold < len(basis)-3 or source.stat().st_size != len(basis)*h*w*3:
        raise ValueError(f'Incomplete view {name}')
    # Unit-length view rays in the actual game lens. The image crop was
    # centred and Y grows down. The field and camera eye remain fixed.
    lens = np.array([[f, 0, (w-1)*.5], [0, -f, (h-1)*.5], [0, 0, 1.]])
    rays = basis[0] @ np.linalg.inv(lens)
    data = np.memmap(source, dtype=np.uint8, mode='r', shape=(len(basis),h,w,3))
    pairs, change, edges = [], [], []
    recent = []
    margin = max(12, len(basis))
    trim = (slice(margin,-margin),)*2
    for i, view in enumerate(data):
        # Display-referred luma. Use the same interpolation for all three
        # modes, away from the outermost pixels. Reject a broken survey.
        H = lens @ basis[i].T @ rays
        delta = H @ [w*.5,h*.5,1]
        if abs(delta[0]/delta[2]-w*.5) > margin-3:
            raise ValueError('Camera pan left the measured area')
        raw = cv2.cvtColor(view, cv2.COLOR_RGB2GRAY).astype('f4')
        stable = cv2.warpPerspective(raw, H, (w,h),
            flags=cv2.INTER_CUBIC | cv2.WARP_INVERSE_MAP)[trim]
        if i == hold-1 and np.std(stable) < 3:
            raise ValueError('Blank image')
        edges.append(np.mean(np.abs(cv2.Sobel(raw[trim], cv2.CV_32F, 1, 0, scale=.125))))
        if recent:
            pairs.append(np.mean(np.abs(stable-recent[-1])))
        if len(recent) == 2:
            d = (stable+recent[0])*.5 - recent[1]
            change.append(np.sqrt(np.mean(d*d)))
            recent.pop(0)
        recent.append(stable)
    moved = np.linalg.inv(lens) @ (lens @ basis[-1].T @ rays @ np.array([w*.5,h*.5,1]))
    if abs(moved[0]*f) < 1:
        raise ValueError('Missing camera rotation')
    # Mean adjacent-image residual in the still, motion-compensated MAE
    # and temporal curvature in motion. Edge slope uses the native samples
    # before alignment so a blur-only improvement can also be seen.
    return np.array([np.mean(pairs[:hold-1]), np.mean(pairs[hold:]),
                     np.mean(change[hold:]), np.mean(edges[:hold]), np.mean(edges[hold:])]),basis


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('capture', type=Path)
    args = parser.parse_args()
    cv2.setNumThreads(2)
    print('card / still MAE / aligned pan MAE / pan flicker / still slope / moving slope')
    for card in ('roof','field'):
        if card=='field' and not (args.capture/'edges-field.json').exists():
            continue
        first = None
        for label in MODES:
            name = f'{label}-{card}'
            result,poses = sample(args.capture, name)
            if first is None:
                first = poses
            elif not np.allclose(poses,first,rtol=0.,atol=1.e-5):
                raise ValueError('Selected cameras do not match')
            print(name, ' '.join('%.4f'%v for v in result), flush=True)


if __name__ == '__main__':
    main()
