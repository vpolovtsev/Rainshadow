"""[FICTIONAL] Render the two ground contacts and the loose metal cue.

The short fragments from Cpl. Marco Mancha's recording omit voices and
radio. Source list in reference/loss/SOURCES.txt. Ground textures in
reference/atmos/SOURCES.txt. Use mix.py's mono spatial format.
"""
from mix import ROOT, RATE, read, pitch, fade, norm, band, export, add, times, pick, np


def contacts():
    audio = read(ROOT/'reference/loss/video/114175.mp4')

    def clip(at, length, speed, floor=650):
        i = round(at*RATE)
        a = audio[i:i+round(length*RATE)]
        return norm(pitch(fade(band(a,floor,11900),.004,.047),speed))

    # [FICTIONAL] Distinct pairs of high, short transients. Stagger
    # the second hit within each region of first contact, retaining
    # the dry click of the tool on steel above its pitched tail.
    for j,(first,second) in enumerate([(146.194,172.524),(153.26,169.806),(181.585,170.418)]):
        pair = np.zeros_like(times(.379))
        add(pair,clip(first-.017,.201,.599+j*.077,443),.0,.81)
        add(pair,clip(first-.012,.106,1.08,2130),.003,.26)
        add(pair,clip(second-.016,.154,.769,700),.064+j*.024,.43)
        add(pair,clip(first-.017,.171,.786,743),.119,.127)
        export('link%d'%j,fade(np.tanh(.168*pair),.004,.074))

    # Two ringing pieces, repeated hits on the larger casting and a
    # short run of bolts. Keep the slow decay of the first strike.
    chain = np.zeros_like(times(.823))
    add(chain,clip(175.226,.39,.62),.005,.49)
    add(chain,clip(182.804,.269,.36),.047,.27)
    add(chain,clip(172.504,.134,.43),.211,.37)
    export('unseat',fade(np.tanh(chain*.112),.009,.282))

    for j in range(2):
        t = times(1.714)
        thud = norm(band(read('thud%d.wav'%(2+j)),58,4000))
        body = np.zeros_like(t)
        layer = band(read('rain-thunder.ogg', 24.1+j*4.32, 1.9),41,251)[:len(t)]
        body += norm(layer)*np.exp(-t*3.8)*4.03
        add(body, pitch(thud,.47+.05*j),.006,2.23)
        add(body, pitch(pick('gravel'),.58+.21*j),.064,.59)
        add(body, clip((169.523,175.218)[j],.371,.35,476),.011,1.07)
        add(body, clip((181.569,183.123)[j],.203,.31),.024,.72)
        add(body, clip((157.171,169.762)[j],(.633,.781)[j],.39+.23*j,878),.168,.192)
        add(body, clip((172.185,170.393)[j],.146,.48),.327+.212*j,.26)
        direct = body.copy()
        for delay,gain in [(.073,.19),(.116,.138),(.232,.062)]:
            add(body,band(direct,110,3720),delay,gain)
        export('land%d'%j,fade(np.tanh(.141*body),.008,.309))


if __name__ == '__main__':
    contacts()
