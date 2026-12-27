shader_type spatial;
// [FICTIONAL] Painted slats, rolled tube edges, steel fasteners and
// dark returns follow their own parent panel through a moving strike.
render_mode diffuse_burley, specular_schlick_ggx;
global uniform float wetness;
global uniform float roadlight;
#include "res://code/aftermath.gdshaderinc"
#include "res://code/column/crease.gdshaderinc"
uniform bool aft_grille=false;
uniform sampler2D grain : filter_linear_mipmap_anisotropic, repeat_enable;
#include "res://code/column/soil.gdshaderinc"
instance uniform float patina : instance_index(0) = .0;
instance uniform vec4 arches : instance_index(15) = vec4(.0);
varying flat mat3 local_view;
varying vec3 bent;

void vertex(){
    rest_point=VERTEX;
    rest_axis=NORMAL;
    local_view=mat3(MODELVIEW_MATRIX);
    if(loss>.0)VERTEX=fold_body(VERTEX)+panel_sag(rest_point);
    bent=VERTEX;
}

void fragment(){
    vec3 weights=rest_axis*rest_axis;
    weights*=weights;
    weights/=max(.0001,weights.x+weights.y+weights.z);
    vec3 uv=bent*vec3(1.,-1.,1.)+patina;
    vec4 finish=texture(grain,uv.zy*.81)*weights.x+
        texture(grain,uv.xz*.81)*weights.y+texture(grain,uv.xy*.81)*weights.z;
    float luminance=dot(COLOR.rgb,vec3(.299,.587,.114));
    float rim=smoothstep(.116,.237,luminance);
    float zinc=smoothstep(.017,.082,luminance);
    float return_lip=1.-smoothstep(.004,.022,luminance);
    float water=wetness*(.49+.36*finish.g+.15*rest_axis.y);
    ALBEDO=COLOR.rgb*(.302+.986*finish.r+.327*finish.a)*(1.-.254*water);
    METALLIC=.195*zinc+.514*rim;
    ROUGHNESS=clamp(.71+.121*return_lip+.218*(finish.a-.5)-.279*rim-.141*water,.24,.955);
    CLEARCOAT=water*.564;
    CLEARCOAT_ROUGHNESS=.224;
    AO=.937-.36*return_lip;
    // Mineral scale, vertical runs and carbon collect unevenly in
    // the frame. The punched lip is bare over part of its bevel.
    vec2 plane=vec2(uv.x+.157*uv.z,uv.y-.036*uv.z);
    vec4 drips=texture(grain,vec2(plane.x*1.108,plane.y*.176));
    vec2 trace=finish.rg-vec2(.502);
    NORMAL=normalize(NORMAL+local_view*vec3(trace.y,trace.x,trace.y)*(.55+.396*return_lip));
    ALBEDO*=clamp(.661+.716*drips.a+.517*trace.x,.481,1.131);
    if(aft_grille){
        vec2 panel=rest_point.xy-vec2(-.01,1.186);
        float width=max(abs(panel.x),abs(panel.y)*1.234);
        float smoke=1.-smoothstep(.319,.596,width+.186*(drips.a-.499));
        float sunk=1.-smoothstep(4.131,4.164,rest_point.z);
        float sleeve=smoothstep(.382,.404,width)*(1.-smoothstep(.413,.446,width));
        float lip=sleeve*smoothstep(4.164,4.167,rest_point.z);
        float pits=smoothstep(.469,.807,finish.b+.629*(drips.a-.511)+.407*trace.x);
        float carbon=smoke*clamp(.37+.337*sunk+.52*(.51-drips.a)-.124*pits,.0,.86);
        ALBEDO=mix(ALBEDO,vec3(.013,.013,.012),carbon);
        // Hold the underlying iron in the recesses. Lift only the
        // uneven fragments of exposed primer around the perforations.
        ALBEDO=mix(ALBEDO,vec3(.194,.097,.047),smoke*pits*(.117+.452*lip));
        ALBEDO+=vec3(.061,.057,.054)*sleeve*(1.-sunk)*smoothstep(.027,.119,abs(rest_axis.x)+abs(rest_axis.y));
        METALLIC=mix(METALLIC,.46,smoke*.659);
        ROUGHNESS=clamp(ROUGHNESS+smoke*(.131*carbon-.113*pits),.236,.893);
        AO*=1.-carbon*sunk*.48;
        // The ridges sit below the clear film. Fade them continuously
        // when one ridge is smaller than a pixel to avoid strobing.
        vec2 disc=vec2(abs(rest_point.x)-1.569,rest_point.y-1.535);
        float groove=length(disc)*176.;
        float enamel=1.-smoothstep(.17,.43,fwidth(groove));
        if(COLOR.r>.06 && COLOR.g<COLOR.r*.107 && abs(panel.x)>1.38){
            float lens=.5+.5*cos(groove*6.283185);
            float glint=pow(abs(lens),5.);
            // A prismatic return breaks up the concentric ridges.
            vec2 flute=cos(disc*vec2(1067.,1344.)+vec2(.74,.0));
            float recess=smoothstep(.019,.049,length(disc));
            float broken=.862+enamel*(.287*flute.x*flute.y+.049*flute.y+(lens-.48)*(.236+.351*recess));
            ALBEDO=vec3(.124,.0023,.0032)*broken*(.666+.671*finish.b);
            ROUGHNESS=.233+.097*enamel*(1.-glint);
            float cover=loss>.0?smoothstep(.431,1.16,closest_scar(rest_point)):1.;
            float scatter=.603+.317*enamel*glint+(1.-smoothstep(.0,.022,length(disc)))*.572;
            EMISSION=vec3(.651,.012,.003)*roadlight*cover*scatter;
            METALLIC=.064;
            CLEARCOAT=.879;
            CLEARCOAT_ROUGHNESS=.167;
            NORMAL=normalize(NORMAL+local_view*vec3(disc*(enamel*(lens-.5)*4.1)+flute*enamel*.064,.0));
        }
    }
    if(pickup.x+pickup.y>.002){
        vec4 chips;
        float coverage=hull_soil(bent,arches,finish,patina,false,false,chips)*(1.-return_lip);
        clinging(chips,coverage,ALBEDO,ROUGHNESS,METALLIC,CLEARCOAT);
        NORMAL=normalize(NORMAL+local_view*vec3(chips.g-.5,chips.r-.5,chips.g-.5)*(.69*coverage));
    }
    if(loss>.0){
        weather_damage(rest_point,finish.b,false,ALBEDO,ROUGHNESS,METALLIC,CLEARCOAT);
        fold_finish(rest_point,rest_axis,local_view,finish.b,cross(dFdx(VERTEX),dFdy(VERTEX)),
                    VIEW,NORMAL,ALBEDO,ROUGHNESS,METALLIC,CLEARCOAT);
    }
}
