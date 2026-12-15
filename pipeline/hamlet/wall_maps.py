"""[FICTIONAL] Authoring only. Retrieve the five CC0 wall surface studies.
No game or release build needs the sources or any network connection.
"""
import argparse
from concurrent.futures import ThreadPoolExecutor
import hashlib
from pathlib import Path
import re
import urllib.request

directory=Path('.work/walls51')
ledger=Path('reference/hamlet/SOURCES.txt').read_text(encoding='utf-8')
rows=re.findall(r'^(https://dl\.polyhaven\.org/file/ph-assets/Textures/png/1k/\w+/\w+_1k\.png)\nSHA-256 (\w{64})$',
                ledger.split('Surface losses. CC0 1.0 via Poly Haven.',1)[1],re.M)
parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument('--fetch',action='store_true',help='Download missing files after verifying the source ledger')
args=parser.parse_args()


def check(pair):
    url,sha=pair
    path=directory/url.split('/')[-1]
    if not path.is_file() and args.fetch:
        req=urllib.request.Request(url,headers={'User-Agent':'Rainshadow offline CC0 materials'})
        with urllib.request.urlopen(req,timeout=50) as stream:
            data=stream.read()
        if hashlib.sha256(data).hexdigest()!=sha:
            raise ValueError(f'Unexpected data for {path}')
        path.write_bytes(data)
    if not path.is_file() or hashlib.sha256(path.read_bytes()).hexdigest()!=sha:
        raise ValueError(f'Missing or changed scan {path}')
    return path.name


if __name__=='__main__':
    if len(set(rows))!=20:raise ValueError('Incomplete wall ledger')
    directory.mkdir(exist_ok=True,parents=True)
    with ThreadPoolExecutor(3) as pool:
        checked=list(pool.map(check,rows))
    print('PASS',len(checked),'wall maps')
