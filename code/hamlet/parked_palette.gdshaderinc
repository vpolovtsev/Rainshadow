// [FICTIONAL] A local registration palette shared by the opaque coating
// and ray-hit colour. Stable across steps, camera cuts and a collapse.
float kerb_age(vec2 at) {
    vec2 block=floor(at*2.+.23);
    return fract(dot(block,vec2(.06117,.3673))+.591);
}

vec3 kerb_colour(vec2 at,int region) {
    float seed=fract(dot(floor(at+.38),vec2(.7281,.4152))+.371*float(region));
    if(seed<.12) return vec3(.381,.372,.334);
    if(seed<.22) return vec3(.125,.148,.151);
    if(seed<.31) return vec3(.321,.045,.033);
    if(seed<.41) return vec3(.037,.058,.087);
    if(seed<.51) return vec3(.067,.101,.069);
    if(seed<.6) return vec3(.059,.058,.055);
    if(region==1) return mix(vec3(.408,.393,.316),vec3(.131,.185,.128),step(.851,seed));
    if(region==3) return mix(vec3(.606,.557,.466),vec3(.353,.229,.127),step(.868,seed));
    if(region==4) return mix(vec3(.329,.401,.414),vec3(.418,.081,.039),step(.779,seed));
    if(seed<.777) return vec3(.614,.611,.58);
    return vec3(.161,.226,.299);
}
