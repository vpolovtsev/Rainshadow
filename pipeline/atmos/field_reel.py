"""Assemble in-engine moving views with their matching captured sound.
python -B pipeline/atmos/field_reel.py winter captures/release77-winter-film
"""
# [FICTIONAL] Source frames and sound belong to a scripted game replay.
from argparse import ArgumentParser
from pathlib import Path
import re
import subprocess
import wave

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
FPS, RATE = 30, 48000
CHUNK = RATE // FPS
# Each list gives the capture order and the number of 30 Hz images in
# that take. The encoder keeps the draw-clock cross-check on every cut.
REELS = {
    'boundaries': ('through', [('line', 137), ('cover', 92), ('village-push', 154), ('break', 86),
                                ('forest-push', 117), ('city-push', 140), ('desert-push', 124), ('tundra-push', 132)]),
    'revetments': ('bank', [('cut', 105), ('approach', 103), ('file', 123), ('posts', 76),
                              ('bags', 105), ('salvo', 79), ('inside', 96), ('timbers', 137)]),
    'spaceport': ('delivery', [('doors', 102), ('rollout', 97), ('road', 128),
                                ('transfer', 112), ('lift', 131), ('dusk', 96), ('cloud', 123)]),
    'reports': ('light', [('meadow',75),('north',94),('patrol',91),('lastlight',72),
                          ('road',114),('woods',74),('height',110),('dusk',124)]),
    'falls': ('ground', [('brace0', 64), ('fall0', 79), ('fall1', 73), ('brace1', 58), ('fall2', 69),
                         ('fall3', 70), ('fall4', 82), ('brace2', 62), ('fall5', 87), ('fall6', 76), ('fall7', 96)]),
    'jets': ('pass', [('approach', 145), ('viper', 71), ('ladder', 83), ('bank', 102),
                          ('delta', 108), ('inside', 65), ('canard', 65), ('cross', 103),
                          ('flanker', 100), ('reheat', 81), ('turn', 73),
                          ('brake', 77), ('phantom', 104), ('backseat', 68), ('driver', 70), ('departure', 141)]),
    'arrivals': ('breakup', [('drop80', 134), ('drop81', 119), ('drop82', 146), ('drop83', 131),
                              ('drop70', 172), ('drop71', 159), ('drop72', 181), ('drop73', 156)]),
    'rotors': ('flight', [('clutch', 96), ('power', 68), ('lift', 142), ('chin', 70),
                          ('sweep', 103), ('watch', 66), ('turn', 101), ('wing', 110),
                          ('observer', 67), ('pass', 131), ('skid', 96),
                          ('earth', 111), ('stop', 106)]),
    'patrols': ('round', [('trail', 93), ('scout', 71), ('hands', 63), ('verge', 83), ('sweep', 97),
                           ('optic', 71), ('strut', 58), ('broad', 96), ('shield', 84), ('fall', 110),
                           ('wipers', 63), ('storm', 87), ('glow', 75)]),
    'porters': ('course', [('crew0', 180), ('home', 168), ('crew1', 180), ('crew2', 180), ('crew3', 180)]),
    'carriers': ('rise', [('verge', 86), ('pilot', 57), ('panel', 57), ('steering', 64), ('rod', 66),
                           ('sky', 101), ('cross', 126), ('turn', 141), ('dusk', 162), ('drop', 100)]),
    'posture': ('walk', [('drop', 121), ('approach', 137), ('load', 107), ('look', 117), ('rise', 118)]),
    'foot': ('street', [('turn0', 103), ('turn1', 103), ('turn2', 103), ('turn3', 103)]),
    'links': ('run', [('moving', 63), ('hang', 89), ('curl', 128), ('slats', 83),
                       ('strike', 100), ('pads', 63), ('roll', 134)]),
    'loss': ('separation', [('approach', 71), ('held', 86), ('tilt', 123),
                            ('edge', 58), ('spill', 141), ('opening', 72), ('turn', 169)]),
    'roll': ('crossings', [('saloon', 168), ('van', 168), ('estate', 168)]),
    'guns': ('elevation', [('support', 137), ('ridge', 78), ('jets', 126),
                           ('wheel', 62), ('slide', 79), ('cheek', 125), ('high', 143)]),
    'fleet': ('turrets', [('cross', 112), ('deck', 66), ('spur', 70), ('drive', 93),
                          ('echo', 109), ('return', 129)]),
    'cinders': ('air', [('edge', 124), ('gust', 113), ('coals', 124), ('ground', 126)]),
    'fracture': ('corners', [('left', 149), ('right', 149), ('ridge', 149)]),
    'winter': ('fall', [('eave', 96), ('line', 86), ('slide', 122), ('rear', 138), ('ground', 94)]),
}
W, H = 112, 63


def call(ff, *args):
    return subprocess.check_output([*ff, *args])


def decode(ff, file):
    # Godot writes interleaved MJPEG and uncompressed PCM. The movie
    # includes loading, pauses and every off-cut camera move. Use its
    # image track only to locate each original frame in that timeline.
    raw = call(ff, '-i', file, '-an', '-vf', f'scale={W}:{H}:flags=area',
               '-fps_mode', 'passthrough', '-pix_fmt', 'gray', '-f', 'rawvideo', '-')
    video = np.frombuffer(raw, 'u1').reshape(-1, H, W)
    raw = call(ff, '-i', file, '-vn', '-ac', '2', '-ar', str(RATE), '-f', 'f32le', '-')
    audio = np.frombuffer(raw, '<f4').reshape(-1, 2)
    if abs(len(audio) - len(video)*CHUNK) > CHUNK:
        raise ValueError(f'Check capture clock {len(video)} frames / {len(audio)} stereo samples')
    print(f'Movie writer recorded {len(video)} frames with {len(audio)} stereo samples')
    return video, audio


def find_cut(video, files, low, high):
    taps = np.linspace(0, len(files)-1, 13).round().astype(int)
    end = min(high, len(video)-len(files)+1)
    candidates = np.arange(max(0, low), end, dtype=int)
    if len(candidates) < 1:
        raise ValueError('No engine frame inside search interval')
    scores = np.zeros(len(candidates))
    picks = []
    for i in taps:
        with Image.open(files[i]) as pic:
            target = np.array(pic.convert('L').resize((W, H), Image.Resampling.BOX), np.float32)
        errors = np.abs(video[candidates+i].astype(np.float32)-target).mean(axis=(1, 2))
        scores += errors
        picks.append(candidates[errors.argmin()])
    winner = candidates[scores.argmin()]
    votes = np.count_nonzero(np.abs(np.asarray(picks)-winner) <= 1)
    error = float(scores.min()/len(taps))
    print(f'  movie frame {winner} / mean difference {error:.2f} / {votes} of {len(taps)} anchors')
    if votes < 10 or error > 5.5:
        raise ValueError(f'Inspect edit boundary against the movie. Votes {picks}')
    return winner


def excerpt(audio, frame, n):
    data = audio[frame*CHUNK:(frame+n)*CHUNK].copy()
    if len(data)!=n*CHUNK or not np.isfinite(data).all():
        raise ValueError(f'Incomplete audio at {frame}')
    rms = np.sqrt(np.mean(data**2, axis=0))
    peak = float(np.max(np.abs(data)))
    print(f'  stereo rms {20*np.log10(np.maximum(rms, 1e-8))} dBFS, peak {peak:.4f}')
    if rms.min()<.00005 or peak>.999:
        raise ValueError('Silent or clipped take')
    # A six-millisecond ramp on either edge keeps an edit from clicking.
    # Keep the stereo balance and level of the Encounters and Ambience buses.
    ramp = np.linspace(.0, 1., round(RATE*.006), dtype='f4')[:, None]
    data[:len(ramp)] *= ramp
    data[-len(ramp):] *= ramp[::-1]
    return data


def match_audio(pcm, sound, takes):
    # The AAC decoder can retain part of the last padded frame. Compare
    # only the common range. Check each channel and cut separately so a
    # missing interval cannot be hidden by a good recording of the rest.
    with wave.open(str(pcm), 'rb') as src:
        reference = np.frombuffer(src.readframes(src.getnframes()), '<i2').reshape(-1, 2)
    reference = reference.astype('f4')/32768.
    decoded = np.frombuffer(sound, '<f4').reshape(-1, 2)
    common = min(len(reference), len(decoded))
    if abs(common-sum(n for _, n in takes)*CHUNK)>1024 or not np.isfinite(decoded).all():
        raise ValueError('Invalid decoded sample count or data')
    start, worst = 0, 1.
    for name, count in takes:
        stop = min(start+count*CHUNK, common)
        left = reference[start:stop]
        right = decoded[start:stop]
        scale = np.sqrt((left**2).sum(axis=0)*(right**2).sum(axis=0))
        pair = (left*right).sum(axis=0)/np.maximum(scale, 1.e-10)
        if pair.min() < .91:
            raise ValueError(f'Check channel order and edit sync on {name} {pair}')
        worst = min(worst, pair.min())
        start = stop
    print(f'Lowest channel correlation after AAC across all takes {worst:.5f}')


def match_video(ff, files, out, takes):
    """Check actual encoded levels and the first, middle and last frame of each cut."""
    w, h = 160, 90
    raw = call(ff, '-i', str(out), '-an', '-vf', f'scale={w}:{h}:flags=area+accurate_rnd',
               '-fps_mode', 'passthrough', '-pix_fmt', 'yuv420p', '-f', 'rawvideo', '-')
    video = np.frombuffer(raw, 'u1').reshape(-1, w*h*3//2)
    if len(video) != len(files) or sum(count for _, count in takes) != len(files):
        raise ValueError(f'Edited length {len(files)} vs decoded {len(video)}')
    bias, error = [], []
    start = 0
    for name, count in takes:
        for ix in [start, start+count//2, start+count-1]:
            with Image.open(files[ix]) as image:
                rgb = np.asarray(image.convert('RGB'), np.float32)
            # Full-range Rec. 709 luma from the original RGB capture.
            y = rgb[:, :, 0]*.2126 + rgb[:, :, 1]*.7152 + rgb[:, :, 2]*.0722
            src = Image.fromarray(y).resize((w, h), Image.Resampling.BOX)
            decoded = video[ix, :w*h].reshape(h, w).astype(np.float32)
            diff = (decoded-16.)*(255./219.) - np.asarray(src)
            bias.append(float(diff.mean()))
            error.append(float(np.abs(diff).mean()))
            if abs(bias[-1]) > 1.3 or error[-1] > 4.:
                raise ValueError(f'Check picture at {name} frame {ix}, offsets {bias[-1]}, {error[-1]}')
        start += count
    print(f'{len(bias)} picture checks / luma shift {np.mean(bias):+.3f} / largest mean error {max(error):.3f}')
    return len(video)


def render(ff, files, pcm, out, takes, quality, bitrate=None):
    cmd = [*ff, '-y', '-f', 'mjpeg', '-framerate', str(FPS), '-i', '-',
           '-i', str(pcm), '-map', '0:v:0', '-map', '1:a:0',
           '-vf', 'scale=flags=accurate_rnd+full_chroma_int+bicubic:in_range=full:out_range=limited:'
                  'out_color_matrix=bt709,format=yuv420p',
           '-color_primaries', 'bt709', '-color_trc', 'bt709', '-colorspace', 'bt709',
           '-c:v', 'libx264', '-preset', 'slow', '-crf', str(quality), '-threads', '6',
           '-c:a', 'aac', '-b:a', '224k', '-movflags', '+faststart', str(out)]
    if bitrate is not None:
        cmd[-1:-1] = ['-maxrate', f'{bitrate}k', '-bufsize', f'{bitrate * 2}k']
    elif takes in (REELS['jets'][1], REELS['rotors'][1], REELS['arrivals'][1], REELS['falls'][1]):
        cmd[-1:-1] = ['-maxrate', '16100k', '-bufsize', '28400k']
    elif takes in (REELS['patrols'][1], REELS['boundaries'][1]):
        # Dense foliage, sparks and rain exceed the offline gallery budget at
        # constant quality. Borrow bits over short cuts with a bounded buffer.
        cmd[-1:-1] = ['-maxrate', '19750k', '-bufsize', '32500k']
    out.parent.mkdir(parents=True, exist_ok=True)
    with subprocess.Popen(cmd, stdin=subprocess.PIPE) as proc:
        for file in files:
            proc.stdin.write(file.read_bytes())
        proc.stdin.close()
        if proc.wait():
            raise RuntimeError('Encoding failed')
    n = match_video(ff, files, out, takes)
    sound = call(ff, '-i', str(out), '-vn', '-ar', str(RATE), '-ac', '2', '-f', 'f32le', '-')
    duration = len(sound)//8
    if n!=len(files) or abs(len(files)*CHUNK-duration)>1024 or out.stat().st_size>=95_000_000:
        raise ValueError((n, duration, len(files), out.stat().st_size))
    match_audio(pcm, sound, takes)
    print(f'{out.name} {n} frames {n/FPS:.2f} s / stereo {duration} samples / {out.stat().st_size/2**20:.2f} MiB')


def sync_grid(folder, out, takes):
    """Use each recorded pressure field once. The webpage can open locally."""
    import base64
    import json
    tracks=[]
    for tag, count in takes:
        data=json.loads((folder/(tag+'.json')).read_text('utf8'))
        assert data['tag']==tag and len(data['frames'])==count
        assert data['cells'][0]==''
        assert all(len(base64.b64decode(row))==13*29 for row in data['cells'][1:])
        assert len(data['cells'])>10
        for i, sample in enumerate(data['frames']):
            assert 0<=sample[0]<len(data['cells'])
            if i: assert sample[-1]==data['frames'][i-1][-1]+1
        tracks.append(data)
    target=out.with_name('compression.js')
    target.write_text('// [FICTIONAL] Recorded in the game at 30 Hz.\n'
                      'const CONTACTS='+json.dumps(tracks,separators=(',',':'))+';\n',
                      encoding='utf8',newline='\n')
    print('Synchronized strain records',sum(len(t['cells']) for t in tracks),target)


def collect(ff, folder, takes):
    trace = (folder/'run.txt').read_text(encoding='utf-8')
    if not trace.rstrip().endswith('END failures=0'):
        raise ValueError('Only complete packaged or source runs can be assembled')
    video, audio = decode(ff, str(folder/'mix.avi'))
    files, parts, cursor, offsets = [], [], 0, []
    for tag, count in takes:
        names = sorted((folder/tag).glob('*.jpg'))
        stamp = re.search(rf'TAKE {tag} engine frames (\d+)\.\.(\d+)', trace)
        if not stamp or len(names)!=count:
            raise ValueError((tag, stamp, len(names)))
        frame, last = map(int, stamp.groups())
        if abs((last-frame)-count)>1:
            raise ValueError(f'Inconsistent reported frame span {tag} {frame}..{last}')
        print(f'{tag} / reported {frame} to {last}')
        # The start of the engine counter may differ from the first
        # recorded viewport frame at project startup. Establish each
        # offset independently, and reject discontinuous or ambiguous cuts.
        index = find_cut(video, names, max(cursor, frame-100), frame+101)
        offsets.append(int(index)-frame)
        if max(offsets)-min(offsets)>1:
            raise ValueError(f'Inconsistent movie clock relative to draw counter {offsets}')
        cursor = index+count
        parts.append(excerpt(audio, index, count))
        files.extend(names)
    return files, parts


def save_mix(folder, parts):
    pcm = folder/'player.wav'
    with wave.open(str(pcm), 'wb') as wavefile:
        wavefile.setnchannels(2)
        wavefile.setsampwidth(2)
        wavefile.setframerate(RATE)
        wavefile.writeframes(np.rint(np.concatenate(parts)*32767).astype('<i2').tobytes())
    return pcm


def main(study=None):
    parser = ArgumentParser(description=__doc__)
    if study is None:
        parser.add_argument('study', choices=REELS)
    parser.add_argument('folder', type=Path)
    parser.add_argument('--out', type=Path)
    parser.add_argument('--quality', type=float)
    parser.add_argument('--encoder', type=Path)
    parser.add_argument('--audio-only', action='store_true')
    args = parser.parse_args()
    if study is None:
        study = args.study
    name, takes = REELS[study]
    out = args.out or ROOT/'design/atlas'/study/(name+'.mp4')
    quality = args.quality if args.quality is not None else {'cinders':15,'patrols':17.5,'rotors':17,'jets':17,'arrivals':17}.get(study,16)
    if not 0<=quality<=51: parser.error('CRF must be between 0 and 51')
    folder = args.folder
    if args.encoder:
        encoder = str(args.encoder)
    else:
        import imageio_ffmpeg
        encoder = imageio_ffmpeg.get_ffmpeg_exe()
    ff = [encoder, '-v', 'error', '-nostdin', '-threads', '2']
    files, parts = collect(ff, folder, takes)
    pcm = save_mix(folder, parts)
    if not args.audio_only:
        render(ff, files, pcm, out, takes, quality)
        if study=='roll': sync_grid(folder,out,takes)


if __name__ == '__main__':
    main()
