shader_type spatial;
// [FICTIONAL] One light sheet per alcove. It records visibility from the
// room, the sash and the nearby practical lamp. The actor moves separately.
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2DArray pigments : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stationery : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D exposure : filter_linear_mipmap, repeat_disable;
instance uniform vec2 room_time=vec2(0.);
instance uniform vec3 desk_light=vec3(1.,.651,.329);
varying flat int finish;
varying flat float paint_id;

void vertex() {
    vec2 tag=floor(UV2);
    paint_id=tag.x;
    finish=int(tag.y);
    UV2-=tag;
}

void fragment() {
    // Three texels of extension protect the edge of each chart. Clamp to
    // the first mip so tiny handles do not borrow light from the ceiling.
    vec2 texel=max(abs(dFdx(UV2)),abs(dFdy(UV2)))*1024.;
    float lod=clamp(log2(max(1.,max(texel.x,texel.y))),0.,1.04);
    vec3 irradiance=textureLod(exposure,UV2,lod).rgb;
    vec3 uv=vec3(UV,paint_id);
    vec3 base=texture(pigments,uv).rgb;
    vec3 fibre=texture(relief,uv).rgb;
    float paper=finish>=6 ? 1. : 0.;
    float enamel=finish==2||finish==3 ? 1. : 0.;
    float day=irradiance.g*irradiance.g;
    float point=irradiance.b*irradiance.b;
    float occlusion=irradiance.r;
    float dusk=room_time.x;
    float smoke=1.-.74*smoothstep(.17,.68,room_time.y);
    float clean=max(enamel*.51,paper*.865);
    base=mix(base,vec3(.696,.708,.683),clean);
    if(finish==8) base=texture(stationery,UV).rgb;
    base*=COLOR.rgb*COLOR.rgb;
    // Apply the scan gradient in chart space. Preserve the actual shading
    // normal on end caps with singular UVs.
    vec2 da=dFdx(UV),db=dFdy(UV);
    vec3 dx=dFdx(VERTEX),dy=dFdy(VERTEX);
    vec3 axis=dx*db.y-dy*da.y,across=dy*da.x-dx*db.x;
    float area=da.x*db.y-da.y*db.x;
    float energy=max(dot(axis,axis),dot(across,across));
    if(energy>1.e-18 && abs(area)>1.e-12) {
        vec2 bump=(fibre.rg-.5)*(.64-.56*paper);
        NORMAL=normalize(NORMAL+sign(area)*inversesqrt(energy)*(axis*bump.x-across*bump.y));
    }
    vec3 bounce=vec3(.74,.84,.98)*(.028+.237*day)*(1.-dusk);
    vec3 lamp=desk_light*(.10+.90*dusk)*(.054+1.927*point);
    float contact=.24+.76*occlusion;
    ALBEDO=base*contact*smoke*(.49+.46*day);
    EMISSION=base*contact*(bounce+lamp)*smoke;
    if(finish==4) EMISSION=desk_light*smoke*(.573+4.57*dusk);
    if(finish==3) EMISSION+=desk_light*.16*(.044+dusk)*smoke;
    ROUGHNESS=clamp(.61+.31*fibre.b-.39*enamel,.21,.98);
    SPECULAR=.24+.17*enamel;
    METALLIC=.26*enamel;
    AO=.25+.75*occlusion;
}
