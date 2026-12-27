"""Run the [FICTIONAL] game regressions without opening any windows.
python -B tests/check.py
python -B tests/check.py --release --replay player
python -B tests/check.py --only operations-720 operations-2160 --replay source
"""
import argparse
from datetime import datetime
import hashlib
import os
from pathlib import Path
import re
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[1]
WORK = ROOT / '.work'
ENGINE = ROOT / 'runtime/Godot_v4.8-stable_win64_console.exe'
PLAYER = ROOT / 'player'
DUMMY = ['--headless', '--accessibility-driver', 'dummy']
BAD = re.compile(r'(?:^|\s)(?:ERROR:|WARNING:|FAIL |SCRIPT ERROR:|Parse Error:)|END failures=[1-9]', re.M)
SCRIPTS = ['shaders', 'field_cover', 'field_art', 'trenches', 'reports', 'deployments', 'groundfall', 'discovery', 'landing_space', 'smoke', 'shot_dust', 'wakes', 'whiteout', 'exhaust', 'cadence', 'jets', 'air_loss', 'hangar', 'aircrew', 'rotors', 'sky_clock', 'textiles', 'eyes', 'headwear', 'luggage', 'lens', 'coatings', 'carriage', 'sandbox', 'scenery', 'yards', 'utilities', 'curb', 'grade', 'street_rays', 'roofline', 'preview', 'networks', 'audio', 'fire_mix', 'balance', 'editor', 'economy', 'income', 'simulation', 'earthworks', 'banks', 'debris', 'sift', 'ruts', 'understory', 'footfalls', 'rainwater', 'woodland', 'showers', 'lamps', 'drivers', 'parking', 'rollover', 'destruction', 'fracture', 'borders', 'rubble', 'openings', 'glass', 'wall_losses', 'billows', 'plumes', 'cinders', 'winter', 'startle', 'bodywork', 'wear', 'paint', 'wreckage', 'traverse', 'separation', 'links', 'tyres', 'sites', 'passages', 'interiors', 'delivery', 'return_walk', 'joinery', 'loading', 'actors', 'portraits', 'gestures', 'transitions', 'posture',
           'desk', 'station', 'catalogue', 'land', 'campaign', 'ten']
# Frame rates here advance the simulation clock only. Do not report them as GPU performance.
REPLAYS = {
    'skyline': ('--skyline --short', '1280x720', 30),
    'cinders-720': ('--plumes --cinders', '1280x720', 30),
    'cinders-film': ('--plumes --cinders --motion', '1920x1080', 30),
    'plumes-720': ('--plumes --short', '1280x720', 30),
    'plumes-film': ('--plumes --motion', '1920x1080', 30),
    'tyres-shoes': ('--tyres --shoes', '1280x720', 30),
    'tyres-720': ('--tyres --short', '1280x720', 30),
    'tyres-film': ('--tyres --motion', '1920x1080', 30),
    'sampling': ('--sampling --short', '1280x720', 30),
    'fracture-720': ('--fracture', '1280x720', 30),
    'fracture-load': ('--fracture --fracture-load', '1280x720', 30),
    'fracture-film': ('--fracture --motion', '1920x1080', 30),
    'patrol-report': ('--patrol-report', '1280x720', 30),
    'road-report': ('--road-report', '1280x720', 30),
    'foot-report': ('--foot-report', '1280x720', 30),
    'foot-film': ('--foot-report --motion', '1920x1080', 30),
    'startle-720': ('--startle', '1280x720', 30),
    'startle-film': ('--startle --motion', '1920x1080', 30),
    'winter-720': ('--winter', '1280x720', 30),
    'winter-film': ('--winter --motion', '1920x1080', 30),
    'yards-720': ('--yards --short', '1280x720', 30),
    'yards-film': ('--yards --motion', '1920x1080', 30),
    'skyline-film': ('--skyline --motion', '1920x1080', 30),
    'bays-720': ('--bays', '1280x720', 30),
    'scrap': ('--scrap', '1920x1080', 30),
    'corners-720': ('--corners', '1280x720', 30),
    'corners-2160': ('--corners', '3840x2160', 30),
    'streets-720': ('--streets', '1280x720', 30),
    'streets-2160': ('--streets', '3840x2160', 30),
    'scenery-720': ('--scenery', '1280x720', 30),
    'scenery-2160': ('--scenery', '3840x2160', 30),
    'frames-720': ('--frames', '1280x720', 30),
    'frames-2160': ('--frames', '3840x2160', 30),
    'sandbox-720': ('--sandbox', '1280x720', 30),
    'sandbox-2160': ('--sandbox', '3840x2160', 30),
    'parked': ('--parked', '1920x1080', 30),
    'costume': ('--stride --costume', '1280x720', 30),
    'costume-film': ('--stride --costume --motion', '1920x1080', 30),
    'drive-lane': ('--rollover', '1280x720', 30),
    'drive-film': ('--rollover --motion', '1920x1080', 30),
    'loss-film': ('--stride --fleet --loss --motion', '1920x1080', 30),
    'loss': ('--stride --fleet --loss', '1280x720', 30),
    'links-film': ('--stride --fleet --links --motion', '1920x1080', 30),
    'links-view': ('--stride --fleet --links', '1280x720', 30),
    'porters': ('--stride --porters --all', '1280x720', 30),
    'porters-film': ('--stride --porters --motion', '1920x1080', 30),
    'jets-pairs': ('--stride --jets --pairs', '1280x720', 30),
    'jets-seats': ('--stride --jets --seats --bank', '1280x720', 30),
    'falls-film': ('--stride --groundfall --motion', '1920x1080', 30),
    'start-seed': ('--stride --deployments', '1280x720', 30),
    'whiteout-camera': ('--stride --whiteout', '1280x720', 30),
    'whiteout-night': ('--stride --whiteout --night-screen', '1280x720', 30),
    'whiteout-line': ('--stride --whiteout --line-screen --cost-screen', '1280x720', 30),
    'whiteout-line-film': ('--stride --whiteout --line-screen --motion', '1280x720', 30),
    'whiteout-film': ('--stride --whiteout --motion', '1920x1080', 30),
    'wakes-convoy': ('--stride --wakes --convoy', '1280x720', 30),
    'wakes-convoy-film': ('--stride --wakes --convoy --motion', '1920x1080', 30),
    'wakes-camera': ('--stride --wakes', '1280x720', 30),
    'wakes-film': ('--stride --wakes --motion', '1920x1080', 30),
    'wakes-cold': ('--stride --wakes --frost', '1280x720', 30),
    'wakes-cold-film': ('--stride --wakes --frost --motion', '1920x1080', 30),
    'wakes-wet': ('--stride --wakes --wet', '1280x720', 30),
    'wakes-wet-film': ('--stride --wakes --wet --motion', '1920x1080', 30),
    'wakes-repeat': ('--stride --wakes --compaction', '1280x720', 30),
    'wakes-repeat-cold': ('--stride --wakes --frost --compaction', '1280x720', 30),
    'wakes-city': ('--stride --wakes --asphalt', '1280x720', 30),
    'wakes-rotor': ('--stride --wakes --lift', '1280x720', 30),
    'wakes-rotor-film': ('--stride --wakes --lift --motion', '1920x1080', 30),
    'dust-camera': ('--stride --shot-dust', '1280x720', 30),
    'exhaust-camera': ('--stride --exhaust', '1280x720', 30),
    'exhaust-frost': ('--stride --exhaust --frost', '1280x720', 30),
    'exhaust-film': ('--stride --exhaust --motion', '1920x1080', 30),
    'exhaust-time': ('--stride --exhaust --time-exhaust', '1280x720', 30),
    'motor-camera': ('--stride --motors', '1280x720', 30),
    'station-720': ('--station', '1280x720', 30),
    'station-wide': ('--station', '3440x1440', 30),
    'station-2160': ('--station', '3840x2160', 30),
    'desk-camera': ('--desk', '1280x720', 30),
    'desk-ten': ('--desk --stress', '1280x720', 30),
    'desk-wide': ('--desk --caspian', '3440x1440', 30),
    'smoke-camera': ('--stride --screen', '1280x720', 30),
    'discovery-camera': ('--stride --discovery', '1280x720', 30),
    'boundaries-camera': ('--stride --field-cover', '1280x720', 30),
    'boundaries-film': ('--stride --field-cover --motion', '1280x720', 30),
    'revetments-film': ('--stride --trenches --motion', '1280x720', 30),
    'revetments': ('--stride --trenches', '1280x720', 30),
    'spaceport-film': ('--stride --spaceport --motion', '1280x720', 30),
    'spaceport': ('--stride --spaceport', '1280x720', 30),
    'firing-line': ('--stride --firing-line', '1280x720', 30),
    'reports-film': ('--stride --reports --motion', '1920x1080', 30),
    'reports-camera': ('--stride --reports', '1280x720', 30),
    'falls': ('--stride --groundfall --all', '1280x720', 30),
    'falls-field': ('--stride --groundfall --sandbox-floor', '1280x720', 30),
    'jets-pass': ('--stride --jets --pass', '1280x720', 30),
    'jets-film': ('--stride --jets --motion', '1920x1080', 30),
    'rotors-seats': ('--stride --rotors --seats', '1280x720', 30),
    'rotors-pair': ('--stride --rotors --pair', '1280x720', 30),
    'airfield': ('--airfield', '1280x720', 30),
    'arrivals-film': ('--stride --arrivals --motion', '1920x1080', 30),
    'arrivals': ('--stride --arrivals --all', '1280x720', 30),
    'rotors-lift': ('--stride --rotors --lift', '1280x720', 30),
    'rotors-film': ('--stride --rotors --motion', '1920x1080', 30),
    'patrols': ('--stride --patrols --all', '1280x720', 30),
    'patrols-film': ('--stride --patrols --motion', '1920x1080', 30),
    'carriers': ('--stride --carriers --all', '1280x720', 30),
    'carriers-film': ('--stride --carriers --motion', '1920x1080', 30),
    'guns': ('--stride --fleet --guns', '1280x720', 30),
    'guns-film': ('--stride --fleet --guns --motion', '1920x1080', 30),
    'fleet-film': ('--stride --fleet --motion', '1920x1080', 30),
    'fleet': ('--stride --fleet --short', '1280x720', 30),
    'posture-view': ('--stride --low-walk', '1280x720', 30),
    'posture-film': ('--stride --low-walk --motion', '1920x1080', 30),
    'drill': ('--stride --drill', '1280x720', 30),
    'drill-film': ('--stride --drill --motion', '1920x1080', 30),
    'stride': ('--stride', '1280x720', 30),
    'packs': ('--stride --packs', '1280x720', 30),
    'packs-film': ('--stride --packs --motion', '1920x1080', 30),
    'fittings': ('--stride --fittings', '1280x720', 30),
    'fittings-film': ('--stride --fittings --motion', '1920x1080', 30),
    'faces': ('--stride --faces', '1280x720', 30),
    'faces-film': ('--stride --faces --motion', '1920x1080', 30),
    'wet-drive': ('--gloss', '1280x720', 30),
    'lighting': ('--lighting', '1280x720', 30),
    'operations-720': ('--operations', '1280x720', 30),
    'operations-1080': ('--operations', '1920x1080', 30),
    'operations-2160': ('--operations', '3840x2160', 30),
    'workshops-720': ('--workshops', '1280x720', 30),
    'workshops': ('--workshops', '1920x1080', 30),
    'workshops-2160': ('--workshops', '3840x2160', 30),
    'roster': ('--roster --motion', '1920x1080', 30),
    'tailoring': ('--tailoring', '1280x720', 30),
    'lenses': ('--lenses', '1280x720', 30),
    'joiners': ('--joiners', '1280x720', 30),
    'meadow': ('--meadow', '1280x720', 30),
    'districts': ('--districts', '1600x900', 30),
    'regions': ('--landscapes', '1600x900', 30),
    'weather': ('--stress', '1920x1080', 30),
    'air': ('--air', '1920x1080', 30),
    'match': ('--outcome', '1600x900', 10),
    'damage': ('--damage --motion', '1920x1080', 30),
    'bankfall': ('--bankfall', '1280x720', 30),
    'soil': ('--soil', '1920x1080', 30),
}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--release', action='store_true', help='Also check the installed release and scratch overrides')
    parser.add_argument('--replay', choices=('source','player'), help='Add headless viewport input replays')
    parser.add_argument('--only', nargs='+', help='Select a subset by name')
    parser.add_argument('--source-only', action='store_true', help='Omit checks for local research media and art proofs')
    opts = parser.parse_args()
    cases = ['content', *SCRIPTS, 'panels']
    if opts.release:
        cases += ['packaged', 'installed']
    if opts.replay:
        cases += REPLAYS
    if opts.only:
        if any(name not in cases for name in opts.only):
            parser.error('Available cases with these options are ' + ', '.join(cases))
        cases = list(dict.fromkeys(opts.only))
    tag = 'check-' + datetime.now().strftime('%Y%m%d-%H%M%S') + '-' + str(os.getpid())
    out = WORK / tag
    out.mkdir(parents=True)
    profile = out / 'profile'
    profile.mkdir()
    env = dict(os.environ, TMP=str(out), TEMP=str(out), APPDATA=str(profile), LOCALAPPDATA=str(profile),
               PYTHONUTF8='1', PYTHONDONTWRITEBYTECODE='1')
    print('Headless checks only. Logs at',out,flush=True)
    # Use the built-in roster for scripted walkthroughs even when the player has local overrides.
    release = out / 'player'
    images = ['Rainshadow.exe', 'Rainshadow.pck']
    if (PLAYER/'rainshadow_grade.dll').is_file():
        images.append('rainshadow_grade.dll')
    if opts.replay=='player' or 'packaged' in cases:
        release.mkdir()
        for name in images:
            os.link(PLAYER/name,release/name)
    paths = [PLAYER/name for name in ('balance.json','display.cfg')]
    def signatures():
        return [hashlib.sha256(p.read_bytes()).hexdigest() if p.exists() else None for p in paths]
    initial = signatures()
    failed = []
    report = []
    for name in cases:
        log = out / (name+'.log')
        engine = out / (name+'.engine.log')
        trace = None
        start = time.monotonic()
        required = []
        if name in SCRIPTS:
            script = 'campaign' if name=='ten' else name
            # Skin streaming waits for worker threads while the frame clock runs.
            # Bound the frame rate so busy disk I/O cannot exhaust 210 empty frames.
            cadence = ['--max-fps', '100', '--quit-after', '9000'] if name in ('bodywork','drivers','wear','paint','hangar','aircrew','rotors','jets','audio','air_loss','fire_mix','traverse') else ['--quit-after', '210']
            cmd = [ENGINE,*DUMMY,'--path',ROOT,'--log-file',engine,*cadence,
                   '--script','res://tests/'+script+'.gd']
            if name=='ten':
                cmd += ['--','ten']
            required = ['END failures=0' if name in ['shaders','station','field_cover','field_art','reports','deployments','groundfall','discovery','landing_space','smoke','shot_dust','wakes','whiteout','exhaust','cadence','jets','hangar','aircrew','rotors','air_loss','yards','sky_clock','textiles','eyes','headwear','luggage','lens','coatings','carriage','sandbox','scenery','utilities','curb','grade','street_rays','roofline','preview','networks','audio','fire_mix','ten','campaign','land','banks','sift','destruction','fracture','borders','ruts','footfalls','rainwater','passages','interiors','return_walk','rubble','openings','glass','wall_losses','billows','plumes','cinders','winter','startle','bodywork','wear','paint','wreckage','traverse','separation','links','tyres','posture','economy','gestures','transitions','loading','portraits','woodland','showers','lamps','drivers','rollover'] else 'PASS ']
        elif name=='content':
            cmd = [sys.executable,'-B',ROOT/'tests/content.py']
            if opts.source_only:
                cmd.append('--source-only')
            required = ['PASS developer labels', 'checkout assets' if opts.source_only else 'reference entries']
        elif name=='panels':
            cmd = [sys.executable,'-B',ROOT/'tests/panels.py','--proof']
            required = ['END failures=0']
        elif name=='packaged':
            cmd = [sys.executable,'-B',ROOT/'tests/packaged_balance.py',out]
            required = ['PASS Balance file built-in','PASS Invalid NATO','PASS Balance file error','PASS Balance editor ready  /  Compare forces']
        elif name=='installed':
            cmd = [PLAYER/'Rainshadow.exe',*DUMMY,'--log-file',engine,'--','--check-balance']
            required = ['Balance errors 0', 'Iran / recovery']
        else:
            flags,size,fps = REPLAYS[name]
            source = opts.replay=='source'
            exe = ENGINE if source else release/'Rainshadow.exe'
            label = f'{tag}-{name}' if source else name
            trace = (ROOT if source else out)/'captures'/label/'run.txt'
            # Damage lenses can drain thousands of dummy frames waiting for a
            # skin. Both the skin test and this runner have wall-time deadlines.
            streams = name=='guns' or name.startswith(('arrivals','carriers','rotors','patrols','patrol-report','links','loss','workshops','scrap','tyres','plumes','cinders','bays'))
            guard = [] if streams else ['--quit-after','5000']
            cmd = [exe,*DUMMY,'--resolution',size,'--fixed-fps',str(fps),*guard,
                   *(['--path',ROOT] if source else []),'--log-file',engine,'--','--inspect-field','--logic-size='+size,
                   '--set='+label,*flags.split()]
            x,y=size.split('x')
            required = ['Source project' if source else 'Packaged player', f'HEADLESS   /   ({x}.0, {y}.0)',
                        'PASS Deploy enters live field','END failures=0']
        code = -1
        with log.open('wb') as stream:
            try:
                code = subprocess.run(cmd,cwd=ROOT,env=env,creationflags=subprocess.CREATE_NO_WINDOW,
                                      stdout=stream,stderr=subprocess.STDOUT,timeout=320).returncode
            except (subprocess.TimeoutExpired,OSError) as exc:
                stream.write(str(exc).encode('utf8'))
        def read(path):
            return path.read_text(encoding='utf8',errors='replace') if path and path.exists() else ''
        if name=='packaged':
            # Also restore isolation after an interrupted subprocess.
            for sidecar in ('balance.json','balance.json.bak','display.cfg'):
                if (release/sidecar).exists():
                    (release/sidecar).unlink()
                    failed.append('packaged left '+sidecar)
        output = read(log)+'\n'+read(engine)
        text = read(trace) if trace else output
        missing = [s for s in required if s not in text]
        errors = [line for line in (output+'\n'+text).splitlines() if BAD.search(line)]
        ok = code==0 and not missing and not errors
        if not ok:
            failed.append(name)
        msg = f"{'PASS' if ok else 'FAIL'} {name} ({time.monotonic()-start:.2f}s)"
        if not ok:
            msg += f' exit={code} missing={missing} errors={errors[:3]}'
        report.append(msg)
        print(msg,flush=True)
        (out/'report.txt').write_text('\n'.join(report)+'\n',encoding='utf8')
    if release.is_dir():
        # A Windows image lock can outlive the last child. Retain a locked
        # hard link with its own run's logs rather than deleting a live file.
        retained=False
        for file in reversed(images):
            target=release/file
            try:
                target.unlink()
            except PermissionError as exc:
                if getattr(exc,'winerror',None)!=32: raise
                retained=True
                print('Windows still has the test image open. Preserved hard link at',target)
        if not retained: release.rmdir()
    if signatures()!=initial:
        failed.append('live settings changed during the checks')
    print(len(cases),'cases. Failures',failed,flush=True)
    return int(bool(failed))


if __name__=='__main__':
    raise SystemExit(main())
