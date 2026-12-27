"""[FICTIONAL] Detect dark, empty or flat grids in actual Windows output."""
from pathlib import Path
from PIL import Image, ImageChops, ImageStat


def inspect_banks(root):
    # Use the output of the normal atlas builder. Check large regions on
    # a reduced image so frame jitter and compression have little weight.
    def view(name):
        with Image.open(root / (name+'.webp')) as im:
            assert im.size==(3840,2160), name
            return im.convert('RGB').resize((480,270), Image.Resampling.BOX)

    for name, minimum in [('layers-close',.27),('layers-aerial',.085),
                          ('fine-close',.27),('fine-aerial',.085),
                          ('rank-rank',.25),('reserve-wave',.05)]:
        delta=ImageChops.difference(view(name+'-off'),view(name+'-full'))
        fraction=sum(delta.convert('L').histogram()[16:])/(480*270)
        assert minimum<fraction<.85, (name,fraction)

    # The six groups include two in the smaller grid. Their upper folds
    # must all cover their respective patches of earth and retain detail.
    a=view('rank-company-off')
    b=view('rank-company-full')
    heads=[]
    for x,y in [(206,78),(262,95),(320,132),(141,127),(189,153),(257,191)]:
        box=(x-11,y-10,x+11,y+10)
        cloud=b.crop(box)
        soil=a.crop(box)
        blue=ImageStat.Stat(cloud)
        assert ImageStat.Stat(ImageChops.difference(cloud,soil)).mean[2]>19, (x,y)
        assert blue.stddev[2]>2.65, (x,y,blue.stddev)
        heads.append(blue.mean[2])
    assert max(heads)-min(heads)<16 and min(heads)>140, heads

    # The near flash adds more red than blue to the night bank and
    # leaves the frame again. The intensifier is a separate F7 exposure.
    pulse=view('flash-glow-current')
    for name in ('flash-still','flash-soot','flash-glow-separate'):
        red,_,blue=ImageStat.Stat(ImageChops.subtract(pulse,view(name))).mean
        assert red>16 and red>blue+7, (name,red,blue)
    green=ImageStat.Stat(view('flash-intensifier')).mean
    assert green[1]>green[0]+15 and green[1]>green[2], green
    print('PASS native smoke, six illuminated banks, warm pulse, decay and F7')


if __name__=='__main__':
    inspect_banks(Path(__file__).resolve().parents[1]/'design/atlas/whiteout')
