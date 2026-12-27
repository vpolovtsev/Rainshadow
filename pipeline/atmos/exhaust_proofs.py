"""[FICTIONAL] Native Windows frames. Run exhaust_proofs.py release105."""
from argparse import ArgumentParser
from road_proofs import ROOT, export_frames


VIEWS = {
    "exhaust-2160": [
        ('air', 'hot-air'),
        ('heat', 'hot-heat'),
        ('metal', 'outfit-metal'),
        ('reflector', 'outfit-reflector'),
        ('guard', 'outfit-guard'),
        ('idle-off', 'outfit-idle-off'),
        ('idle-on', 'outfit-idle-on'),
        ('wash-off', 'outfit-wash-off'),
        ('wash-on', 'outfit-wash-on'),
        ('before', 'strike-before'),
        ('first-off', 'strike-first-off'),
        ('first-on', 'strike-first-on'),
        ('opposite', 'strike-opposite'),
        ('second-off', 'carry-second-off'),
        ('second-on', 'carry-second-on'),
        ('surviving', 'carry-surviving'),
        ('carry-off', 'carry-carry-off'),
        ('carry-on', 'carry-carry-on'),
        ('unlit', 'carry-unlit'),
        ('late', 'carry-late'),
        ('ruin', 'carry-ruin'),
        ('convoy-off', 'ranks-convoy-off'),
        ('convoy-on', 'ranks-convoy-on'),
        ('tower', 'ranks-tower'),
        ('cups', 'cast-cups'),
        ('retreat', 'cast-retreat'),
    ],
    "exhaust-frost-2160": [
        ('metal', 'rim-metal'),
        ('air', 'rim-air'),
        ('heat', 'rim-heat'),
        ('idle-off', 'rim-idle-off'),
        ('idle-on', 'rim-idle-on'),
        ('wash-off', 'rim-wash-off'),
        ('wash-on', 'rim-wash-on'),
        ('before', 'twin-before'),
        ('first-off', 'twin-first-off'),
        ('first-on', 'twin-first-on'),
        ('opposite', 'twin-opposite'),
        ('second-off', 'twin-second-off'),
        ('second-on', 'twin-second-on'),
        ('surviving', 'winter-surviving'),
        ('carry-off', 'winter-carry-off'),
        ('carry-on', 'winter-carry-on'),
        ('unlit', 'winter-unlit'),
        ('late', 'winter-late'),
        ('ruin', 'winter-ruin'),
        ('convoy-off', 'march-convoy-off'),
        ('convoy-on', 'march-convoy-on'),
        ('tower', 'march-tower'),
        ('cups', 'march-cups'),
        ('retreat', 'march-retreat'),
    ],
    "motors-2160": [
        ('20-load', 'sun-20-load'),
        ('21-load', 'sun-21-load'),
        ('22-load', 'sun-22-load'),
        ('23-load', 'sun-23-load'),
        ('30-load', 'guns-30-load'),
        ('31-load', 'guns-31-load'),
        ('32-load', 'guns-32-load'),
        ('33-load', 'guns-33-load'),
        ('90-load', 'field-90-load'),
        ('91-load', 'field-91-load'),
        ('92-load', 'field-92-load'),
        ('93-load', 'field-93-load'),
        ('130-load', 'cars-130-load'),
        ('131-load', 'cars-131-load'),
        ('132-load', 'cars-132-load'),
        ('133-load', 'cars-133-load'),
        ('140-load', 'rockets-140-load'),
        ('141-load', 'rockets-141-load'),
        ('142-load', 'rockets-142-load'),
        ('143-load', 'rockets-143-load'),
        ('150-load', 'lift-150-load'),
        ('151-load', 'lift-151-load'),
        ('152-load', 'lift-152-load'),
        ('153-load', 'lift-153-load'),
    ],
    "motors-cold-2160": [
        ('20-load', 'ice-20-load'),
        ('21-load', 'ice-21-load'),
        ('22-load', 'ice-22-load'),
        ('23-load', 'ice-23-load'),
        ('30-load', 'coldguns-30-load'),
        ('31-load', 'coldguns-31-load'),
        ('32-load', 'coldguns-32-load'),
        ('33-load', 'coldguns-33-load'),
        ('90-load', 'coldfield-90-load'),
        ('91-load', 'coldfield-91-load'),
        ('92-load', 'coldfield-92-load'),
        ('93-load', 'coldfield-93-load'),
        ('130-load', 'coldcars-130-load'),
        ('131-load', 'coldcars-131-load'),
        ('132-load', 'coldcars-132-load'),
        ('133-load', 'coldcars-133-load'),
        ('140-load', 'coldrockets-140-load'),
        ('141-load', 'coldrockets-141-load'),
        ('142-load', 'coldrockets-142-load'),
        ('143-load', 'coldrockets-143-load'),
        ('150-load', 'coldlift-150-load'),
        ('151-load', 'coldlift-151-load'),
        ('152-load', 'coldlift-152-load'),
        ('153-load', 'coldlift-153-load'),
    ],
}


def main():
    cli=ArgumentParser(description=__doc__)
    cli.add_argument('tag')
    args=cli.parse_args()
    target=ROOT/'design/atlas/exhaust'
    sizes=[]
    for key,pairs in VIEWS.items():
        folder=ROOT/'captures'/(args.tag+'-'+key)
        sizes.extend(export_frames(folder,target,pairs))
        print(key,len(pairs),'native frames',flush=True)
    print(f'{len(sizes)} native stills, {sum(sizes)/2**20:.1f} MiB')


if __name__=='__main__':
    main()
