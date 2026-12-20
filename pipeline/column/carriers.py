"""[FICTIONAL] Bake the four exterior bodies for the road exhibit.

python -B pipeline/column/carriers.py [--quick] [140 141 142 143]
Sources, credits, animation fits and follow-up bakes in design/CARRIERS.md.
"""
import os
for name in ('OMP_NUM_THREADS','MKL_NUM_THREADS','OPENBLAS_NUM_THREADS'):
    os.environ[name] = '1'
from concurrent.futures import ProcessPoolExecutor
import argparse

from roadstudies import nato, russia
from forward import china, iran

BUILDERS = {140:nato,141:china,142:russia,143:iran}


def build(key,quick):
    m = BUILDERS[key]()
    m.write(quick)


if __name__=='__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('keys',nargs='*',type=int)
    parser.add_argument('--quick',action='store_true')
    args = parser.parse_args()
    keys = sorted(set(args.keys or BUILDERS))
    if any(k not in BUILDERS for k in keys):
        parser.error('Choose 140, 141, 142 or 143')
    with ProcessPoolExecutor(max_workers=min(len(keys),4)) as pool:
        list(pool.map(build,keys,[args.quick]*len(keys)))
