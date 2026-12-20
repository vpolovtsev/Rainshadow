// [FICTIONAL] Local space deformation for an empty shell. The solid
// body, window frames and glass use the same coordinates and timing.
global uniform float field_time;
global uniform float wetness;
uniform float dusk=0.;
uniform sampler2DArray finishes : filter_linear_mipmap, repeat_enable;
uniform sampler2DArray courtyard : source_color, filter_linear_mipmap, repeat_enable;
instance uniform vec4 dent : instance_index(0) = vec4(0.);
instance uniform vec4 suspension : instance_index(1) = vec4(0.);
varying vec3 local;
varying vec3 wear;
varying flat vec2 porch;
varying flat float group;

// [FICTIONAL] Compressed shells use two snapshots of their local
// load grid. The following paint and glass vertices read the same grid.
// Ordinary cars keep both values at zero and share their two materials.
uniform sampler2D press_now : filter_linear, repeat_disable;
uniform sampler2D press_last : filter_linear, repeat_disable;
instance uniform vec4 squeeze : instance_index(2) = vec4(0.);
instance uniform vec2 shade_origin : instance_index(3) = vec2(0.);

vec3 flatten_sheet(vec3 p,bool wheel,out vec3 damage) {
    vec2 xy=(p.xz/squeeze.xy*.5+.5)*vec2(12.,28.);
    vec2 uv=(xy+.5)/vec2(13.,29.);
    float age=clamp((field_time-squeeze.z)*30.,0.,1.);
    vec4 marked=textureLod(press_now,uv,0.);
    vec4 prior=textureLod(press_last,uv,0.);
    vec4 cell=mix(prior,marked,smoothstep(0.,1.,age));
    float f=cell.y;
    damage=vec3(.0);
    if(f<.0004) return p;
    vec3 q=p;
    float r=sin(p.z*8.22+1.76*p.y+sin(p.x*3.24+p.z*3.7)*1.314);
    float h=sin(p.x*11.3+sin(p.z*4.63)*1.26+p.y*8.09);
    // Paint rolls over sharp folds as pressure reaches the shoulders.
    float pleat=abs(sin(8.6*p.z+2.18*p.x+1.36*p.y+.624*h));
    float flange=.021-.061*pleat*pleat;
    float crease=sin(p.y*15.8+2.8*r-.6*h);
    float bow=sin(clamp(p.y*2.64,.0,3.142));
    float rim=smoothstep(.044,.404,p.y);
    vec2 shear=cell.zw;
    float reduced=max(.076,p.y*(1.-f));
    if(wheel) {
        float toe=f*(1.-smoothstep(.031,.47,p.y));
        q.y=min(p.y,reduced+.041)*(.869+.17*toe);
        q.x+=sign(p.x)*(.067+.227*p.y)*f;
        q.z+=f*(.056*r+.207*(p.y-.33));
        q.xz+=shear*.46;
    } else {
        // A folding pillar moves farther sideways in the middle.
        // The roof changes height before the sill, then buckles over it.
        float bend=smoothstep(.0,.78,p.y);
        float bulge=.054*crease+.113*bow+.027*h+flange;
        q.xz+=shear*(.4+.79*bend);
        q.x+=smoothstep(.023,.712,abs(p.x))*sign(p.x)*bulge*f*rim;
        q.z+=f*rim*(.063*r*bow+.037*h-.077*sign(p.z)*smoothstep(1.2,2.1,abs(p.z)));
        float slack=(.021*r+.018*crease+.021*h+flange)*f*rim;
        q.y=min(cell.x+.033+slack,p.y*(1.-f*(.89+.11*bend))+slack);
        q.y=max(min(p.y,.027),q.y);
    }
    damage=vec3(smoothstep(.0,.711,f),f,crease);
    return q;
}

vec3 fold_car(vec3 p, vec2 tags,out vec3 damage_car) {
    bool wheel=tags.x>4.5;
    if(wheel) p.y+=suspension[int(clamp(tags.x-5.,0.,3.))];
    if(squeeze.x>.0) return flatten_sheet(p,wheel,damage_car);
    damage_car=vec3(.0);
    if(dent.w<=0.) return p;
    float age=max(.0,field_time-dent.z);
    float speed=smoothstep(.0,.167,age)+.094*sin(max(.0,age-.11)*31.)*exp(-5.*age);
    float amount=speed*dent.w;
    vec2 delta=p.xz-dent.xy;
    float near_side=1.-smoothstep(.171,2.65,length(delta*vec2(1.,.92)));
    float roof=smoothstep(.691,1.93,p.y);
    float crease=sin(p.y*19.3+p.x*5.6-3.*p.z)*sin(p.z*9.7-4.*p.y);
    float fold=sin(p.z*3.2+p.x*4.)*cos(p.y*6.9);
    float bend=near_side*(.28+.86*smoothstep(.23,.91,p.y));
    vec2 inward=normalize(-dent.xy+vec2(.001));
    vec3 q=p;
    if(wheel) {
        float side=sign(p.x);
        float compression=near_side*amount;
        q.x+=side*(p.y-.17)*.6*compression;
        q.z+=.087*inward.y*compression;
        q.y-=max(.0,.26-p.y)*compression*.37;
    } else {
        q.xz+=inward*bend*amount*(.249+.123*fold-.055*crease);
        q.x+=amount*roof*(fold*.19-.117*sign(p.x));
        q.y-=amount*(roof*(.324+.371*near_side-.14*fold)+.171*bend+.052*crease*near_side);
        q.z+=.077*roof*fold*amount;
    }
    q.y-=amount*(.079+.063*near_side)*smoothstep(.0,.221,p.y);
    damage_car=vec3(clamp(amount,0.,1.),near_side,crease);
    return q;
}

vec3 kerb_sky(vec3 r) {
    vec2 horizon=vec2(atan(r.x,r.z)/6.2831853+.51,clamp(.748-r.y*1.15,.018,.978));
    vec3 street=texture(finishes,vec3(horizon,3.)).rgb;
    vec3 leaf=texture(courtyard,vec3(.52+.39*r.x+.057*r.z,clamp(.796-.68*r.y,.03,.976),2.)).rgb;
    return mix(leaf,street*street,smoothstep(-.48,-.08,r.y)*.74)*(1.-.962*dusk);
}
