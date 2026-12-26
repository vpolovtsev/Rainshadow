"""[FICTIONAL] Assemble 15 live Sandbox photographs at the roster tile pitch."""
import argparse
from pathlib import Path
from PIL import Image, ImageFilter, ImageOps
from fetch import ROOT

ROWS = ('village', 'forest', 'city', 'desert', 'tundra')
KINDS = ('stone', 'hedge', 'fence')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('capture', type=Path, help='Output from inspect_player.py boundary-cards')
    args = parser.parse_args()
    record = (args.capture / 'run.txt').read_text(encoding='utf-8')
    assert 'END failures=0' in record and 'HEADLESS' not in record
    atlas = Image.new('RGB', (600,640))
    for row, zone in enumerate(ROWS):
        for col, kind in enumerate(KINDS):
            key = zone + ('-back-' if kind=='stone' and zone in ('city','forest','tundra') else '-') + kind
            with Image.open(args.capture / (key+'.png')) as source:
                assert source.width >= 1920 and source.height >= 1080
                tile = ImageOps.fit(source.convert('RGB'),(192,120),Image.Resampling.LANCZOS)
            tile = tile.filter(ImageFilter.UnsharpMask(radius=1.12,percent=69,threshold=2))
            # Extrude four pixels of border to avoid bleeding in the menu.
            x, y = 200*col, 128*row
            for a,b,c,d in ((0,1,0,4),(0,192,4,196),(191,192,196,200)):
                for e,f,g,h in ((0,1,0,4),(0,120,4,124),(119,120,124,128)):
                    atlas.paste(tile.crop((a,e,b,f)).resize((d-c,h-g)),(x+c,y+g))
    atlas.save(ROOT/'assets/field/cards.bin',format='PNG',compress_level=9)
    print('Wrote 15 photographs from',args.capture)


if __name__=='__main__':
    main()
