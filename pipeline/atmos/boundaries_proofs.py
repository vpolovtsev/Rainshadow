"""[FICTIONAL] Game study. Preserve native stills from a complete Windows player run."""
from argparse import ArgumentParser

from road_proofs import export_frames, ROOT


PAIRS = [
    ('low-rail', 'section-low-rail'),
    ('over-rail', 'section-over-rail'),
    ('over-rail-smoke', 'section-over-rail-smoke'),
    ('near-side', 'section-near-side'),
    ('sheltered', 'section-sheltered'),
    ('flank', 'section-flank'),
    ('shelter-ui', 'section-shelter-ui'),
    ('palette', 'section-palette'),
    ('village-burst', 'impact-village-burst'),
    ('village-breach', 'impact-village-breach'),
    ('city-breach', 'impact-city-breach'),
    ('tundra-breach', 'impact-tundra-breach'),
    ('village-drive', 'village-village-drive'),
    ('village-fold', 'village-village-fold'),
    ('village-cross', 'village-village-cross'),
    ('village-leaves', 'village-village-leaves'),
    ('village-opening', 'village-village-opening'),
    ('village-rest', 'village-village-rest'),
    ('village-wild-stone', 'village-village-wild-stone'),
    ('village-wild-hedge', 'village-village-wild-hedge'),
    ('village-wild-fence', 'village-village-wild-fence'),
    ('village-border', 'village-village-border'),
    ('village-scuff', 'village-village-scuff'),
    ('forest-drive', 'forest-forest-drive'),
    ('forest-fold', 'forest-forest-fold'),
    ('forest-cross', 'forest-forest-cross'),
    ('forest-leaves', 'forest-forest-leaves'),
    ('forest-opening', 'forest-forest-opening'),
    ('forest-rest', 'forest-forest-rest'),
    ('forest-wild-stone', 'forest-forest-wild-stone'),
    ('forest-wild-hedge', 'forest-forest-wild-hedge'),
    ('forest-wild-fence', 'forest-forest-wild-fence'),
    ('forest-border', 'forest-forest-border'),
    ('forest-scuff', 'forest-forest-scuff'),
    ('city-drive', 'city-city-drive'),
    ('city-fold', 'city-city-fold'),
    ('city-cross', 'city-city-cross'),
    ('city-leaves', 'city-city-leaves'),
    ('city-opening', 'city-city-opening'),
    ('city-rest', 'city-city-rest'),
    ('city-wild-stone', 'city-city-wild-stone'),
    ('city-wild-hedge', 'city-city-wild-hedge'),
    ('city-wild-fence', 'city-city-wild-fence'),
    ('city-border', 'city-city-border'),
    ('city-scuff', 'city-city-scuff'),
    ('desert-drive', 'desert-desert-drive'),
    ('desert-fold', 'desert-desert-fold'),
    ('desert-cross', 'desert-desert-cross'),
    ('desert-leaves', 'desert-desert-leaves'),
    ('desert-opening', 'desert-desert-opening'),
    ('desert-rest', 'desert-desert-rest'),
    ('desert-wild-stone', 'desert-desert-wild-stone'),
    ('desert-wild-hedge', 'desert-desert-wild-hedge'),
    ('desert-wild-fence', 'desert-desert-wild-fence'),
    ('desert-border', 'desert-desert-border'),
    ('desert-scuff', 'desert-desert-scuff'),
    ('tundra-drive', 'tundra-tundra-drive'),
    ('tundra-fold', 'tundra-tundra-fold'),
    ('tundra-cross', 'tundra-tundra-cross'),
    ('tundra-leaves', 'tundra-tundra-leaves'),
    ('tundra-opening', 'tundra-tundra-opening'),
    ('tundra-rest', 'tundra-tundra-rest'),
    ('tundra-wild-stone', 'tundra-tundra-wild-stone'),
    ('tundra-wild-hedge', 'tundra-tundra-wild-hedge'),
    ('tundra-wild-fence', 'tundra-tundra-wild-fence'),
    ('tundra-border', 'tundra-tundra-border'),
    ('tundra-scuff', 'tundra-tundra-scuff'),
]


if __name__ == '__main__':
    parser=ArgumentParser(description=__doc__)
    parser.add_argument('capture', help='name of the completed 4K run in captures')
    folder=ROOT/'design/atlas/boundaries'
    sizes=export_frames(ROOT/'captures'/parser.parse_args().capture,folder,PAIRS)
    print(f'{len(sizes)} native stills, {sum(sizes)/2**20:.1f} MiB')
