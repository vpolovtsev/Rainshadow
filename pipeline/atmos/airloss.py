"""[FICTIONAL] Airframe contact cues, all in the ordinary mono spatial bank.

Source records in reference/{airloss,atmos}/SOURCES.txt. The three new
recordings are CC0 effects by Joseph Sardin. Reuse the long weather master
and the two duller contacts already used for Rainshadow's truck tracks.
"""
from mix import ROOT, RATE, add, band, export, fade, np, pitch, read, times

RAW = ROOT/'reference/airloss/raw'


def level(x, duration):
    # Keep the attack above the tail and control the resonant bar peaks.
    rms = np.sqrt(np.mean(x[:round(duration*RATE)]**2))
    return x / max(rms,.00001)


def contacts():
    bar = [read(RAW/'1776.ogg', .06),read(RAW/'1778.ogg', .082)]
    blast = read(RAW/'1808.ogg')
    cloud = read('rain-thunder.ogg', 20.7, 19.)
    dark = [read('thud2.wav'),read('thud3.wav')]
    for i in range(3):
        # A smaller drop, then two different long, compressed reports.
        # The creaks, falling panels and secondary blows are separate
        # sounds placed in world space by the impact solver.
        t = times([1.67,2.592,2.783][i])
        bed = np.zeros_like(t)
        metal = pitch(bar[i%2],[.39,.24,.19][i])
        metal = band(metal,113,6700)*np.exp(-times(len(metal)/RATE)*1.56)
        add(bed,level(metal,.16),.018,[.527,.253,.212][i])
        dull = pitch(band(dark[i%2],58,6930),[.68,.501,.44][i])
        add(bed,level(dull,.103),.014,[.342,.236,.214][i])
        offset = round([1.3,6.86,12.36][i]*RATE)
        tail = cloud[offset:offset+len(t)]
        early = pitch(blast,[.958,.44,.36][i])
        add(bed,level(early,.076),.003,[.624,1.18,1.213][i])
        if i:
            add(bed,level(pitch(blast,.83),.042),.031,.21)
            add(bed,level(pitch(blast,.263),.127),.148 if i==2 else .111,.392)
        roll = level(band(tail,37,519),.8)
        bed += [.188,.433,.563][i]*roll*np.exp(-t*[2.64,1.82,1.43][i])*np.minimum(t*28.,1.)
        direct = band(bed,55,2320)
        for a,b in [(.106,.223),(.261,.161),(.418,.079),(.561,.058)]:
            add(bed,direct,a*(.945+i*.094),b)
        export(f'crush{i}',fade(np.tanh(bed*.443),.003,.314))

        # Use different ringing tails for a loose edge and a smaller
        # blade. The two CC0 sources have distinct secondary transients.
        ring = pitch(bar[1-i%2],[.624,.352,.483][i])
        tail = np.zeros_like(times([.829,1.266,1.174][i]))
        add(tail,level(band(ring,159,8600),.22),.003,.358)
        add(tail,level(band(metal,170,5100),.097),.047+.038*i,.206)
        add(tail,level(dull,.117),.014,.322)
        export(f'fold{i}',fade(np.tanh(tail*.501),.003,.219))


if __name__ == '__main__':
    contacts()
