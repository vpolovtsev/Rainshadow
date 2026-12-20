# [FICTIONAL] Location recording edited for the game's outdoor sound mix.
"""Rebuild three mono reports from the cited DVIDS camera track."""
from hashlib import sha256

import numpy as np
from mix import ROOT, RATE, read, fade, band, export

SOURCE = ROOT/'reference/people/original/886127.mp4'
FINGERPRINT = '12a90e22ca330a20400d34a835e29db9f79e7ba15dfb2ea46e7f36e2277f42a6'


def render():
    if sha256(SOURCE.read_bytes()).hexdigest() != FINGERPRINT:
        raise ValueError('Use the 1920 by 1080 original listed in reference/people/SOURCES.txt')
    track = read(SOURCE)
    for k, (start, seconds) in enumerate([(23.261, .596), (27.879, .633), (30.279, .682)]):
        # Preserve the original attack and short return. Clean the wind,
        # lift the quiet end of each take and leave space for nearby voices.
        a = round(RATE*start)
        clip = band(track[a:a+round(RATE*seconds)], 64, 12600)
        body = band(clip, 104, 790)
        t = np.arange(len(clip))/RATE
        level = 1. + 2.3*np.minimum(t/.194, 1.)
        cut = np.tanh((clip+.41*body)*level*.91)
        export('snap%d'%k, fade(cut, .0021, .127))


if __name__ == '__main__':
    render()
