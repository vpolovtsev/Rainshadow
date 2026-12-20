"""[FICTIONAL] Bake the four exterior bodies for the patrol exhibit.

python -B pipeline/column/patrols.py [--quick] [130 131 132 133]
Sources, credits, animation fits and follow-up bakes in design/PATROLS.md.
"""
import os
for name in ('OMP_NUM_THREADS','MKL_NUM_THREADS','OPENBLAS_NUM_THREADS'):
    os.environ[name] = '1'
from concurrent.futures import ProcessPoolExecutor
import argparse

from cupolas import station
from motorpool import mengshi, tigr
from mrap import oshkosh
from toofan import toofan

BUILDERS = {130:oshkosh,131:mengshi,132:tigr,133:toofan}


def build(key,quick):
    m = BUILDERS[key]()
    station(m)
    m.write(quick)


if __name__=='__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('keys',nargs='*',type=int)
    parser.add_argument('--quick',action='store_true')
    args = parser.parse_args()
    keys = sorted(set(args.keys or BUILDERS))
    if any(k not in BUILDERS for k in keys):
        parser.error('Choose 130, 131, 132 or 133')
    with ProcessPoolExecutor(max_workers=min(len(keys),4)) as pool:
        list(pool.map(build,keys,[args.quick]*len(keys)))
