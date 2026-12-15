"""Save small CC0 windows from the 2023 USGS Cinder Lake data release.
This acquisition is optional. The retained windows suffice for an offline rebuild.
[FICTIONAL] Window selection and all mapping to game space are art choices.
"""
from pathlib import Path
import requests, numpy as np, tifffile as t, concurrent.futures, json, cv2

ROOT=Path(__file__).resolve().parents[2]
base=ROOT/'.work/earth31'
REF=ROOT/'reference/terrain'
RECORD="https://www.sciencebase.gov/catalog/item/69cebbc4b66b01fb592824b0?format=json"
# Centers and crop radii on the 1:16 preview. Purely visual selection.
WINDOWS=[[520,1075,15],[569,1021,12],[666,1006,9],[649,956,8],[749,981,10],[725,1140,11],[794,1257,10],[861,860,10],[877,793,10],[796,779,9],[843,747,7],[778,936,7],[462,1047,8],[677,921,7],[773,1123,7],[928,1109,9]]
dem,photo=None,None

def interval(url,s,e):
 for _ in range(3):
  try:
   with requests.get(url,headers={'Range':'bytes=%d-%d'%(s,e-1)},timeout=48,stream=True) as r:
    if r.status_code==206:
     d=r.content
     if len(d)==e-s and r.headers.get("Content-Range","").startswith("bytes %d-"%s):return d
     print("Unexpected range",r.headers.get("Content-Range"),len(d),s,e,flush=True)
    else:print('Code',r.status_code,flush=True)
  except requests.RequestException as e1:print(str(e1)[:180],flush=True)
 raise ValueError((s,e))

def tiles(key,index,ids):
 item=photo if key=='ortho' else dem
 with t.TiffFile(str(base/(key+".bin"))) as f:
  p=f.pages[index]; width=(p.shape[1]+511)//512
  dtype=p.dtype; dims=(512,512,*p.shape[2:])
  ids=sorted(set(ids))
  packs=[]
  for i in ids:
   if not packs or i>packs[-1][-1]+1 or len(packs[-1])>=14: packs.append([])
   packs[-1].append(i)
  def load(pack):
   low=p.dataoffsets[pack[0]]
   end=p.dataoffsets[pack[-1]]+p.databytecounts[pack[-1]]
   block=interval(item['publishedS3Uri'],low,end)
   for i in pack:
    a=p.dataoffsets[i]-low
    y,x=divmod(i,width)
    dest=base/f'{key}-{index}-{x}-{y}.npy'
    np.save(dest,np.frombuffer(block[a:a+p.databytecounts[i]],dtype).reshape(dims))
   print(key,len(pack),'tiles',flush=True)
  with concurrent.futures.ThreadPoolExecutor(3) as pool:list(pool.map(load,packs))

def window(mode,index,x,y,r):
    step=16//(2**index)
    u,v=int((x+.5)*step),int((y+.5)*step)
    m=int(np.ceil(r*step*1.88))
    return u-m,v-m,u+m+1,v+m+1


def acquire(mode,index):
    item=photo if mode=='ortho' else dem
    header=base/(mode+'.bin')
    if not header.exists():
        header.write_bytes(interval(item['publishedS3Uri'],0,65536))
    with t.TiffFile(str(header)) as f:
        p=f.pages[index]
        cols=(p.shape[1]+511)//512
        assert p.compression==1 and p.tilewidth==512 and p.tilelength==512
    required=set()
    for x,y,r in WINDOWS:
        left,top,right,bottom=window(mode,index,x,y,r)
        for j in range(top//512,(bottom-1)//512+1):
            for i in range(left//512,(right-1)//512+1):
                if not (base/f'{mode}-{index}-{i}-{j}.npy').is_file(): required.add(j*cols+i)
    tiles(mode,index,required)


def cut(mode,index,x,y,r):
    l,u,b,v=window(mode,index,x,y,r)
    bands=[]
    for j in range(u//512,(v-1)//512+1):
        pieces=[np.load(base/f'{mode}-{index}-{i}-{j}.npy') for i in range(l//512,(b-1)//512+1)]
        bands.append(np.concatenate(pieces,1))
    a=np.concatenate(bands,0)
    return a[u%512:u%512+v-u,l%512:l%512+b-l].copy()


def main():
    global dem,photo
    base.mkdir(parents=True,exist_ok=True)
    record=base/'69cebbc4b66b01fb592824b0.json'
    if not record.exists():
        resp=requests.get(RECORD,timeout=24)
        resp.raise_for_status()
        record.write_bytes(resp.content)
    files=json.loads(record.read_bytes())['files']
    dem=next(f for f in files if f['name'].endswith('DEM_2023-003.tif'))
    photo=next(f for f in files if f['name'].endswith('Orthomosaic_2023-002.tif'))
    acquire('dem',0)
    acquire('ortho',1)
    a={}
    plates=[]
    for i,(x,y,r) in enumerate(WINDOWS):
        dem_cut=cut('dem',0,x,y,r)
        assert dem_cut.min()>0 and dem_cut.dtype==np.float32
        a['window%02d'%i]=dem_cut
        color=cut('ortho',1,x,y,r)
        plates.append(cv2.resize(color,(352,352),interpolation=cv2.INTER_CUBIC))
    np.savez_compressed(REF/'cinder.npz',**a)
    sheet=np.vstack([np.hstack(plates[i:i+4]) for i in range(0,len(plates),4)])
    assert cv2.imwrite(str(REF/'cinder.jpg'),sheet[:,:,::-1],[cv2.IMWRITE_JPEG_QUALITY,94])
    print(len(plates),'selected landforms saved in',REF)


if __name__=='__main__':
    main()
