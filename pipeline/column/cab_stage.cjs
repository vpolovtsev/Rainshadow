// [FICTIONAL] Reusable bindings for the Godot cab in the rain and night
// software studies. The vehicle shaders run as written. The matrix and
// lighting bindings below supply the studio, never an engine benchmark.
'use strict'
module.exports=function cabStage({source,material}){
  const main=source.slice(0,source.indexOf('float rounded('))
  const begin=`
   uniform mat4 MODEL_MATRIX;
   uniform float evening;
   uniform mat4 VIEW_MATRIX,INV_VIEW_MATRIX,MAIN_CAM_INV_VIEW_MATRIX;
   vec3 VERTEX,NORMAL,VIEW,ALBEDO,EMISSION,NORMAL_MAP;
   vec4 COLOR;
   vec2 UV;
   bool FRONT_FACING;
   float ROUGHNESS,SPECULAR,METALLIC,CLEARCOAT,CLEARCOAT_ROUGHNESS,NORMAL_MAP_DEPTH;
  `
  const varying=`
   vec3 unbent,face,model,point,normal;
   vec2 uv;
   vec4 vcolour,strip_link,arm_link;
  `.trim().split('\n').map(x=>x.trim())
  const tone=(globalThis.shadowCode||'const vec3 daylight=vec3(-.37,1.,-.35);float shade(vec3 p){return 1.;}\n')+`
   vec3 grade(vec3 colour) {
    vec2 screen=gl_FragCoord.xy/vec2(${w}.,${h}.)-.5;
    colour*=vec3(.976,1.,1.06)*(1.-.416*dot(screen,screen));
    vec3 mapped=colour*(1.55+.35*colour)/(1.+colour*1.9);
    return pow(max(vec3(.0),mapped-vec3(.0035)),vec3(.45455));
   }
  `
  const vs=begin+main.replace(/void fold_finish\([^]+?\n}/,'')+`
   layout(location=0) in vec3 position;
   layout(location=1) in vec3 surface_axis;
   layout(location=2) in vec2 chart;
   layout(location=3) in vec4 pigment;
   uniform vec2 lens;
   ${varying.map(x=>'out '+x).join('\n')}
   void main(){
    VERTEX=position;NORMAL=surface_axis;UV=chart;COLOR=pigment;
    vertex();
    unbent=rest_point;face=rest_axis;model=steel;
    point=(VIEW_MATRIX*MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    normal=transpose(inverse(mat3(VIEW_MATRIX*MODEL_MATRIX)))*NORMAL;
    uv=UV;vcolour=COLOR;strip_link=blade;arm_link=shoulder;
    gl_Position=vec4(point.xy*lens,-1.003*point.z-.0501,-point.z);
   }
  `
  const fs=begin+'float ALPHA;\n'+source+tone+`
   ${varying.map(x=>'in '+x).join('\n')}
   out vec4 result;
   void main(){
    VERTEX=point;NORMAL=normalize(normal);UV=uv;COLOR=vcolour;
    FRONT_FACING=gl_FrontFacing;
    blade=strip_link;shoulder=arm_link;axis=face;steel=model;rest_point=unbent;rest_axis=face;
    VIEW=normalize(-point);
    ALBEDO=EMISSION=vec3(.0);CLEARCOAT=.0;METALLIC=.0;ROUGHNESS=.76;SPECULAR=.41;
    fragment();
    vec3 n=normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
    vec3 v=normalize(mat3(INV_VIEW_MATRIX)*VIEW);
    vec3 l=normalize(daylight);
    vec3 r=reflect(-v,n);
    float sky=clamp(.49+.51*n.y,.0,1.);
    vec3 overcast=mix(vec3(.17,.156,.128),vec3(.72,.83,.96),sky);
    float grazing=pow(1.-clamp(dot(n,v),.0,1.),5.);
    float shine=(.028+SPECULAR*.074+.082*CLEARCOAT+.26*METALLIC)*(1.-ROUGHNESS*.81);
    float high=pow(max(.0,dot(r,l)),mix(47.,4.,ROUGHNESS));
    vec3 reflected=mix(vec3(.127,.114,.09),vec3(.78,.87,1.),smoothstep(-.16,.42,r.y));
    vec3 spec=reflected*(shine+.134*grazing)+vec3(.67,.76,.84)*high*shine;
    vec3 c=ALBEDO*(overcast+vec3(.34)*max(.0,dot(n,l)))+EMISSION+spec*(glass?.124:.61);
    float direct=shade(point);
    c*=mix(vec3(.317,.368,.426),vec3(1.),direct);
    vec3 dim=c*vec3(.178,.243,.343);
    dim+=ALBEDO*vec3(.36,.213,.108)*pow(max(.0,dot(n,normalize(vec3(.86,.42,.07)))),3.);
    result=vec4(grade(mix(c*1.32,dim,evening)),1.);
    #ifdef CAB_VIEW
    result.a=ALPHA;
    #endif
    if(any(isnan(c))||any(isinf(c)))result=vec4(1.,.0,1.,1.);
   }
  `
  const cab=compile(vs,fs)
  const truck={}
  for(const key in material.surfaces){
   const surfaces=material.surfaces[key]
   truck[key]=surfaces.filter(([file])=>buffers[file]).map(([file,paint,tag])=>({
    geometry:upload(buffers[file]),paint,tag
   }))
  }
  gl.frontFace(gl.CW)
  const all={}
  for(const [name,dim] of Object.entries(material.swatches))if(assets[name]){
   all[name]=bind(cab,'none',0,name,...dim,{srgb:name!=='enamel'&&name!=='canvas',mip:true,repeat:true})
  }
  bind(cab,'passes',2,'sweep',2304,1024)
  bind(cab,'panes',3,'fractures',256,256,{mip:true})
  gl.uniform1i(cab('creases'),3)
  gl.uniform1i(cab('grain'),1)
  gl.uniform1i(cab('base'),0)
  gl.uniform1f(cab('wetness'),.91)
  gl.uniform1f(cab('gain'),1.07)
  gl.uniformMatrix4fv(cab('MODEL_MATRIX'),false,[1,0,0,0,0,1,0,0,0,0,1,0,0,0,0,1])
  function normalize(v){const len=Math.hypot(...v);return v.map(x=>x/len)}
  function cross([x,y,z],[a,b,c]){return [y*c-z*b,z*a-x*c,x*b-y*a]}
  function dot(a,b){return a[0]*b[0]+a[1]*b[1]+a[2]*b[2]}
  function frame(aim,offset,span,at=cab){
   const eye=aim.map((v,i)=>v+offset[i])
   const back=normalize(offset)
   const along=normalize(cross([0,1,0],back))
   const up=cross(back,along)
   const inv=[...along,0,...up,0,...back,0,...eye,1]
   const view=[0,1,2].flatMap(i=>[along[i],up[i],back[i],0]).concat(-dot(eye,along),-dot(eye,up),-dot(eye,back),1)
   const f=2*Math.hypot(...offset)/span
   gl.uniform2f(at('lens'),f,f*w/h)
   gl.uniformMatrix4fv(at('VIEW_MATRIX'),false,view)
   gl.uniformMatrix4fv(at('INV_VIEW_MATRIX'),false,inv)
   gl.uniformMatrix4fv(at('MAIN_CAM_INV_VIEW_MATRIX'),false,inv)
   return {f,eye,along,up,back,view,inv}
  }
  Object.assign(globalThis,{begin,tone,truck,cab,all,frame,normalize,cross,dot})
}
