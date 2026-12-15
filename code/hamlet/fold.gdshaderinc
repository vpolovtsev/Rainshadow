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

vec3 fold_car(vec3 p, vec2 tags,out vec3 damage_car) {
    bool wheel=tags.x>4.5;
    if(wheel) p.y+=suspension[int(clamp(tags.x-5.,0.,3.))];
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
