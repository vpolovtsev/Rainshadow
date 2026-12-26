"""[FICTIONAL] Native Windows frames. Run screens_proofs.py release100."""
from argparse import ArgumentParser
from road_proofs import ROOT, export_frames


VIEWS = {
    'shot-dust-2160': [
    ('main-flash', 'gun-main-flash'),
    ('main-roll', 'gun-main-roll'),
    ('main-push', 'gun-main-push'),
    ('main-contact', 'gun-main-contact'),
    ('main-strike', 'gun-main-strike'),
    ('main-wash', 'gun-main-wash'),
    ('main-carry', 'gun-main-carry'),
    ('main-command', 'gun-main-command'),
    ('main-fast', 'gun-main-fast'),
    ('snap-contact', 'small-snap-contact'),
    ('snap-strike', 'small-snap-strike'),
    ('snap-flash', 'small-snap-flash'),
    ('snap-roll', 'small-snap-roll'),
    ('patrol-flash', 'small-patrol-flash'),
    ('patrol-roll', 'small-patrol-roll'),
    ('patrol-contact', 'small-patrol-contact'),
    ('patrol-strike', 'small-patrol-strike'),
    ('battery-flash', 'howitzer-battery-flash'),
    ('battery-roll', 'howitzer-battery-roll'),
    ('battery-push', 'howitzer-battery-push'),
    ('battery-contact', 'howitzer-battery-contact'),
    ('battery-strike', 'howitzer-battery-strike'),
    ('battery-wash', 'howitzer-battery-wash'),
    ('battery-carry', 'howitzer-battery-carry'),
    ('battery-command', 'howitzer-battery-command'),
    ],
    'shot-dust-wet-2160': [
    ('main-flash', 'wet-main-flash'),
    ('main-roll', 'wet-main-roll'),
    ('main-strike', 'wet-main-strike'),
    ('main-carry', 'wet-main-carry'),
    ('snap-contact', 'wet-snap-contact'),
    ('battery-roll', 'wet-battery-roll'),
    ('battery-strike', 'wet-battery-strike'),
    ],
    'shot-dust-cold-2160': [
    ('main-flash', 'cold-main-flash'),
    ('main-roll', 'cold-main-roll'),
    ('main-strike', 'cold-main-strike'),
    ('main-carry', 'cold-main-carry'),
    ('snap-contact', 'cold-snap-contact'),
    ('battery-roll', 'cold-battery-roll'),
    ('battery-strike', 'cold-battery-strike'),
    ],
    'motors-2160': [
    ('20-idle', 'grille-20-idle'),
    ('20-load', 'grille-20-load'),
    ('20-moving', 'grille-20-moving'),
    ('21-load', 'grille-21-load'),
    ('21-moving', 'grille-21-moving'),
    ('22-idle', 'grille-22-idle'),
    ('22-load', 'grille-22-load'),
    ('22-moving', 'grille-22-moving'),
    ('23-load', 'grille-23-load'),
    ('23-moving', 'grille-23-moving'),
    ('30-idle', 'tracked-30-idle'),
    ('30-load', 'tracked-30-load'),
    ('30-moving', 'tracked-30-moving'),
    ('31-load', 'tracked-31-load'),
    ('31-moving', 'tracked-31-moving'),
    ('32-load', 'tracked-32-load'),
    ('33-load', 'tracked-33-load'),
    ('33-moving', 'tracked-33-moving'),
    ('143-idle', 'stack-143-idle'),
    ('143-load', 'stack-143-load'),
    ('143-moving', 'stack-143-moving'),
    ('140-load', 'stack-140-load'),
    ('140-moving', 'stack-140-moving'),
    ('141-load', 'stack-141-load'),
    ('141-moving', 'stack-141-moving'),
    ('142-load', 'stack-142-load'),
    ('142-moving', 'stack-142-moving'),
    ('130-load', 'road-130-load'),
    ('130-moving', 'road-130-moving'),
    ('131-load', 'road-131-load'),
    ('132-load', 'road-132-load'),
    ('133-load', 'road-133-load'),
    ('90-load', 'road-90-load'),
    ('91-load', 'road-91-load'),
    ('92-load', 'road-92-load'),
    ('93-load', 'road-93-load'),
    ('150-load', 'road-150-load'),
    ('151-load', 'road-151-load'),
    ('152-load', 'road-152-load'),
    ('153-load', 'road-153-load'),
    ],
    'motors-cold-2160': [
    ('22-idle', 'frost-22-idle'),
    ('22-load', 'frost-22-load'),
    ('22-moving', 'frost-22-moving'),
    ('20-load', 'frost-20-load'),
    ('30-load', 'frost-30-load'),
    ('130-load', 'frost-130-load'),
    ('140-moving', 'frost-140-moving'),
    ('143-load', 'frost-143-load'),
    ],
    'smoke-2160': [
    ('drift', 'section-drift'),
    ('clear', 'section-clear'),
    ('cast', 'section-cast'),
    ('air', 'section-air'),
    ('fuse', 'section-fuse'),
    ('vent', 'section-vent'),
    ('bank', 'section-bank'),
    ('across', 'section-across'),
    ('thin', 'section-thin'),
    ('arcs', 'armor-arcs'),
    ('burst', 'armor-burst'),
    ('triple', 'armor-triple'),
    ('wall', 'armor-wall'),
    ('leaving', 'armor-leaving'),
    ('overview', 'armor-overview'),
    ('break', 'armor-break'),
    ('trailing', 'armor-trailing'),
    ('fast', 'armor-fast'),
    ],
}


def main():
    cli=ArgumentParser(description=__doc__)
    cli.add_argument('tag')
    args=cli.parse_args()
    target=ROOT/'design/atlas/screens'
    sizes=[]
    for key,pairs in VIEWS.items():
        folder=ROOT/'captures'/(args.tag+'-'+key)
        sizes.extend(export_frames(folder,target,pairs))
        print(key,len(pairs),'native frames',flush=True)
    print(f'{len(sizes)} native stills, {sum(sizes)/2**20:.1f} MiB')


if __name__=='__main__':
    main()
