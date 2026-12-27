// [FICTIONAL] Loose soil picked up on the left and right paths. Sample
// along the surface, so the clumps travel with the body and rolling tread.
// xy hold the two amounts, z selects frost or rain and w the dry ground tint.
instance uniform vec4 pickup : instance_index(14) = vec4(0.);
uniform sampler2D sediment : filter_linear_mipmap_anisotropic, repeat_enable;

vec3 surface_soil(vec4 fleck) {
    vec3 dust = mix(vec3(.167,.118,.071),vec3(.29,.207,.128),pickup.w);
    vec3 wet = mix(vec3(.044,.021,.011),vec3(.121,.07,.038),fleck.a);
    vec3 snow = mix(vec3(.24,.26,.265),vec3(.742,.775,.8),fleck.b);
    vec3 earth = mix(mix(dust,wet,max(pickup.z,0.)),snow,max(-pickup.z,0.));
    return earth*(.51+.96*fleck.b);
}

void clinging(vec4 fleck,float coverage,inout vec3 color,inout float roughness,inout float metal,inout float coat_weight) {
    float cover = clamp(coverage,0.,1.);
    float moisture = max(0.,pickup.z);
    float gloss = clamp(.438+.55*fleck.a-.38*moisture,.21,.92);
    color = mix(color,surface_soil(fleck),cover);
    roughness = mix(roughness,gloss,cover);
    metal *= 1.-cover;
    coat_weight = mix(coat_weight,moisture*.29,cover);
}

// [FICTIONAL] The leading wheel leaves a fan across the lower door.
// A belt carries a lower, continuous line between the two ends.
float hull_soil(vec3 point,vec4 axles,vec4 detail,float phase,bool glass,bool cloth,out vec4 chips) {
    float side = smoothstep(-.34,.34,point.x);
    float film = mix(pickup.x,pickup.y,side);
    float edge = smoothstep(.15,.92,abs(point.x)/max(.25,axles.z));
    float y = max(0.,point.y);
    vec2 offset = point.z-axles.xy-vec2(.61,.43)*y;
    float arch = 1.-smoothstep(.33,1.22+.36*y,min(abs(offset.x),abs(offset.y)));
    float band = smoothstep(axles.x-.7,axles.x+.08,point.z)*(1.-smoothstep(axles.y,axles.y+.74,point.z));
    float spray = mix(arch,max(.65*arch,.54*band),axles.w);
    vec2 q = vec2(point.z+.46*point.x-.1*y,point.y+.38*point.x);
    chips = texture(sediment,q/.97+phase);
    float edge_height = .29+.47*film+(.43+.39*film)*spray*edge;
    float top = edge_height-y+.6*(chips.b-.5)+.7*(detail.a-.5);
    float bank = smoothstep(-.11,.19,top);
    float spots = smoothstep(.65,.85,chips.b+.22*(detail.b-.5))*smoothstep(-.59,.12,top);
    float coverage = film*clamp(bank*.91+spots,0.,1.);
    if (glass) coverage *= .24*spots;
    if (cloth) coverage *= .65;
    return coverage;
}
