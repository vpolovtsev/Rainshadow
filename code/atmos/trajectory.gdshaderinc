// [FICTIONAL] A visual arc relative to the final surveyed contact.
// These are presentation seconds. Soil, attached roots and released
// grains all evaluate the same path up to each grain's separation.
vec3 bank_offset(vec3 shift,float duration,float fraction){
    vec3 delta=shift*(1.-fraction);
    delta.y+=4.905*duration*duration*fraction*(1.-fraction);
    return delta;
}
