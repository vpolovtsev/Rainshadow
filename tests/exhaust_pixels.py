"""[FICTIONAL] Read the exported player's frozen comparisons from the field viewer."""
from pathlib import Path

from PIL import Image, ImageChops, ImageStat


def inspect_engines(root):
    def view(name):
        with Image.open(root/(name+'.webp')) as frame:
            assert frame.size==(3840,2160), name
            return frame.convert('RGB').resize((640,360),Image.Resampling.BOX)

    # The grille in front is in focus. Only the vehicle farther away
    # loses definition when hot air passes between it and the camera.
    ripples=ImageChops.difference(view('hot-air'),view('hot-heat'))
    truck=ImageStat.Stat(ripples.crop((192,90,474,228))).mean
    hood=ImageStat.Stat(ripples.crop((532,102,640,274))).mean
    assert truck[0]>1.35 and sum(truck)>2.1*sum(hood), (truck,hood)

    def gain(start,end,box):
        delta=ImageChops.subtract(view(end),view(start))
        return ImageStat.Stat(delta.crop(box)).mean

    # A white cloud develops beyond the lip. Require more than a
    # difference in the color grading of two different landscapes.
    box=(0,65,352,304)
    dry=gain('outfit-idle-off','outfit-idle-on',box)
    cold=gain('rim-idle-off','rim-idle-on',box)
    assert cold[2]>5.4 and cold[2]>dry[2]+3., (dry,cold)

    for tag in ['carry','winter']:
        # Further along the lane there must be an old dark trail even
        # as the burning panel continues with the surviving body.
        trail=gain(tag+'-carry-on',tag+'-carry-off',(43,23,302,198))
        assert min(trail)>9, (tag,trail)
        red,green,blue=gain(tag+'-unlit',tag+'-late',(298,42,612,289))
        clear=gain(tag+'-unlit',tag+'-late',(20,73,240,240))
        assert red>5. and red>green>blue and red>max(clear)+4., (tag,red,green,blue,clear)

    # The open left lens has a red center. Only a portion of the
    # right lens is visible through the lattice. A missing cap used
    # to leave a pale, solid patch in the middle of each lens.
    def ruby(name):
        r,g,b=view('outfit-'+name).split()
        return ImageChops.subtract(r,ImageChops.lighter(g,b)).crop((279,135,361,226))

    left=ruby('reflector')
    right=ruby('guard')
    a=sum(left.histogram()[32:])
    b=sum(right.histogram()[32:])
    middle=ImageStat.Stat(left.crop((35,32,46,43))).mean[0]
    assert a>290 and 24<b<a*.7 and middle>38., (a,b,middle)
    print('PASS native heat, silhouette, ice, damage trail, firelight and rear lenses')


if __name__=='__main__':
    inspect_engines(Path(__file__).resolve().parents[1]/'design/atlas/exhaust')
