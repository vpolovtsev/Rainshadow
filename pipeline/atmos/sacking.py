# [FICTIONAL] Short, separated cloth and weight contacts for the room crews.
"""Edit a camera track from DVIDS 527131 for field playback."""
from hashlib import sha256

import numpy as np
from mix import ROOT, RATE, band, export, fade, read

MASTER = ROOT/'reference/people/original/527131.mp4'
DIGEST = 'a2b340ea30d9c4436ada5c7b9660abca661469345d33dfaf781ebeb94f34f855'


def render(source=MASTER):
    if sha256(source.read_bytes()).hexdigest() != DIGEST:
        raise ValueError('Check camera master against reference/people/SOURCES.txt')
    field = read(source, start=26., length=10.5)

    def cut(at, length, low, high, tail):
        start = round((at-26.)*RATE)
        raw = field[start:start+round(length*RATE)]
        clean = band(np.array(raw, dtype='d'), low, high)
        return fade(clean, .012, tail)

    for i, (touch, cloth) in enumerate([(35.411, 34.567), (30.896, 30.542)]):
        body = cut(touch, .384, 51, 835, .26)
        tick = cut(cloth, .384, 432, 9260, .212)
        body /= max(.001, np.max(np.abs(body)))
        tick /= max(.001, np.max(np.abs(tick)))
        export('sack%d'%i, body+.47*tick)
    for i, pull in enumerate([35.712, 27.443]):
        rub = cut(pull, .364, 538, 8360, .143)
        export('sacking%d'%i, rub)


if __name__ == '__main__':
    render()
