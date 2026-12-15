shader_type spatial;
// [FICTIONAL] Audio and visual effects use authored game timing and response curves.
render_mode cull_disabled, diffuse_burley;
#include "res://code/atmos/trajectory.gdshaderinc"
global uniform float field_time;
global uniform float wetness;
uniform bool powder=false;
uniform sampler2D surface_map : filter_linear_mipmap, repeat_enable;
uniform sampler2DArray deposits : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D heights : filter_linear_mipmap_anisotropic, repeat_enable;
instance uniform bool soil;
instance uniform bool stone;
instance uniform float bed=0.;
instance uniform bool turf=false;
instance uniform float born = 0.;
varying vec3 chips;
varying vec3 round_axis;
varying float shoulder;
varying vec3 layers;

void vertex() {
    float duration = INSTANCE_CUSTOM.w;
    float id = soil ? COLOR.a : fract(float(INSTANCE_ID)*.618034);
    float dt = max(0.,field_time-born-id*.093);
    float t = clamp(dt/max(.001,duration),0.,1.);
    vec3 pos = MODEL_MATRIX[3].xyz;
    // In world coordinates the fragments travel independently of their size.
    vec3 base = VERTEX;
    // [FICTIONAL] A shared mass cue keeps the stems on their parent
    // clod through the landing. No second simulation for the roots.
    float bulk = soil ? smoothstep(.059,.182,max(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[2].xyz))) : 0.;
    float jag = sin(dot(round(base*90.)*.011,vec3(11.17,6.51,13.38))+id*15.);
    if (turf) {
        float blade=1.-step(2.5,UV2.x);
        float ease=smoothstep(duration+.06,duration+.6,dt);
        if(duration<0.) ease=1.;
        float wave=sin(4.3*field_time+id*52.+UV2.y*3.)+.37*sin(7.2*field_time+base.x*6.);
        base.xz+=vec2(wave*.058,.021*wave)*ease*blade*UV.x*UV.x;
        base*=1.-smoothstep(21.,31.,distance(pos,CAMERA_POSITION_WORLD));
    } else if(soil) {
        // The mesh already has a broken shelf and a cap. Shear each
        // shared column in a different direction, preserving its seams.
        float face=fract(id*31.381);
        float notch=smoothstep(.155,.52,base.z+base.x*(.72-1.5*face));
        float side=smoothstep(.136,.46,length(base.xz));
        base.xz*=1.+.113*jag-.162*notch;
        base.z+=.147*base.y*(face-.41);
        base.x-=.093*base.y+.049*sin(id*71.+base.z*12.)*side;
        base.y+=.048*jag+.06*base.z-.067*notch+.063*sin(base.x*8.+id*19.);
        base.y-=bulk*(.149*side+.118)*(1.-smoothstep(-.22,.26,base.y));
    } else if (stone) {
        base *= 1.+.135*jag;
        base.y += .071*sin(base.x*8.8+id*19.)+.067*base.z;
    }
    mat3 to_world=mat3(MODEL_MATRIX);
    mat3 inverse_frame=inverse(to_world);
    vec3 q = to_world*base;
    // [FICTIONAL] Retain the material frame while a fragment spins. A
    // random origin breaks repetition without swimming through the stone.
    chips=q+fract(id*vec3(77.1,13.6,53.7))*3.;
    shoulder=base.y;
    vec3 soft_axis=normalize(transpose(inverse_frame)*NORMAL);
    // [FICTIONAL] The first scatter uses a positive flight time. A negative
    // value encodes a later contact on one resting clod within the batch.
    layers=soft_axis*soft_axis;
    if (duration <= -1.) {
        float span=clamp(.107+.47*length(INSTANCE_CUSTOM.xyz),.11,.33);
        float hop=clamp((field_time+duration+1.)/span,0.,1.);
        float left=1.-hop;
        q*=1.+.388889*left*left;
        q+=INSTANCE_CUSTOM.xyz*left*left;
        q.y+=(.14+span*.31)*hop*left;
    } else if (duration > .0 && dt < duration+.26) {
        vec3 delta=bank_offset(INSTANCE_CUSTOM.xyz,duration,t);
        // [FICTIONAL] Heavy sod settles early. Pebbles keep the longer
        // rebound, with a twist that vanishes at the sampled resting pose.
        float scatter = fract(id*16.543+.219);
        float tail = soil ? (.171+.089*scatter)*(1.-.43*bulk) : .26;
        float bounce = clamp((dt-duration)/tail,0.,1.);
        float spring = bounce*(1.-bounce);
        delta.y += (soil ? (.139+.193*scatter)*(1.-.76*bulk) : .34)*spring;
        float a = (1.-t)*(3.+id*9.);
        if (soil) {
            // Turf tilts up from the lip. Small loose chips tumble faster.
            a=a*(1.-bulk*.789)+(1.48*scatter-.74)*spring*(1.-.36*bulk);
        }
        mat2 spin = mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));
        q.xy = spin*q.xy;
        q.yz = spin*q.yz;
        soft_axis.xy=spin*soft_axis.xy;
        soft_axis.yz=spin*soft_axis.yz;
        q += delta;
        if (field_time-born < id*.093) q = vec3(0.);
    }
    round_axis=mat3(VIEW_MATRIX)*soft_axis;
    VERTEX = inverse_frame*q;
}

// [FICTIONAL] Project continuous grain in the resting frame. The three
// projections share a smooth weight and follow the vertex through flight.
vec3 earth_finish(vec3 p, vec3 w, vec3 tint) {
    vec3 loam=texture(deposits,vec3(p.zy*2.25,5.)).rgb*w.x+
              texture(deposits,vec3(p.xz*2.25,5.)).rgb*w.y+
              texture(deposits,vec3(p.xy*2.25,5.)).rgb*w.z;
    vec3 stone_color=texture(deposits,vec3(p.zy*3.31,6.)).rgb*w.x+
                     texture(deposits,vec3(p.xz*3.31,6.)).rgb*w.y+
                     texture(deposits,vec3(p.xy*3.31,6.)).rgb*w.z;
    vec3 pale=vec3(.64,.58,.47)*stone_color;
    float light=dot(stone_color,vec3(.246,.654,.10));
    vec3 base=mix(loam,pale,.46*smoothstep(.14,.36,light));
    vec3 earth=mix(tint,base,.64);
    if(bed>.6){
        vec3 seal=vec3(.105,.096,.083)*(.57+2.1*light);
        return mix(earth,seal,.781);
    }
    if(bed<-.1 && bed>-.9) earth=mix(earth,vec3(.361,.219,.113)*(.63+light),.64);
    return earth;
}

vec3 sand_normal(vec3 p,vec3 w,vec3 n,vec3 point) {
    vec2 a=texture(heights,p.zy*1.72).rg-.5;
    vec2 b=texture(heights,p.xz*1.72).rg-.5;
    vec2 c=texture(heights,p.xy*1.72).rg-.5;
    vec3 grain=w.x*vec3(0.,a.y,a.x)+w.y*vec3(b.x,0.,b.y)+w.z*vec3(c.x,c.y,0.);
    vec3 dx=dFdx(point),dy=dFdy(point);
    vec3 horizontal=cross(dy,n),vertical=cross(n,dx);
    float scale=dot(dx,horizontal);
    vec3 offset=dot(grain,dFdx(p))*horizontal+dot(grain,dFdy(p))*vertical;
    return normalize(n+1.68*offset*sign(scale)/max(abs(scale),1.e-12));
}

void fragment() {
    vec3 n = normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
    if (dot(n,VIEW)<0.) n = -n;
    if (turf && UV2.x<3.5) {
        bool fibre=UV2.x>2.5;
        vec3 base=fibre ? vec3(.237,.128,.043) : vec3(.084,.092,.023);
        vec3 high=fibre ? vec3(.32,.198,.086) : vec3(.148,.174,.039);
        if(UV2.x>1.5 && !fibre) {
            base=vec3(.156,.096,.034);
            high=vec3(.282,.211,.086);
        }
        vec3 stem=mix(base,high,UV.x)*(.47+.83*UV2.y);
        float root=smoothstep(.0,.71,UV.x);
        if(powder && !fibre) stem=mix(stem,vec3(.55,.63,.67),root*.62);
        float crease=1.-smoothstep(.0,.258,abs(UV.y-.5));
        float age=smoothstep(.286,.964,UV.x)*(.19+.51*UV2.y);
        if(!fibre) stem=mix(stem,vec3(.235,.144,.048),age*.45);
        stem*=.81+.14*crease+.113*UV.y;
        ALBEDO=mix(COLOR.rgb,stem,.57+.43*root)*(.35+.65*root)*(1.-.38*wetness);
        AO=.41+.59*root;
        NORMAL=normalize(n+round_axis*sign(dot(round_axis,n))*.66);
        ROUGHNESS=.88-.24*wetness;
        SPECULAR=.18;
    } else if(soil) {
        vec3 soft=normalize(round_axis);
        if(dot(soft,n)<0.) soft=-soft;
        n=normalize(mix(n,soft,turf ? .844 : (bed>.6 ? .194 : .431)));
        vec3 w=layers*layers;
        w/=max(.0001,dot(w,vec3(1.)));
        float grade=smoothstep(-.172,.331,shoulder);
        vec3 dirt=earth_finish(chips,w,COLOR.rgb);
        if(turf) dirt*=vec3(.781,.744,.675)*(.61+.71*UV2.y);
        float upper=dot(n,normalize(mat3(VIEW_MATRIX)*vec3(0.,1.,0.)));
        float snow=powder ? .13+.71*smoothstep(-.23,.93,upper)*grade : 0.;
        ALBEDO=mix(dirt,vec3(.546,.614,.695),snow)*(.39+.61*grade)*(1.-.31*wetness);
        AO=.49+.51*grade;
        NORMAL=sand_normal(chips,w,n,VERTEX);
        ROUGHNESS=.93-.29*wetness;
        SPECULAR=.213;
    } else {
        vec2 coord=chips.xz+chips.y*vec2(.74,-.52);
        vec4 grit=texture(surface_map,coord*1.81);
        ALBEDO=COLOR.rgb*(.31+1.33*grit.b)*(.77+.39*grit.a)*(1.-.3*wetness);
        vec2 bump=(grit.rg-.5)*.75;
        if(stone) {
            vec4 relief=texture(heights,coord*1.42);
            vec4 scan=texture(deposits,vec3(coord*.67,17.));
            ALBEDO*=mix(vec3(1.),clamp(scan.rgb*5.4,vec3(.12),vec3(1.8)),.36);
            ALBEDO*=.55+.48*relief.b;
            bump+=(relief.rg-.5)*1.13;
        }
        // Carry the scan's gradient into view space with the tumbling rock.
        vec2 ds=dFdx(coord),dt=dFdy(coord);
        vec3 dx=dFdx(VERTEX),dy=dFdy(VERTEX);
        vec3 x=dx*dt.y-dy*ds.y,z=dy*ds.x-dx*dt.x;
        float energy=max(dot(x,x),dot(z,z));
        if(energy>1.e-17) {
            float parity=sign(ds.x*dt.y-ds.y*dt.x);
            n=normalize(n+(bump.x*x-bump.y*z)*parity*inversesqrt(energy));
        }
        NORMAL=n;
        ROUGHNESS=.93-.27*wetness;
        SPECULAR=.26;
    }
}
