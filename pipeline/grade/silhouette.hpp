// [FICTIONAL] Rebuild the opaque ray silhouette of a broken structure.
// Preserve vertex indices for intact faces. Doors and shutters still need
// their independent transforms, so return those faces after the fixed shell.
#pragma once
#include "surface.hpp"

namespace rainshadow::silhouette {
inline bool gather(Bytes index,Bytes owner,Bytes tags,Bytes held,std::vector<int32_t> &out) {
    if (held.size<1 || held.size>4096 || index.size<12 || index.size%12 ||
        index.size>(32<<20) || owner.size<4 || owner.size%4 || owner.size>(16<<20) ||
        tags.size!=owner.size*2) return false;
    const int32_t count=int32_t(owner.size/4);
    std::vector<int32_t> moving;
    out.reserve(1+size_t(index.size/4));
    out.push_back(0);
    for (int64_t i=0;i<index.size;i+=12) {
        int32_t tri[3];
        std::memcpy(tri,index.base+i,12);
        for (auto id:tri) if (id<0 || id>=count) return false;
        float piece,group;
        std::memcpy(&piece,owner.base+tri[0]*4,4);
        if (!std::isfinite(piece) || piece<0.f || piece+.5f>=float(held.size)) return false;
        if (!held.base[int(piece+.5f)]) continue;
        std::memcpy(&group,tags.base+tri[0]*8+4,4);
        if (!std::isfinite(group) || std::abs(group)>65536.f) return false;
        int kind=int(std::round(group));
        if (kind==26 || kind==7 || kind==12) continue;
        auto &dst=(kind==3 || kind==9 || kind==10)?moving:out;
        for (int32_t v:tri) dst.push_back(v);
    }
    out[0]=int32_t(out.size()-1);
    out.insert(out.end(),moving.begin(),moving.end());
    return true;
}
} // namespace rainshadow::silhouette
