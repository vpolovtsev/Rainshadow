// [FICTIONAL] Offline asphalt study. The photographs, normals, paint, wet
// surface ripples and beam texture are shared with the game. The studio
// uses its own reflection camera and analytical haze, lamps and contacts.
'use strict'
module.exports=function road({ground,soaking}){
 const quad=`void main(){
  vec2 q=vec2((gl_VertexID<<1)&2,gl_VertexID&2);
  gl_Position=vec4(q*2.-1.,0.,1.);
 }`
 const resolution=`const vec2 size=vec2(${w}.,${h}.);\n`
 const street=compile(quad,resolution+tone+`
  uniform mat4 INV_VIEW_MATRIX,MODEL_MATRIX;
  uniform vec2 lens;
  uniform vec3 travel;
  uniform vec3 headlights[2],tail[2];
  uniform vec4 signals,intact;
  uniform vec4 axles[8];
  uniform int tyres;
  uniform float evening,field_time,wetness,roadlight;
  uniform sampler2D beam,survey,weathering,horizon,skyline;
  uniform sampler2DArray photos,detail;
  out vec4 result;
  ${ground}
  float radialWeight(vec2 x,vec2 axes){
   vec2 d=x/axes;
   return exp(-dot(d,d));
  }
  // Lobe in the view/light plane. Broad along the line of the reflected
  // light and broken up by grains and ripples across that line.
  float glint(vec3 toLight,vec3 eye,vec2 slope,float roughness){
   vec2 axis=normalize(eye.xz+vec2(.00001));
   vec2 left=vec2(-axis.y,axis.x);
   vec3 H=normalize(normalize(toLight)+normalize(eye));
   vec2 tilt=H.xz-slope;
   float glint=radialWeight(vec2(dot(tilt,left),dot(tilt,axis)),
      vec2(.045+.073*roughness,.219+.41*roughness));
   return glint*min(1.,12./(.1+dot(toLight,toLight)));
  }
  void main(){
   vec2 uv=gl_FragCoord.xy/size;
   vec3 eye=INV_VIEW_MATRIX[3].xyz;
   vec3 ray=normalize(mat3(INV_VIEW_MATRIX)*vec3((uv*2.-1.)/lens,-1.));
   mat2 spin=turn(-travel.z);
   vec2 distant=spin*ray.xz;
   vec2 dome=vec2(.24+.77*atan(distant.x,distant.y),clamp(.73-3.43*ray.y,.0,1.));
   vec3 trees=textureLod(skyline,dome,1.37).rgb;
   vec3 overcast=mix(vec3(.45,.59,.71),vec3(.058,.091,.144),evening);
   vec3 haze=mix(overcast,mix(vec3(.76,.692,.539),vec3(.253,.16,.087),evening),
     pow(max(.0,dot(ray,normalize(vec3(1.,.11,-.51)))),3.1));
   vec3 far=mix(haze*.071+trees*haze*1.42,haze,smoothstep(.105,.28,ray.y));
   float distance=-eye.y/min(-.006,ray.y);
   vec3 pos=eye+ray*distance;
   vec2 p=pos.xz;
   vec2 domain=spin*p+travel.xy+vec2(1.37,18.29);
   float aa=max(.001,.51*max(length(dFdx(domain)),length(dFdy(domain))));

   vec4 aerial=texture(survey,domain/510.);
   vec4 mid=texture(survey,domain/167.);
   float breakup=mid.a*.63+mid.r*.37;
   vec2 uv_wear=mat2(vec2(.844,.536),vec2(-.536,.844))*(domain+(aerial.ag-.5)*.61+(aerial.ga-.5)*1.38);
   vec4 crust=texture(weathering,uv_wear/13.6);
   float twin=abs(abs(abs(domain.x)-1.51)-.82);
   float wear=1.-smoothstep(.079,.41,twin);
   Layer tar=macadam(domain,vec4(abs(domain.x),10.,domain.y,10.),1.,breakup,aa,crust,twin,wear);
   vec2 ripples=rainfall(domain,aa);
   // Stage a flat damp section of hardstanding. Terrain bed and water
   // coverage are lifted from the running terrain shader just below.
   float hardstanding=1.,gravel=.0,channel=.0,lip=.0,pavement=1.,rim=.0;
   float wheel=wear*.202,soak=wetness,film=.0,pool=.0;
   vec3 face=vec3(.0,1.,.0),work=vec3(.0);
   ${soaking}
   float rough=mix(clamp(tar.rough-soak*.24-film*.17,.23,.99),.127,pool);
   vec2 slope=(tar.normal*mix(.438,.046,pool)+ripples*pool*2.34+(crust.rg-.5)*.011)*spin;
   float shade=1.;
   float length_cab=tail[0].z;
   vec2 under=max(vec2(.0),abs(p)-vec2(.48,length_cab*.73));
   shade*=1.-.84*radialWeight(under,vec2(.933,1.42));
   for(int i=0;i<8;i++){
    if(i>=tyres)break;
    vec2 q=p-axles[i].xz;
    float r=axles[i].w;
    shade*=(1.-.41*radialWeight(q,vec2(1.03,1.48)*r))*(1.-.851*radialWeight(q,vec2(.43,.551)*r));
   }
   vec3 asphalt=tar.color*(.58+.4*tar.grain)*(1.-soak*.28-film*.24-pool*.15);
   vec3 c=asphalt*mix(vec3(.91,.954,1.),vec3(.119,.193,.26),evening)*shade;
   float facing=clamp(-ray.y,.0,1.);
   float grazing=pow(1.-facing,3.);
   vec2 coord=vec2(uv.x,1.-uv.y)+slope*vec2(.091,.152);
   vec4 reflected=textureLod(horizon,coord,.17+2.56*rough);
   vec3 image=pow(max(vec3(.0),reflected.rgb),vec3(2.2))*.76;
   vec3 sky=haze*(.63+.91*tar.grain);
   vec3 reflection=mix(sky,image,reflected.a);
   float fresnel=(.018+.532*grazing)*(.046+wetness*.064+.142*film+.72*pool);
   c+=reflection*fresnel*shade;
   vec3 low=vec3(.995,.865,.629);
   vec3 ahead=vec3(.0);
   for(int i=0;i<2;i++){
    vec3 front=(MODEL_MATRIX*vec4(headlights[i],1.)).xyz;
    vec3 rear=(MODEL_MATRIX*vec4(tail[i],1.)).xyz;
    vec3 toLight=front-pos;
    vec3 local=transpose(mat3(MODEL_MATRIX))*(-toLight);
    local.xz=turn((i==1?-.025:.025))*local.xz;
    local.yz=turn(.148)*local.yz;
    float depth=max(.05,-local.z);
    float fade=smoothstep(.19,.53,depth)*(1.-smoothstep(9.,18.9,depth));
    vec2 mask=.5+.5*local.xy/(.521*depth);
    float pool=textureLod(beam,mask,.12).r*fade*intact[i]*roadlight;
    float fall=1./(1.+.17*pow(depth,1.24));
    float shine=glint(toLight,-ray,slope,rough)*wetness;
    ahead+=low*pool*fall*(asphalt*19.31+.049*pool+shine*3.84);
    ahead+=low*shine*roadlight*intact[i]*fade*.18;
    vec3 back=rear-pos;
    float red=glint(back,-ray,slope,rough)*wetness;
    float k=signals[2+i];
    vec3 tint=vec3(1.,.028,.008)*(.11*roadlight+.47*signals.x);
    tint+=vec3(1.,.32,.02)*k*.177+vec3(1.,.861,.725)*signals.y*.59;
    vec3 glow=tint*intact[2+i]*smoothstep(-.07,.21,-back.z);
    ahead+=glow*(asphalt*3.24/(.34+dot(back,back))+.29*red);
   }
   c+=ahead;
   c=mix(c,haze*.52,smoothstep(2.,41.,distance)*.597);
   c=mix(c,far,1.-smoothstep(.021,.057,-ray.y));
   result=vec4(grade(c*1.18),1.);
   if(any(isnan(c))||any(isinf(c)))result=vec4(1.,.0,1.,1.);
  }
 `)
 const repeat={mip:true,repeat:true}
 bind(street,'photos',8,'photos',1024,1024,{...repeat,srgb:true})
 bind(street,'detail',9,'detail',1024,1024,repeat)
 bind(street,'survey',10,'survey',2048,2048,repeat)
 bind(street,'weathering',11,'weathering',2048,2048,repeat)
 bind(street,'beam',12,'beam',128,128,{mip:true})
 gl.uniform1i(street('skyline'),6)
 gl.uniform1i(street('horizon'),13)
 function backdrop(spec){
  const {id,t,wet,power,signals,intact,evening,body,travel,camera}=spec
  const config=plans[id]
  street.use()
  frame(...camera,street)
  gl.uniform3fv(street('travel'),travel)
  gl.uniformMatrix4fv(street('MODEL_MATRIX'),false,body)
  for(const [name,value] of Object.entries({evening,wetness:wet,roadlight:power,field_time:t}))
   gl.uniform1f(street(name),value)
  gl.uniform3fv(street('headlights[0]'),config.front.flat())
  gl.uniform3fv(street('tail[0]'),config.rear.flat())
  gl.uniform4fv(street('axles[0]'),config.wheels.flat())
  gl.uniform1i(street('tyres'),config.wheels.length)
  gl.uniform4fv(street('signals'),signals)
  gl.uniform4fv(street('intact'),intact)
  gl.disable(gl.DEPTH_TEST)
  gl.bindVertexArray(null)
  gl.drawArrays(gl.TRIANGLES,0,3)
  check()
 }
 const finish=compile(quad,resolution+`
  uniform sampler2D scene;
  uniform vec4 source0,source1;
  uniform float fog,reverseShot;
  out vec4 result;
  vec3 hot(vec2 uv,float level){
   vec3 c=textureLod(scene,uv,level).rgb;
   return c*smoothstep(.57,.96,max(max(c.x,c.y),c.z));
  }
  vec3 flare(vec2 uv,vec4 bulb){
   vec2 screen=(uv-bulb.xy)*vec2(1.,size.y/size.x);
   float r=length(screen);
   float den=max(.002,bulb.z);
   float band=exp(-abs(1.4*screen.y-.057*screen.x)/den*.76);
   float core=exp(-r/den*.63);
   float mist=exp(-r/den*.193)*(.53+.47*smoothstep(-.093,.27,-screen.y));
   vec3 colour=mix(vec3(1.,.853,.668),vec3(1.,.087,.025),reverseShot);
   return colour*(.36*core+.177*mist+.058*band*exp(-r/den*.177))*bulb.w;
  }
  void main(){
   vec2 uv=gl_FragCoord.xy/size;
   vec3 rgb=textureLod(scene,uv,.0).rgb;
   vec3 bloom=hot(uv,2.)*.074+hot(uv,3.7)*.139+hot(uv,5.)*.29;
   vec2 tilt=vec2(13.,1.1)/size;
   bloom+=.084*(hot(uv+tilt,3.7)+hot(uv-tilt,3.7));
   vec3 haze=mix(rgb,vec3(.221,.273,.359),fog);
   vec3 light=bloom+flare(uv,source0)+flare(uv,source1);
   result=vec4(haze+light,1.);
  }
 `)
 gl.uniform1i(finish('scene'),14)
 function plate(unit,scale){
  gl.activeTexture(gl.TEXTURE0+unit)
  const width=w/scale,height=h/scale
  const frame=gl.createFramebuffer()
  gl.bindFramebuffer(gl.FRAMEBUFFER,frame)
  const image=gl.createTexture()
  gl.bindTexture(gl.TEXTURE_2D,image)
  gl.texImage2D(gl.TEXTURE_2D,0,gl.RGBA8,width,height,0,gl.RGBA,gl.UNSIGNED_BYTE,null)
  gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_WRAP_S,gl.CLAMP_TO_EDGE)
  gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_WRAP_T,gl.CLAMP_TO_EDGE)
  gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MIN_FILTER,gl.LINEAR_MIPMAP_LINEAR)
  gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MAG_FILTER,gl.LINEAR)
  gl.framebufferTexture2D(gl.FRAMEBUFFER,gl.COLOR_ATTACHMENT0,gl.TEXTURE_2D,image,0)
  const depth=gl.createRenderbuffer()
  gl.bindRenderbuffer(gl.RENDERBUFFER,depth)
  gl.renderbufferStorage(gl.RENDERBUFFER,gl.DEPTH_COMPONENT24,width,height)
  gl.framebufferRenderbuffer(gl.FRAMEBUFFER,gl.DEPTH_ATTACHMENT,gl.RENDERBUFFER,depth)
  if(gl.checkFramebufferStatus(gl.FRAMEBUFFER)!==gl.FRAMEBUFFER_COMPLETE)throw Error('Plate')
  gl.bindFramebuffer(gl.FRAMEBUFFER,null)
  return {begin(){
   gl.bindFramebuffer(gl.FRAMEBUFFER,frame)
   gl.viewport(0,0,width,height)
   gl.clearColor(0,0,0,0)
   gl.clear(gl.COLOR_BUFFER_BIT|gl.DEPTH_BUFFER_BIT)
  },develop(){
   gl.bindFramebuffer(gl.FRAMEBUFFER,null)
   gl.activeTexture(gl.TEXTURE0+unit)
   gl.bindTexture(gl.TEXTURE_2D,image)
   gl.generateMipmap(gl.TEXTURE_2D)
   gl.viewport(0,0,w,h)
   check()
  }}
 }
 const mirror=plate(13,2),main=plate(14,1)
 function screen(spec){
  finish.use()
  const {camera,id,body,power,intact,signals}=spec
  const rear=camera[1][2]>0
  const {view,f}=frame(...camera,finish)
  function transform(m,v){return [0,1,2].map(i=>m[i]*v[0]+m[i+4]*v[1]+m[i+8]*v[2]+m[12+i])}
  for(let j=0;j<2;j++){
   const position=plans[id][rear?'rear':'front'][j]
   const [x,y,z]=transform(view,transform(body,position))
   const flux=rear?.193+.407*signals[0]:power
   gl.uniform4f(finish('source'+j),.5-.5*x*f/z,.5-.5*y*f*w/h/z,
     Math.min(.053,-.103*f/z),flux*intact[(rear?2:0)+j])
  }
  gl.uniform1f(finish('fog'),Math.min(.137,Math.hypot(...camera[1])*.013))
  gl.uniform1f(finish('reverseShot'),+rear)
  gl.disable(gl.DEPTH_TEST)
  gl.bindVertexArray(null)
  gl.drawArrays(gl.TRIANGLES,0,3)
  check()
 }
 Object.assign(globalThis,{backdrop,mirror,main,screenGrade:screen})
}
