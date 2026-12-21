"""[FICTIONAL] Field recordings edited for the four rotorcraft.

Run with python -B pipeline/atmos/rotors.py. Source authors, license links
and modifications are in reference/rotary/SOURCES.txt. Use the masters
there, never a lossy copy of a release clip. No speech or music is used.
"""
from hashlib import sha256
import numpy as np
from scipy import ndimage, signal
from mix import ROOT, RATE, read, master, norm, band

ORIGINAL=ROOT/'reference/rotary/original'
MASTER={
    'ila.ogv':'260a51fea0b7fb5abd18c0ce9f4d0221e901d79157cd4c64d27a79c65c4b1eb2',
    '847453.mp4':'6d1c23089051d584194cbb1d7d2cc79a20d30f86632f20f4fe6e60629ef23431',
    '832420.mp4':'e64c123161239420c8da9a0ede3f40633a053e5aebc7e9d0c07853c9d0dc26e3',
    '154053.mp4':'c49e5d841101e27c055879c6493c7b9284eb6d3d75c5cd462277889bb8ea07e0'
}


def take(key,start,end):
    src=ORIGINAL/key
    with src.open('rb') as f:
        result=sha256()
        while block:=f.read(524288):
            result.update(block)
    if result.hexdigest()!=MASTER[key]:
        raise ValueError(src.name)
    return read(src,start,end-start).astype(float)


def bed(x,window=.423):
    power=ndimage.uniform_filter1d(x*x,size=round(RATE*window))
    return x/np.maximum(.018,np.sqrt(power))


def fix_rate(x,clock,relative):
    # Compensate for part of the shift as the camera is passed. A second
    # Doppler cue is added in the game, relative to the current listener.
    step=np.interp(np.arange(len(x))/RATE,clock,relative)
    address=np.cumsum(step)
    return np.interp(np.arange(address[-1]),address,x)


def repeat(label,x,overlap=.817):
    # Within the chosen cut find a join where the low pulses agree.
    # This avoids a regular hole in the rotor beat on every circuit.
    n=int(RATE*overlap)
    wiggle=round(RATE*.162)
    low=norm(band(x,42,258))
    ref=low[:n]*np.hanning(n)
    compare=signal.correlate(low[-n-wiggle:],ref,mode='valid',method='fft')
    best=int(compare.argmax())
    x=x[:len(x)-wiggle+best]
    master(label,np.tanh(x*.389),n/RATE)


def air():
    # The two DVIDS Apache shots supply engine whine and moving blades.
    # Tilt the first bed up so the low pulses can spin up separately.
    idle=take('832420.mp4',22.912,28.071)
    turbine=.563*norm(band(idle,376,5910))+.384*norm(band(idle,932,2815))+.146*norm(band(idle,323,847))
    repeat('shaft',bed(turbine,.618),.983)
    fly=take('847453.mp4',51.98,59.87)
    flat=fix_rate(fly,[.0,2.35,5.8,7.89],[1.,1.003,1.002,1.012])
    low=bed(band(flat,42,353))
    air=bed(band(flat,179,5604))
    repeat('blade0',.737*low+.551*air,.846)
    # Related AH-1W ship-board pass for the older Cobra artwork. Remove
    # persistent deck rumble and weight the pulse over the whistling air.
    deck=take('154053.mp4',201.683,208.56)
    thump=bed(band(deck,55,271),.647)
    face=bed(band(deck,182,1037),.563)
    rush=bed(band(deck,875,6170),.691)
    repeat('blade3',.627*thump+.617*face+.281*rush,.957)
    # LEJ.approach/dvldi, CC BY 3.0. The announcers are outside this cut.
    # Use the approaching half, before the abrupt change in perspective.
    mil=take('ila.ogv',6.351,11.816)
    head=fix_rate(mil,[0.,.918,1.721,2.411,3.081,3.704,4.545,5.465],
                      [1.086,1.076,1.054,1.02,.966,.943,.92,.907])
    bass=bed(band(head,39,293),.371)
    roll=bed(band(head,177,4213),.37)
    repeat('blade2',.643*bass+.604*roll,.927)
    # Z-10 sound design. Blend two independent sources and shift their
    # timbre. No isolated Z-10 recording is claimed.
    whuff=signal.resample_poly(roll,119,103)
    beat=signal.resample_poly(low,100,108)
    chatter=signal.resample_poly(air,100,108)
    n=min(len(beat),len(chatter),len(whuff))
    repeat('blade1',.584*beat[:n]+.371*chatter[:n]+.413*whuff[:n],.738)


if __name__=='__main__':
    air()
