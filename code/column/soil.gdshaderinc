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
