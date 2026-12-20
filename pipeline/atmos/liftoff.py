"""[FICTIONAL] Two exterior cues from separate takes in DVIDS 698988.

The camera changes its gain during each pass. Restore the attack and soften
the upper mids while keeping the short reflected tail of the recording.
The credited source and exact master are in reference/carriers/SOURCES.txt.
"""
from hashlib import sha256
import numpy as np
from mix import ROOT, RATE, read, fade, band, export

MASTER = ROOT/'reference/carriers/original/698988.mp4'
SHA = '2a610999fd897d88db74b4e89534f9aa9600758be87680aa82d838dc10d64b52'


def render():
    if sha256(MASTER.read_bytes()).hexdigest() != SHA:
        raise ValueError('Use the 1024 by 576 camera master in the source list')
    field = read(MASTER)
    for i,(start,span) in enumerate([(1.482,3.34),(45.569,3.13)]):
        a = round(start*RATE)
        y = np.asarray(field[a:a+round(span*RATE)], dtype='d')
        sub = band(y,41,288)
        wash = band(y,59,11800)
        bark = band(y,1480,7490)
        t = np.arange(len(y))/RATE
        # Let the camera's sharp leading sound through. Leave room for
        # another cue and the motor under the lower and more distant echo.
        gain = np.interp(t,[0,.07,.28,.56,1.05,1.62,2.36,span],
                           [1.,1.,.746,.646,.511,.337,.299,.171])
        body = (wash+.69*sub-.237*bark)*gain
        export('liftoff%d'%i,fade(body,.006,.702))


if __name__ == '__main__':
    render()
