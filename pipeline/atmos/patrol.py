"""[FICTIONAL] Two continuous engine layers and three single reports.

Run with python -B pipeline/atmos/patrol.py after copying the two local
DVIDS masters listed in reference/patrol/SOURCES.txt. The location tracks
were recorded with other vehicles nearby. These are sound design sources,
not isolated recordings for each of the four models.
"""
from hashlib import sha256
import numpy as np
from scipy import ndimage

from mix import ROOT, RATE, read, fade, band, norm, master, export


def location(number, digest):
    path=ROOT/'reference/patrol/original'/f'{number}.mp4'
    if sha256(path.read_bytes()).hexdigest()!=digest:
        raise ValueError(f'Check {path.name} against reference/patrol/SOURCES.txt')
    return read(path).astype(float)


def motor():
    track=location(90450,'a3410d0c473da7726dea8198957bb0315c9a498baac6b61cbf6a4c3eb991acc6')
    # Trace the fundamental through engine speed, camera approach and
    # departure. Flatten the pass before adding speed back in the game.
    clock=[42.96,43.57,44.43,45.17,45.8,46.48,47.33,47.81,48.35,48.85,
           49.27,49.86,50.2,50.76,51.33,51.78,52.06,52.44,52.98,53.38]
    hz=[66.5,66.8,65.5,64.3,64.3,67.2,66.9,68.,71.,75.,75.7,76.,77.,
        85.,92.,92.7,90.,94.4,98.,97.]
    # Use non-overlapping edits of the quieter approach and close pass.
    for label,first,last,tone,upper,overlap in [
        ('patrol_low',42.97,47.844,59.,3260,.786),
        ('patrol_high',47.872,53.358,81.,6680,.813)]:
        a,b=round(first*RATE),round(last*RATE)
        freq=np.interp(np.arange(a,b)/RATE,clock,hz)
        phase=np.cumsum(freq/tone)
        x=np.interp(np.arange(phase[-1]),phase,track[a:b])
        # Compensate for the microphone distance, retaining individual
        # pulses and the changing balance between air and low harmonics.
        x=band(x,38,upper)
        power=ndimage.uniform_filter1d(x*x,size=round(RATE*.439))
        x=norm(x/np.maximum(.029,np.sqrt(power)))
        bottom=norm(band(x,42,266))
        body=norm(band(x,158,647))
        y=.65*x+.53*bottom+.18*body
        master(label,np.tanh(y*.43),overlap)


def reports():
    track=location(926492,'7d3d75c26ebb3dc7b47d13b7768f16ea864354d6750a03596f616b6af1699d45')
    for i,(strike,field,delay) in enumerate([
            (110.050375,212.091,.062),
            (204.04575,208.808,.087),
            (215.19875,215.537,.069)]):
        # Isolate a single attack. Reintroduce a much softer piece of the
        # open-air tail, stopping before the next call from the range.
        a=round((strike-.004)*RATE)
        start=band(track[a:a+round(.104*RATE)],51,12980)
        impact=band(start,57,471)
        attack=fade(np.tanh((start+.789*impact)*1.328),.002,.028)
        b=round(field*RATE)
        tail=band(track[b:b+round(.452*RATE)],69,6930)
        tail=fade(np.tanh(tail*1.66),.053,.158)
        length=round(.571*RATE)
        y=np.zeros(length)
        y[:len(attack)]=attack
        offset=round(delay*RATE)
        y[offset:offset+len(tail)]+=.306*tail
        export(f'roof{i}',y)


if __name__=='__main__':
    motor()
    reports()
