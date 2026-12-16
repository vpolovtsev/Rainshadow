// [FICTIONAL] Rigid fragments in the character of the game's illustrated
// buildings. Evaluated on the live contact graph and the current ground,
// once per impact. No editor pre-animation, global RNG or Godot objects.
#pragma once
#include "surface.hpp"
#include <limits>

namespace rainshadow::rubble {
constexpr int samples=201;
struct Vec {
    float x=0, y=0, z=0;
    Vec operator+(Vec b) const { return {x+b.x,y+b.y,z+b.z}; }
    Vec operator-(Vec b) const { return {x-b.x,y-b.y,z-b.z}; }
    Vec operator*(float s) const { return {s*x,s*y,s*z}; }
    Vec &operator+=(Vec b) { x+=b.x; y+=b.y; z+=b.z; return *this; }
    Vec &operator-=(Vec b) { x-=b.x; y-=b.y; z-=b.z; return *this; }
    float dot(Vec b) const { return x*b.x+y*b.y+z*b.z; }
    float square() const { return dot(*this); }
    Vec cross(Vec b) const { return {y*b.z-z*b.y,z*b.x-x*b.z,x*b.y-y*b.x}; }
    Vec unit() const { return *this*(1.f/std::sqrt(std::max(1.e-10f,square()))); }
    Vec limited(float r) const { return square()>r*r?unit()*r:*this; }
};

struct Rot {
    Vec v;
    float w=1.f;
    void turn(Vec angular, float dt) {
        Vec half=angular*(.5f*dt);
        Vec sum=v+half*w+half.cross(v);
        w-=half.dot(v);
        float d=1.f/std::sqrt(w*w+sum.square());
        v=sum*d; w*=d;
    }
    Vec apply(Vec p) const { return p+v.cross(v.cross(p)+p*w)*2.f; }
};

struct Noise {
    uint32_t seed=0;
    float next() {
        seed=seed*1664525u+1013904223u;
        return float(seed>>8)*(1.f/16777216.f);
    }
    float between(float a,float b) { return a+(b-a)*next(); }
    Vec xyz() { return {between(-1,1),between(-1,1),between(-1,1)}; }
};

inline float clamp(float x,float lo=0.f,float hi=1.f) { return std::min(hi,std::max(lo,x)); }
inline float mix(float a,float b,float t) { return a+(b-a)*t; }
inline uint16_t half(float n) {
    // Finite transforms only. Tiny values round to zero in this half atlas.
    uint32_t b;
    std::memcpy(&b,&n,4);
    uint32_t sign=(b>>16)&32768u;
    b=(b&0x7fffffff)+4096u;
    if (b<0x38800000u) return 0u;
    return uint16_t(sign|std::min(31743u,(b-0x38000000u)>>13));
}

struct Body {
    Vec anchor,span,p,v,spin;
    Rot q;
    float delay=-1.f, radius=0.f, inv=0.f, inertia=0.f;
    float first=-1.f, radius0=0.f, mass=0.f, thickness=1.f;
    bool drawn=false, mobile=false, grounded=false, stacked=false;
    int quiet=0;
    void kick(Vec dv,Vec arm) {
        v+=dv*inv;
        spin+=arm.cross(dv)*inertia;
    }
};

struct Tie {
    int a,b;
    Vec lever;
    float stretch, stiffness;
};

struct Floor {
    const float *height;
    int n;
    float pitch;
    const uint32_t *shelves;
    const float *pins;
    float below(Vec p,Vec &normal,float margin) const {
        float u=clamp(p.x/pitch+(n-1)*.5f,0.f,n-1.001f);
        float v=clamp(p.z/pitch+(n-1)*.5f,0.f,n-1.001f);
        int j=int(u)+n*int(v);
        float x=u-int(u),z=v-int(v);
        float b=mix(height[j],height[j+1],x);
        float f=mix(height[j+n],height[j+n+1],x);
        float slope=mix(height[j]-height[j+1],height[j+n]-height[j+n+1],z);
        normal=Vec{slope,pitch,b-f}.unit();
        float h=mix(b,f,z);
        // Thin surfaces such as ceilings do not stop a piece falling in
        // the room underneath. Look down from its pre-contact centre.
        if (p.y+margin<.51f || std::abs(p.x)>=12.f || std::abs(p.z)>=12.f) return h;
        int at=std::min(63,int(p.x/.375f+32.f))+64*std::min(63,int(p.z/.375f+32.f));
        for (uint32_t k=shelves[at];k<shelves[at+1];k++) {
            uint32_t item=shelves[k];
            float slab=float(item>>16)*(1.f/1024.f);
            if (slab<=h) break;
            if (p.y+margin>=slab && pins[item&65535]>.5f) {
                normal={0,1,0};
                return slab;
            }
        }
        return h;
    }
};

// Press a turning panel against the local grade. Point contact and
// friction exchange linear and angular momentum. A chipped face loses
// thickness after a hard landing, while broad slabs keep their orientation.
inline void land(Body &b,const Floor &ground,float now) {
    b.grounded=false;
    Vec normal;
    float h=ground.below(b.p,normal,std::max(.13f,-b.v.y*.023f));
    if (b.p.y-h>b.span.x+b.span.y+b.span.z+.14f) { b.quiet=0; return; }
    float k=b.first<0?b.thickness:std::min(b.thickness,1.f-.51f*clamp((now-b.first)*3.87f));
    Vec a=b.q.apply({b.span.x,0,0});
    Vec c=b.q.apply({0,b.span.y,0});
    Vec d=b.q.apply({0,0,b.span.z});
    // A softened box support leaves room for settling on a broken edge.
    Vec touch=a*clamp(-a.dot(normal)*19.f,-1,1)+
              c*clamp(-c.dot(normal)*19.f,-1,1)+
              d*clamp(-d.dot(normal)*19.f,-1,1);
    Vec arm=touch*(.68f*k)-normal*(.33f*b.radius);
    float depth=-arm.dot(normal)-(b.p.y-h)*normal.y;
    if (depth<-.001f) { b.quiet=0; return; }
    b.grounded=true;
    if (b.first<0) b.first=now;
    Vec cp=b.v+b.spin.cross(arm);
    float speed=cp.dot(normal);
    if (speed<0) {
        float kick=-(speed<-2.3f?1.19f:1.f)*speed/(b.inv+arm.cross(normal).square()*b.inertia);
        b.kick(normal*kick,arm);
        Vec sliding=cp-normal*speed;
        float length=std::sqrt(sliding.square());
        if (length>.0001f) {
            Vec dir=sliding*(1.f/length);
            float friction=std::min(kick*.69f,length/(b.inv+b.inertia*arm.cross(dir).square()));
            b.kick(dir*(-friction),arm);
        }
    }
    b.p+=normal*std::max(0.f,depth*.887f);
    b.spin=b.spin*(speed<-1.1f?.83f:.885f);
    b.v=b.v*(speed<-1.1f?.883f:.861f);
    if (b.v.square()<.089f && b.spin.square()<.21f) ++b.quiet;
    else b.quiet=0;
}

struct Field {
    // Broad phase in building space. Include stationary pieces next to
    // the cut so a falling edge cannot pass freely through a surviving wall.
    static constexpr int S=28, P=S*S;
    std::vector<int> cells, next;
    explicit Field(int n):cells(S*P,-1),next(n,-1){}
    static int address(Vec p) {
        return int(clamp(p.x*.81f+14.f,1,26))+
               int(clamp(p.z*.81f+14.f,1,26))*S+
               int(clamp(p.y*.81f+6.f,1,26))*P;
    }
    void build(const std::vector<Body>& bodies,const std::vector<int>& all) {
        std::fill(cells.begin(),cells.end(),-1);
        for (int j: all) {
            int index=address(bodies[j].p);
            next[j]=cells[index]; cells[index]=j;
        }
    }
    static void pair(Body &a,Body &b) {
        Vec gap=a.p-b.p;
        float reach=(a.radius+b.radius)*(b.drawn?1.f:.64f);
        float sq=gap.square();
        if (sq>=reach*reach||sq<1.e-9f) return;
        float r=std::sqrt(sq);
        Vec n=gap*(1.f/r);
        // Keep very close, originally overlapping ornament and board
        // centres together until they separate on their own.
        if (a.first<0 && b.first<0 && (a.anchor-b.anchor).square()<.72f*reach*reach) return;
        // A moving edge can come to rest on an already grounded piece.
        // Clear this on every step so the next fall can release it again.
        if (b.first>=0 && n.y>.327f && (b.grounded || b.quiet>=9)) a.stacked=true;
        if (a.first>=0 && n.y<-.327f && (a.grounded || a.quiet>=9)) b.stacked=true;
        bool movable=b.mobile && b.quiet<9;
        float ia=a.inv, ib=movable?b.inv:0.f;
        float w=1.f/(ia+ib);
        Vec push=n*(std::max(.0f,reach-r-.009f)*.437f*w);
        a.p+=push*ia;
        b.p-=push*ib;
        Vec dv=a.v-(movable?b.v:Vec{});
        float closing=n.dot(dv);
        if (closing>=0) return;
        Vec t=(dv-n*closing)*(b.drawn?.186f:.041f);
        Vec reaction=(n*(-1.21f*closing)-t.limited(-closing*.56f))*w;
        if (!b.drawn && a.first<0 && n.y>.53f) {
            // Glancing contact with the broken edge of an immovable pier.
            Vec slide={n.x,0.f,n.z};
            reaction+=slide.unit()*(-closing*w*.28f);
        }
        a.kick(reaction,n*(-a.radius));
        if (movable) b.kick(reaction*(-1.f),n*b.radius);
        if (closing<-.87f) { a.quiet=0; if (closing<-2.f) b.quiet=0; }
    }
    void contact(std::vector<Body>& parts,int id) const {
        Body &a=parts[id];
        int origin=address(a.p);
        for (int z=-P;z<=P;z+=P) for (int y=-S;y<=S;y+=S) {
            int off=origin+z+y;
            for (int x=off-1;x<=off+1;x++) {
                for (int j=cells[x];j>=0;j=next[j]) {
                    Body &b=parts[j];
                    if (j==id || (j<id && b.mobile && b.quiet<9)) continue;
                    pair(a,b);
                }
            }
        }
    }
};

inline void connect(std::vector<Tie>& joins,std::vector<Body>& bodies,int a,int b,float intensity, Noise& rnd) {
    Body &left=bodies[a], &right=bodies[b];
    if (!left.drawn || !right.drawn || left.thickness<1.f || right.thickness<1.f) return;
    Vec axis=(right.anchor-left.anchor)*.5f;
    float strength=clamp(intensity);
    if (axis.square()>.96f || strength<.27f || rnd.next()>strength*.881f) return;
    float ductile=.041f+.173f*strength*rnd.between(.66f,1.14f);
    joins.push_back({a,b,axis,ductile,.11f+.278f*strength});
}

inline bool constrain(Tie &link,std::vector<Body> &parts) {
    Body &a=parts[link.a], &b=parts[link.b];
    if (!a.mobile && !b.mobile) return true;
    if (a.first>=0 || b.first>=0 || (!a.mobile && b.v.y < -.87f) || (!b.mobile && a.v.y < -.87f)) return false;
    Vec ra=a.q.apply(link.lever);
    Vec rb=b.q.apply(link.lever)*(-1.f);
    Vec gap=(b.p+rb)-(a.p+ra);
    float dist=gap.square();
    if (dist>link.stretch*link.stretch) return false;
    float ia=a.mobile?a.inv:0.f, ib=b.mobile?b.inv:0.f;
    Vec fix=gap*(link.stiffness/(ia+ib));
    if (a.mobile) {
        a.p+=fix*ia;
        a.v+=fix*(ia*4.2f);
        a.spin+=ra.cross(fix)*(a.inertia*4.f);
    }
    if (b.mobile) {
        b.p-=fix*ib;
        b.v-=fix*(ib*4.2f);
        b.spin-=rb.cross(fix)*(b.inertia*4.f);
    }
    return true;
}

inline void draw(uint16_t *out,const Body& p,int id,int columns,int k,float now) {
    uint16_t *rotation=out+(2*id*columns+k)*4;
    uint16_t *travel=rotation+columns*4;
    Vec offset=p.p-p.anchor;
    rotation[0]=half(p.q.v.x); rotation[1]=half(p.q.v.y);
    rotation[2]=half(p.q.v.z); rotation[3]=half(p.q.w);
    travel[0]=half(offset.x); travel[1]=half(offset.y);
    travel[2]=half(offset.z);
    // Alpha records first touch, then the settling of each piece.
    travel[3]=half(p.first<0?p.thickness:std::min(p.thickness,.986f-.51f*clamp((now-p.first)*3.87f)));
}

inline int64_t bytes(Bytes chart,Bytes impulse) {
    if (chart.size<12 || std::memcmp(chart.base,"RSB3",4) || impulse.size<64) return 0;
    uint32_t n=0,e=0;
    std::memcpy(&n,chart.base+4,4);
    std::memcpy(&e,chart.base+8,4);
    if (n<1 || n>4096 || e>32*n || chart.size!=12+n*64+e*6) return 0;
    float req[16];
    std::memcpy(req,impulse.base,64);
    for (float v:req) if (!std::isfinite(v)) return 0;
    if (req[0]!=float(n)||req[1]!=samples||req[2]<5 || req[2]>129 || req[3]<.064f) return 0;
    int pitch=int(req[2]);
    if (req[14]<0 || req[14]>n || req[14]!=float(int(req[14]))) return 0;
    if (impulse.size!=64+8*n+4*pitch*pitch+48*int(req[14])) return 0;
    return int64_t(n)*16*samples;
}

inline bool run(Bytes chart,Bytes impulse,Bytes decks,uint8_t *target) {
    int64_t length=bytes(chart,impulse);
    if (!length || !target) return false;
    int n=int(length/(samples*16));
    auto *out=reinterpret_cast<uint16_t*>(target);
    std::memset(out,0,size_t(length));
    std::vector<float> data,req;
    data.resize(16*n);
    req.resize(size_t(impulse.size/4));
    std::memcpy(data.data(),chart.base+12,n*64);
    std::memcpy(req.data(),impulse.base,size_t(impulse.size));
    for (float a: data) if (!std::isfinite(a)||std::abs(a)>10000.f) return false;
    for (float r: req) if (!std::isfinite(r)||std::abs(r)>16777216.f) return false;
    const float *delay=req.data()+16;
    const float *still=delay+n;
    if (decks.size<4097*4 || decks.size>4*1048576 || decks.size%4!=0) return false;
    std::vector<uint32_t> shelf(size_t(decks.size/4));
    std::memcpy(shelf.data(),decks.base,size_t(decks.size));
    if (shelf[0]!=4097 || shelf[4096]!=shelf.size()) return false;
    for (int i=0;i<4096;i++) if (shelf[i]>shelf[i+1]) return false;
    for (size_t k=4097;k<shelf.size();k++) if (int(shelf[k]&65535)>=n) return false;
    Floor ground{still+n,int(req[2]),req[3],shelf.data(),still};
    std::vector<const float*> resume(n,nullptr);
    const float *saved=ground.height+ground.n*ground.n;
    for (int k=0;k<int(req[14]);k++,saved+=12) {
        int j=int(saved[0]);
        if (j<0 || j>=n || still[j]>.5f || delay[j]>=0 || resume[j]) return false;
        resume[j]=saved;
    }
    Vec impact{req[4],req[5],req[6]};
    Vec heading{req[8],req[9],req[10]};
    float size=clamp(req[7],.5f,20.f);
    float built=req[13];
    Noise rnd{uint32_t(std::abs(req[11]))};
    bool whole=req[12]>.5f;
    Vec lean=rnd.xyz();
    lean.y=0;
    lean=lean.unit();
    std::vector<Body> parts(n);
    std::vector<int> moving,all;
    std::vector<Tie> ties;
    for (int i=0;i<n;i++) {
        const float* row=data.data()+i*16;
        Body &p=parts[i];
        if (row[7]>built+.003f || (delay[i]<0 && still[i]<.5f && !resume[i])) continue;
        p.p=p.anchor={row[0],row[1],row[2]};
        p.span={clamp(row[4],.042f,1.31f),clamp(row[5],.042f,1.31f),clamp(row[6],.042f,1.31f)};
        float area=clamp(row[3],.013f,28.f);
        p.mass=.27f+std::sqrt(area);
        p.inv=1.f/p.mass;
        p.inertia=clamp(2.16f/std::max(.18f,p.span.square()),1.f,6.f)*p.inv;
        p.radius=p.radius0=clamp(std::sqrt(area)*.155f+.044f,.079f,.47f);
        p.delay=resume[i]?0.f:delay[i];
        p.drawn=p.delay>=0;
        all.push_back(i);
        if (!p.drawn) continue;
        moving.push_back(i);
        if (const float* state=resume[i]) {
            // Upper-storey fragments leave the failed slab at their
            // displayed orientation and speed, including during a fall.
            p.q={{state[1],state[2],state[3]},state[4]};
            float norm=p.q.v.square()+p.q.w*p.q.w;
            if (norm<.93f || norm>1.07f) return false;
            p.q.turn({},0.f);
            p.p+=Vec{state[5],state[6],state[7]};
            p.thickness=clamp(state[8],.47f,1.f);
            p.radius0*=.6f+.4f*p.thickness;
            p.radius=p.radius0;
            p.v=Vec{state[9],state[10],state[11]}.limited(21.f);
            p.v+=(p.p-impact).unit()*rnd.between(.17f,1.239f);
            p.spin=rnd.xyz()*1.47f;
            continue;
        }
        Vec delta=p.anchor-impact;
        float range=std::sqrt(delta.square());
        Vec outward=delta.unit();
        float shove=clamp(1.f-range/(size*1.74f+.61f));
        float reach=clamp(p.anchor.y*.115f);
        float lateral=(.57f+reach)*rnd.between(.36f,1.35f);
        Vec bend=Vec{outward.x,.0f,outward.z}*((whole?.46f:-.51f)*lateral);
        Vec roll=lean*(.33f+reach*.79f);
        Vec tumble=rnd.xyz();
        p.v=bend+roll+tumble*.29f+heading*(.46f+shove*2.53f);
        p.v+=outward*(shove*rnd.between(2.7f,5.62f));
        p.v.y+=rnd.between(.24f,2.51f)*shove;
        p.v.y=clamp(p.v.y,-2.55f,3.24f);
        p.spin=(rnd.xyz()*(.51f+3.76f*shove)+lean.cross(Vec{0,1,0})*.58f);
    }
    for (int64_t j=12+64*n;j<chart.size;j+=6) {
        uint16_t pair[3];
        std::memcpy(pair,chart.base+j,6);
        if (pair[0]>=n || pair[1]>=n) return false;
        connect(ties,parts,pair[0],pair[1],pair[2]*.001f,rnd);
    }
    Field field(n);
    constexpr float dt=.02f;
    for (int i:moving) draw(out,parts[i],i,samples,0,0);
    for (int tick=1;tick<samples;tick++) {
        const float now=dt*float(tick);
        bool any=false;
        for (int i:moving) {
            Body &p=parts[i];
            if (p.delay>=now || p.quiet>=9) continue;
            any=true;
            float step=p.mobile?dt:std::min(dt,now-p.delay);
            p.mobile=true;
            p.stacked=false;
            p.v.y-=13.18f*step;
            p.p+=p.v*step;
            p.q.turn(p.spin,step);
            p.spin=p.spin*.995f;
            if (p.first>=0) p.radius=p.radius0*mix(1.f,.588f,clamp((now-p.first)*4.68f));
        }
        if (any) {
            size_t keep=0;
            for (Tie &link:ties) if (constrain(link,parts)) ties[keep++]=link;
            ties.resize(now<.607f ? keep : 0);
            field.build(parts,all);
            for (int i:moving) {
                Body &p=parts[i];
                if (p.mobile && p.quiet<9) {
                    field.contact(parts,i);
                    land(p,ground,now);
                    p.spin=p.spin.limited(10.f);
                    p.v=p.v.limited(24.f);
                    if (p.stacked || p.grounded) {
                        if (p.first<0) p.first=now;
                        float slow=1.f-.52f*clamp((now-p.first-.51f)*1.6f);
                        p.spin=p.spin*slow; p.v=p.v*slow;
                        if (now-p.first>1.14f && p.v.square()<.062f && p.spin.square()<.159f) {
                            p.quiet=9; p.v={}; p.spin={};
                        }
                    }
                }
            }
        }
        for (int i:moving) draw(out,parts[i],i,samples,tick,now);
    }
    return true;
}
} // namespace rainshadow::rubble
