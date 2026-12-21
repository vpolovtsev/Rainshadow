# [FICTIONAL] Outdoor landings. Each sound is triggered by its own support.
"""python -B pipeline/atmos/fall_sound.py. See reference/groundfall/SOURCES.txt."""
import os
from functools import lru_cache
from hashlib import sha256
from pathlib import Path

import numpy as np

from mix import ROOT, RATE, read, pitch, band, fade, export

SOURCE = Path(os.environ.get("RAINSHADOW_FALLS",ROOT/'.work/fall94'))
DIGEST = {
    '163164_2841386-hq.mp3': 'cff57ce92253d93350c0ddd0c0c9e23c0b073bd552a28e53c3ee1d2c9c527dfc',
    '172413_394245-hq.mp3': '5400c3491146ad511cf33061c604e6f80b227bb644cded54e9d34cb33edacb26',
    '380701_167075-hq.mp3': '60e03297b8e919eacc6fe524c6840d09baa5edca1cb2d2600fb19101b6b4b2fc',
    '392008_917043-hq.mp3': '9bf9e491d6cd8447116ef7127c741ec01bf26b7bfbca32292aa006b014ccf3d9',
    '413278_8096222-hq.mp3': '9c782c3d259d67765e31061576a705fc8f74ac0536ec7f737473fce2a6c8ca0b',
    '504626_4437257-hq.mp3': '336a44d95279173764073a9b2d4d7e12f4167cfb0c1ad5c58e316895e129c6bb',
    '556648_9250976-hq.mp3': '5d8ff98f449eddaa5a219514368d4fba9f7d74ca12ea60a7b100d0cc2f44fd6a',
    '778499_8927049-hq.mp3': 'a07ab10edb0f30ec710ad8fb5d0497707edaa2f8534e17e22464f774c752b994'
}


@lru_cache(None)
def mono(number):
    name = next(s for s in DIGEST if s.startswith(str(number)+'_'))
    src = SOURCE/name
    assert sha256(src.read_bytes()).hexdigest()==DIGEST[name]
    return read(src)


def cut(number,start,duration,ratio=1.,lo=64,hi=12600):
    x = mono(number)[round(start*RATE):round((start+duration)*RATE)]
    sound = fade(band(pitch(x,ratio),lo,hi),.002,.043)
    return sound/np.max(np.abs(sound))


def blend(*layers):
    frames = [(round(t*RATE),gain,clip) for t,gain,clip in layers]
    x = np.zeros(max(a+len(c) for a,g,c in frames))
    for a,g,c in frames:
        x[a:a+len(c)] += g*c
    # Preserve the attack when two quiet layers arrive together.
    return np.tanh(1.18*x)


def sound():
    for i in range(2):
        cloth = cut(163164,[.049,.548][i],[.39,.61][i],.975,277)
        strap = cut(380701,[.092,.842][i],.411,.97,348)
        shoe = cut(778499,.03,.389,.82+.17*i,175)
        flat = cut(172413,[1.563,4.676][i],.526,.96,55)
        canvas = cut(392008,[26.607,12.813][i],.77,.91,46)
        dirt = cut(392008,[17.898,21.219][i],.625,.86,74)
        gear = cut(413278,[.536,8.285][i],.64,.95,69)
        steel = cut(556648,[2.537,11.714][i],.568,.86,130)
        sand = cut(504626,.392,.695,.94+.05*i,37)
        bank = {
            'shift':blend((0,.81,cloth),(.047,.296,strap)),
            'sleeve':blend((0,.79,shoe),(.021,.39,cloth),(.003,.17,dirt)),
            'weight':blend((0,.79,canvas),(.039,.273,sand),(.082,.24,strap)),
            'firm':blend((0,.75,flat),(.045,.33,gear),(.072,.25,strap)),
            'buckle':blend((0,.85,gear),(.03,.49,strap)),
            'metal':blend((0,.66,steel),(.006,.5,dirt),(.058,.27,strap)),
        }
        for name,clip in bank.items():
            # The preview files can contain several tens of ms of lead.
            # Start within one 60 Hz pose of the actual contact.
            onset = int(np.argmax(np.abs(clip)>.1*np.max(np.abs(clip))))
            assert onset<round(.1*RATE)
            export('fall_'+name+str(i),clip[max(0,onset-round(.006*RATE)):])


if __name__=='__main__':
    sound()
