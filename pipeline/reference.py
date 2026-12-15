"""Build the local reference viewer from the review notes. No network access."""
import json
import re
from pathlib import Path

import cv2

ROOT=Path(__file__).resolve().parents[1]
DESIGN=ROOT/'design'
REF=ROOT/'reference/aftermath'
THUMBS=REF/'posters'
THUMBS.mkdir(exist_ok=True)
cv2.setNumThreads(1)

GROUND={'river-east.jpg':'https://npgallery.nps.gov/AssetDetail/',
        'puddles.webm':'https://commons.wikimedia.org/wiki/File:Puddles_of_rain.webm',
        'rain-road.webm':'https://commons.wikimedia.org/wiki/File:Rain_falling_on_road_-_gnangarra.webm',
        'shallow.jpg':'https://commons.wikimedia.org/wiki/File:Small_Puddle_in_a_depression.jpg',
        'new-snow.jpg':'https://commons.wikimedia.org/wiki/File:Hiking_boots_and_foot_print_in_fresh_snow.jpeg',
        'muddy_tracks_diff_2k.jpg':'https://polyhaven.com/a/muddy_tracks'}

# Original stills in each subject folder double as the viewer posters.
GALLERIES=('boundaries','structures','panels','rooms','banks','lift','faces','woodland','weathering','lamplight','driving','facades')
DVIDS_STILLS={
    'lift':{'relay.jpg':'261513','reach.jpg':'6245392'},
    'faces':{'brim.jpg':'1672821','powder.jpg':'2648','temple.jpg':'4045991'},
}

def media():
    records=[]
    for line in (DESIGN/'REFERENCES.md').read_text(encoding='utf-8-sig').splitlines():
        if not line.startswith('| ['): continue
        dvids='../reference/aftermath/' in line and '[DVIDS ' in line
        survey='../reference/terrain/cinder.jpg' in line and '[USGS ' in line
        gallery=next((name for name in GALLERIES if '../reference/'+name+'/' in line),None)
        ground=any('../reference/terrain/'+name in line for name in GROUND)
        house='../reference/aftermath/toledo-bend.jpg' in line and '[NWS ' in line
        if not (dvids or survey or ground or house or gallery): continue
        cells=[s.strip() for s in line.strip('|').split('|')]
        title,path=re.fullmatch(r'\[([^]]+)\]\(([^)]+)\)',cells[0]).groups()
        credit,url=re.fullmatch(r'\[([^]]+)\]\(([^)]+)\)',cells[-1]).groups()
        actual=(DESIGN/path).resolve()
        assert actual.is_file()
        if house:
            assert actual==REF/'toledo-bend.jpg' and url=='https://www.weather.gov/lch/e111703'
        elif gallery:
            assert actual.parent==ROOT/'reference'/gallery
            agency=DVIDS_STILLS.get(gallery,{}).get(actual.name)
            if agency:
                assert url.startswith('https://www.dvidshub.net/image/'+agency+'/')
            else:
                assert url.startswith('https://commons.wikimedia.org/wiki/File:')
            if gallery=='boundaries': assert 'CC BY-SA 2.0' in credit
        elif ground:
            assert actual.parent==ROOT/'reference/terrain' and url.startswith(GROUND[actual.name])
        elif survey:
            assert actual==ROOT/'reference/terrain/cinder.jpg' and url.startswith('https://www.usgs.gov/')
        else:
            assert actual.parent==REF and url.startswith('https://www.dvidshub.net/')
        clip=actual.suffix in ('.mp4','.webm')
        start=0
        if clip:
            mins,secs=map(int,cells[1].split(':'))
            start=60*mins+secs
            cap=cv2.VideoCapture(str(actual),cv2.CAP_FFMPEG,[cv2.CAP_PROP_N_THREADS,2])
            frames=int(cap.get(cv2.CAP_PROP_FRAME_COUNT))
            fps=cap.get(cv2.CAP_PROP_FPS)
            assert fps>0 and start*fps<frames
            cap.set(cv2.CAP_PROP_POS_FRAMES,int(start*fps))
            ok,frame=cap.read()
            cap.release()
            assert ok
            secs=round(frames/fps)
            stamp=f'{secs//60}:{secs%60:02}'
        else:
            frame=cv2.imread(str(actual))
            stamp='Still'
        assert frame is not None
        poster=path
        if not gallery and actual.name not in ('new-snow.jpg','shallow.jpg'):
            thumb=THUMBS/(actual.stem+'.jpg')
            scale=min(1.,672/max(frame.shape[:2]))
            pic=cv2.resize(frame,None,fx=scale,fy=scale,interpolation=cv2.INTER_AREA)
            assert cv2.imwrite(str(thumb),pic,[cv2.IMWRITE_JPEG_QUALITY,87])
            poster='../reference/aftermath/posters/'+thumb.name
        records.append(dict(title=title,path=path,note=cells[-2],subject=cells[-3],credit=credit,source=url,
                            video=clip,stamp=stamp,start=start,poster=poster))
    expected={p for p in REF.iterdir() if p.suffix in ('.jpg','.mp4')}|{ROOT/'reference/terrain/cinder.jpg'}
    expected.update(ROOT/'reference/terrain'/name for name in GROUND)
    for name in GALLERIES:
        expected.update((ROOT/'reference'/name).glob('*.jpg'))
    assert len(records)==len(expected) and {(DESIGN/r['path']).resolve() for r in records}==expected
    return records

if __name__=='__main__':
    from compare import build
    records=media()
    comparisons=build(records)
    for row in records:
        row['review']=comparisons[row['path']]
    template=Path(__file__).with_name('viewer.html.in').read_text(encoding='utf-8-sig')
    out=template.replace('/* RECORDS */',json.dumps(records,indent=1,ensure_ascii=False).replace('</','<\\/'))
    (DESIGN/'Reference viewer.html').write_text(out,encoding='utf-8',newline='\n')
    print('Saved',len(records),'local references and preview frames.')

