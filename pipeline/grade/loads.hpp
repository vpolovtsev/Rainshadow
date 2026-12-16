// [FICTIONAL] Propagate the game building load in ground-first order.
// This routine shares its exact packed weights, order and state with the
// portable path in contacts.gd. It contains no persistent simulation data.
#pragma once
#include "surface.hpp"

namespace rainshadow::support {

struct Shape {
    int32_t n=0,edges=0,roots=0;
};

inline int64_t bytes(Bytes plan,Bytes state) {
    Shape shape;
    if (plan.size<12) return 0;
    std::memcpy(&shape,plan.base,12);
    if (shape.n<1 || shape.n>4096 || shape.edges<0 || shape.edges>64*shape.n ||
        shape.roots<1 || shape.roots>shape.n) return 0;
    if (plan.size!=4*(4+2*shape.n+shape.roots+2*shape.edges) || state.size!=shape.n*4) return 0;
    return 4+shape.n*12;
}

inline bool run(Bytes plan,Bytes state,uint8_t *target) {
    if (!target || !bytes(plan,state)) return false;
    Shape shape;
    std::memcpy(&shape,plan.base,12);
    const int n=shape.n;
    std::vector<int32_t> indices(size_t(n+1+shape.edges+shape.roots));
    std::memcpy(indices.data(),plan.base+12,indices.size()*4);
    auto start=indices.data(), links=start+(n+1), roots=links+shape.edges;
    if (start[0]!=0 || start[n]!=shape.edges) return false;
    for (int i=0;i<n;i++) if (start[i]>start[i+1]) return false;
    for (int i=0;i<shape.edges+shape.roots;i++) if (links[i]<0 || links[i]>=n) return false;

    std::vector<float> data(size_t(2*n+shape.edges));
    float *wear=data.data(), *load=wear+n, *weight=load+n;
    std::memcpy(wear,state.base,n*4);
    std::memcpy(load,plan.base+12+indices.size()*4,(n+shape.edges)*4);
    for (int i=0;i<n;i++)
        if (!std::isfinite(wear[i]) || wear[i]<0.f || wear[i]>1.f || !std::isfinite(load[i]) || load[i]<0.f || load[i]>1.e6f) return false;
    for (int i=0;i<shape.edges;i++) if (!std::isfinite(weight[i]) || weight[i]<0.f || weight[i]>1.e4f) return false;

    std::vector<int32_t> buffer(size_t(1+2*n),-1);
    int32_t *depth=buffer.data()+1, *order=depth+n;
    int found=0;
    for (int j=0;j<shape.roots;j++) {
        int id=roots[j];
        if (wear[id]>=1.f || depth[id]>=0) continue;
        order[found++]=id;
        depth[id]=0;
    }
    for (int i=0;i<found;i++) {
        int j=order[i];
        for (int k=start[j];k<start[j+1];k++) {
            int m=links[k];
            if (depth[m]>=0 || wear[m]>=1.f) continue;
            depth[m]=depth[j]+1;
            order[found++]=m;
        }
    }
    for (int i=found-1;i>=0;i--) {
        int j=order[i], row=depth[j]-1;
        if (row<0) break;
        double total=0.;
        for (int k=start[j];k<start[j+1];k++) {
            int m=links[k];
            if (depth[m]==row) total+=double(weight[k])*(1.-.69*wear[m]);
        }
        double share=double(load[j])/std::max(1.e-5,total);
        for (int k=start[j];k<start[j+1];k++) {
            int m=links[k];
            if (depth[m]==row) load[m]=float(load[m]+share*double(weight[k])*(1.-.69*wear[m]));
        }
    }
    buffer[0]=found;
    std::memcpy(target,buffer.data(),buffer.size()*4);
    std::memcpy(target+buffer.size()*4,load,n*4);
    return true;
}
} // namespace rainshadow::support
