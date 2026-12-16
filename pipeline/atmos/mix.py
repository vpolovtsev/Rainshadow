"""Offline sound edit. Python 3.11+, numpy/scipy, imageio-ffmpeg and bsdtar (tar.exe on Windows).
Run with -B; sources.py --fetch is only necessary if raw masters have been removed.
All sound files are baked here; there is no runtime Python, codec or online dependency.
"""
# [FICTIONAL] Sound layers, levels and timing are an authored game mix.
from pathlib import Path
import subprocess
import zipfile

import imageio_ffmpeg
import numpy as np
from scipy import signal

ROOT = Path(__file__).resolve().parents[2]
RAW = ROOT / 'reference/atmos/raw'
OUT = ROOT / 'assets/sound'
RATE = 32000
FF = [imageio_ffmpeg.get_ffmpeg_exe(), '-v', 'error', '-cpucount', '2', '-filter_threads', '1', '-threads', '1']
RNG = np.random.default_rng(35849)
TAU = 2 * np.pi


def read(name, start=0.0, length=None, stereo=False, take=None):
    path = RAW / name
    opts = ['-ss', str(start)] if start else []
    if length is not None:
        opts += ['-t', str(length)]
    src = None
    if take:
        if name.endswith('.zip'):
            with zipfile.ZipFile(path) as archive:
                src = archive.read(take)
        else:
            src = subprocess.check_output(['tar', '-xOf', path, take])
    data = subprocess.check_output(FF + ['-i', '-' if take else path, *opts, '-ac', '2' if stereo else '1',
                                         '-ar', str(RATE), '-f', 'f32le', '-'], input=src)
    wave = np.frombuffer(data, '<f4')
    return wave.reshape(-1, 2) if stereo else wave


def export(name, x, loop=False, ogg=False):
    # Leave summing headroom; preserve dynamics within each environment.
    x = x - x.mean(axis=0)
    if loop:
        x = x * min(.104 / x.std(), .78 / np.abs(x).max())
    else:
        x = fade(x, .001, .035)
        x = x * (.76 / np.abs(x).max())
    if ogg or loop:
        opts = ['-c:a', 'libvorbis', '-q:a', '4', '-fflags', '+bitexact', '-flags:a', '+bitexact']
        file = OUT / (name + '.ogg')
    else:
        opts = ['-c:a', 'pcm_s16le']
        file = OUT / (name + '.wav')
    subprocess.run(FF + ['-f', 'f32le', '-ar', str(RATE), '-ac', str(x.shape[1] if x.ndim == 2 else 1),
                         '-i', '-', '-threads', '1', *opts, '-y', file], input=x.astype('<f4').tobytes(), check=True)
    print(f'{file.name:22} {len(x)/RATE:6.2f}s   {20*np.log10(x.std()):6.2f} dB rms   {file.stat().st_size:7} bytes')


def times(seconds):
    return np.arange(round(seconds * RATE)) / RATE


def fade(x, attack=.008, release=.025):
    i = np.arange(len(x))
    env = np.clip(np.minimum(i / (attack * RATE), (len(x) - 1 - i) / (release * RATE)), 0, 1)
    return x * (env[:, None] if x.ndim == 2 else env)


def band(x, lo, hi):
    return signal.sosfilt(signal.butter(2, [lo, hi], 'bandpass', fs=RATE, output='sos'), x, axis=0)


def norm(x):
    return x / x.std()


def pitch(x, factor):
    return signal.resample_poly(x, 100, round(100 * factor), axis=0)


def master(name, x, overlap):
    # Crossfade in the middle of the material, not across a resource boundary.
    n = round(overlap * RATE)
    assert len(x) > n * 2
    theta = np.linspace(0, np.pi / 2, n)
    if x.ndim == 2:
        theta = theta[:, None]
    join = x[-n:] * np.cos(theta) + x[:n] * np.sin(theta)
    export(name, np.concatenate((x[n:-n], join)), loop=True)


def wind():
    # [FICTIONAL] Keep the park recording's roll, swells and stereo
    # balance, but give the separate wildlife layer control of the calls.
    # Above the low roll, fit the broadband texture to the stereo field
    # and remove pitched calls from that part of the recording.
    from scipy.ndimage import gaussian_filter
    x = band(read('park_ambience_wind.wav', 42, 63, True), 84, 10400)
    n = 1024
    opts = dict(fs=RATE, nperseg=n, noverlap=3*n//4)
    f, _, z = signal.stft(x.T.astype('f'), **opts)
    rng = np.random.default_rng(519150)
    a = rng.standard_normal((3, len(x)), dtype=np.float32)
    _, _, hiss = signal.stft((a[:2] + .54*a[2])/1.136, **opts)
    # Smooth the spectral envelope over 310 Hz and 185 ms. Limit
    # narrow transient peaks before they colour the new high band.
    roll = np.clip((f-330)/301, 0., 1.)
    blend = (.5-.5*np.cos(roll*np.pi))[:,None]
    for part, noise in zip(z, hiss):
        db = 20*np.log10(np.maximum(np.abs(part), 1e-10))
        center = np.median(db, axis=1, keepdims=True)
        swell = gaussian_filter(np.clip(db-center, -10., 4.5), (10., 23.))
        envelope = gaussian_filter(center, (5., 0.)) + 1.61*swell
        reference = np.median(np.abs(noise))
        part *= np.sqrt(1.-blend)
        part += np.sqrt(blend)*noise*(10**(envelope/20.))/reference
    _, out = signal.istft(z, **opts)
    master('air', out.T[:len(x)], 4.2)


def ambience():
    # Different lengths and excursions keep the layers out of sync.
    wind()
    master('gust', band(read('storm_arwen_2022.flac', 14, 45, True), 73, 6100), 3.8)
    master('rain', band(read('rain-thunder.ogg', 0, 20.5, True), 120, 12400), 2.25)
    master('city', band(read('gatve%20Varniu_2.ogg', 3, 39, True), 110, 1900), 2.6)
    master('dawn', band(read('birds-isaiah658_0.ogg', .9, 28, True), 710, 11100), 1.6)
    master('night', band(read('crickets_1.mp3', .1, 11, True), 1100, 9500), .6)
    thunder = band(read('rain-thunder.ogg', 20.6, 18, True), 32, 1300)
    export('thunder', fade(thunder, .37, 4.3), ogg=True)


def motor():
    # Use related but non-identical layers at idle, under load and rolling.
    c = norm(band(read('loop_0.wav'), 34, 2900))
    start = norm(band(read('engine_start_up_01.wav', .38, .93), 43, 3600))
    t = times(5.8)
    # Periodic master has a short recording cycle. Vary phase across both
    # channels of the composite to avoid phase-locked fleets.
    phases = t + .0009 * np.sin(TAU * t * 2.2) + .003 * np.sin(5 * t)
    fuel = np.interp(phases * RATE, np.arange(len(c)), c, period=len(c))
    exhaust = np.interp(phases * .79 * RATE, np.arange(len(start)), start, period=len(start))
    master('diesel', band(fuel * .71 + exhaust * .53, 34, 3900), .65)
    grit = norm(band(read('379883_4766646-hq.ogg', .04, 1.41), 190, 5100))
    ratchet = norm(band(read('winch.zip', .08, 2.36, take='winch - Marker #9.wav'), 370, 5900))
    chain = np.interp((phases * .82 * RATE), np.arange(len(ratchet)), ratchet, period=len(ratchet))
    roller = np.interp((phases * .63 * RATE), np.arange(len(grit)), grit, period=len(grit))
    master('tracks', .58 * chain + .86 * roller + .46 * exhaust, .82)
    master('tyres', band(read('gatve%20Varniu_2.ogg', 36, 10), 190, 4200), 1.45)
    fly = norm(band(read('heli_0.ogg', 8.1, 10), 33, 8400))
    master('rotor', fly + .3 * pitch(fly, .78)[:len(fly)], 2.15)
    t = times(3.25)
    fine = norm(band(pitch(fly, 2.24)[:len(t)], 350, 6800))
    hum = np.zeros_like(t)
    for hz in (218, 225, 236, 239):
        base = TAU * hz * t + 2.5 * np.sin(t * hz * .039) + 4.0 * np.sin(3 * t + hz)
        hum += .29 * np.sin(base) + .21 * np.sin(base * 2) + .08 * np.sin(base * 4.05)
    master('drone', fine + hum, .6)
    # A constructed rush of air and two narrow whistle bands above passing
    # traffic; not a recording of, or claim about, any particular aircraft.
    t = times(11.3)
    gust = read('storm_arwen_2022.flac', 46, 11.3)[:len(t)]
    rush = norm(band(read('gatve%20Varniu_2.ogg', 23, 11.3)[:len(t)], 68, 5800))
    rush += .39 * norm(band(gust, 36, 150)) + .38 * norm(band(gust, 710, 6500))
    rush += .16 * norm(band(gust, 1295, 1335)) + .094 * norm(band(gust, 2260, 2340))
    master('turbine', rush, 2.3)
    rumble = norm(band(read('rain-thunder.ogg', 21, 9), 36, 440))
    export('depart', fade(rush[:len(rumble)] + rumble * .85, .41, 4.4), ogg=True)


def add(a, x, shift=0, level=1):
    start = round(shift * RATE)
    duration = min(len(a) - start, len(x))
    a[start:start + duration] += level * x[:duration]


def pick(name):
    return norm(band(read('%5Bkdd%5DDifferentSteps_0.zip', take=name + '.ogg'), 89, 10500))


def snow(i):
    path = f'Corsica_S-Walking_in_Snow/Corsica_S-Walking_on_snow_covered_gravel_{i:02d}.flac'
    x = norm(band(read('corsica_s-walking_in_snow.7z', take=path), 98, 10300))
    return x[max(0, np.argmax(abs(x) > .8) - 420):]


# [FICTIONAL] Short splatters at the edge give way to a broader surge
# with a submerged heel. Layer field recordings within the same step voice.
def water_steps():
    def splash(number,rate,cut=0.,lo=132,hi=10200):
        x=read('water-splash-slime-sfx.zip',take=f'splash_{number:02d}.ogg')
        x=band(x[round(cut*RATE):],lo,hi)
        return norm(fade(pitch(x,rate),.003,.075))
    mud=pick('mud02')
    for i,(tip,swirl,tail) in enumerate([(14,8,12),(5,13,6),(3,15,7)]):
        edge=np.zeros(round(.41*RATE))
        add(edge,pitch(mud,.89+.071*i),0.,.99)
        add(edge,splash(tip,.94+.048*i),.006,.68)
        add(edge,splash(tail,1.12,.01,790),.064,.215)
        export('edge'+str(i),edge)
        deep=np.zeros(round(.59*RATE))
        add(deep,norm(band(pitch(mud,.76+.05*i),72,768)),0.,.48)
        add(deep,splash(swirl,.81+.037*i,.009,86,7950),.003,1.)
        # Different releases keep a distinctive bubble from repeating at
        # every planted foot.
        add(deep,splash([5,2,7][i],.77+.081*i,.022,67,4880),.016+.014*i,[.337,.308,.448][i])
        add(deep,splash(tail,1.058-.072*i,.014,750),.094+.028*i,.303)
        export('wade'+str(i),deep)


# [FICTIONAL] Separate the ringing attack from the looser sound of a
# chip finding a surface. The game chooses the delay and the landing point.
def glazing():
    def glass(part,number):
        data=read('sfx_breaking_and_falling.zip',take=f'bfh1_glass_{part}_{number:02d}.ogg')
        return data/max(abs(data))
    dry=read('glass_breaking.wav')
    dry=dry/max(abs(dry))
    def grain(src,offset,length,rate,lo,hi):
        section=src[round(offset*RATE):round((offset+length)*RATE)]
        shape=band(pitch(section,rate),lo,hi)
        return fade(shape,.0015,.035)/max(.0001,max(abs(shape)))
    for i,rate in enumerate((.91,1.04,.842)):
        click=np.zeros(round(.26*RATE))
        add(click,grain(glass('breaking',[1,3,5][i]),0.,.12,rate,239,11360),0.,1.)
        add(click,grain(dry,.195+.068*i,.21,rate*.76,87,1303),.004,.4)
        add(click,grain(glass('breaking',3),.098,.156,rate*1.17,1380,7680),.018,.113)
        export('pane'+str(i),click)
        # Larger openings include a lower, longer rattle.
        split=np.zeros(round(.678*RATE))
        add(split,click,0.,.69)
        add(split,grain(glass('breaking',4+i),.0,.51,.81+.086*i,300,9200),.011,.74)
        add(split,grain(dry,.18,.448,.756+.061*i,95,2670),.019,.431)
        add(split,grain(glass('breaking',3),.035,.475,.83+.049*i,930,11300),.049,.47)
        export('splinter'+str(i),split)
        tinkle=np.zeros(round(.519*RATE))
        add(tinkle,grain(glass('falling',i+1),.007,.37,rate*.958,592,9570),.0,.85)
        add(tinkle,grain(dry,.172+.096*i,.377,rate,156,3580),.012,.441)
        add(tinkle,grain(glass('falling',4),.059,.32,.93+.121*i,870,7260),.074+.02*i,.413)
        export('slivers'+str(i),tinkle)


# [FICTIONAL] Close carpentry Foley. The original wood, metal and chain
# masters are credited in reference/atmos/SOURCES.txt. Trim pre-roll
# before combining them, so a cue begins at the frame of visible contact.
def joinery():
    def attack(x, pre=.001):
        cut=np.flatnonzero(np.abs(x)>np.abs(x).max()*.115)[0]-round(pre*RATE)
        x=x[max(0,cut):]
        return x/np.max(abs(x))

    def reflections(name,wave):
        reflection=band(wave,193,5400)
        for delay,gain in [(.023,.16),(.057,.114),(.13,.055),(.174,.031)]:
            add(wave,reflection,delay,gain)
        export(name,band(wave,79,12900))

    iron=attack(read('clink2.wav'))
    wood=[attack(pick('wood%02d'%(i+1))) for i in range(3)]
    thud=[attack(read('thud%d.wav'%i)) for i in (2,3)]
    for i in range(3):
        # Short leading tick, a hollow knock through the bench and
        # three weak inharmonic modes decaying into the nearby walls.
        t=times(.411)
        voice=t*0.
        add(voice,pitch(wood[i],1.06+.061*i),.0005,.86)
        add(voice,pitch(iron,.86+.069*i),.0,.47)
        add(voice,pitch(thud[i%2],1.45-.067*i),.003,.39)
        for freq,damping,level in [(327,47,.18),(1010,89,.127),(3190,35,.069)]:
            ring=np.sin(TAU*(freq*([.985,1.07,1.018][i]))*t)
            voice+=level*ring*np.exp(-damping*t)*(1.-np.exp(-5400.*t))
        reflections('nail%d'%i,voice)
        # Each end touches a few milliseconds apart. Preserve the rough
        # recoil while softening the higher metallic partials.
        pair=np.zeros_like(times(.57))
        add(pair,pitch(wood[(i+1)%3],.683+.079*i),0.,.87)
        add(pair,pitch(wood[i],.861),.019+.008*i,.59)
        add(pair,pitch(band(thud[i%2],82,1357),1.08),.008,.53)
        add(pair,pitch(wood[i],1.04),.074+.007*i,.111)
        reflections('plank%d'%i,pair)
        # A steel cradle takes the load before the loose chain chatters.
        seat=np.zeros_like(times(.747))
        file='winch - Marker #%d.wav'%[2,5,7][i]
        chain=attack(band(read('winch.zip',take=file),380,8800))
        add(seat,pitch(thud[(i+1)%2],.783+.054*i),0.,.83)
        add(seat,pitch(iron,.665+.076*i),.012,.39)
        add(seat,pitch(chain,1.283-.088*i),.018,.2)
        reflections('cradle%d'%i,seat)


def step_and_impact():
    dirt = pick('gravel')
    heel = pick('stone01')
    mud = pick('mud02')
    leaves = [pick('leaves01'), pick('leaves02')]
    for i in range(3):
        for kind, texture in [('hard', dirt), ('dry', leaves[i % 2]), ('wet', mud), ('frost', snow(i + 9))]:
            take = np.zeros(round(.46 * RATE))
            add(take, pitch(texture, .92 + .07 * i), .023, .74 if kind == 'hard' else .97)
            add(take, pitch(heel if kind == 'hard' else mud, .82 + .06 * i), 0, .84)
            add(take, pitch(leaves[(i + 1) % 2], 1.09 + .03 * i), .073 + i * .01, .22)
            export(kind + str(i), fade(take, .003, .13))
    thuds = [norm(band(read('thud' + str(i) + '.wav'), 46, 8500)) for i in (2, 3)]
    iron = norm(band(read('clink2.wav', .04), 110, 7600))
    for i, event in enumerate(['contact', 'stone', 'metal', 'break', 'settle']):
        large = event in ('break', 'settle')
        t = times(2.22 if large else .87)
        body = np.zeros_like(t)
        add(body, pitch(thuds[i % 2], .44 if large else .84), level=.76)
        add(body, pitch(dirt, .64 + .12 * i), .046, .36 if event == 'metal' else .84)
        if event in ('metal', 'settle'):
            add(body, pitch(iron, .43), .052, .44)
        low = norm(band(read('rain-thunder.ogg', 21.05 + i * 2, len(t) / RATE)[:len(t)], 37, 680))
        add(body, low * np.exp(-t * (1.54 if large else 5.7)), .019, 3.06 if large else 1.21)
        if large:
            for j in range(7):
                add(body, pitch(heel, RNG.uniform(.54, 1.1)), RNG.uniform(.2, 1.4), .36 / (1 + .26 * j))
        # A few low, damped early reflections behind the initial transient.
        direct = body.copy()
        for delay in (.076, .121, .194):
            add(body, band(direct, 90, 1600), delay, .18)
        export(event, fade(body, .002, .18))
    work = norm(read('winch.zip', .18, .68, take='winch - Marker #2.wav'))
    add(work, thuds[0], .095, .79)
    export('assembly', fade(work, .009, .12))


def desk():
    switch = norm(band(read('tape_recorder_closing.wav', .814, .16), 220, 6600))
    enter = norm(band(read('tape_recorder_closing.wav', .026, .155), 185, 7700))
    # Mechanical foreground, quiet coded partials behind it. Syntax ascends
    # for acceptance, descends for problems, single detent for navigation.
    grammar = {
        'ui': [], 'confirm': [660, 880], 'reject': [445, 312],
        'ready': [586, 880, 1172], 'capture': [391, 586, 782], 'contest': [440, 440, 330],
        'connected': [520, 780], 'isolated': [520, 390], 'lost': [391, 293, 196],
        'uplink': [523, 782, 1046, 1564], 'won': [391, 586, 782, 987, 1172],
        'defeat': [391, 349, 293, 246, 196],
    }
    for name, notes in grammar.items():
        short = name in ('ui', 'confirm', 'reject')
        end = name in ('won', 'defeat')
        spacing = .21 if end else (.066 if short else .119)
        t = times(len(notes) * spacing + (.64 if end else .155))
        cue = np.zeros_like(t)
        add(cue, pitch(enter if name == 'ui' else switch, 1.42), 0, .51 if short else .24)
        for i, freq in enumerate(notes):
            theta = t * TAU * freq
            env = (1 - np.exp(-t * 390)) * np.exp(-t * (6.1 if end else (35 if short else 18)))
            signal_part = np.sin(theta) + .16 * np.sin(theta * 2.01) + .068 * np.sin(theta * 3.03)
            add(cue, signal_part * env, .021 + spacing * i, .55 if short else 1.0)
        export(name, cue)


if __name__ == '__main__':
    OUT.mkdir(parents=True, exist_ok=True)
    import argparse
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--water',action='store_true',help='Rebuild just the six water steps')
    parser.add_argument('--glass',action='store_true',help='Rebuild the paired glass cues')
    parser.add_argument('--joinery',action='store_true',help='Rebuild the workbench and landing cues')
    parser.add_argument('--wind',action='store_true',help='Rebuild the outdoor background without wildlife')
    args=parser.parse_args()
    all_sounds=not (args.water or args.glass or args.joinery or args.wind)
    if args.wind: wind()
    if all_sounds:
        ambience()
        motor()
        step_and_impact()
        desk()
    if args.water or all_sounds: water_steps()
    if args.glass or all_sounds: glazing()
    if args.joinery or all_sounds: joinery()
