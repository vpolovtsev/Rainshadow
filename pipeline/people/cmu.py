"""Read the calibrated Vicon ASF/AMC pair, recovering markers in metres, +Z forward."""
from collections import defaultdict
import re
import numpy as np
from scipy.spatial.transform import Rotation
from scipy.ndimage import gaussian_filter1d
from rig import ORIGINAL


def xyz(a):
    return Rotation.from_euler('xyz', a, degrees=True).as_matrix()


def apply(rot, vec):
    return (rot @ np.asarray(vec)[..., None])[..., 0]


def read(take):
    subject = take.split('_')[0]
    text = (ORIGINAL / (subject+'.asf')).read_text()
    unit = .0254 / float(text.split(':units')[1].split('length')[1].split()[0])
    hierarchy = text.split(':hierarchy')[1].split('begin')[1].split('end')[0]
    parents = {}
    for line in hierarchy.splitlines():
        words = line.split()
        for child in words[1:]:
            parents[child] = words[0]
    dims = {}
    for data in text.split(':bonedata')[1].split(':hierarchy')[0].split('begin')[1:]:
        fields = {m[1]: m[2].split() for m in re.finditer(r'(?m)^\s*(\w+) +([^\n]+)', data)}
        offset = np.array(fields['direction'], float) * float(fields['length'][0]) * unit
        axis = xyz(np.array(fields['axis'][:3], float))
        dims[fields['name'][0]] = offset, axis, fields.get('dof', [])
    channels = defaultdict(list)
    for line in (ORIGINAL / (take+'.amc')).read_text().splitlines():
        if line and line[0].isalpha():
            name, *values = line.split()
            channels[name].append(values)
    raw = np.array(channels['root'], float)
    pos = {'root': raw[:, :3] * unit}
    ori = {'root': xyz(raw[:, 3:])}
    for name, parent in parents.items():
        offset, axis, dof = dims[name]
        if dof:
            angles = np.zeros((len(raw), 3))
            angles[:, ['xyz'.index(ch[1]) for ch in dof]] = np.array(channels[name], float)
            ori[name] = ori[parent] @ axis @ xyz(angles) @ axis.T
        else:
            ori[name] = ori[parent]
        pos[name] = pos[parent] + apply(ori[name], offset)
    return {k: gaussian_filter1d(v, 1.8, axis=0) for k, v in pos.items()}, ori
