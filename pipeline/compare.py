"""Build the offline art comparison from production stills, reviewed captures and source notes.
[FICTIONAL] Roster art, staged motion and field captures illustrate the game only.
"""
import ast
import json
from pathlib import Path
import re
import shutil
from urllib.parse import unquote

ROOT=Path(__file__).resolve().parents[1]
DESIGN=ROOT/'design'
STUDIES=DESIGN/'studies'
UNIT_ORDER=['Section','Support','Tank','Artillery','Recon','Loiter','FPV','Fixed wing','Helicopter',
            'Signals','Scouts','Engineers','Medics','Patrol','Rockets','Recovery']
EXTRA={0:'498994 6842849 new-snow',1:'498994 8479403',2:'384044',3:'8169929',4:'9331347',5:'1004427',
       6:'989907',7:'1004427',8:'903219',9:'9236125',10:'498994 6842849 new-snow',11:'7037377 8868844',
       12:'8479403',13:'965675',14:'965675 384044',15:'1515834'}
BUILDINGS=['Command house','Barracks','Motor pool','Flight deck','Sector bunker','Field trench',
           'Mine cluster','Wire belt','Tank trap']
SITES=['Command house','Command house','Motor pool and service yards','Flight deck','Sector bunker',
       'Sector bunker','Cluster','Cluster','Cluster']
SITE_EXTRA=['8170664 871293','7037377 8868844 8170664 3075356','7037377 8868844 871293 757652',
            '871293 965675','509147 9925498','20506 8954524','20505','8479403','9955385']
FAMILIES=['NATO','China','Russia','Iran']


def build(records):
    STUDIES.mkdir(exist_ok=True)
    book=(ROOT/'code/book.gd').read_text(encoding='utf-8-sig')
    def titles(name):
        return ast.literal_eval(re.search('const '+name+r' = (\[.*?\n\])',book,re.S)[1])
    main,extra=titles('TITLES'),titles('SPECIALISTS')
    assert all(len(a+b)==16 for a,b in zip(main,extra))
    notes=(DESIGN/'REFERENCES.md').read_text(encoding='utf-8-sig')
    groups={}
    media={Path(r['path']).stem:r for r in records}
    for line in notes.split('## Video studies')[0].splitlines():
        if not line.startswith('|') or '../reference/' not in line:
            continue
        name,paths,caption=[s.strip() for s in line.strip('|').split('|')]
        keys=[]
        for label,path in re.findall(r'\[([^]]+)\]\((\.\./reference/[^)]+)\)',paths):
            target=DESIGN/unquote(path)
            if target.suffix not in ('.png','.jpg','.mp4','.webm'):
                continue
            key=target.stem
            folder=path.split('/')[2]
            if key not in media:
                docs='works.txt' if folder=='works' else folder+'/SOURCES.txt'
                media[key]=dict(title=label,path=path,note=caption,subject=name,source='../reference/'+docs,
                                credit='Local source notes',video=False,start=0)
            assert media[key]['path']==path
            keys.append(key)
        groups[name.split(',')[0]]=(caption,keys)
    decks=[]
    def local(path,title,kind,start=0):
        assert (DESIGN/unquote(path)).is_file(),path
        return dict(title=title,path=path,kind=kind,video=path.endswith('.mp4'),start=start)
    def studio(name,title,sub='stills'):
        path=ROOT/'.work/cards'/sub/(name+'.png')
        out=STUDIES/(name+'.png')
        if path.is_file():
            shutil.copyfile(path,out)
        kind={'stills':'Studio card','decay':'Damage still','jobs':'Studio still','wear':'Vehicle still','cover':'Boundary still','prints':'Track still','soles':'Boot still','visits':'Entry still','water':'Rain still','glass':'Glass still','panels':'Panel still','rooms':'Room still','banks':'Bank still','lift':'Lift still','faces':'Portrait still','woodland':'Woodland still','showers':'Glass in rain','headlights':'Night road','drivers':'Behind the wheel','facades':'Broken finish'}[sub]
        if sub=='jobs' and name.startswith('2-f'):
            kind='Fortification still'
        return local('studies/'+out.name,title,kind)
    def landform(name,title):
        path=ROOT/'.work/soil31'/(name+'.png')
        out=STUDIES/path.name
        if path.is_file():
            shutil.copyfile(path,out)
        return local('studies/'+out.name,title,'Terrain still')
    def collapse():
        return local('../captures/field-review/Collapse-study.mp4','Panel motion','Collapse study')
    def dust():
        return local('../captures/field-review/Dust-study.mp4','With dust','Dust study')
    def field(name,title):
        return local('../captures/'+name+'.png',title,'Earlier Vulkan capture')
    def reel(title,start=0,work=False):
        clip='Construction-study' if work else 'Field-footage'
        return local('../captures/field-review/'+clip+'.mp4',title,'Offline pose study' if work else 'Earlier Vulkan edit',start)
    def add(uid,section,label,notes,images,keys,house=False):
        assert images and keys and all(k in media for k in keys),(uid,keys)
        decks.append(dict(id=uid,section=section,title=label,note=notes,game=images,
                          refs=list(dict.fromkeys(keys)),house=house))
    for k,name in enumerate(UNIT_ORDER):
        note,keys=groups[name]
        gallery=[]
        for f,house in enumerate(FAMILIES):
            title=(main[f]+extra[f])[k]
            cards=[studio(f'unit-{f}-{k}',title)]
            if k<10:
                cards.append(field(f'ship18-release/model-{f}-{k}','Earlier study'))
            if k==10 and f==0:
                cards.append(local('../captures/field-review/Scout-study.mp4','Map motion','Scout study'))
            gallery.append(cards)
        add('unit-'+str(k),'Formations',name,note,gallery,keys+EXTRA[k].split(),True)
    entry_path='../captures/field-review/Entry-study.mp4'
    for k,name in enumerate(BUILDINGS):
        note,keys=groups[SITES[k]]
        cards=[studio('site-'+str(k),name)]
        if k==0:
            cards.append(field('ship18-final-weather/02-court','Winter detail'))
        if k==1:
            cards.extend([collapse(),field('damage19b/30-whole','Standing'),field('damage19b/31-breach','Breach'),
                          field('damage19b/33-settled','Rubble'),reel('Collapse',17.8),dust(),
                          local(entry_path,'Entering and leaving','Entry study')])
        if k==2:
            cards.extend([reel('Assembly',0,True),reel('Fortification',10,True)])
        add('site-'+str(k),'Structures',name,note,cards,keys+SITE_EXTRA[k].split())
    section='Field studies'
    def study(uid,label,tag,images,more,caption=None,skip_base=False):
        note,keys=groups[tag]
        add(uid,section,label,caption or note,images,([] if skip_base else keys)+more.split())
    study('crew','Construction crew','Scaffold and handoff',
          [reel('Full build',0,True),studio('2-detail05','Bench detail','jobs'),studio('2-detail03','Carrying detail','jobs'),
           reel('Handoff',2,True)],'757652 509147 8954524 9535132 790910')
    study('facades','Wall finishes','Wall finishes',
          [local('../captures/field-review/Walls-study.mp4','Five finishes','Walls study'),
           studio('flake023','In motion','facades'),studio('flake078','Clay brick','facades'),
           studio('flake181','Plaster','facades'),studio('flake266','Poured wall','facades'),
           studio('flake367','Sheet metal','facades'),studio('flake465','Timber','facades')],
          '589237')
    study('driving','Cab drivers','Cab drivers',
          [local('../captures/field-review/Drivers-study.mp4','Five views','Drivers study'),
           studio('drivecab071','Front seat','drivers'),studio('drivecab136','Through rain','drivers'),
           studio('drivecab228','Side view','drivers'),studio('drivecab333','Mid turn','drivers'),
           studio('drivecab415','Inside','drivers'),studio('drivecab456','At the wheel','drivers')],
          '104479')
    study('lamplight','Driving lights','Driving lights',
          [local('../captures/field-review/Headlights-study.mp4','Four vehicles','Headlights study'),
           studio('drive014','Flashing','headlights'),studio('drive109','Dipped lights','headlights'),
           studio('drive252','Braking','headlights'),studio('drive286','Backing','headlights'),
           studio('drive380','Dark glass','headlights')],
          '660135 357134')
    study('weathering','Rain on glass','Rain on glass',
          [local('../captures/field-review/Showers-study.mp4','On the glass','Showers study'),
           studio('shower033','One pass','showers'),studio('shower115','Hinge','showers'),
           studio('shower138','Moving edge','showers'),studio('shower235','Two blades','showers'),
           studio('shower367','Drop trails','showers')],
          '357134 660135 550091')
    study('woodland','Broken trees','Woodland',
          [local('../captures/field-review/Woodland-study.mp4','Crown and stump','Woodland study'),
           studio('wood038','Falling','woodland'),studio('wood121','Opening','woodland'),
           studio('wood166','Splintered oak','woodland'),studio('wood244','Settling','woodland'),
           studio('wood362','Broken alder','woodland')],
          '1018178')
    study('faces','Faces and gaze','Faces',
          [local('../captures/field-review/Portrait-study.mp4','Eyes in motion','Portrait study'),
           studio('person062','On foot','faces'),studio('person127','Reading','faces'),
           studio('person244','In profile','faces'),studio('person332','Closed lids','faces'),
           studio('person360','After the blink','faces')],
          '947008')
    study('lift','Upper deck','Lift crew',
          [local('../captures/field-review/Lift-study.mp4','From ladder to handoff','Lift study'),
           studio('lift075','First steps','lift'),studio('lift183','Arrival','lift'),
           studio('lift239','Guiding the load','lift'),studio('lift274','Clamps clear','lift'),
           studio('lift344','Finishing the roof','lift')],
          '739964')
    study('entry','Garrison entry','Section',
          [local(entry_path,'Arriving and leaving','Entry study'),
           studio('porch022','Approach','visits'),studio('porch067','Steps','visits'),
           studio('porch109','Closing leaf','visits'),studio('porch205','Rejoining','visits')],
          '3075356 498994 7037377 8170664',
          'Follow the hands holding the cases, the gaps between shoulders as the group narrows, then the change of stride on the steps. They come back out at 6 s.',True)
    study('bags','Fortification','Sector bunker',
          [reel('Fortifying the site',11.04,True),studio('2-f318','First courses','jobs'),
           studio('2-f361','Near seam','jobs'),studio('2-f373','Final course','jobs')],
          '9712330 3401039 8954524','Look at the turned ends, the seams and the weight of the fabric where two bags meet.',True)
    study('bank','Soil and roots','Cut bank',
          [local('../captures/field-review/Bank-study.mp4','Rim at ground level','Bank study'),
           studio('bank024','In the air','banks'),studio('bank070','Settled rim','banks'),
           studio('bank113','Root mat','banks'),studio('bank174','Bent blades','banks'),
           studio('bank257','Loose gravel','banks')],
          '1023423')
    study('earth','Crater and spoil','Deformation and craters',
          [local('../captures/field-review/Crater-study.mp4','Rim in motion','Crater study'),
           landform('soil078','Broken lip'),landform('soil000','Plan'),landform('soil139','Clods'),
           field('soil-c3/rim','Earlier rim'),field('soil-c3/clods','Ground level'),field('soil-c3/horizon','Silhouette'),
           field('soil-c3/plan','Overhead'),field('damage19b/13-settled','Second impact'),reel('Earlier cut')],
          'cinder 9119305 9629695 8169931 9703203 9925498 20505 20506 20507 245950 9955385',skip_base=True)
    study('wear','Vehicle wear','Damage and atmosphere',
          [local('../captures/field-review/Wear-study.mp4','Five conditions','Vehicle study'),
           studio('wear000','Intact','wear'),studio('wear125','Heavy wear','wear'),studio('wear167','Airborne cargo','wear'),
           studio('wear199','Settled','wear'),studio('wear231','Open cab','wear'),
           field('damage19b/21-hit','Earlier marks'),field('damage19b/22-wreck','Earlier burnout'),
           field('damage19b/20-clean','Clean body'),reel('Impacts',9.7)],
          '7980178 8340761 7980369 1026888 1030588 10052711 1021362',
          'Follow the paint, glass, wheels and body as the condition changes. Compare the shade of the metal with the cab photograph.',True)
    study('panelwork','Folded bodywork','Vehicle panels',
          [local('../captures/field-review/Panel-study.mp4','Moving folds','Panel study'),
           studio('panel012','Clean shell','panels'),studio('panel064','First crease','panels'),
           studio('panel121','Peeling paint','panels'),studio('panel202','Load bed','panels'),
           studio('panel280','Settled rails','panels')],
          '8340761 7980178')
    study('breach','Building damage','Damage and atmosphere',
          [collapse(),studio('1-f037','Falling panels','decay'),studio('1-f069','Open interior','decay'),
           studio('1-f158','Settled pile','decay'),field('damage19b/31-breach','Earlier breach'),
           field('damage19b/32-rubble','Earlier dust'),field('damage19b/33-settled','Earlier pile'),reel('Earlier cut',17.8),dust()],
          '8170664 toledo-bend 973462 759450 8169929 7164807 1004427 1021362',
          'Watch the front fall away. Compare the broken roof, hanging strands and surviving furniture with the open room in the second photograph.',True)
    study('inhabited','Occupied rooms','Occupied windows',
          [local('../captures/field-review/Room-study.mp4','Beyond the sill','Room study'),
           studio('room018','Crossing','rooms'),studio('room091','At the desk','rooms'),
           studio('room191','Mezzanine','rooms'),studio('room223','After dark','rooms'),
           studio('room348','Behind the cracks','rooms')],
          '')
    study('glass','Breaking windows','Window panes',
          [local('../captures/field-review/Glass-study.mp4','Falling glass','Glass study'),
           studio('light012','Reflection','glass'),studio('light112','First split','glass'),
           studio('light144','Falling shards','glass'),studio('light162','On the crate','glass'),
           studio('light258','Open panes','glass')],
          '8170664 973462')
    study('cover','Broken street cover','Street cover',
          [local('../captures/field-review/Cover-study.mp4','Wall, hedge and gate','Boundary study'),
           studio('cover071','Broken masonry','cover'),studio('cover165','Cut hedge','cover'),
           studio('cover249','One gate leaf','cover'),studio('cover000','Standing wall','cover')],
          '8170664 small_rural_road_02')
    study('tracks','Wheel marks','Wheel marks',
          [local('../captures/field-review/Tracks-study.mp4','Wheel and tread motion','Track study'),
           studio('tread045','Ground contact','prints'),studio('tread119','Tire marks','prints'),
           studio('tread264','On the slope','prints'),studio('tread318','After the turn','prints')],
          '993641 384044 1515834 965675')
    study('footsteps','Boot prints','Section',
          [local('../captures/field-review/Boots-study.mp4','Walk and jog','Boot study'),
           studio('sole072','Crossing the rim','soles'),studio('sole203','In wet earth','soles'),
           studio('sole245','Toe roll','soles'),studio('sole347','In snow','soles')],
          '6842849 new-snow 498994 989907 952615',
          'Watch the rim crumble under the foot. Compare the heel, the shallow bridge under the arch and the toe against the impression in the second photograph.',True)
    study('pools','Rainwater','Rainwater',
          [local('../captures/field-review/Rain-study.mp4','Filling and wading','Rain study'),
           studio('pool091','Shoreline','water'),studio('pool241','First step','water'),
           studio('pool268','Wake','water'),studio('pool302','Wet cuffs','water')],
          '6842849 498994 952615')
    study('rain','Roads in rain','Village',
          [field('p20a/Village-Day','Wet road'),field('p20a/freight-wet','Rear view'),
           field('ship18-final-weather/03-rain-study','Rain at night')],
          '952615 640568 977626 1515834 8479403',skip_base=True)
    study('cold','Winter and snow','Desert and tundra',
          [field('ship18-final-weather/02-command','Winter base'),field('ship18-final-weather/02-court','Snow on masonry')],
          '989907 1738622 450421 993641 rural_winter_roadside',skip_base=True)
    study('dusk','Dust and sky','Desert and tundra',[field('p20a/Desert-Dusk','Desert dusk')],
          '903219 774638 9331347 8169929 dry_meadow',skip_base=True)
    study('green','Grass and forest','Village',
          [field('p20a/Forest-Dawn','Morning verge'),field('p20a/compact-hold','Distant grass')],'498994 9331347')
    study('port','Spaceport','Orbital works and freight',
          [field('p20a/works','Station'),field('p20a/platform','Platform'),field('p20a/freight-wet','Freight')],'965675')
    used={k for group in decks for k in group['refs']}
    assert set(media)==used, set(media)-used
    for r in media.values():
        for key in ['path','source']:
            if r[key].startswith('https://'): continue
            assert (DESIGN/unquote(r[key])).is_file(),r[key]
    payload={'families':FAMILIES,'decks':decks,'media':media}
    template=Path(__file__).with_name('compare.html.in').read_text(encoding='utf-8-sig')
    out=template.replace('/* DECKS */',json.dumps(payload,ensure_ascii=False).replace('</','<\\/'))
    (DESIGN/'Art review.html').write_text(out,encoding='utf-8',newline='\n')
    print(len(decks),'comparisons,',len(media),'sources,',len(list(STUDIES.glob('*.png'))),'studio views')
    links={}
    for key in used:
        candidates=[d for d in decks if key in d['refs']]
        best=min(candidates,key=lambda d:d['refs'].index(key))
        links[media[key]['path']]=best['id']+'/0/0/'+str(best['refs'].index(key))
    return links

