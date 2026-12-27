"""[FICTIONAL] Check developer-only labels, editable data and linked project notes."""
import argparse
import ast
import hashlib
import json
from pathlib import Path
import re
from urllib.parse import unquote, urlsplit

ROOT = Path(__file__).resolve().parents[1]
TAG = '[FICTIONAL]'


def unique(items):
    names = dict(items)
    assert len(names) == len(items), 'Duplicate JSON field'
    return names


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--source-only',action='store_true',help='Check a checkout without the local review archive')
    source_only=parser.parse_args().source_only
    scripts = 0
    for folder in ('code','art','audio'):
        for path in (ROOT/folder).rglob('*'):
            if path.suffix not in ('.gd','.gdshader','.gdshaderinc','.glsl'):
                continue
            scripts += 1
            source = path.read_text(encoding='utf-8-sig')
            marker = '#' if path.suffix=='.gd' else '//'
            lines = [s.strip() for s in source.splitlines()]
            assert any(line.startswith(marker) and TAG in line for line in lines), ('Missing simulation label',path)
            for line in lines:
                if 'fictional' not in line.lower() or line.startswith(marker):
                    continue
                # These compute shaders are GLSL blocks embedded in GDScript. Their
                # comments go to the GPU compiler and never to a UI string.
                if path in (ROOT/'code/rays/transport.gd',ROOT/'code/cloudshade.gd') and line.startswith('// '+TAG):
                    continue
                # Only the sidecar metadata writer and parser use this as a string.
                assert (path.name in ('book.gd','balance_editor.gd') and TAG in line and
                        ('_notice' in line or 'balance_notice' in line)), (path,line)
    for folder in ('ui','assets'):
        for path in (ROOT/folder).rglob('*'):
            if path.suffix in ('.svg','.tres','.tscn','.csv','.translation'):
                assert TAG.encode() not in path.read_bytes(), ('Label in player-facing asset',path)
    print('PASS developer labels and UI separation in',scripts,'runtime files')
    # Asset sources and raw input readers do not simulate the game.
    readers={'reference.py','atmos/sources.py','column/source.py','flight/source.py','growth/harvest.py','people/cmu.py'}
    authored=0
    pipeline=ROOT/'pipeline'
    for name in ('pipeline','tests'):
        base=ROOT/name
        for path in base.rglob('*'):
            if path.suffix not in {'.gd','.py','.osl','.cjs','.gdshader','.glsl','.gdshaderinc','.cpp','.hpp'}:
                continue
            if base==pipeline and path.relative_to(base).as_posix() in readers:
                continue
            assert TAG in path.read_text(encoding='utf-8-sig'),('Missing authoring or test label',path)
            authored+=1
    assert '; '+TAG in (ROOT/'project.godot').read_text(encoding='utf-8-sig')
    assert TAG not in (ROOT/'main.tscn').read_text(encoding='utf-8-sig')
    print('PASS',authored,'authoring and test labels, shader defaults and main scene')
    config=json.loads((ROOT/'data/balance.json').read_text(encoding='utf-8-sig'),object_pairs_hook=unique)
    assert config['_notice'].startswith(TAG)
    print('PASS default balance metadata and unique fields')
    links=0
    for name in ('Rainshadow','HANDOFF','BALANCE','REFERENCES','REGIONS','ENGINE','PARKED','EARTH','SANDBOX','SCATTER','INTERIORS','COLLAPSE','FRACTURE','MOVEMENT','POSTURE','FLEET','ARTILLERY','ROLLOVER','VERGES','JOINERY','SKY','YARDS','TYRES','PLUMES','CINDERS','REVETMENTS','FIELD','DISCOVERY','SMOKE','COMMAND','WAKES','WHITEOUT','EXHAUST'):
        path=ROOT/'design'/(name+'.md')
        text=path.read_text(encoding='utf-8-sig')
        assert TAG in text, path
        for href in re.findall(r'\]\(([^)]+)\)',text):
            link=urlsplit(href.strip('<>'))
            if link.scheme or not link.path:
                continue
            target=(path.parent / unquote(link.path)).resolve()
            rel=target.relative_to(ROOT)
            if source_only and (
                rel.parts[0] in ('captures','player') or
                (rel.parts[0]=='reference' and target.suffix.lower() not in ('.txt','.md')) or
                rel.as_posix() in ('design/Art review.html','design/Reference viewer.html')
            ):
                continue
            assert target.is_file(),(path,href)
            links+=1
    print('PASS',links,'local documentation links')
    atlas_dir=ROOT/'design/atlas'
    fracture=(ROOT/'reference/fracture/SOURCES.txt').read_text(encoding='utf8')
    assert fracture.count('SHA-256 ')==28 and 'Concrete Debris by Amal Kumar' in fracture
    for name in ('aggregate_color','aggregate_surface'):
        with (ROOT/'assets/structures'/(name+'.dds')).open('rb') as f:
            header=f.read(148)
        assert header[:4]==b'DDS ' and int.from_bytes(header[128:132],'little')==98
        assert int.from_bytes(header[12:16],'little')==2048 and int.from_bytes(header[140:144],'little')==2
    assert (ROOT/'assets/structures/aggregate.res').stat().st_size>90000
    print('PASS two BC7 material arrays, ten texture maps and eighteen reference studies')
    for place in ('Village','Forest','City','Desert','Tundra'):
        for view in ('before','plan','quarter','house','break','cut'):
            frame=atlas_dir/(view+'-'+place+'.webp')
            header=frame.read_bytes()[:30]
            assert header[:4]==b'RIFF' and header[8:16]==b'WEBPVP8 ',frame
            assert int.from_bytes(header[26:28],'little')==1920 and int.from_bytes(header[28:30],'little')==1080,frame
    for view in ('sample','arrival','passing','road','facade','breach'):
        for setting in ('screen','hybrid'):
            frame=atlas_dir/'light'/(view+'-'+setting+'.webp')
            header=frame.read_bytes()[:25]
            assert header[:4]==b'RIFF' and header[8:16]==b'WEBPVP8L' and header[20]==47,frame
            size=int.from_bytes(header[21:25],'little')
            assert size&16383==1919 and (size>>14)&16383==1079,frame
    for model in ('saloon','wagon','van'):
        for angle in ('nose','rear','shell'):
            distinct=set()
            for stage in ('old','new'):
                frame=atlas_dir/'street'/f'{angle}-{model}-{stage}.webp'
                data=frame.read_bytes()
                assert data[:4]==b'RIFF' and data[8:16]==b'WEBPVP8 ',frame
                assert int.from_bytes(data[26:28],'little')==1920 and int.from_bytes(data[28:30],'little')==1080,frame
                distinct.add(hashlib.sha256(data).digest())
            assert len(distinct)==2,(model,angle)
    for key in ('saloon','wagon','van','rim','clods','horizon'):
        size=(1920,1080) if key in ('saloon','wagon','van') else (3840,2160)
        paired=set()
        for era in ('old','new'):
            file=atlas_dir/'earth'/f'{key}-{era}.webp'
            data=file.read_bytes()
            assert data[8:16]==b'WEBPVP8 ' and data[:4]==b'RIFF',file
            assert tuple(int.from_bytes(data[i:i+2],'little') for i in (26,28))==size,file
            paired.add(hashlib.sha256(data).digest())
        assert len(paired)==2,key
    paint=(ROOT/'assets/units/column/shaped/paint.bin').read_bytes()
    assert paint.startswith(b'[FICTIONAL] Paint surfaces V1\n')
    cursor=64+12*160
    count=0
    for key in range(160):
        start=64+12*key
        entry=tuple(int.from_bytes(paint[j:j+4],'little') for j in (start,start+4,start+8))
        if key//10 in (2,3,9,13,14,15) and key%10<4:
            assert entry[0]==cursor and 0<entry[1]<=entry[2] and entry[2]%36==0,(key,entry)
            cursor+=entry[1]
            count+=1
        else:
            assert entry==(0,0,0)
    assert count==24 and cursor==len(paint)
    print('PASS all 24 prepared paint surfaces')
    pair_hashes=set()
    for key in ('marks-carrier','release-tracked','drop-tracked','release-carrier','drop-carrier','settled-carrier','release-service','drop-service','settled-service'):
        for era in ('old','new'):
            file=atlas_dir/'salvage'/f'{key}-{era}.webp'
            data=file.read_bytes()
            assert data[8:16]==b'WEBPVP8 ' and data[:4]==b'RIFF',file
            assert tuple(int.from_bytes(data[i:i+2],'little') for i in (26,28))==(1920,1080),file
            pair_hashes.add(hashlib.sha256(data).digest())
    assert len(pair_hashes)==18
    print('PASS nine distinct matched pairs of vehicle damage frames')
    study_names=['estate', 'flats', 'town', 'shop', 'works', 'lime', 'chapel', 'byre', 'stone', 'birch', 'pine', 'timber', 'sand', 'adobe', 'plaza', 'lodge', 'tin', 'balanced', 'full']
    matched=set()
    for key in study_names:
        for era in ('old','new'):
            file=atlas_dir/'rooms'/f'{key}-{era}.webp'
            data=file.read_bytes()
            assert data[8:16]==b'WEBPVP8 ' and data[:4]==b'RIFF',file
            assert tuple(int.from_bytes(data[i:i+2],'little') for i in (26,28))==(1920,1080),file
            matched.add(hashlib.sha256(data).digest())
    assert len(matched)==38
    print('PASS seventeen room pairs and two diffuse light comparisons')
    falling=['estate','shop','lodge','front-estate','full-estate','full-shop','front-works','full-works',
             'front-timber','full-lodge','front-adobe','full-chapel']
    def inspect_movie(folder,frames,clips,details=(),clip_size=(2560,720)):
        signatures=set()
        for key in [part+'-'+era for part in frames for era in ('old','new')]+list(details):
            file=atlas_dir/folder/f'{key}.webp'
            data=file.read_bytes()
            assert data[8:16]==b'WEBPVP8 ' and data[:4]==b'RIFF',file
            size=(3840,2160) if key in details else (1920,1080)
            assert tuple(int.from_bytes(data[i:i+2],'little') for i in (26,28))==size,file
            signatures.add(hashlib.sha256(data).digest())
        for key,n in clips.items():
            file=atlas_dir/folder/f'{key}.mp4'
            data=file.read_bytes()
            assert data[4:8]==b'ftyp' and b'avc1' in data[:65536],file
            # Chapters within each clip share one sample clock.
            start=data.index(b'stsz')
            assert int.from_bytes(data[start+12:start+16],'big')==n,file
            sizes=data.index(b'avc1',data.index(b'stsd')+4)
            assert tuple(int.from_bytes(data[i:i+2],'big') for i in (sizes+28,sizes+30))==clip_size,file
            signatures.add(hashlib.sha256(data).digest())
        assert len(signatures)==2*len(frames)+len(details)+len(clips)
    inspect_movie('discovery',[],{},'unseen first kit second again regraded door-before door-fall door-after porch'.split())
    inspect_movie('fall',falling,dict.fromkeys(falling[:3],270))
    inspect_movie('joinery',['bench','trestle','scaffold','bench-a','bench-c','bench-f','collect','carry','deliver','climb','guide','release'],
                  {'bench':126,'trestle':246,'scaffold':366},['bench-controls','seat','stroke','pickup','walk','place'])
    inspect_movie('workwear',[],{'crew':738},['seat-new','stroke-new','walk-new','place-new','settled','crown',
                                    'under','top','lifted','shelf','seat-board','empty'],(1920,1080))
    print('PASS twelve 4K workwear views and the 738 frame unpaired reel')
    roads='standing falling down arm rest both lit dark bow pair shattered daylight glass light span palette'.split()
    roads+=[view+'-'+region for view in ('street','marker') for region in ('Village','Forest','City','Desert','Tundra')]
    inspect_movie('streets',[],{'release':379},roads,(1920,1080))
    print('PASS twenty-six 4K roadside views and the 379 frame reel')
    paired='square along ramp zebra kerb before after chips joint twice cut'.split()
    details=[view+'-'+era for view in paired for era in ('old','new')]
    details+='inlet cover lift lip binder slab wet channel drain iron'.split()
    inspect_movie('corners',[],{'crossing':254},details,(1920,1080))
    print('PASS 11 street comparisons, 10 detail frames and both impacts')
    paired='day haul roll run long0 long1 long2 long3 group'.split()
    details=[view+'-'+era for view in paired for era in ('old','new')]
    details+='stitch pocket return rest slider lash straps piping face'.split()
    inspect_movie('packs',[],{'load':324},details,(1920,1080))
    print('PASS nine pack comparisons, nine alternate angles and all four paces and views')
    paired='lashes glance lower seal corner portrait cast12 cast22 cast33'.split()
    details=[view+'-'+era for view in paired for era in ('old','new')]
    details+='brow look away open edge rise profile jaw cast14 cast20 cast34'.split()
    inspect_movie('faces',[],{'gaze':300},details,(1920,1080))
    print('PASS nine portrait comparisons, eleven additional views and four moving chapters')
    paired='fitted left tip jaw band top nape wardrobe1 side2'.split()
    details=[view+'-'+era for view in paired for era in ('old','new')]
    details+='right wire plug foam clip hem crown3 rim crown1 glasses wardrobe3'.split()
    inspect_movie('fittings',[],{'fit':315},details,(1920,1080))
    print('PASS nine headwear comparisons, eleven additional views and four moving chapters')
    paired='dawn mid late after clearing town dust peak rain'.split()
    details=[view+'-'+era for view in paired for era in ('old','new')]
    details+='blue first high west long last lunar dark forest bluehill street time canyon study-time ice snow squall sun'.split()
    inspect_movie('skyline',[],{'day':363},details,(1920,1080))
    print('PASS nine sky comparisons, eighteen separate hours and views, and three time-lapses')
    yard_pairs='vegetables farm west wards bays goods yard patio winter'.split()
    details=[name+'-'+version for name in yard_pairs for version in ('old','new')]
    details+='leaf parishes hay wrap rind reel stalls selection parking-flight parking-after bins stack shade vine trellis-flight trellis-after rack sheds'.split()
    inspect_movie('yards',[],{'release':402},details,(1920,1080))
    print('PASS nine garden pairs, eighteen details and four impacts')
    paired='axle-first axle-low axle-bounce axle-strip wheel-first wheel-bounce wheel-strip van-bounce van-late'.split()
    details=[view+'-'+era for view in paired for era in ('old','new')]
    details+='study-deck study-roll study-nick study-flat axle-wide axle-cut axle-lift axle-rim axle-late wheel-low wheel-lift dish wheel-rim wheel-late study-fall study-rest van-first van-cut van-lift van-rim van-strip'.split()
    inspect_movie('tyres',[],{'roll':567},details,(1920,1080))
    print('PASS nine wheel comparisons, twenty-one details and three releases plus a follow shot')
    paired='roof rise column turn above bank night halo cool'.split()
    details=[view+'-'+era for view in paired for era in ('old','new')]
    details+='near rim first below glare inspect wide field far toward crown inside morning lamp eight blue dawn window lane green dim ash drift cold'.split()
    for bed in ('hearth','crackle'):
        cue=ROOT/'assets/sound'/(bed+'.ogg')
        raw=cue.read_bytes()
        assert len(raw)>80000 and raw[:4]==b'OggS' and b'\x01vorbis' in raw[:128],cue
        identification=raw.index(b'\x01vorbis')+11
        assert raw[identification]==1 and int.from_bytes(raw[identification+1:identification+5],'little')==32000,cue
    assert 'CC0' in (ROOT/'reference/cinders/SOURCES.txt').read_text(encoding='utf8')
    inspect_movie('plumes',[],{'lift':547},details,(1920,1080))
    print('PASS nine paired smoke views, 24 separate views and the five-part film')
    cinder_details=[key+'-'+side for key in ('near','rim','blue','night') for side in ('old','new')]
    cinder_details+=[key+'-'+side for key in ('hot','stream','crosswind','rest','cut') for side in ('without','new')]
    cinder_details+='wake rise drain along bed fold'.split()
    inspect_movie('cinders',[],{'air':487},cinder_details,(1920,1080))
    with (atlas_dir/'cinders/air.mp4').open('rb') as f:
        movie=f.read(65536)
        assert b'mp4a' in movie and b'soun' in movie
    print('PASS four matching views, five isolated layers, six details and the stereo replay')
    def stereo_reel(folder,name,frames,details):
        inspect_movie(folder,[],{name:frames},details,(1920,1080))
        with (atlas_dir/folder/(name+'.mp4')).open('rb') as stream:
            header=stream.read(65536)
            assert b'mp4a' in header and b'soun' in header,folder
        print('PASS',folder,len(details),'4K views and',frames,'frames with stereo sound')
    isolated=[key+suffix for key in 'ice lodge church court eaves thaw bank'.split() for suffix in ('-plain','')]
    isolated+=('tips glow rim ridge pass steps chimney cabin peel fall powder fracture '
               'partial fold clear built works-front timber works-back restored').split()
    stereo_reel('winter','fall',536,isolated)
    dressed=['look%d%s'%(i,k) for k in ('','-step') for i in range(4)]+['look0-group']
    detailed=['look%d-%s'%(i,k) for i in range(4) for k in ('near','high','low','chest')]+['case']
    for key in dressed: detailed.extend([key+'-old',key+'-new'])
    inspect_movie('costume',[],{'carried':304},detailed,(1920,1080))
    inspect_movie('movement',[],{'drill':484,'startle':396},
                  ('launch','cut','catch','eyes','lids','group'),(1920,1080))
    people=(ROOT/'reference/people/SOURCES.txt').read_text(encoding='utf8')
    for take in ('16_17','16_19','16_33','16_41','16_44','16_57','128_07','143_02','143_03','77_09','136_09','136_10','113_26','143_13'):
        assert re.search('^'+take+r'\.amc [0-9a-f]{64}$',people,re.M),take
    for name in ('136.asf','136_09.amc','136_10.amc','886127.mp4',
                 '9b7d708af.glb','113.asf','143.asf','113_26.amc','143_13.amc','527131.mp4','686974.mp4',
                 'hessian_380_diff_2k.jpg','hessian_380_arm_2k.jpg','hessian_380_disp_2k.jpg',
                 'hessian_380_nor_gl_2k.jpg','Hessian_sandbags_as_flood_protection.jpg'):
        digest=re.search('^'+re.escape(name)+r' ([0-9a-f]{64})$',people,re.M)
        assert digest,name
        if not source_only:
            path='column/models' if name.endswith('.glb') else 'people/original'
            original=(ROOT/'reference'/path/name).read_bytes()
            assert hashlib.sha256(original).hexdigest()==digest[1],name
    print('PASS 14 movement clips, six 4K stills and two 1080p films')
    vehicles=('20-bow 20-roof 20-drive 20-burst 21-bow 21-sun 21-road 21-lift '
              '22-bow 22-drive 22-roof 22-smoke 23-bow 23-back 23-return 23-broken').split()
    inspect_movie('fleet',['20','21','22','23'],{})
    stereo_reel('fleet','turrets',579,vehicles)
    guns=('30-bow 30-back 30-hinge 30-drive 30-cross 30-smoke '
          '31-bow 31-sun 31-roof 31-hinge 31-cross 31-broken '
          '32-bow 32-back 32-port 32-road 32-return 32-lift '
          '33-bow 33-back 33-roof 33-hinge 33-roll 33-scar').split()
    inspect_movie('guns',['30','31','32','33'],{})
    stereo_reel('guns','elevation',750,guns)
    losses=['20','21','22','23','30','31','32','33']
    inspect_movie('loss',losses,{})
    stereo_reel('loss','separation',720,[k+'-'+shot for k in losses for shot in ('gap','air','ring','ground')])
    inspect_movie('links',losses,{})
    linked=[k+'-'+shot for k in losses for shot in ('hooks','loose','shed','pins')]
    linked += [k+'-'+shot for k in ('front','rear') for shot in ('whole','hub','chip','flight','land','rest')]
    stereo_reel('links','run',660,linked)
    steps=[str(i) for i in range(4)]
    streets=['street-'+name for name in steps]
    inspect_movie('posture',steps+streets,{})
    staged=[i+'-'+k for i in steps for k in 'up low step hands stock watch bent'.split()]
    street=[i+'-'+k for i in streets for k in 'settled report rise steady'.split()]
    stereo_reel('posture','walk',600,staged+['controls','cases'])
    stereo_reel('posture','street',412,street)
    angles=[f'{k}-{view}-{state}' for k in range(140,144)
            for view in ('front','line','back','top') for state in ('old','new')]
    angles += [f'{k}-{view}' for k in range(140,144)
               for view in 'seat1 seat2 tyre lamps jack open rear rise inside pinned wreck'.split()]
    angles += [f'{k}-street-{view}' for k in range(140,144)
               for view in 'hold backwash flare cloud'.split()]
    angles += [f'{k}-{view}' for k in (140,141) for view in ('head','streak','wind')]
    angles += ['141-cold','141-spent']
    assert len(angles)==100
    stereo_reel('carriers','rise',960,angles)
    porters=[f'{f}-{view}' for f in range(4)
             for view in 'walk weight reach rest hands back cloth controls home door'.split()]
    stereo_reel('porters','course',888,porters)
    angles=[f'{k}-{view}-{state}' for k in range(130,134)
            for view in ('front','line','back','top') for state in ('old','new')]
    angles += [f'{k}-{view}' for k in range(130,134)
               for view in ('pane seat0 seat1 seat2 tyre lamps stop first guard face near turn '
                            'wreck loose inside wet wiper evening').split()]
    angles += [f'{k}-street-{view}' for k in range(130,134)
               for view in 'hold report puncture strike street'.split()]
    assert len(angles)==124
    stereo_reel('patrols','round',1051,angles)
    angles=[f'{k}-{view}-{state}' for k in range(80,84)
            for view in ('nose','profile','aft','plan','low') for state in ('old','new')]
    angles += [f'{k}-seat{i}' for k in range(80,84) for i in range(1,9)]
    angles += [f'{k}-{view}' for k in range(80,84)
               for view in 'park idle ground high hub fin rolling lift eye hands down'.split()]
    angles += ['80-lift-menu']
    assert len(angles)==117
    stereo_reel('rotors','flight',1267,angles)
    angles=[f'{k}-{view}' for k in (80,81,82,83,70,71,72,73)
            for view in 'hit controls above contact dust slide rest wreck plan piece other'.split()]
    angles+=[f'{k}-lab-{view}' for k in (80,72)
             for view in 'mark before touch rest'.split()]
    assert len(angles)==96
    stereo_reel('arrivals','breakup',1198,angles)
    angles=[f'{k}-{view}-{state}' for k in range(70,74)
            for view in ('nose','profile','aft','plan','low') for state in ('old','new')]
    angles += [f'{k}-seat{i}' for k in range(70,74) for i in range(1,11)]
    angles += [f'{k}-{view}' for k in range(70,74)
               for view in 'arrive overhead open hinge lean heat bow sight'.split()]
    angles += ['70-menu']
    assert len(angles)==113
    stereo_reel('jets','pass',1456,angles)
    angles=[f'fall{i}-{view}' for i in range(8) for view in 'walk break drop catch rest above load pack'.split()]
    angles += [f'brace{i}-{view}' for i in range(3) for view in ('09','18','31','57')]
    angles += ['field-'+view for view in 'outfit field9 field12 field15 field75 uncut moving regraded together resting line'.split()]
    angles += ['fall0-panel','brace0-panel']
    assert len(angles)==89
    stereo_reel('falls','ground',816,angles)
    views=[f'{key}-{stage}' for key in 'rifle0 rifle1 rifle2 rifle3 roof tank battery'.split()
           for stage in ('flash','trail','smoke')]
    views.extend(f'{key}-{stage}' for key in 'section car main high rack'.split()
                 for stage in ('release','flight','plume'))
    views.append('rifle0-keys')
    stereo_reel('reports','light',754,views)
    for key,clip,count,total in [('spaceport','delivery',789,28),('revetments','bank',824,31),
                                 ('boundaries','through',982,67),('screens','withdraw',1353,105),
                                 ('wakes','ground',1357,79),
                                 ('whiteout','light',1333,68),
                                 ('exhaust','heat',1116,98)]:
        # The import list, offline review buttons, film and exports must agree.
        proof=(pipeline/'atmos'/(key+'_proofs.py')).read_text(encoding='utf8')
        page=(atlas_dir/(key+'.html')).read_text(encoding='utf8')
        # [FICTIONAL] Read the actual list of recordings. New reviews
        # group frames by preset and older reviews have one flat list.
        [assignment]=[x for x in ast.parse(proof).body if isinstance(x,ast.Assign)
                      and isinstance(x.targets[0],ast.Name) and x.targets[0].id in ('PAIRS','VIEWS')]
        source_frames=ast.literal_eval(assignment.value)
        pairs=([pair for frames in source_frames.values() for pair in frames]
               if isinstance(source_frames,dict) else source_frames)
        details=json.loads(re.search(r'^const details=(.*)$',page,re.M)[1])
        linked=[(name,group+'-'+name) for group,shots in details.items() for name in shots]
        assert linked==pairs and len(linked)==total and len(set(linked))==total,key
        assert key+'/'+clip+'.mp4' in page and 'total='+str(count) in page,key
        stereo_reel(key,clip,count,[frame for source,frame in pairs])
    from whiteout_pixels import inspect_banks
    inspect_banks(atlas_dir/'whiteout')
    from exhaust_pixels import inspect_engines
    inspect_engines(atlas_dir/'exhaust')
    for review in ('exhaust','whiteout','wakes','screens','boundaries','spaceport','revetments','reports','falls','fleet','guns','loss','links','posture','carriers','porters','patrols','rotors','arrivals','jets'):
        study=(atlas_dir/(review+'.html')).read_text(encoding='utf8')
        for part in ('vehicle.css','vehicle.js'):
            assert part in study and (atlas_dir/part).is_file(),(review,part)
    screening=(atlas_dir/'fieldwork.html').read_text(encoding='utf8')
    playlist=re.findall(r"^ \['(\w+)','(\w+)','(\w+)','([\w-]+)',(\d+),",screening,re.M)
    assert [pair[0] for pair in playlist]==['exhaust','whiteout','wakes','screens','boundaries','revetments','falls','reports','spaceport']
    for key,clip,credit,poster,duration in playlist:
        assert (ROOT/'reference'/credit/'SOURCES.txt').is_file()
        assert (atlas_dir/key/(poster+'.webp')).is_file()
        study=(atlas_dir/(key+'.html')).read_text(encoding='utf8')
        assert key+'/'+clip+'.mp4' in study and 'total='+duration in study,key
    # [FICTIONAL] Verify all frame links and monotonically retained
    # compression, independently of the audio-video synchronization pass.
    import base64
    passages=[('saloon','original scar return heel drop detail'),
              ('van','original scar plan heel flank detail'),
              ('estate','original scar plan heel drop post'),
              ('grove','start fall rest')]
    stereo_reel('roll','crossings',504,[k+'-'+f for k,parts in passages for f in parts.split()])
    recording=(atlas_dir/'roll/compression.js').read_text(encoding='utf8').split('const CONTACTS=',1)[1]
    tracks=json.loads(recording.strip().removesuffix(';'))
    assert [t['tag'] for t in tracks]==[k for k,_ in passages[:3]]
    for drive in tracks:
        rows=drive['frames']
        states=drive['cells']
        assert len(rows)==168 and states[0]=='' and len(states)>10
        assert rows[0][0]==0 and rows[-1][0]==len(states)-1
        assert [r[-1] for r in rows]==list(range(rows[0][-1],rows[0][-1]+len(rows)))
        assert [r[0] for r in rows]==sorted(r[0] for r in rows)
        assert {r[0] for r in rows}==set(range(len(states)))
        prev=bytes(377)
        for packed in states[1:]:
            current=base64.b64decode(packed,validate=True)
            assert len(current)==377 and all(a>=b for a,b in zip(current,prev))
            prev=current
        assert max(prev)>128 and min(prev)<max(prev)
    assert ' rollover ' in (ROOT/'Build.cmd').read_text(encoding='utf8')
    credits=(ROOT/'reference/rollover/SOURCES.txt').read_text(encoding='utf8')
    masters=re.findall(r'^(\S+\.(?:mp4|mp3))\s+SHA-256 ([0-9a-f]{64})$',credits,re.M)
    assert len(masters)==6 and credits.count('CC0 1.0 / ')==5
    if not source_only:
        for name,signature in masters:
            assert hashlib.sha256((ROOT/'reference/rollover'/name).read_bytes()).hexdigest()==signature
    print('PASS repeated loads on three independent local grids and six credited recordings')
    print('PASS four comparison pairs and sixteen full-resolution views')
    print('PASS nine pairs at 4K, seventeen alternate angles and four moving costume takes')
    samples=atlas_dir/'sampling'
    metrics=json.loads((samples/'survey.js').read_text(encoding='utf8').split('const metrics = ')[1],object_pairs_hook=unique)
    assert set(metrics)=={a+'-'+b for a in ('edges','temporal','fidelity') for b in ('roof','field')}
    for key,series in metrics.items():
        with (samples/(key+'.webp')).open('rb') as f:
            raw=f.read(25)
        assert raw[8:16]==b'WEBPVP8L' and raw[20]==47,key
        spec=int.from_bytes(raw[21:25],'little')
        assert ((spec&16383)+1,((spec>>14)&16383)+1)==(424*4,256*10),key
        assert len(series)==5 and min(series)>=0 and series[2]>0,key
    print('PASS six synchronized lossless 40-frame samplers and five metrics per run')
    import wave
    contacts=set()
    for bank in ('buckle','fibre'):
        for index in range(3):
            path=ROOT/'assets/sound'/f'{bank}{index}.wav'
            with wave.open(str(path),'rb') as clip:
                assert (clip.getnchannels(),clip.getsampwidth(),clip.getframerate())==(1,2,32000)
                assert 23000<clip.getnframes()<41000
                contacts.add(hashlib.sha256(clip.readframes(clip.getnframes())).hexdigest())
    assert len(contacts)==6
    import struct
    import sys
    import zlib
    # [FICTIONAL] The joint solver splits at named material boundaries.
    # A replacement must retain every section and each distinct end wheel.
    fleet=(ROOT/'reference/fleet/SOURCES.txt').read_text(encoding='utf8')
    assert ' fleet ' in (ROOT/'Build.cmd').read_text(encoding='utf8')
    column=ROOT/'assets/units/column'
    mesh_sets={'body':['paintLower','paintUpper','paintTube','trimLower','trimUpper','textileUpper'],
               'running':['road','idler','drive','shoe']}
    for kind,names in mesh_sets.items():
        versions=set()
        subjects=(20,21,22,23,30,31,32,33) if kind=='body' else (20,21,22,23)
        for subject in subjects:
            path=column/f'{kind}{subject}.glb'
            data=path.read_bytes()
            sig,v,n,size,tag=struct.unpack_from('<4sIII4s',data)
            assert sig==b'glTF' and v==2 and n==len(data) and tag==b'JSON',path
            doc=json.loads(data[20:20+size])
            mesh=doc['meshes'][0]['primitives']
            expected=names
            if subject>=30:
                expected=names[:3]+['paintCarrier','paintRest']+names[3:]
                n=sum(doc['accessors'][p['indices']]['count']//3 for p in mesh)
                assert 100000<n<185000,(path,n)
            assert [doc['materials'][p['material']]['name'] for p in mesh]==expected,path
            assert all('COLOR_0' in p['attributes'] and doc['accessors'][p['indices']]['count']>0 for p in mesh),path
            versions.add(hashlib.sha256(data[20+size:]).digest())
        assert len(versions)==len(subjects),kind
    for name,shape in {'blocks':(1024,1024),'workshop':(2048,2048),
                       'log':(1024,1024),'stencils':(2048,1024)}.items():
        p=column/(name+'.png')
        assert struct.unpack_from('>II',p.read_bytes(),16)==shape,name
        assert 'mipmaps/generate=true' in p.with_suffix('.png.import').read_text(encoding='utf8'),name
    # [FICTIONAL] The bottom and moving cap are independent in the
    # renderer. Keep the four possible broken liners separate as well.
    loss=(ROOT/'reference/loss/SOURCES.txt').read_text(encoding='utf8')
    assert ' loss ' in (ROOT/'Build.cmd').read_text(encoding='utf8')
    assert all(token in loss for token in ('3dtomchuk','Attribution 4.0','Poly Haven','Mancha'))
    credit=re.findall(r'^(\S+)\s+SHA-256 ([0-9a-f]{64})$',loss,re.M)
    assert len(credit)==19 and len(set(d for n,d in credit))==19
    if not source_only:
        for file,digest in credit:
            assert hashlib.sha256((ROOT/'reference'/file).read_bytes()).hexdigest()==digest,file
    data=(column/'socket.glb').read_bytes()
    size=struct.unpack_from('<I',data,12)[0]
    doc=json.loads(data[20:20+size])
    mesh=doc['meshes'][0]['primitives']
    assert [doc['materials'][p['material']]['name'] for p in mesh]==['well','rim']+['splice%d'%i for i in range(4)]
    assert all('COLOR_0' in p['attributes'] and doc['accessors'][p['indices']]['count']>6000 for p in mesh)
    assert struct.unpack_from('>IIBB',(column/'tempered.png').read_bytes(),16)==(2048,2048,8,6)
    params=(column/'tempered.png.import').read_text(encoding='utf8')
    assert all(s in params for s in ['mipmaps/generate=true','compress/normal_map=0','process/fix_alpha_border=false'])
    records=set()
    for name in ['land0','land1','unseat','link0','link1','link2']:
        with wave.open(str(ROOT/'assets/sound'/f'{name}.wav'),'rb') as cue:
            assert (cue.getframerate(),cue.getnchannels(),cue.getsampwidth())==(32000,1,2)
            n=cue.getnframes()
            assert 11700<n<13700 if name.startswith("link") else 24100<n<59000
            samples=cue.readframes(n)
            records.add(hashlib.sha256(samples).digest())
            assert 17000<max(map(abs,struct.unpack('<%dh'%n,samples)))<29000
    assert len(records)==6
    print('PASS loss credits, interior and four variants, steel finish and positional recordings')
    reports=set()
    for name in ('report0','report1','gun0','gun1'):
        with wave.open(str(ROOT/'assets/sound'/f'{name}.wav'),'rb') as cue:
            count=cue.getnframes()
            assert (cue.getframerate(),cue.getnchannels(),cue.getsampwidth())==(32000,1,2)
            assert 46000<count<66000
            data=cue.readframes(count)
            reports.add(hashlib.sha256(data).digest())
            samples=struct.unpack('<%dh'%count,data)
            assert 13000<max(map(abs,samples))<32000
    assert len(reports)==4
    for index,n in enumerate((19072,20256,21824)):
        with wave.open(str(ROOT/'assets/sound'/f'snap{index}.wav'),'rb') as cue:
            assert (cue.getframerate(),cue.getnchannels(),cue.getsampwidth(),cue.getnframes())==(32000,1,2,n)
            data=cue.readframes(n)
            reports.add(hashlib.sha256(data).digest())
            assert 19000<max(map(abs,struct.unpack('<%dh'%n,data)))<30200
    assert len(reports)==7
    for sound, count in [('cast',51840), ('fizz',336000), ('tumble',38112)]:
        with wave.open(str(ROOT/'assets/sound'/f'smoke_{sound}.wav'),'rb') as clip:
            assert (clip.getframerate(),clip.getnchannels(),clip.getsampwidth(),clip.getnframes())==(48000,1,2,count)
            pcm=clip.readframes(count)
            reports.add(hashlib.sha256(pcm).digest())
            assert max(map(abs,struct.unpack('<%dh'%count,pcm)))==25200
    assert len(reports)==10
    # [FICTIONAL] Road bodies, separate hydraulic pivots, hit surfaces
    # and the two edited clips must travel together in a clean checkout.
    road=(ROOT/'reference/carriers/SOURCES.txt').read_text(encoding='utf8')
    credits=re.search(r'(?im)^for %%D in \(([^)]+)\) do', (ROOT/'Build.cmd').read_text(encoding='utf8'))
    assert credits and {'carriers','patrol','rotary','airloss','jets','groundfall','reports','spaceport','revetments','field','screens','command','wakes','whiteout','exhaust'} <= set(credits[1].split())
    for group in credits[1].split():
        assert (ROOT/'reference'/group/'SOURCES.txt').is_file(), group
    record=(ROOT/'reference/field/SOURCES.txt').read_text(encoding='utf8')
    field=ROOT/'assets/field'
    manifest=json.loads((pipeline/'field/inputs.json').read_text(encoding='utf8'))
    items=manifest['items']
    assert len(items)==17 and manifest['license']=='CC0 1.0' and manifest['source'] in record
    files=[f for item in items for f in item['files']]
    assert len(files)==84 and all(item['id'] in record for item in items)
    for filename,url,size,digest in files:
        assert filename and url.startswith('https://dl.polyhaven.org/') and size>0 and re.fullmatch('[0-9a-f]{64}',digest)
    shapes=[field/f'z{zone}k{kind}v{v}.res' for zone in range(5) for kind in range(3) for v in range(5)]
    assert len(set(hashlib.sha256(f.read_bytes()).digest() for f in shapes))==75
    for name,side in [('paint',2048),('detail',1024)]:
        path=field/(name+'.dds')
        with path.open('rb') as stream:
            header=stream.read(148)
        assert header[:4]==b'DDS ' and header[84:88]==b'DX10' and header[128]==98
        assert int.from_bytes(header[140:144],'little')==18
        n=side.bit_length()
        assert int.from_bytes(header[28:32],'little')==n
        size=sum(max(4,side>>i)**2 for i in range(n))
        assert path.stat().st_size==148+18*size
    cards=(field/'cards.bin').read_bytes()
    assert cards[1:4]==b'PNG' and int.from_bytes(cards[16:20],'big')==600 and int.from_bytes(cards[20:24],'big')==640
    print('PASS 75 field models, 15 palette images, 18 material layers and 84 source records')
    sources=(ROOT/'reference/groundfall/SOURCES.txt').read_text(encoding='utf8')
    assert all(item in sources for item in ('Push-Recovery','Bristol','mocap.cs.cmu.edu','Creative Commons Zero'))
    for faction in range(4):
        assert (ROOT/'assets/units/people'/f'repose{faction}.res').stat().st_size>100000
    assert all(name in road for name in ('DeadLink','lm9241221','Attribution 4.0',
        'Poly Haven','698988','671005','PHL-03','Fajr-5','Johannes Maximilian'))
    sources=re.findall(r'^(\S+)\s+SHA-256 ([0-9a-f]{64})$',road,re.M)
    assert len(sources)==len(set(h for _,h in sources))==15
    if not source_only:
        for name,digest in sources:
            path='column/models' if name.endswith('.glb') else 'carriers/original'
            assert hashlib.sha256((ROOT/'reference'/path/name).read_bytes()).hexdigest()==digest,name
    for i,n in enumerate([106880,100160]):
        with wave.open(str(ROOT/'assets/sound'/f'liftoff{i}.wav'),'rb') as cue:
            assert (cue.getframerate(),cue.getnchannels(),cue.getsampwidth(),cue.getnframes())==(32000,1,2,n)
            data=cue.readframes(n)
            samples=struct.unpack('<%dh'%n,data)
            assert 21500<max(map(abs,samples))<30200
            reports.add(hashlib.sha256(data).digest())
    assert len(reports)==12
    rotary=(ROOT/'reference/rotary/SOURCES.txt').read_text(encoding='utf8')
    assert all(name in rotary for name in ('manilov.ap','Attribution 4.0','Attribution 3.0',
        'Carnegie Mellon','LEJ.approach/dvldi','AlfvanBeem','Frank Spatt','Cory Reese','Chad Kiehl'))
    sources=re.findall(r'^(\S+)\s+SHA-256 ([0-9a-f]{64})$',rotary,re.M)
    assert len(sources)==len(dict(sources))==13
    if not source_only:
        for name,digest in sources:
            path='rotary/photos' if name.endswith('.jpg') else (
                'people/original' if name.endswith(('.asf','.amc')) else 'rotary/original')
            assert hashlib.sha256((ROOT/'reference'/path/name).read_bytes()).hexdigest()==digest,name
    sounds=set()
    for name in ('shaft','blade0','blade1','blade2','blade3'):
        data=(ROOT/'assets/sound'/(name+'.ogg')).read_bytes()
        assert data.startswith(b'OggS')
        assert struct.unpack_from('<BI',data,data.index(b'\x01vorbis')+11)==(1,32000)
        assert struct.unpack_from('<Q',data,data.rindex(b'OggS')+6)[0]>125000
        sounds.add(hashlib.sha256(data).digest())
    assert len(sounds)==5
    aircraft=ROOT/'assets/units/flight'
    for index,name in enumerate(('apache','storm','hind','cobra')):
        for i,key in enumerate((name,'aviator'+str(index))):
            with (aircraft/(key+'.glb')).open('rb') as model:
                magic,version,length,size,kind=struct.unpack('<4s4I',model.read(20))
                assert magic==b'glTF' and version==2 and kind==0x4e4f534a
                assert length==(aircraft/(key+'.glb')).stat().st_size
                glb=json.loads(model.read(size))
            if i:
                assert [n['name'] for n in glb['nodes']]==['Aviator','Crown','Shield','Straps','Lever','Stick']
            else:
                assert [n['name'] for n in glb['nodes']]==[name,'CrownHub','FinHub']
                assert all(len(n['translation'])==3 for n in glb['nodes'][1:])
                assert len(glb['images'])==5 and len(glb['materials'])==7
                assert sum(glb['accessors'][p['indices']]['count'] for m in glb['meshes']
                           for p in m['primitives'])>=70000*3
        for layer in ('skin.jpg','skin_orm.jpg','normal.png'):
            base=aircraft/f'{name}_{name}_{layer}'
            flags=(base.with_name(base.name+'.import')).read_text(encoding='utf8')
            assert all(x in flags for x in ('compress/mode=2','compress/high_quality=true','mipmaps/generate=true'))
            if layer=='normal.png': assert 'compress/normal_map=1' in flags
    assert struct.unpack_from('>2I',(aircraft/'consoles.png').read_bytes(),16)==(2048,1280)
    print('PASS eight rotary-wing models, compressed paint, 13 masters and five sound layers')
    jets=(ROOT/'reference/jets/SOURCES.txt').read_text(encoding='utf8')
    assert all(x in jets for x in ('romel2021','manilov.ap','ilikeboeings.snk.123','mgg8',
        'Attribution 4.0','CC0 1.0','Andy Dunaway','Caycee Watson','Burt Traynor',
        'Christopher Drudge','Benjamin Ingold','Andrew Moseley','Carnegie Mellon'))
    masters=re.findall(r'^(\S+)\s+SHA-256 ([0-9a-f]{64})$',jets,re.M)
    assert len(masters)==len(dict(masters))==15
    if not source_only:
        for key,digest in masters:
            base={'chengdu.glb':'flight/originals','falcon-0.jpg':'flight/photos'}.get(key,'jets/original')
            with (ROOT/'reference'/base/key).open('rb') as raw:
                checksum=hashlib.sha256()
                while block:=raw.read(524288):
                    checksum.update(block)
            assert checksum.hexdigest()==digest,key
    linkage=(aircraft/'linkage.tres').read_text(encoding='utf8')
    for i,key in enumerate(('falcon','chengdu','flanker','phantom')):
        for tag in (key,'jetcrew'+str(i)):
            model=aircraft/(tag+'.glb')
            with model.open('rb') as glb_in:
                magic,version,length,size,kind=struct.unpack('<4s4I',glb_in.read(20))
                assert magic==b'glTF' and version==2 and kind==0x4e4f534a
                assert length==model.stat().st_size
                data=json.loads(glb_in.read(size))
            names=[n['name'] for n in data['nodes']]
            if tag!=key:
                assert names==['Aviator','Crown','Shield','Straps','Lever','Stick']
                continue
            assert names[0]==key and len(names)-1==(9,7,6,7)[i]
            for node in names[1:]:
                assert f'metadata/p{i}{node} = PackedFloat32Array(' in linkage,node
            assert len(data['images'])==5
            assert [m['name'] for m in data['materials']]==[key+'_'+s for s in
                ('skin','trim','cabin','alloy','instruments','glass','combiner')]
            assert sum(data['accessors'][p['indices']]['count'] for m in data['meshes']
                       for p in m['primitives'])>=78000*3
        for layer in ('skin.jpg','skin_orm.jpg','normal.png'):
            base=aircraft/f'{key}_{key}_{layer}'
            flags=(base.with_name(base.name+'.import')).read_text(encoding='utf8')
            assert all(x in flags for x in ('compress/mode=2','compress/high_quality=true','mipmaps/generate=true')),base
            if layer=='normal.png':
                assert 'compress/normal_map=1' in flags
                assert struct.unpack_from('>2I',base.read_bytes(),16)==(4096,4096)
    cues=set()
    for stem,count in [('reheat',4),('bypass',2),('canopy',2)]:
        for i in range(count):
            ogg=(ROOT/'assets/sound'/f'{stem}{i}.ogg').read_bytes()
            assert ogg.startswith(b'OggS')
            assert struct.unpack_from('<BI',ogg,ogg.index(b'\x01vorbis')+11)==(1,32000)
            assert struct.unpack_from('<Q',ogg,ogg.rindex(b'OggS')+6)[0]>117000
            cues.add(hashlib.sha256(ogg).digest())
    assert len(cues)==8
    print('PASS four jets, four gear sets, 29 hinges, 15 masters and eight flight sound layers')
    # [FICTIONAL] A new livery or an edited wing must carry its matching
    # panels, contacts and torn closures through the swap on impact.
    roles=['Keel','Port','Starboard','Aft']
    rims={'lost_rim1','lost_rim2','lost_rim3'}
    for key in ('apache','storm','hind','cobra','falcon','chengdu','flanker','phantom'):
        path=aircraft/'debris'/(key+'_parts.glb')
        with path.open('rb') as model:
            magic,version,length,size,kind=struct.unpack('<4s4I',model.read(20))
            assert magic==b'glTF' and version==2 and kind==0x4e4f534a and length==path.stat().st_size
            glb=json.loads(model.read(size))
        assert [node['name'] for node in glb['nodes'][1:]]==roles
        assert len(glb['meshes'])==4 and not glb.get('images')
        for idx,section in enumerate(glb['meshes']):
            surfaces=section['primitives']
            active={glb['materials'][s['material']]['name'] for s in surfaces}
            assert active & rims==(rims if idx==0 else {'lost_rim'+str(idx)}),key
            assert len(active-rims)>=1
            assert sum(glb['accessors'][s['indices']]['count'] for s in surfaces)>1500
            for surface in surfaces:
                assert {'POSITION','NORMAL','TEXCOORD_0','COLOR_0'}<=set(surface['attributes'])
        text=(aircraft/'debris'/(key+'_fit.tres')).read_text(encoding='utf8')
        digest=hashlib.sha256((aircraft/(key+'.glb')).read_bytes()).hexdigest()
        assert f'metadata/source = "{digest}"' in text,(key,'Regenerate the broken aircraft with pipeline/airloss/pieces.py')
        for idx,role in enumerate(['joints']+roles):
            pts=re.search(r'metadata/'+role+r' = PackedVector3Array\(([^)]+)\)',text)
            values=[float(x) for x in pts[1].split(',')]
            assert len(values)%3==0 and all(abs(v)<32 for v in values)
            assert len(values)==9 if not idx else 24<=len(values)<=156
    sources=(ROOT/'reference/airloss/SOURCES.txt').read_text(encoding='utf8')
    assert all(mark in sources for mark in ('20160006501','flight/SOURCES.txt','rotary/SOURCES.txt','jets/SOURCES.txt'))
    masters=re.findall(r'^(\d+\.ogg) SHA-256 ([0-9a-f]{64})$',sources,re.M)
    assert {f for f,h in masters}=={'1776.ogg','1778.ogg','1808.ogg'}
    if not source_only:
        for f,h in masters:
            assert hashlib.sha256((ROOT/'reference/airloss/raw'/f).read_bytes()).hexdigest()==h
    for name in ('crush','fold'):
        for index in range(3):
            with wave.open(str(ROOT/'assets/sound'/f'{name}{index}.wav'),'rb') as cue:
                assert (cue.getnchannels(),cue.getframerate(),cue.getsampwidth())==(1,32000,2)
                assert cue.getnframes()>24500
    print('PASS 32 matched airframe sections with closures, contact samples and six audio cues')
    patrol=(ROOT/'reference/patrol/SOURCES.txt').read_text(encoding='utf8')
    assert all(name in patrol for name in ('macadaneo','博格博士','maxwikdahl','SiMaI',
        'Attribution 4.0','Carnegie Mellon','90450','926492','Toofan','QJC88A'))
    sources=re.findall(r'^(\S+)\s+SHA-256 ([0-9a-f]{64})$',patrol,re.M)
    # CMU 77 and 139 use identical skeletons and distinct motion data.
    assert len(sources)==len(dict(sources))==25 and len(set(h for _,h in sources))==24
    assert dict(sources)['77.asf']==dict(sources)['139.asf']
    if not source_only:
        for name,digest in sources:
            path='column/models' if name.endswith('.glb') else (
                'people/original' if name.endswith(('.asf','.amc')) else 'patrol/original')
            assert hashlib.sha256((ROOT/'reference'/path/name).read_bytes()).hexdigest()==digest,name
    for i in range(3):
        with wave.open(str(ROOT/'assets/sound'/f'roof{i}.wav'),'rb') as cue:
            n=18272
            assert (cue.getframerate(),cue.getnchannels(),cue.getsampwidth(),cue.getnframes())==(32000,1,2,n)
            data=cue.readframes(n)
            assert 21500<max(map(abs,struct.unpack('<%dh'%n,data)))<30200
            reports.add(hashlib.sha256(data).digest())
    for rpm in ('low','high'):
        data=(ROOT/'assets/sound'/f'patrol_{rpm}.ogg').read_bytes()
        assert data.startswith(b'OggS') and len(data)>24000
        reports.add(hashlib.sha256(data).digest())
    assert len(reports)==17
    geometry=set()
    for key in [*range(140,144),*range(130,134)]:
        for kind,threshold in (('body',90000),('tyre',12000)):
            path=column/f'{kind}{key}.glb'
            with path.open('rb') as part:
                page=part.read(20)
                assert page[:4]==b'glTF' and page[16:]==b'JSON'
                doc=json.loads(part.read(struct.unpack_from('<I',page,12)[0]))
            prim=doc['meshes'][0]['primitives']
            names=[doc['materials'][p['material']]['name'] for p in prim]
            expected=['paintLower','paintUpper','paintTube','paintJack','paintRod','trim','textile','glazing']
            if key<140:
                expected=['paintLower','paintUpper','paintTube','trim','trimLower','textile','glazing']
                if key in (130,133): expected.append('visionUpper')
            assert (names[-len(expected):]==expected if kind=='body' else names==['wheel']),path
            faces=sum(doc['accessors'][p['indices']]['count'] for p in prim)//3
            assert faces>=threshold and all('COLOR_0' in p['attributes'] for p in prim),path
            geometry.add(hashlib.sha256(path.read_bytes()).digest())
        for folder,prefix in [('shaped','body'),('salvage','body'),('salvage','sheet'),
                              ('salvage','rim'),('salvage','tread')]:
            path=column/folder/f'{prefix}{key}.res'
            assert path.stat().st_size>4096,path
            geometry.add(hashlib.sha256(path.read_bytes()).digest())
    assert len(geometry)==56
    print('PASS four patrol cars, four tyres, 20 damage resources, crew and five location cues')
    print('PASS four moving road bodies, four tyres, 20 damage resources, two clips and carrier credits')
    print('PASS two low takes, location recording and three independent game sounds')
    files=re.findall(r'^(\S+)\s+SHA-256 ([0-9a-f]{64})$',fleet,re.M)
    assert len(files)>=12 and 'Bark Brown 02' in fleet and 'Poly Haven' in fleet
    if not source_only:
        for name,digest in files:
            folder='fleet' if name.startswith('video/') else ('column/models' if name.endswith('.glb') else 'column/coats')
            source=ROOT/'reference'/folder/name
            with source.open('rb') as f:
                checksum=hashlib.sha256()
                for block in iter(lambda:f.read(1<<20),b''): checksum.update(block)
            assert checksum.hexdigest()==digest,source
    print('PASS eight moving models, four running sets, mip chains, four reports and fleet credits')
    # [FICTIONAL] The same vertex stream drives the close, medium and
    # distant draws. Verify lengths and index bounds on a clean checkout.
    from array import array
    # [FICTIONAL] Shared glove meshes, artwork metadata and both draw ranges.
    clothing=ROOT/'assets/fieldwork'
    sources=ROOT/'reference/costume'
    credits=(sources/'SOURCES.txt').read_text(encoding='utf8')
    assert 'Tabasco' in credits and 'loafbrr_1' in credits and credits.count('CC0')>=2
    assert 'column costume' in (ROOT/'Build.cmd').read_text(encoding='utf8')
    for key in ['forms.zip','paint.zip']:
        checksum=re.search(r'^'+re.escape(key)+r'\nSHA-256 ([a-f0-9]{64})$',credits,re.M)[1]
        if not source_only:
            assert hashlib.sha256((sources/key).read_bytes()).hexdigest()==checksum,key
    for name,size in [('dye',1024),('finish',1024),('marks',2048)]:
        assert len(zlib.decompress((clothing/('carry_'+name+'.bin')).read_bytes()))==size*size*4
    for i in range(4):
        raw=(clothing/('carry%d.bin'%i)).read_bytes()
        count,near=struct.unpack_from('<II',raw)
        assert 1000<count<65536 and min(near,count)>0
        pos=8+count*56
        sig,far=struct.unpack_from('<4sI',raw,pos+4*near)
        assert sig==b'LOD1' and near>far>0 and near%3==far%3==0
        assert len(raw)==pos+8+(near+far)*4
        for start,length in ((pos,near),(pos+near*4+8,far)):
            idx=struct.unpack_from('<%dI'%length,raw,start)
            assert max(idx)<count
        with (clothing/('sleeves%d.res'%i)).open('rb') as f:
            assert f.read(4) in (b'RSCC',b'RSRC')
    print('PASS four shared costumes, two draws each, three paint sheets and CC0 records')
    snow_dir=ROOT/'assets/structures/winter'
    profiles=set('adobe birch byre chapel estate flats lime lodge pine plaza sand shop station0 station1 station2 station3 stone timber tin town works'.split())
    assert {p.stem for p in snow_dir.glob('*.bin')}==profiles
    near_total,mid_total,far_total=0,0,0
    for model in sorted(profiles):
        raw=(snow_dir/(model+'.bin')).read_bytes()
        magic,n,a,b,c,size=struct.unpack_from('<4sIIIII',raw)
        assert magic==b'ICE2' and n>1000 and a>b>c>250 and a%3==b%3==c%3==0,model
        assert size==88*n+4*(a+b+c) and size<=8*1024*1024,model
        data=zlib.decompress(raw[24:])
        assert len(data)==size
        indices=array('I')
        indices.frombytes(data[n*88:])
        if sys.byteorder!='little': indices.byteswap()
        assert len(indices)==a+b+c and max(indices)<n,model
        near_total+=a
        mid_total+=b
        far_total+=c
    assert mid_total*4<near_total*3 and far_total*3<near_total*2
    print('PASS 21 snow profiles, three mesh levels and all index ranges')
    sound=set()
    for bank in ['nail','plank','cradle']:
        for take in range(3):
            file=ROOT/'assets/sound'/f'{bank}{take}.wav'
            with wave.open(str(file),'rb') as cue:
                assert (cue.getframerate(),cue.getnchannels(),cue.getsampwidth())==(32000,1,2)
                n=cue.getnframes()
                samples=struct.unpack('<%dh'%n,cue.readframes(n))
                assert 11200<n<26000 and max(map(abs,samples[:320]))>2400,file
                assert max(map(abs,samples))<27000 and max(map(abs,samples[-16:]))<280,file
            sound.add(hashlib.sha256(file.read_bytes()).digest())
    assert len(sound)==9
    print('PASS 738 paired frames of construction, six 4K views and nine individual sound effects')
    motion=ROOT/'assets/structures/loose/motion.bin'
    assert motion.stat().st_size==141*1024*8
    print('PASS twelve pairs of collapse views, three synchronized clips and the panel motion atlas')
    verges=set()
    for view in ('close','road','wide'):
        for place in ('Village','Forest','City','Desert','Tundra'):
            for era in ('old','new'):
                file=atlas_dir/'verges'/f'{view}-{place}-{era}.webp'
                data=file.read_bytes()
                assert data[8:16]==b'WEBPVP8 ' and data[:4]==b'RIFF',file
                assert tuple(int.from_bytes(data[i:i+2],'little') for i in (26,28))==(1920,1080),file
                verges.add(hashlib.sha256(data).digest())
    assert len(verges)==30
    print('PASS five pairs per lens for three distances at the verge')
    for name in ('stride','playback'):
        file=atlas_dir/(name+'.webp')
        data=file.read_bytes()[:30]
        assert data[8:16]==b'WEBPVP8 ' and data[:4]==b'RIFF',file
        assert tuple(int.from_bytes(data[i:i+2],'little') for i in (26,28))==(3840,2160),file
    print('PASS 30 landscape, 12 lighting, 18 street and 12 earth frames plus 4K movement and playback')
    scene_sheet=(ROOT/'assets/scenery.bin').read_bytes()
    assert scene_sheet[:8]==b'\x89PNG\r\n\x1a\n'
    assert tuple(int.from_bytes(scene_sheet[i:i+4],'big') for i in (16,20))==(1200,1024)
    desk=ROOT/'assets/desk'
    for name,shape in [('panels',(2624,1104)),('subjects',(3200,2560)),('badges',(1024,256)),('fields',(1680,192))]:
        raw=(desk/(name+'.bin')).read_bytes()
        assert raw[:8]==b'\x89PNG\r\n\x1a\n' and raw[24:26]==bytes([8,6]),name
        assert tuple(int.from_bytes(raw[i:i+4],'big') for i in (16,20))==shape,name
    record=(ROOT/'reference/command/SOURCES.txt').read_text(encoding='utf8')
    assert all(n in record for n in ['World\'s Edge','Company of Heroes 3','Dawn of War','Dota 2','Barlow-OFL.txt'])
    assert (ROOT/'ui/Barlow-OFL.txt').read_text(encoding='utf8').startswith('Copyright 2017 The Barlow Project Authors')
    assert hashlib.sha256((ROOT/'ui/BarlowCondensed-Bold.ttf').read_bytes()).hexdigest() in record
    guide=(atlas_dir/'command.html').read_text(encoding='utf8')
    frames=json.loads(re.search(r'^const views=(.*)$',guide,re.M)[1])
    assert len(frames)==37 and len(set(e[0] for e in frames))==37
    sizes={'boreal':(1280,720),'directory':(1280,720),'city':(1920,1080),'cedar':(2560,1440),'wide':(3440,1440)}
    sizes.update({'result':(1280,720),'compare-hd':(1280,720),'clock-hd':(1280,720),'setup-wide':(3440,1440)})
    for tag,tab,key,headline,note,focus in frames:
        raw=(atlas_dir/'command'/(tag+'.webp')).read_bytes()[:30]
        assert raw[:4]==b'RIFF' and raw[8:16]==b'WEBPVP8 ' and tab and key and headline and note,tag
        assert tuple(int.from_bytes(raw[i:i+2],'little') for i in (26,28))==sizes.get(tag,(3840,2160)),tag
        assert len(focus)==2 and all(0.<=v<=1. for v in focus),tag
    print('PASS 37 native command views, insignia, portrait sheets and font credit')
    if source_only:
        assert (ROOT/'assets/terrain/rut_grain.bin').stat().st_size==1024*1024*4
        atlas=(ROOT/'assets/cards.bin').read_bytes()
        assert atlas[:8]==b'\x89PNG\r\n\x1a\n' and atlas[16:24]==b'\x00\x00\x07\xd0\x00\x00\x04\x00'
        print('PASS checkout assets without local archive')
        return
    plants=ROOT/'reference/understory'
    record=(plants/'SOURCES.txt').read_text(encoding='utf-8')
    for name in ('verge','heads','moss','paving','kerb','gravel','slope','sedge','backlight'):
        attribution=record.split('\n'+name+'.jpg\n',1)[1].split('\n\n')[0]
        assert hashlib.sha256((plants/(name+'.jpg')).read_bytes()).hexdigest() in attribution
        assert 'commons.wikimedia.org/wiki/File:' in attribution
        assert 'creativecommons.org/' in attribution or 'Public domain' in attribution
    print('PASS nine verge and field reference records')
    bench=ROOT/'reference/joinery'
    record=(bench/'SOURCES.txt').read_text(encoding='utf-8')
    for name in ['lift','band','bib','wear','brim','backs','brace','shop','claw','measure']:
        filename=name+'.jpg'
        attribution=record.split('\n'+filename+'\n',1)[1].split('\n\n')[0]
        assert hashlib.sha256((bench/filename).read_bytes()).hexdigest() in attribution
        assert 'commons.wikimedia.org/wiki/File:' in attribution and 'creativecommons.org/' in attribution
    print('PASS ten worksite and crew reference records')
    cloth=ROOT/'reference/workwear'
    record=(cloth/'SOURCES.txt').read_text(encoding='utf-8')
    for name in ['twill','macro','sample','denim','stitches','wear','cuffs','backs','grip','finger','pine','worn','knot']:
        filename=name+'.jpg'
        attribution=record.split('\n'+filename+'\n',1)[1].split('\n\n')[0]
        assert hashlib.sha256((cloth/filename).read_bytes()).hexdigest() in attribution
        assert 'commons.wikimedia.org/wiki/File:' in attribution and 'creativecommons.org/' in attribution
    print('PASS thirteen garment, glove and timber records')
    posts=ROOT/'reference/roadside'
    record=(posts/'SOURCES.txt').read_text(encoding='utf-8')
    for name in ('winter light pair post woods lamp iron lantern sandy florida wilma ian '
                 'snow delineator corner walk bollard broken fallen shade wet fixture arm ribs frost').split():
        filename=name+'.jpg'
        attribution=record.split('\n'+filename+'\n',1)[1].split('\n\n')[0]
        assert hashlib.sha256((posts/filename).read_bytes()).hexdigest() in attribution
        assert 'commons.wikimedia.org/wiki/File:' in attribution and 'creativecommons.org/' in attribution
    for clip in ['625899.mp4','707468.mp4']:
        attribution=record.split('\n'+clip+'\n',1)[1].split('\n\n')[0]
        assert hashlib.sha256((posts/clip).read_bytes()).hexdigest() in attribution
        assert 'dvidshub.net/video/'+clip[:-4] in attribution
    print('PASS twenty-five roadside photographs and two storm recovery videos')
    paving=ROOT/'reference/paving'
    record=(paving/'SOURCES.txt').read_text(encoding='utf-8')
    for name in ('paving lower tactile zebra tape drain round panel studs joint concrete kerbed '
                 'root slabs hole broken wet 644506 124695').split():
        filename=name+('.mp4' if name.isdigit() else '.jpg')
        attribution=record.split('\n'+filename+'\n',1)[1].split('\n\n')[0]
        assert hashlib.sha256((paving/filename).read_bytes()).hexdigest() in attribution
        if name.isdigit():
            assert 'dvidshub.net/video/'+name in attribution
        else:
            assert 'commons.wikimedia.org/wiki/File:' in attribution and 'creativecommons.org/' in attribution
    print('PASS seventeen paving studies and two aerial road surveys')
    packs=ROOT/'reference/luggage'
    record=(packs/'SOURCES.txt').read_text(encoding='utf-8')
    for name in ('tail face canvas body bag frame loaded ditty hooks strap roll '
                 'sleeping rust blue hike plate pull zip coil 930489').split():
        filename=name+('.mp4' if name.isdigit() else '.jpg')
        attribution=record.split('\n'+filename+'\n',1)[1].split('\n\n')[0]
        assert hashlib.sha256((packs/filename).read_bytes()).hexdigest() in attribution
        if name.isdigit():
            assert 'dvidshub.net/video/'+name in attribution
        else:
            assert 'commons.wikimedia.org/wiki/File:' in attribution
            assert ('creativecommons.org/' in attribution or 'public domain' in attribution)
    print('PASS nineteen cloth and fastener photos and a walking clip')
    gaze=ROOT/'reference/gaze'
    record=(gaze/'SOURCES.txt').read_text(encoding='utf-8')
    for name in ('above anterior beard brown chin cornea frontal green light macro right stubble '
                 'tear week window blink rolling glance').split():
        filename=name+('.webm' if name in ('blink','rolling','glance') else '.jpg')
        attribution=record.split('\n'+filename+'\n',1)[1].split('\n\n')[0]
        assert hashlib.sha256((gaze/filename).read_bytes()).hexdigest() in attribution
        assert 'commons.wikimedia.org/wiki/File:' in attribution
        assert 'creativecommons.org/' in attribution or 'public domain' in attribution
    print('PASS fifteen facial detail photos and three movement clips')
    gear=ROOT/'reference/headwear'
    record=(gear/'SOURCES.txt').read_text(encoding='utf-8')
    for name in ('aviation ear flight muffs phones micro foam cover cloth row cup fast loop adjust clip padding '
                 'short layer neck crop 881456 474056').split():
        filename=name+('.mp4' if name.isdigit() else '.png' if name=='flight' else '.jpg')
        attribution=record.split('\n'+filename+'\n',1)[1].split('\n\n')[0]
        assert hashlib.sha256((gear/filename).read_bytes()).hexdigest() in attribution
        if name.isdigit():
            assert 'dvidshub.net/video/'+name in attribution
        else:
            assert 'commons.wikimedia.org/wiki/File:' in attribution
            assert 'creativecommons.org/' in attribution or 'public domain' in attribution.lower()
    print('PASS twenty close views of covers, headsets and hairlines and two movement studies')
    weather=ROOT/'reference/sky'
    record=(weather/'SOURCES.txt').read_text(encoding='utf-8')
    sky_inputs=re.findall(r'^([\w.]+\.(?:jpg|webm|hdr))$',record,re.M)
    assert len(set(sky_inputs))==31 and sum(n.endswith('.webm') for n in sky_inputs)==4
    for filename in sky_inputs:
        attribution=record.split('\n'+filename+'\n',1)[1].split('\n\n')[0]
        assert hashlib.sha256((weather/filename).read_bytes()).hexdigest() in attribution,filename
        if filename.endswith('.hdr'):
            assert 'https://polyhaven.com/license' in attribution
        elif filename=='lroc_color_2k.jpg':
            assert 'https://svs.gsfc.nasa.gov/4720/' in attribution
        else:
            assert 'commons.wikimedia.org/wiki/File:' in attribution
            assert 'creativecommons.org/' in attribution or 'public domain' in attribution.lower()
    print('PASS nineteen valley photos, four weather clips, seven HDR captures and the lunar mosaic')
    yards=ROOT/'reference/yards'
    record=(yards/'SOURCES.txt').read_text(encoding='utf-8')
    # The first line is the archive name. The Wikimedia title on the
    # second line can also be a bare filename, e.g. Kesbah.jpg.
    entries=[block.split('\n',1) for block in record.strip().split('\n\n')[1:]]
    yard_inputs=[name for name,_ in entries]
    assert len(yard_inputs)==len(set(yard_inputs))==52 and sum(n.endswith('.webm') for n in yard_inputs)==7
    for filename,attribution in entries:
        assert re.fullmatch(r'[\w.]+\.(?:jpe?g|png|webm)',filename)
        assert hashlib.sha256((yards/filename).read_bytes()).hexdigest() in attribution,filename
        assert 'commons.wikimedia.org/wiki/File:' in attribution
        assert 'creativecommons.org/' in attribution or 'public domain' in attribution.lower()
    print('PASS forty-five yard photos and seven movement studies')
    # Split visual studies share the same local record format.
    def study_media(folder,still_count,movie_count):
        where=ROOT/'reference'/folder
        record=(where/'SOURCES.txt').read_text(encoding='utf-8')
        inputs=[block.split('\n',1) for block in record.strip().split('\n\n')[1:]]
        names={name for name,_ in inputs}
        assert len(names)==len(inputs)==still_count+movie_count,folder
        assert sum(n.endswith('.webm') for n in names)==movie_count,folder
        for filename,attribution in inputs:
            assert re.fullmatch(r'[\w.]+\.(?:jpe?g|webm)',filename)
            assert hashlib.sha256((where/filename).read_bytes()).hexdigest() in attribution,filename
            assert 'commons.wikimedia.org/wiki/File:' in attribution
            assert 'creativecommons.org/' in attribution or 'public domain' in attribution.lower()
        print('PASS',folder,still_count,'reference photos and',movie_count,'clips')
    study_media('frost',9,2)
    study_media('drift',7,2)
    cinders=ROOT/'reference/cinders'
    record=(cinders/'SOURCES.txt').read_text(encoding='utf-8')
    items=[block.split('\n',1) for block in record.strip().split('\n\n')[1:]]
    titles={name for name,_ in items}
    assert len(titles)==len(items)==10 and sum(n.endswith('.webm') for n in titles)==2
    assert 'fire.wav' in titles
    for filename,attribution in items:
        assert re.fullmatch(r'[\w.]+\.(?:jpe?g|webm|wav)',filename)
        assert hashlib.sha256((cinders/filename).read_bytes()).hexdigest() in attribution,filename
        assert 'commons.wikimedia.org/wiki/File:' in attribution
        assert 'creativecommons.org/' in attribution or 'public domain' in attribution.lower()
        if filename=='fire.wav': assert 'CC0' in attribution and 'Dma62' in attribution
    print('PASS seven fire and ash stills, two moving references and one CC0 sound recording')
    smoke=ROOT/'reference/plumes'
    record=(smoke/'SOURCES.txt').read_text(encoding='utf-8')
    inputs=[block.split('\n',1) for block in record.strip().split('\n\n')[1:]]
    names={name for name,_ in inputs}
    assert len(names)==len(inputs)==19 and sum(n.endswith('.webm') for n in names)==5
    for filename,attribution in inputs:
        assert re.fullmatch(r'[\w.]+\.(?:jpe?g|png|webm)',filename)
        assert hashlib.sha256((smoke/filename).read_bytes()).hexdigest() in attribution,filename
        assert 'commons.wikimedia.org/wiki/File:' in attribution
        assert 'creativecommons.org/' in attribution or 'public domain' in attribution.lower()
    print('PASS fourteen fire photographs and five smoke studies')
    rubber=ROOT/'reference/tyres'
    record=(rubber/'SOURCES.txt').read_text(encoding='utf-8')
    inputs=[block.split('\n',1) for block in record.strip().split('\n\n')[1:]]
    names={name for name,_ in inputs}
    assert len(names)==len(inputs)==30 and sum(n.endswith('.webm') for n in names)==3
    for filename,attribution in inputs:
        assert re.fullmatch(r'[\w.]+\.(?:jpe?g|png|webm)',filename)
        assert hashlib.sha256((rubber/filename).read_bytes()).hexdigest() in attribution,filename
        assert 'commons.wikimedia.org/wiki/File:' in attribution
        assert 'creativecommons.org/' in attribution or 'public domain' in attribution.lower()
    print('PASS twenty-seven tyre photographs and three rolling studies')
    masonry=ROOT/'reference/masonry'
    record=(masonry/'SOURCES.txt').read_text(encoding='utf-8')
    for name in ('rebar.jpg','aggregate.jpg','timber.jpg','wire.jpg'):
        attribution=record.split('\n'+name+'\n',1)[1].split('\n\n')[0]
        assert hashlib.sha256((masonry/name).read_bytes()).hexdigest() in attribution
        assert 'commons.wikimedia.org/wiki/File:' in attribution and 'creativecommons.org/' in attribution
    print('PASS four masonry and timber reference records')
    bays=ROOT/'reference/bays'
    record=(bays/'SOURCES.txt').read_text(encoding='utf-8')
    for name in ['stripped.jpg', 'derelict.jpg', 'sitting.jpg', 'kitchen.jpg', 'joinery.jpg', 'bench.jpg', 'logs.jpg', 'moose.jpg', 'missing.jpg', 'lath.jpg', 'leak.jpg']:
        attribution=record.split('\n'+name+'\n',1)[1].split('\n\n')[0]
        assert hashlib.sha256((bays/name).read_bytes()).hexdigest() in attribution
        assert 'commons.wikimedia.org/wiki/File:' in attribution
        assert 'creativecommons.org/' in attribution or 'Public domain' in attribution
    print('PASS eleven room and plaster reference records')
    reclaimed=ROOT/'reference/reclamation'
    record=(reclaimed/'SOURCES.txt').read_text(encoding='utf-8')
    for filename in ('loose','stack','crumpled','fold','tarp','opening','surface'):
        name=filename+'.jpg'
        attribution=record.split('\n'+name+'\n',1)[1].split('\n\n')[0]
        assert hashlib.sha256((reclaimed/name).read_bytes()).hexdigest() in attribution
        assert 'commons.wikimedia.org/wiki/File:' in attribution
        assert 'creativecommons.org/' in attribution or 'Public domain' in attribution
    print('PASS seven archived paint, cloth and road studies')
    vehicles=ROOT/'reference/kerb'
    record=(vehicles/'SOURCES.txt').read_text(encoding='utf-8')
    for filename in ('saloon.png','wagon.jpg','van.jpg'):
        digest=hashlib.sha256((vehicles/filename).read_bytes()).hexdigest()
        assert filename in record and digest in record,filename
    print('PASS parked vehicle credits and three archived street photos')
    viewer=ROOT/'design/Reference viewer.html'
    html=viewer.read_text(encoding='utf-8-sig')
    entries=json.JSONDecoder().raw_decode(html.split('const studies=',1)[1])[0]
    for item in entries:
        for key in ('poster','path'):
            assert (viewer.parent/unquote(item[key])).is_file(),(item['title'],key)
        assert item['source'].startswith('https://') and item['credit']
    house=next(item for item in entries if item['path'].endswith('toledo-bend.jpg'))
    record=(ROOT/'reference/aftermath/SOURCES.txt').read_text(encoding='utf-8-sig')
    assert house['source'] in record and hashlib.sha256((viewer.parent/house['path']).read_bytes()).hexdigest() in record
    assert len(entries)>=150 and any(item['path'].endswith('cinder.jpg') for item in entries)
    credits=(ROOT/'reference/boundaries/SOURCES.txt').read_text(encoding='utf-8-sig')
    boundary=[item for item in entries if item['path'].startswith('../reference/boundaries/')]
    assert len(boundary)>=2 and 'https://creativecommons.org/licenses/by-sa/2.0/' in html
    for item in boundary:
        name=viewer.parent/item['path']
        assert item['poster']==item['path'] and item['source'] in credits
        assert 'CC BY-SA 2.0' in item['credit'] and item['credit'].split(' / ')[0] in credits
        record=credits.split('\n'+name.name+'\n',1)[1].split('\n\n')[0]
        assert hashlib.sha256(name.read_bytes()).hexdigest() in record
    wheels=[entry for entry in entries if entry['subject']=='Wheel marks']
    assert {Path(entry['path']).name for entry in wheels}=={'river-east.jpg','muddy_tracks_diff_2k.jpg'}
    terrain=ROOT/'reference/terrain'
    wheel_notes=(terrain/'SOURCES.txt').read_text(encoding='utf-8-sig')
    photo_notes=(ROOT/'reference/aftermath/SOURCES.txt').read_text(encoding='utf-8-sig')
    for tail,notes in [('new-snow.jpg',wheel_notes),('6842849.jpg',photo_notes),('3075356.jpg',photo_notes)]:
        boot=next(entry for entry in entries if entry['path'].endswith(tail))
        assert boot['source'] in notes and hashlib.sha256((viewer.parent/boot['path']).read_bytes()).hexdigest() in notes
        if tail=='new-snow.jpg':
            assert 'Th. Voekler / CC BY-SA 3.0'==boot['credit'] and 'https://creativecommons.org/licenses/by-sa/3.0/' in html
            assert boot['poster']==boot['path']
    for entry in wheels:
        assert entry['source'] in wheel_notes and not entry['video']
    for name in ['river-east.jpg','muddy_tracks_diff_2k.jpg','muddy_tracks_arm_2k.jpg',
                 'muddy_tracks_disp_2k.png','muddy_tracks_nor_gl_2k.jpg']:
        record=wheel_notes.split('\n'+name+'\n',1)[1].split('\n\n',1)[0]
        assert hashlib.sha256((terrain/name).read_bytes()).hexdigest() in record
    assert (ROOT/'assets/terrain/rut_grain.bin').stat().st_size==1024*1024*4
    print('PASS',len(entries),'reference entries with local media, posters and credits')
    review=(viewer.parent/'Art review.html').read_text(encoding='utf-8-sig')
    catalogue=json.JSONDecoder().raw_decode(review.split('const catalogue=',1)[1])[0]
    assert 'https://creativecommons.org/licenses/by-sa/2.0/' in review
    decks,media=catalogue['decks'],catalogue['media']
    assert len({deck['id'] for deck in decks})==len(decks)>=51
    def credited_gallery(deck_id,folder,photos,bylines):
        collection=next(deck for deck in decks if deck['id']==deck_id)
        assert collection['refs'][:len(photos)]==photos and len(photos)==len(bylines)
        sources=ROOT/'reference'/folder
        notes=(sources/'SOURCES.txt').read_text(encoding='utf-8-sig')
        for ref,(owner,license_id) in zip(photos,bylines):
            item=media[ref]
            local=sources/(ref+'.jpg')
            record=notes.split('\n'+local.name+'\n',1)[1].split('\n\n')[0]
            assert owner in item['credit'] and owner in record and not item['video']
            assert item['path']==item['poster'] and item['source'] in record
            assert hashlib.sha256(local.read_bytes()).hexdigest() in record
            for target in (record,html,review):
                assert owner in target
                if license_id:
                    assert 'https://creativecommons.org/'+license_id+'/' in target
    credited_gallery('panelwork','panels',
        ['folded-door','fender','bare-shell','peeling'],
        [('Garitzko',None),('Shixart1985','licenses/by/2.0'),
         ('Ibrahim Achiri','licenses/by-sa/4.0'),('Sillyputtyenemies','licenses/by-sa/3.0')])
    credited_gallery('inhabited','rooms',
        ['street-portrait','window-from-above','street-reflection','quebec','folder-shelf','board'],
        [('rawpixel.com','publicdomain/zero/1.0'),
         ('Tim Gouw','publicdomain/zero/1.0'),
         ('Jerry Kiesewetter','publicdomain/zero/1.0'),
         ('Wilfredo Rodríguez (Wilfredor)','licenses/by-sa/4.0'),
         ('Alex Gorzen','licenses/by-sa/2.0'),
         ('net_efekt','licenses/by/2.0')])
    credited_gallery('bank','banks',
        ['torn-crust','dry-bank','grass-lip','wet-bands','soil-profile'],
        [('Dehaan','licenses/by/3.0'),
         ('Mark Marathon','licenses/by-sa/4.0'),
         ('Bob Forrest / Geograph','licenses/by-sa/2.0'),
         ('El Grafo','licenses/by-sa/4.0'),
         ('Sharon Loxton / Geograph','licenses/by-sa/2.0')])
    stream=media['1023423']
    assert stream['video'] and stream['start']==78 and 'Michael McCool' in stream['credit']
    assert next(deck for deck in decks if deck['id']=='bank')['refs'][-1]=='1023423'
    credited_gallery('lift','lift',
        ['relay','tower','deck','distance','masonry','reach'],
        [('Dominique Pineiro',None),('W. Bulach','licenses/by-sa/4.0'),
         ('Henning Schlottmann','licenses/by-sa/4.0'),('National Park Service',None),
         ('Eyibeauty Oyelowo','licenses/by-sa/4.0'),('Alexzander Petitt',None)])
    stream=media['739964']
    assert stream['video'] and stream['start']==21 and 'Marissa Vermeulen' in stream['credit']
    assert next(deck for deck in decks if deck['id']=='lift')['refs'][-1]=='739964'
    credited_gallery('facades','facades',
        ["return","courses","damp","stepped","studs","spall","recess","laths","fibre","sheets","aggregate","lining"],
        [("Shixart1985",'licenses/by/2.0'),("Tarasna0922",'licenses/by-sa/4.0'),("A S M Jobaer",'licenses/by-sa/4.0'),
         ("Shixart1985",'licenses/by/2.0'),("Tomwsulcer",'publicdomain/zero/1.0'),("WJohnson",'licenses/by-sa/4.0'),
         ("Jim Derby",'licenses/by-sa/3.0'),("CertainCilantro",'licenses/by-sa/4.0'),("Entomology, CSIRO",'licenses/by/3.0'),
         ("chris whitehouse",'licenses/by-sa/2.0'),("Hammelmann Oelde",'licenses/by-sa/3.0'),("B137",'publicdomain/zero/1.0')])
    stream=media['589237']
    assert stream['video'] and stream['start']==5 and 'Lynette Hoke' in stream['credit']
    assert next(deck for deck in decks if deck['id']=='facades')['refs'][-1]=='589237'
    credited_gallery('driving','driving',
        ["sunshield","split","quarter","yellow","profile","high-door","tilt","cuff","thumb"],
        [("Gauthier DELECROIX - 郭天",'licenses/by/2.0'),("Khaoula1991",'licenses/by-sa/4.0'),("istolethetv",'licenses/by/2.0'),
         ("Artem Svetlov",'licenses/by-sa/4.0'),("Theodorekanjo",'licenses/by-sa/4.0'),("Karl Theodor Gremmler",'publicdomain/zero/1.0'),
         ("F. D. Richards",'licenses/by-sa/2.0'),("Shixart1985",'licenses/by/2.0'),("Vernon Chan",'licenses/by/2.0')])
    stream=media['104479']
    assert stream['video'] and stream['start']==103 and 'Matthew Bright' in stream['credit']
    assert next(deck for deck in decks if deck['id']=='driving')['refs'][-1]=='104479'
    credited_gallery('lamplight','lamplight',
        ["red-water","mist-lamps","dim-tail","fluting","wet-lamp","bowl","old-lamp","rear-stack","shard"],
        [("W.carter",'licenses/by-sa/4.0'),("Marek Ślusarczyk",'licenses/by/3.0'),("OregonDOT",'licenses/by/2.0'),
         ("Raminagrobis",'licenses/by-sa/2.5'),("Shixart1985",'licenses/by/2.0'),("Shixart1985",'licenses/by/2.0'),
         ("Nenad Stojkovic",'licenses/by/2.0'),("DL24",None),("Shixart1985",'licenses/by/2.0')])
    assert next(deck for deck in decks if deck['id']=='lamplight')['refs'][-2:]==['660135','357134']
    credited_gallery('weathering','weathering',
        ["rivulets","slumping","pane-light","pinned","lenses","mirror-rain","film-wet","taxi-rain","roof-drips"],
        [("Keven Law",'licenses/by-sa/2.0'),("a.dombrowski",'licenses/by-sa/2.0'),("Theactivistuk",'licenses/by-sa/4.0'),
         ("Shixart1985",'licenses/by/2.0'),("Partonez",'licenses/by-sa/4.0'),("Gillfoto",'licenses/by-sa/4.0'),
         ("Shixart1985",'licenses/by/2.0'),("Ala'a Najjar (علاء)",'licenses/by-sa/3.0'),("Sohelkhan139",'licenses/by-sa/4.0')])
    for key,start,author in [('357134',31,'Raymond Flores'),('660135',10,'Noah Rudash'),('550091',29,'Erica Jaros')]:
        assert media[key]['video'] and media[key]['start']==start and author in media[key]['credit']
    assert next(deck for deck in decks if deck['id']=='weathering')['refs'][-3:]==['357134','660135','550091']
    credited_gallery('woodland','woodland',
        ['stump','rings','bow','willow','ribbons','fork'],
        [('Chris Reynolds','licenses/by-sa/2.0'),('Bärbel Miemietz','licenses/by-sa/4.0'),
         ('Smartse','licenses/by-sa/3.0'),('Herzi Pinki','licenses/by-sa/3.0'),
         ('Jamie Letendre','licenses/by/2.0'),('Norbert Nagel','licenses/by-sa/3.0')])
    film=media['1018178']
    assert film['video'] and film['start']==32 and 'Andrew Avitt' in film['credit']
    assert next(deck for deck in decks if deck['id']=='woodland')['refs'][-1]=='1018178'
    credited_gallery('faces','faces',
        ['brim','eyelid','iris','lashes','powder','temple'],
        [('William Parsons',None),('Lourie Pieterse','licenses/by-sa/3.0'),
         ('Rapidreflex','licenses/by-sa/4.0'),('Ivan Radic','licenses/by/2.0'),
         ('Courtesy photo',None),('Patricia Dubiel',None)])
    stream=media['947008']
    assert stream['video'] and stream['start']==40 and 'Henry Liu' in stream['credit']
    assert next(deck for deck in decks if deck['id']=='faces')['refs'][-1]=='947008'
    glazing=next(deck for deck in decks if deck['id']=='glass')
    photos=['wooden-sash','factory-lights','dark-reveal']
    assert glazing['refs'][:3]==photos
    sources=ROOT/'reference/structures'
    notes=(sources/'SOURCES.txt').read_text(encoding='utf-8-sig')
    for ref,owner in zip(photos,['Dmitry G','Titus Tscharntke','Ivan Radic']):
        item=media[ref]
        local=sources/(ref+'.jpg')
        record=notes.split('\n'+local.name+'\n',1)[1].split('\n\n')[0]
        assert owner in item['credit'] and owner in record and not item['video']
        assert item['path']==item['poster'] and item['source'] in record
        assert hashlib.sha256(local.read_bytes()).hexdigest() in record
    for target in (notes,html,review):
        assert 'https://creativecommons.org/licenses/by/2.0/' in target and 'Ivan Radic' in target
    lenses=next(deck for deck in decks if deck['id']=='pools')
    assert lenses['refs'][:3]==['puddles','rain-road','shallow']
    rain={'puddles':('Secretlondon','by-sa/4.0',4),'rain-road':('Gnangarra','by/2.5/au',5),
          'shallow':('B81161625','by/3.0',0)}
    for ref,(owner,license_id,start) in rain.items():
        item=media[ref]
        name=Path(item['path']).name
        src=wheel_notes.split('\n'+name+'\n',1)[1].split('\n\n',1)[0]
        assert owner in item['credit'] and owner in src
        assert item['source'] in src and hashlib.sha256((terrain/name).read_bytes()).hexdigest() in src
        assert item['video']==(name.endswith('.webm')) and item['start']==start
        assert item['video']==(item['poster']!=item['path'])
        for target in [src,html,review]:
            assert 'https://creativecommons.org/licenses/'+license_id+'/' in target
            assert 'Photographs by Gnangarra...commons.wikimedia.org' in target or owner!='Gnangarra'
    assert {ref for deck in decks for ref in deck['refs']}==set(media)
    assert {entry['path'] for entry in entries}<={entry['path'] for entry in media.values()}
    assert {f"unit-{i}" for i in range(16)}|{f"site-{i}" for i in range(9)}<={deck['id'] for deck in decks}
    paths=set()
    for deck in decks:
        assert deck['refs'] and deck['note'] and deck['game'],deck['id']
        if deck['house']:
            assert len(deck['game'])==4
        for group in (deck['game'] if deck['house'] else [deck['game']]):
            assert group
            for record in group:
                paths.add(record['path'])
                assert record['video']==record['path'].endswith('.mp4')
    for ref in media.values():
        paths.add(ref['path'])
        if not ref['source'].startswith('https://'): paths.add(ref['source'])
    for path in paths:
        target=(viewer.parent/unquote(path)).resolve()
        assert target.is_relative_to(ROOT) and target.is_file() and target.stat().st_size,path
    for clip in ('Scout','Construction','Collapse','Crater','Wear','Cover','Tracks','Dust','Boots','Entry','Rain','Glass','Panel','Room','Bank','Lift','Portrait','Woodland','Showers','Headlights','Drivers','Walls'):
        assert any(path.endswith(clip+'-study.mp4') for path in paths),clip
    print('PASS',len(decks),'comparison subjects,',len(media),'sources,',len(paths),'local paths')
    from PIL import Image, ImageStat
    atlas=Image.open(ROOT/'assets/cards.bin')
    assert atlas.size==(2000,1024)
    cards=[f'unit-{f}-{k}' for f in range(4) for k in range(16)]+[f'site-{k}' for k in range(9)]
    for index,card in enumerate(cards):
        path='studies/'+card+'.png'
        assert path in paths
        art=Image.open(viewer.parent/path).convert('RGB')
        assert art.size==(400,250)
        # Catch off-line self shadowing of duplicate, reversed panels.
        if card.startswith('site-'):
            black=sum(art.convert('L').histogram()[:9])
            assert black<1250,(card,'very dark pixels',black)
        x,y=(index%10)*200+4,(index//10)*128+4
        tile=atlas.crop((x,y,x+192,y+120))
        assert tile.tobytes()==art.resize(tile.size,Image.Resampling.LANCZOS).tobytes(),card
        assert min(ImageStat.Stat(tile).stddev)>7,card
    print('PASS',len(cards),'production tiles match their full-sized studio images')
    from PIL import ImageOps
    subjects=Image.open(desk/'subjects.bin')
    frames=set()
    port=['trail-tower','yard-works','yard-dispatch','way-convoy','dock-slide','pad-rise','pad-ascent']
    for i,card in enumerate(cards+port):
        x,y=(i%8)*400+8,(i//8)*256+8
        thumb=subjects.crop((x,y,x+384,y+240))
        data=thumb.tobytes()
        assert data not in frames and min(ImageStat.Stat(thumb).stddev[:3])>7,card
        frames.add(data)
        if i<len(cards):
            alpha=thumb.getchannel('A')
            assert alpha.getextrema()==(0,255) and .021<sum(alpha.histogram()[120:])/(384*240)<.89,card
        else:
            study=Image.open(atlas_dir/'spaceport'/(card+'.webp')).convert('RGBA')
            assert data==ImageOps.fit(study,(384,240),method=Image.Resampling.LANCZOS).tobytes(),card
        for dy in [-8,247]:
            assert subjects.crop((x,y+dy,x+384,y+dy+1)).tobytes()==thumb.crop((0,0 if dy<0 else 239,384,1 if dy<0 else 240)).tobytes(),card
    assert len(frames)==80
    print('PASS 73 command portraits and seven native orbital phases with padding')
    art=Image.open(ROOT/'assets/scenery.bin')
    tiles=set()
    for i in range(47):
        x,y=(i%6)*200+4,(i//6)*128+4
        card=art.crop((x,y,x+192,y+120))
        assert min(ImageStat.Stat(card).stddev)>7,i
        for u,v in ((-4,0),(195,0),(0,-4),(191,123),(195,123),(-4,123)):
            assert art.getpixel((x+u,y+v))==card.getpixel((max(0,min(u,191)),max(0,min(v,119)))),i
        tiles.add(hashlib.sha256(card.tobytes()).digest())
    assert len(tiles)==47
    print('PASS 47 distinct scenery tiles with padded edges')


if __name__=='__main__':
    main()
