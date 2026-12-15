"""Rebuild architecture.py and finishes.py, then pack.gd -- meshes finishes.
RAINSHADOW_HAMLET can point to a private staging project instead of BuiltPlace/smoke.
"""
# [FICTIONAL] Build stages and damage variants follow the game timeline.
import re
from streets import *
import compound
import exposure


def facilities(count=9):
    book = (Path(__file__).resolve().parents[2]/'code/book.gd').read_text('utf-8')
    ledger = re.findall(r'size=Vector2\(([.0-9]+),\s*([.0-9]+)\)', book)
    assert len(ledger)==9
    for k,(a,b) in enumerate(ledger[:count]):
        w,d = float(a),float(b)
        if k==0:
            h = Building(32,w-1.04,d-3.53,BRICK,NAT,WHITE,2,k)
            h.house(SLATE,2.42,True)
        elif k==1:
            h = Building(93,w-1.05,d-3.53,OAK,(.94,.97,.81),GREEN,1,k)
            h.house(IRON,1.34)
        elif k<=3:
            h = garage(218+k,w-1.05,d-1.95,k)
        else:
            h = field(k,w,d)
        if k<2:
            compound.fit(h)
        if k<4:
            exposure.bake(h,k)
        h.save(f'station{k}',(w,d))
    compound.court().save('court')
    compound.supply().save('supply')


def housing():
    recipes = [
        # Exterior wall dimensions, courses, wall finish, joinery, roof finish and pitch.
        ('chapel',10.8,7.7,2,BRICK,NAT,WHITE,SLATE,2.21),
        ('lime',9.4,6.9,2,LIME,(.91,.86,.77),GREEN,TILE,2.12),
        ('byre',8.9,6.5,1,BRICK,(.94,.92,.88),WHITE,TILE,1.85),
        ('stone',11.8,7.3,1,STONE,(.87,.86,.84),STEEL,SLATE,2.38),
        ('pine',8.4,6.3,1,OAK,(.78,.81,.83),WHITE,IRON,2.39),
        ('birch',10.6,6.2,2,OAK,WHITE,STEEL,SLATE,2.98),
        ('timber',7.3,5.7,1,OAK,(.69,.79,.71),ZINC,IRON,1.61),
        ('shop',12.4,8.9,2,LIME,(.86,.86,.82),RUSSET,SLATE,2.52),
        ('town',14.7,9.5,3,BRICK,WHITE,WHITE,SLATE,2.36),
        ('estate',16.1,11.4,4,STONE,(.87,.85,.84),STEEL,TAR,0),
        ('flats',13.5,9.1,3,LIME,(.98,.91,.79),RAIL,TAR,0),
        ('adobe',10.1,7.8,1,LIME,(.94,.8,.63),STEEL,TAR,0),
        ('sand',12.1,7.4,2,LIME,(1.,.91,.77),STEEL,TAR,0),
        ('plaza',10.8,8.4,2,STONE,(.97,.87,.74),GREEN,TILE,1.45),
        ('lodge',11.9,8.8,2,OAK,(.78,.72,.7),WHITE,SLATE,3.73),
        ('tin',7.8,6.5,1,IRON,(.73,.78,.79),WHITE,IRON,1.41),
    ]
    for seed,(name,w,d,n,m,c,trim,roof,rise) in enumerate(recipes):
        h = Building(760+seed,w,d,m,c,trim,n)
        h.house(roof,rise,name in ('town','chapel'),name in ('plaza','shop','flats'))
        exposure.bake(h,4+seed)
        h.save(name,(w,d))
    works = garage(221,13.4,9.2,-1)
    exposure.bake(works,4+len(recipes))
    works.save('works',(13.4,9.2))


def extras():
    car(True,WHITE).save('van',(1.94,4.78))
    car(False,STEEL).save('wagon',(1.73,4.57))
    car(False,(.73,.69,.62)).save('saloon',(1.73,4.57))
    gate().save('picket')
    lamp().save('light')
    utility().save('pole')
    for i in (9,12,14):
        sign(i).save(f'sign{i}')
    for i in range(3):
        yard(i).save(f'yard{i}')
    garden.planting(931,False).save('garden')
    garden.planting(417,True).save('succulents')
    with_cycle = Fabric(791)
    compound.bicycle(with_cycle)
    with_cycle.save('cycle')
    rubble(190,True).save('breach')
    rubble(837,False).save('debris')


if __name__ == '__main__':
    facilities()
    housing()
    extras()
