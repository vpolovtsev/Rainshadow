"""Optional, authoring only. Fetch unmodified CC0 masters and build attribution list."""
import argparse
import hashlib
import requests
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
REF = ROOT / 'reference/atmos'
RAW = REF / 'raw'

# Each tuple pairs the creator's page with the exact public file (not an API key or a session link).
OGA = [
    ('Thimras', 'park-ambiences', 'park_ambience_wind.wav', 'field air'),
    ('isaiah658', 'ambient-bird-sounds', 'birds-isaiah658_0.ogg', 'day wildlife'),
    ('Ted Kerr / Wolfgang_', 'crickets-ambient-noise-loopable', 'crickets_1.mp3', 'night wildlife'),
    ('IgnasD', 'high-traffic-road-sounds', 'gatve%20Varniu_2.ogg', 'distant city traffic'),
    ('WuxiaScrub', 'rain-long-thunder', 'rain-thunder.ogg', 'rain, distant weather, low impact tails'),
    ('Tsorthan Grove', 'storm-arwen-2022', 'storm_arwen_2022.flac', 'exposed wind gusts'),
    ('rubberduck', '75-cc0-breaking-falling-hit-sfx', 'sfx_breaking_and_falling.zip', 'short breaks, loose window glass and bright contacts'),
    ('Till Behrend / TinyWorlds', 'glass-break', 'glass_breaking.wav', 'lower register of window release and scattering'),
    ('rubberduck', '40-cc0-water-splash-slime-sfx', 'water-splash-slime-sfx.zip', 'water displaced by boots at an edge and during a crossing'),
    ('TinyWorlds', 'different-steps-on-wood-stone-leaves-gravel-and-mud', '%5Bkdd%5DDifferentSteps_0.zip', 'footfalls and ground disturbances'),
    ('Corsica_S via qubodup', '42-snow-and-gravel-footsteps', 'corsica_s-walking_in_snow.7z', 'footfalls on ice'),
    ('Brian MacIntosh / BMacZero', 'metal-impact-sounds', 'clink2.wav', 'resonances, UI'),
    ('Brian MacIntosh / BMacZero', 'metal-impact-sounds', 'thud2.wav', 'near impacts'),
    ('Brian MacIntosh / BMacZero', 'metal-impact-sounds', 'thud3.wav', 'near impacts, construction'),
    ('Spring Spring', 'tape-recorder-opening-and-closing-sound-effects', 'tape_recorder_closing.wav', 'interface detents'),
    ('bart', 'chain-winch-sounds', 'winch.zip', 'mechanical movement'),
    ('looneybits', 'car-engine-start-up-02', 'engine_start_up_01.wav', 'road engine bed'),
    ('WuxiaScrub', 'helicopter-sfx', 'heli_0.ogg', 'rotor sound, pitched drone textures'),
    ('domasx2 / PDSounds', 'racing-car-engine-sound-loops', 'loop_0.wav', 'engine idle'),
]


def sources():
    for artist, page, file, use in OGA:
        yield (artist, 'https://opengameart.org/content/' + page,
               'https://opengameart.org/sites/default/files/' + file, use)
    yield ('djfroyd', 'https://freesound.org/people/djfroyd/sounds/379883/',
           'https://cdn.freesound.org/previews/379/379883_4766646-hq.ogg', 'excavator motion')
    name = 'Pa._Guard_aviators_practice_%27dust%27_landings_in_Texas_desert_130107-A-ZZ999-999.jpg'
    yield ('1st Lt. Katherine Kaliski', 'https://commons.wikimedia.org/wiki/File:' + name,
           'https://thumb.wikimedia.org/wikipedia/commons/thumb/4/47/' + name + '/500px-' + name,
           'Public domain, US Army. Visual reference only: dust color, density, dissipation.')


def fetch(entry):
    _, _, url, _ = entry
    path = RAW / url.split('/')[-1]
    if path.exists():
        return
    headers = {'User-Agent': 'RainshadowFieldArt/1.0 (Offline game art study; attribution at reference/atmos/SOURCES.txt)'}
    with requests.get(url, headers=headers, timeout=120) as response:
        response.raise_for_status()
        data = response.content
        if data[:4] not in (b'OggS', b'RIFF', b'fLaC', b'7z\xbc\xaf', b'PK\x03\x04') and not data.startswith((b'ID3', b'\xff\xfb', b'\xff\xd8\xff')):
            raise ValueError(url, data[:30])
        print(path.name, len(data), flush=True)
        path.write_bytes(data)


def credits():
    lines = ['RAINSHADOW / SOUND AND FIELD EFFECTS', '',
             'Audio recordings below: CC0 1.0 Universal, public domain dedication.',
             'https://creativecommons.org/publicdomain/zero/1.0/',
             'Raw public downloads retained unmodified under reference/atmos/raw/.',
             'Production audio edits: selection, noise filtering, crossfade loops, pitch and',
             'timbre shaping, layering with original synthesis, spatial mono or stereo mix,',
             'level mastering and encoding. See pipeline/atmos for reproducible recipes.',
             'Particle density and erosion maps: original procedural artwork.', '']
    for name, page, url, use in sources():
        path = RAW / url.split('/')[-1]
        with path.open('rb') as f:
            sha = hashlib.file_digest(f, 'sha256').hexdigest()
        lines += [name + ' | ' + use, page, url, 'SHA256 ' + sha, '']
    (REF / 'SOURCES.txt').write_text('\n'.join(lines), encoding='utf-8')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--fetch', action='store_true')
    if parser.parse_args().fetch:
        RAW.mkdir(parents=True, exist_ok=True)
        for item in sources():
            fetch(item)
    credits()
