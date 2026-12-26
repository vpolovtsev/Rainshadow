"""[FICTIONAL] Pack Rainshadow's five overhead studies into a mip-safe menu strip."""
from pathlib import Path
from PIL import Image, ImageOps

ROOT = Path(__file__).resolve().parents[2]
REGIONS = ('Village', 'Forest', 'City', 'Desert', 'Tundra')
CELL = 336, 192
PAD = 8


def build():
    out = Image.new('RGBA', (CELL[0]*len(REGIONS), CELL[1]))
    for index, name in enumerate(REGIONS):
        with Image.open(ROOT/'design/atlas'/f'quarter-{name}.webp') as source:
            pic = ImageOps.fit(source.convert('RGBA'), (320, 176), method=Image.Resampling.LANCZOS)
        x = index*CELL[0]
        out.paste(pic, (x+PAD, PAD))
        for edge in [0, 319]:
            left = x if not edge else x+328
            out.paste(pic.crop((edge, 0, edge+1, 176)).resize((PAD, 176)), (left, PAD))
        for edge in [8, 183]:
            row = out.crop((x, edge, x+CELL[0], edge+1))
            out.paste(row.resize((CELL[0], PAD)), (x, 0 if edge==8 else 184))
    return out


if __name__ == '__main__':
    path = ROOT / 'assets/desk/fields.bin'
    build().save(path, 'PNG', optimize=True)
    print('Packed', len(REGIONS), 'regional studies into', path)
