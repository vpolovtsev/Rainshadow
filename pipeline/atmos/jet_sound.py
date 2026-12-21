"""[FICTIONAL] Fixed-wing audio textures for Rainshadow.

python -B pipeline/atmos/jet_sound.py
See reference/jets/SOURCES.txt for masters, authors and edit notes.
Each perspective has its own point of audition in the player. The J-10
uses an original composite of the other field recordings.
"""
from hashlib import sha256
import numpy as np
from mix import ROOT, RATE, read, norm, band, pitch
from rotors import bed, fix_rate, repeat

ORIGINAL=ROOT/'reference/jets/original'
MASTER={
    '370807.mp4': '72046f0b8f3dc1fd9f6c70f8665ce041cecfbfba66bc18ac1cbc7c59ce12e87d',
    '416482.mp4': 'b47d94dbf708d75c881f9cbaa73daabbc224582693a3e1962e53cce2c86bc07c',
    '759869.mp4': 'de5f553c5c4f84e015867d8d8b7f80afad2725f69ef0df587d77368897460445',
    '870884.mp4': '60b997b0a3a7ad73d350dc8853fd3b837e5155c12ba2f59c5d0928ce95f0ea75',
    '121414.mp4': 'ac8708a77165ff51d298aa554b4e4eea992ad05b1485564cea3b21a2917c7423',
    '121416.mp4': 'be14200960a8568795130892777e8c4c2dea6496cb0e3c6c1ff63a886b672c36',
    '121421.mp4': '2f28a68ce9429f9b4afa4a8213ebc5d7e19387fee17368d7bc508baafce64e3d'
}
checked=set()


def take(number,start,end):
    name=f'{number}.mp4'
    path=ORIGINAL/name
    if name not in checked:
        digest=sha256()
        with path.open('rb') as f:
            while block:=f.read(524288):
                digest.update(block)
        if digest.hexdigest()!=MASTER[name]:raise ValueError(name)
        checked.add(name)
    x=read(path,start,end-start).astype(float)
    if len(x)<(end-start-.01)*RATE:raise ValueError((name,len(x)))
    return x


def layer(x,lo,hi,window=.513):
    # Preserve the crackle and fast flutter inside each loudness window.
    return bed(norm(band(x,lo,hi)),window)


def stack(*voices):
    n=min(map(len,voices))
    return np.sum([v[:n] for v in voices],axis=0)


def jets():
    # Separate the rising front from the sustained wake and flatten part
    # of the approach/departure bend. In the player each camera moves
    # relative to both sources, including when the lens follows the jet.
    nj=take(870884,153.386,159.327)
    sc=take(370807,44.684,49.584)
    f16=fix_rate(nj,[0.,1.03,1.88,2.671,3.821,5.94],[1.112,1.091,1.031,.974,.934,.916])
    rush=fix_rate(sc,[0.,2.02,3.11,4.9],[1.071,1.037,.981,.941])
    repeat('reheat0',stack(.673*layer(f16,38,264),.538*layer(rush,172,1501),
                           .301*layer(f16,1278,8325,.7)),.749)
    # Hold the broad Su-27 tail after the wheels leave the runway.
    up=take(121414,24.692,30.968)
    wake=fix_rate(up,[0.,1.441,2.094,4.23,6.27],[1.026,1.002,.934,.893,.877])
    repeat('reheat2',.689*layer(wake,36,247)+.471*layer(wake,187,2420)+
           .276*layer(wake,1461,6720),.937)
    down=take(121416,6.136,14.521)
    hiss=fix_rate(down,[0.,1.93,3.782,6.192,8.4],[1.093,1.076,1.014,.967,.94])
    repeat('reheat1',stack(.557*pitch(layer(f16,49,351),.916),
                           .514*pitch(layer(wake,232,1973),1.17),
                           .352*pitch(layer(hiss,1652,7460),1.12)),.873)
    # Remove the worst microphone buffeting on the QF-4 pass.
    qf4=take(416482,93.926,100.828)
    pair=fix_rate(qf4,[0.,1.301,2.643,4.481,6.901],[1.097,1.071,1.002,.923,.901])
    repeat('reheat3',.6*layer(pair,69,321,.437)+.534*layer(pair,233,1220)+
           .347*layer(pair,1135,6302),.837)
    # Distinct front layers for a broad intake and the Phantom whistle.
    taxi=take(416482,74.184,81.871)
    repeat('bypass0',stack(.761*layer(hiss,561,6915),.242*layer(hiss,341,1216),
                           .263*pitch(layer(taxi,1541,6124),1.19)),1.046)
    repeat('bypass1',.626*layer(taxi,377,4380)+.476*layer(taxi,2031,8690),.979)
    # Close the canopy. These two quiet passages have no narration or
    # score. Save the narrow tones but give the speech band some space.
    cabin=take(759869,5.237,16.623)
    repeat('canopy0',.673*layer(cabin,91,622,1.4)+.371*layer(cabin,614,2681,1.373)+
           .263*layer(cabin,2290,6711,1.102),1.263)
    air=take(121421,13.048,20.146)
    repeat('canopy1',.624*layer(air,63,483,1.)+.534*layer(air,396,2434,1.)+
           .251*layer(air,2156,6921,1.),1.004)


if __name__=='__main__':
    jets()
