// [FICTIONAL] Water on outdoor glazing. p increases down the local pane.
// xy is the change in slope, z is the dark contact line and w the bright
// lower image of the sky. Positions and travel use the paused game clock.
vec3 drop_hash(vec2 cell) {
    vec3 v=fract(cell.xyx*vec3(.1031,.1030,.0973));
    v+=dot(v,v.yzx+33.33);
    return fract((v.xxy+v.yzz)*v.zyx);
}

vec4 water_lens(vec2 d,float edge) {
    float r=length(d);
    float cap=1.-smoothstep(max(.0,1.-edge),1.+edge,r);
    float body=1.-smoothstep(.655-edge,.93+edge,r);
    float base=smoothstep(.05-edge,.54+edge,d.y+.15*d.x);
    float hot=1.-smoothstep(.025,.152+edge*.65,length(d+vec2(.315,.473)));
    float low=base*(.24+.76*body);
    vec2 slope=d*(.39+.32*r);
    return vec4(slope*cap,cap*(.96-.66*body*base),cap*(.84*hot+low));
}

// Pinned droplets grow in place. Big drops slump a little before release.
// A rotated second population prevents rows running along the muntins.
vec4 held_water(vec2 p,float pitch,float t,float key,float pixel,vec2 turn) {
    mat2 axis=mat2(turn,vec2(-turn.y,turn.x));
    vec2 tile=(axis*p)/pitch+vec2(key,key*.373);
    vec3 h=drop_hash(floor(tile));
    vec2 center=.5+(.61-.231*h.z*h.z)*(h.xy-.5);
    float lifetime=fract(t*(.17+.39*h.x)+h.z*7.);
    float fill=smoothstep(.0,.21,lifetime)*(1.-smoothstep(.82,1.,lifetime));
    float radius=(.052+.129*h.z*h.z)*(.65+.35*fill);
    float fade=fill*smoothstep(.19,.69,h.y+.12*h.z)*smoothstep(.23,1.29,radius*pitch/pixel);
    if(fade<=.001) return vec4(.0);
    vec2 q=transpose(axis)*(fract(tile)-center)/radius;
    q.y-=lifetime*lifetime*.21;
    q.x+=q.y*(h.x-.5)*.48;
    q.y*=1.04-.23*h.x;
    q.x*=1.+.113*q.y;
    q+=.079*sin(q.yx*vec2(3.5,4.3)+h.yx*8.);
    float rim=clamp(pixel/(radius*pitch),.052,.83);
    return water_lens(q,rim)*fade;
}

// A short wave follows a deeper head. A fraction of the tail
// sticks to the pane. Clear the smaller beads behind the run.
vec4 running_water(vec2 p,float height,float spacing,float t,float key,float pixel,inout float swept) {
    float lane=floor(p.x/spacing);
    vec3 h=drop_hash(vec2(lane,key));
    float fall=clamp(height,.11,2.6)+.37;
    float duration=fall/(.221+.378*h.x);
    float cycle=(t+h.y*7.1)/(duration+1.99+1.24*h.z);
    vec3 j=drop_hash(vec2(lane+key,floor(cycle)));
    float phase=fract(cycle)*(duration+1.99+1.24*h.z)/duration;
    float head=phase*fall-.069+.015*sin(phase*19.7+key)+.004*cos(phase*49.1+h.x*9.);
    float behind=head-p.y;
    if(behind<-.013 || behind>.34) return vec4(.0);
    float depth=p.y*73.+j.z*13.;
    float wave=.0042*sin(depth*.63)+.00119*sin(depth*2.17+h.z)+.00052*sin(depth*5.09);
    float width=.00255+.0028*j.y;
    float x=p.x-(lane+.244+.512*j.x)*spacing-wave;
    if(abs(x)>.018) return vec4(.0);
    float trail=smoothstep(.0,.013,behind)*(1.-smoothstep(.049,.3,behind));
    swept=max(swept,(1.-smoothstep(width,width+.006,abs(x)))*trail);
    vec2 tip=vec2(x/width,-behind/(width*1.63));
    float edge=clamp(pixel/width,.048,.85);
    vec4 bead=water_lens(tip,edge);
    float neck=.17+.33*trail+.077*sin(depth*4.7)+.083*sin(depth*2.1);
    float s=x/(width*max(.12,neck));
    float stripe=(1.-smoothstep(1.-edge,1.+edge,abs(s)))*trail;
    float glint=smoothstep(.025,.79,s)*(.53+.21*sin(depth+lane));
    vec4 tail=vec4(.48*s,-.04,.53,glint)*stripe;
    return (bead+tail*(1.-bead.z))*smoothstep(.29,1.38,width/pixel);
}

// fade in the larger rivulets first, then individual drops and finally
// the fine spray. Integrate only detail the current lens can resolve.
vec4 rain_glass(vec2 p,float height,float t,float id,vec3 wash,float footprint) {
    float pixel=max(.000066,footprint);
    if(pixel>=.014) return vec4(.0);
    float number=fract(id*.79317)*43.31+2.;
    vec2 at=p+vec2(number*.341,.0);
    float swept=.0;
    vec4 head=running_water(at,height,.123,t,number,pixel,swept);
    head+=running_water(at+vec2(.061,.0),height,.216,t*.864,number+1.17,pixel,swept);
    vec4 water=vec4(.0);
    if(pixel<.010) {
        water=held_water(p,.0313,t,number,pixel,vec2(.96,.28));
        water+=held_water(p,.0179,t,number*1.7,pixel,vec2(.6,-.8));
        if(pixel<.004) water+=held_water(p,.0077,t,number*2.9,pixel,vec2(-.8,-.6))*(1.-smoothstep(.002,.004,pixel));
        water*=(1.-swept*.985)*(1.-smoothstep(.007,.01,pixel));
    }
    water+=head;
    // The blade pushes a wet edge, then leaves faint narrow films
    // that follow the path of defects along its rubber strip.
    water*=1.-.993*wash.x;
    float film=(wash.z-.5*wash.x)*(1.-smoothstep(.002,.008,pixel));
    water.xy+=vec2(.004,.006)*film;
    water.z+=.047*wash.z+.104*wash.y;
    water.w+=.071*wash.y+.019*max(.0,film);
    return clamp(water,vec4(-.87,-.87,.0,.0),vec4(.87,.87,1.,1.21))*(1.-smoothstep(.004,.014,pixel));
}
