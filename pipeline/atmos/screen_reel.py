"""[FICTIONAL] Edit four uninterrupted player recordings on the captured draw clock.

python -B pipeline/atmos/screen_reel.py release100
"""
from argparse import ArgumentParser
from pathlib import Path

from imageio_ffmpeg import get_ffmpeg_exe
from field_reel import ROOT, collect, excerpt, render, save_mix


TAKES = {
    'shot-dust-film': [('main', 115), ('steel', 115), ('snap', 74), ('battery', 115)],
    'motors-film': [('diesel', 92), ('turbine', 96), ('riser', 87)],
    'motors-winter': [('diesel', 92), ('turbine', 96), ('riser', 87)],
    'smoke-film': [('throw', 56), ('cap', 71), ('bank', 81), ('clear', 89),
                   ('release', 74), ('withdraw', 109), ('haze', 87)]
}

# Draw names refer to the original player logs. No interpolated frames,
# synthetic camera movement, rescheduled sounds or duplicated exposures.
CUT = [
    ('shot-dust-film', 'main'), ('shot-dust-film', 'steel'), ('shot-dust-film', 'snap'),
    ('shot-dust-film', 'battery'), ('motors-film', 'turbine'), ('motors-film', 'diesel'),
    ('motors-film', 'riser'), ('motors-winter', 'diesel'),
    ('smoke-film', 'throw'), ('smoke-film', 'cap'), ('smoke-film', 'bank'), ('smoke-film', 'clear'),
    ('smoke-film', 'release'), ('smoke-film', 'withdraw'), ('smoke-film', 'haze')
]


def assemble(tag, output, preview=False, *, sessions=TAKES, cut=CUT, group='screens', limits=None,
             bitrate=14600):
    ff=[get_ffmpeg_exe(), '-v', 'error', '-nostdin', '-threads', '2']
    raw={}
    for scene, shots in sessions.items():
        folder=ROOT/'captures'/f'{tag}-{scene}'
        log=(folder/'run.txt').read_text(encoding='utf8')
        if not preview and 'Packaged player' not in log:
            raise ValueError(f'{folder} requires an exported player')
        print(scene, flush=True)
        frames, sound=collect(ff, folder, shots)
        start=0
        for (name, count), part in zip(shots, sound, strict=True):
            raw[scene,name]=(frames[start:start+count], part)
            start+=count
    files, parts, takes=[], [], []
    for source in cut:
        sequence, part=raw[source]
        # [FICTIONAL] Validate each original take against the full recording,
        # then allow a shorter cut at the end of an uninterrupted exposure.
        if limits and source in limits:
            stop=limits[source]
            if not 0<stop<len(sequence): raise ValueError((source,stop))
            sequence=sequence[:stop]
            part=excerpt(part,0,stop)
        takes.append(('/'.join(source), len(sequence)))
        print(f'{len(files):04d}  {takes[-1]}')
        files.extend(sequence)
        parts.append(part)
    work=ROOT/'captures'/f'{tag}-{group}'
    work.mkdir(exist_ok=True)
    pcm=save_mix(work, parts)
    render(ff, files, pcm, output, takes, 16.5, bitrate)


if __name__=='__main__':
    args=ArgumentParser(description=__doc__)
    args.add_argument('tag')
    args.add_argument('--preview', type=Path, help='local preview from source player runs')
    config=args.parse_args()
    assemble(config.tag, config.preview or ROOT/'design/atlas/screens/withdraw.mp4', bool(config.preview))
