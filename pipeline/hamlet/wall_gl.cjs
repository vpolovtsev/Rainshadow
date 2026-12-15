// [FICTIONAL] Bind the player shaders to studio matrices and a daylight
// rig. All plate sampling and deformation run in the original shader.
'use strict'
const fs=require('node:fs')
function read(file){
 return fs.readFileSync(file,'utf8').replace(/^#include "res:\/\/(.+)".*$/gm,(_,p)=>read(p))
  .replace(/^(shader_type|render_mode)[^\n]+/gm,'')
  .replace(/^(global |instance )?uniform ([^:;=\n]+)[^;\n]*;/gm,'uniform $2;')
}
module.exports=(key,depth=false)=>{
 const raw=read('code/hamlet/'+key+'.gdshader')
 const wall=key==='chipped'
 const index=raw.indexOf('void vertex(')
 const end=raw.indexOf('\n}',index)+2
 const head=`
  const float PI=3.14159265359;
  const float TAU=6.28318530718;
  uniform mat4 MODEL_MATRIX,VIEW_MATRIX,INV_VIEW_MATRIX,MAIN_CAM_INV_VIEW_MATRIX;
  mat3 MODEL_NORMAL_MATRIX;
  vec3 VERTEX,NORMAL,ALBEDO,VIEW,EMISSION;
  vec2 UV,UV2;
  vec4 COLOR,CUSTOM0,CUSTOM1;
  float METALLIC,ROUGHNESS,SPECULAR,AO;
  bool FRONT_FACING;
 `
 const vary=dir=>'\n'+['vec3 point','vec3 axis_view','vec2 tex','vec2 tag','vec4 pigment'].map(q=>dir+' '+q+';').join('\n')+'\n'
 const stage=(dir,text)=>text.replace(/^varying (flat )?/gm,(_,f)=>(f||'')+dir+' ')
 const vert=head+vary('out')+stage('out',raw.slice(0,end))+`
  layout(location=0) in vec3 position;
  layout(location=1) in vec3 orientation;
  layout(location=2) in vec2 chart;
  layout(location=3) in vec2 layer_tag;
  layout(location=4) in vec4 color;
  layout(location=5) in vec4 custom;
  uniform vec2 lens;
  void main(){
   MODEL_NORMAL_MATRIX=transpose(inverse(mat3(MODEL_MATRIX)));
   VERTEX=position;NORMAL=orientation;
   UV=chart;UV2=layer_tag;COLOR=color;
   CUSTOM0=custom;CUSTOM1=custom;
   vertex();
   point=(VIEW_MATRIX*MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
   axis_view=mat3(VIEW_MATRIX)*MODEL_NORMAL_MATRIX*NORMAL;
   tex=UV;tag=UV2;pigment=COLOR;
   gl_Position=${depth?'vec4(point.xy*lens,-point.z*.0625-1.,1.)':'vec4(point.xy*lens,-1.003*point.z-.0501,-point.z)'};
  }
 `
 const pre=head+vary('in')+stage('in',raw.slice(0,index))
 if(depth)return [vert,pre+'\nvoid main(){\n'+(wall?`
   if(group>=32 && group<64){
    vec3 slope=vec3(.0);
    if(lost_surface(local,vec3(1000.),slope).r>.5) discard;
   }`:'')+'\n}']
 const frag=pre+raw.slice(end)+`
  uniform sampler2D sunDepth;
  uniform mat4 sunMatrix;
  uniform vec3 daylight;
  uniform vec2 sunLens;
  uniform vec2 screen;
  out vec4 result;
  float shadow(vec3 pos,float offset){
   vec3 p=(sunMatrix*vec4(pos,1.)).xyz;
   vec2 uv=p.xy*sunLens*.5+.5;
   if(any(greaterThan(abs(uv-.5),vec2(.49))))return 1.;
   float z=-p.z*.03125;
   float bias=.000020+offset*.00005;
   float light=.0;
   for(int j=0;j<12;j++){
    float a=float(j)*2.3999632;
    vec2 xy=uv+vec2(cos(a),sin(a))*sqrt(.5+float(j))*.000397;
    float d=textureLod(sunDepth,xy,.0).r;
    light+=smoothstep(-bias,bias,d-z+bias);
   }
   return light/12.;
  }
  vec3 grade(vec3 c){
   vec2 pt=gl_FragCoord.xy/screen-.5;
   c*=vec3(1.006,1.,.986)*(1.-.391*dot(pt,pt));
   vec3 film=c*(1.55+.35*c)/(1.+c*1.9);
   return pow(max(vec3(.0),film-.0035),vec3(.45455));
  }
  void main(){
   NORMAL=normalize(axis_view);
   FRONT_FACING=gl_FrontFacing;
   VERTEX=point;VIEW=normalize(-point);
   UV=tex;UV2=tag;COLOR=pigment;
   ALBEDO=EMISSION=vec3(.0);
   METALLIC=.0;ROUGHNESS=.82;SPECULAR=.43;AO=1.;
   fragment();
   vec3 n=normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
   vec3 v=normalize(mat3(INV_VIEW_MATRIX)*VIEW);
   vec3 p=(INV_VIEW_MATRIX*vec4(point,1.)).xyz;
   vec3 l=daylight;
   vec3 geom=normalize(mat3(INV_VIEW_MATRIX)*axis_view);
   if(!FRONT_FACING)geom=-geom;
   float sunlight=shadow(p+geom*.00144,1.-abs(dot(geom,l)));
   float direct=max(.0,dot(n,l))*sunlight;
   float sky=clamp(.5+.49*n.y,.0,1.);
   vec3 dome=mix(vec3(.22,.173,.136),vec3(.49,.61,.779),sky);
   vec3 hemi=dome*AO+direct*vec3(1.23,1.174,1.056);
   vec3 r=reflect(-v,n);
   float grazing=pow(1.-clamp(dot(n,v),.0,1.),5.);
   float shine=(.012+.035*SPECULAR+.19*METALLIC)*(1.-ROUGHNESS*.87);
   float peak=pow(max(.0,dot(l,r)),mix(67.,4.,ROUGHNESS));
   vec3 ref=mix(vec3(.127,.114,.09),vec3(.78,.87,1.),smoothstep(-.16,.42,r.y));
   vec3 spec=ref*(shine+.074*grazing)+vec3(.87,.86,.84)*peak*shine*sunlight;
   vec3 c=ALBEDO*hemi+EMISSION+spec*AO;
   result=vec4(grade(c),1.);
   if(any(isnan(c))||any(isinf(c)))result=vec4(1.,.0,1.,1.);
  }
 `
 return [vert,frag]
}
