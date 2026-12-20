shader_type spatial;
// [FICTIONAL] Short arcs from the wheel contact in the moving field.
// Velocity stretches fine drops. Heavy pieces stay close to the road.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
global uniform float field_time;
uniform float fall_rate = 4.9;
varying vec3 pigment;
varying float gloss;

void vertex() {
    float t = max(0.,field_time-INSTANCE_CUSTOM.x);
    bool step_mark=INSTANCE_CUSTOM.y<0.;
    float speed = abs(INSTANCE_CUSTOM.y);
    float type = floor(INSTANCE_CUSTOM.z);
    bool gust=type>=4.;
    if(gust) type-=4.;
    float phase = fract(INSTANCE_CUSTOM.z);
    float size = fract(COLOR.a+phase*.711);
    float angle = fract(COLOR.r+phase*.547);
    float loft = fract(COLOR.g+phase*.413);
    float travel = fract(COLOR.b+phase);
    bool snow = type>2.5;
    bool water = type>1.5 && !snow;
    bool dry = type<.5;
    float wet = (snow || dry) ? 0. : 1.;
    float force = (.47+speed*.7)*(dry ? .58 : 1.);
    vec3 v = vec3(.21+angle*2.52,.52+loft*2.87,-.18+2.33*travel);
    v *= force*(1.-.33*size);
    if(step_mark){
        v=vec3(.21+angle*.83,.47+loft*1.04,.14+phase*.96)*(.55+speed*.29);
        if (water) v=vec3(.17+angle*1.22,.43+loft*1.43,-.46+travel*1.67)*(.61+speed*.43);
    }
    if(gust){
        v=vec3(.47+angle*8.13,1.96+loft*5.334,.71+travel*10.17)*speed*(1.-.29*size);
    }
    float drag = snow ? 1.33 : .66;
    vec3 p = v*t;
    p.xz *= 1./(1.+drag*t);
    p.y -= fall_rate*t*t;
    p.xz += (UV-.5)*(step_mark?.061:.22);
    float grade = smoothstep(.04,.78,length(p.xz))*INSTANCE_CUSTOM.w;
    float radius = (.0035+.024*size*size)*(water ? .59 : 1.)*(.38+speed*.73);
    float remain = smoothstep(-.055,.03,p.y-grade)*(1.-smoothstep(.61,.87,t));
    if(gust){
        radius*=1.172;
        remain*=smoothstep(.0,.042,t);
    }
    if(step_mark && !water){
        radius*=.67;
        if(COLOR.g>.54) remain=0.;
    }
    vec3 normal = NORMAL;
    vec3 flow = normalize(v-vec3(0.,2.*fall_rate*t,0.));
    float stretch = (1.-size)*wet*1.6+.25;
    vec3 protrude = VERTEX+flow*dot(VERTEX,flow)*stretch;
    NORMAL = normalize(normal-flow*dot(normal,flow)*stretch/(1.+stretch));
    VERTEX = remain>.02 ? p+protrude*radius*remain : vec3(0.);
    vec3 clay = mix(vec3(.038,.022,.012),vec3(.169,.105,.053),UV.x);
    if (water) clay = mix(vec3(.119,.14,.136),vec3(.41,.455,.44),angle);
    if (dry) clay = mix(vec3(.086,.051,.021),vec3(.24,.171,.093),angle);
    if (snow) clay = vec3(.681,.739,.79)*(.64+.52*angle);
    pigment = clay;
    gloss = wet;
}

void fragment() {
    ALBEDO = pigment;
    ROUGHNESS = mix(.82,.151,gloss);
    CLEARCOAT = .55*gloss;
    CLEARCOAT_ROUGHNESS = .12;
}
