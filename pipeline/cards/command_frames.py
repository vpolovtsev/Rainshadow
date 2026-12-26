"""[FICTIONAL] Collect menu and roster evidence from packaged inspection runs.

Run python -B pipeline/cards/command_frames.py release101 after the desk
captures. Preserve each display's pixel dimensions. Never bake review text
or a highlight into the frame. Use release102 --deployment for the 14 new views.
"""
from argparse import ArgumentParser
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import re
from PIL import Image

ROOT=Path(__file__).resolve().parents[2]
TARGET=ROOT/'design/atlas/command'
FOUR_K='02-command labels pair armor train build trench orbital map sectors advance one-ready screen map-smoke hit platoon manual'.split()
VIEWS={key:('desk-2160',key,3840,2160) for key in FOUR_K}
VIEWS.update({
    'boreal':('desk-hd','train',1280,720),
    'city':('desk-city','map',1920,1080),
    'cedar':('desk-woods','map',2560,1440),
    'wide':('desk-wide','armor',3440,1440),
    'directory':('desk-ten','directory',1280,720),
})


SETUP={key:('station-2160',key,3840,2160) for key in
       '01-deployment compare rockets rifle palette structures barriers sandbox-clock sandbox-smoke report history'.split()}
SETUP.update({
    'result':('final-match','04-result',1280,720),
    'compare-hd':('station-hd','compare',1280,720),
    'setup-wide':('station-wide','01-deployment',3440,1440),
    'clock-hd':('station-hd','sandbox-clock',1280,720),
})


def capture(label,tag,table):
    scene,name,width,height=table[tag]
    folder=ROOT/'captures'/(label+'-'+scene)
    log=(folder/'run.txt').read_text(encoding='utf8')
    assert 'Packaged player' in log and log.rstrip().endswith('END failures=0'),folder
    assert f'Native ({width}.0, {height}.0)' in log and f'PASS frame {name} ' in log,tag
    path=TARGET/(tag+'.webp')
    with Image.open(folder/(name+'.png')) as image:
        assert image.size==(width,height),tag
        image.convert('RGB').save(path,'WEBP',quality=91,method=5)
    return path.stat().st_size


def main():
    parser=ArgumentParser(description=__doc__)
    parser.add_argument('run')
    parser.add_argument('--deployment', action='store_true')
    args=parser.parse_args()
    table=SETUP if args.deployment else VIEWS
    assert re.fullmatch(r'[a-zA-Z0-9_-]+',args.run)
    TARGET.mkdir(parents=True,exist_ok=True)
    with ThreadPoolExecutor(max_workers=4) as pool:
        data=list(pool.map(lambda key:capture(args.run,key,table),table))
    print(len(data),'verified command views',sum(data),'bytes')


if __name__=='__main__':
    main()
