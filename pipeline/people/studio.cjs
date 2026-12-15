// [FICTIONAL] Offline studio for the imported portrait mesh and live skin shader.
// Angles in radians. Uses a CPU WebGL implementation, no player or window.
'use strict'
const fs=require('node:fs'),path=require('node:path')
const {chromium}=require('playwright-core')
const root='.work/people46/'
const read=(key)=>JSON.parse(fs.readFileSync(root+key+'.json','utf8'))
const geometry=read('geometry')
const texInfo=read('textures')

function shader(source) {
 const body=source.replace(/^(shader_type|render_mode).*$/gm,'')
  .replace(/^(global |instance )?uniform ([^:;=\n]+)[^;\n]*;/gm,'uniform $2;')
 const div=body.indexOf('void vertex()'),end=body.indexOf('\n}',div)+2
 if(div<0||end<2)throw Error('Missing vertex() in fabric shader')
 const common=body.slice(0,div)
 const v=common.replace(/^varying /gm,'out ')+body.slice(div,end)
 const f=common.replace(/^varying /gm,'in ')+body.slice(end)
 return {v,f}
}

async function review(jobs,{shaderFile='code/people/cloth.gdshader',width=720,height=640}={}) {
 const exe=path.resolve(process.env['ProgramFiles(x86)'],'Microsoft/Edge/Application/msedge.exe')
 const browser=await chromium.launch({headless:true,executablePath:exe,args:['--disable-gpu','--use-angle=swiftshader',
  '--disable-background-networking','--disable-sync','--no-first-run','--disable-features=msEdgeFirstRunExperience','--disable-extensions']})
 try {
  const page=await browser.newPage()
  await page.route('**/*',r=>r.abort())
  const stats=await page.evaluate(({v,f,width,height})=>{
   const canvas=document.createElement('canvas')
   canvas.width=width
   canvas.height=height
   const gl=canvas.getContext('webgl2',{antialias:false,preserveDrawingBuffer:true,premultipliedAlpha:false})
   if(!gl)throw Error('No software GL')
   const info=gl.getExtension('WEBGL_debug_renderer_info')
   const name=info&&gl.getParameter(info.UNMASKED_RENDERER_WEBGL)
   if(!name?.includes('SwiftShader'))throw Error('Software rendering required')
   const check=()=>{const e=gl.getError(); if(e)throw Error('GL '+e)}
   const base=`#version 300 es
precision highp float;
precision highp int;
precision highp sampler2D;
uniform vec3 sun,origin,eye,direction,U,V;
uniform float debug_mode;
uniform float perspective,aspect,pass_index,focal_dist,illumination;
uniform sampler2D shadow_map,street;
uniform float horizon,pan,softness,exposure_gain;
uniform vec3 light_warmth;
vec3 light_frame(vec3 p){
 vec3 a=normalize(cross(sun,vec3(.0,1.,.0)));
 vec3 b=cross(a,sun);
 return vec3(dot(p,a),dot(p,b),-.45*dot(p,sun))/.427;
}
`
   const vs=base+`
layout(location=0) in vec3 src_pos;
layout(location=1) in vec3 src_normal;
layout(location=2) in vec4 src_tan;
layout(location=3) in vec2 UV;
layout(location=4) in vec2 UV2;
layout(location=5) in vec4 COLOR;
layout(location=6) in ivec4 bone;
layout(location=7) in vec4 weight;
uniform mat4 bones[20];
uniform float animated;
out vec3 point,normal,tangent,bitangent;
out vec2 tex0,tex1;
out vec4 rgba;
mat3 MODEL_NORMAL_MATRIX=mat3(1.);
vec3 VERTEX,NORMAL;
`+v+`
void main(){
 if(pass_index>1.5){
  vec2 coord=vec2((gl_VertexID<<1)&2,gl_VertexID&2);
  gl_Position=vec4(coord*2.-1.,.99,1.);
  tex0=coord;
  return;
 }
 mat4 model=mat4(1.);
 if(animated>.5){
  model=weight.x*bones[bone.x]+weight.y*bones[bone.y]+weight.z*bones[bone.z]+weight.w*bones[bone.w];
 }
 VERTEX=(model*vec4(src_pos,1.)).xyz; NORMAL=normalize(mat3(model)*src_normal);
 vertex();
 point=VERTEX; normal=NORMAL; tangent=normalize(mat3(model)*src_tan.xyz);
 bitangent=cross(NORMAL,tangent)*src_tan.w;
 tex0=UV; tex1=UV2; rgba=COLOR;
 vec3 q=VERTEX-eye;
 float depth=dot(q,direction);
 gl_Position=pass_index<.5 ? vec4(light_frame(VERTEX-origin),1.) :
             vec4(dot(q,U)*perspective/aspect,dot(q,V)*perspective,depth*1.005-.121,depth);
}`
   const fs=base+`
in vec3 point,normal,tangent,bitangent;
in vec2 tex0,tex1;
in vec4 rgba;
out vec4 output_color;
#define UV tex0
#define UV2 tex1
#define COLOR rgba
vec3 VIEW,NORMAL,TANGENT,BINORMAL,VERTEX;
vec3 ALBEDO=vec3(.0),NORMAL_MAP=vec3(.5,.5,1.);
float NORMAL_MAP_DEPTH=1.,SSS_STRENGTH=.0,ROUGHNESS=.7,SPECULAR=.5,METALLIC=.0,RIM=.0,RIM_TINT=.0;
mat4 PROJECTION_MATRIX;
`+f+`
float shadow(vec3 p,float bias){
 vec3 s=light_frame(p-origin)*.5+.5;
 if(any(greaterThan(abs(s.xy-.5),vec2(.494))))return 1.;
 float w=.0;
 for(int j=-2;j<=2;j++)
 for(int k=-2;k<=2;k++){
  vec2 offset=vec2(float(j),float(k))*.00067;
  w+=step(s.z-bias,texture(shadow_map,s.xy+offset).r);
 }
 return w*.04;
}
vec3 tone_curve(vec3 p) {
 p=max(vec3(0.),p);
 vec3 c=clamp(p*(2.51*p+.03)/(p*(2.43*p+.59)+.14),vec3(.0),vec3(1.));
 return pow(c,vec3(1./2.2));
}
void main(){
 if(pass_index<.5){output_color=vec4(1.);return;}
 if(pass_index>1.5){
  vec2 uv=tex0*2.-1.;
  vec3 ray=normalize(direction+(uv.x*aspect*U+uv.y*V)/perspective);
  vec2 coord=vec2(.5+atan(ray.x,ray.z)*.15915494+pan,.5-asin(ray.y)*.31830989+horizon);
  vec3 sky=vec3(0.);
  for(int j=0;j<17;j++){
   float phi=float(j)*2.3999;
   vec2 offset=vec2(cos(phi),sin(phi)*2.)*.00312*softness*sqrt((float(j)+.5)/17.);
   sky+=textureLod(street,coord+offset,2.53+.49*softness).rgb*(1./17.);
  }
  sky*=vec3(1.,.985,.968)*exposure_gain;
  output_color=vec4(tone_curve(sky),1.); return;
 }
 vec3 N=normalize(normal);
 TANGENT=normalize(tangent);
 BINORMAL=normalize(bitangent);
 NORMAL=N; VIEW=normalize(eye-point);
 VERTEX=vec3(.0,.0,-focal_dist);
 PROJECTION_MATRIX=mat4(perspective);
 fragment();
 vec2 n2=vec2(NORMAL_MAP.x*2.-1.,1.-NORMAL_MAP.y*2.);
 vec3 bump=N*sqrt(max(.0,1.-dot(n2,n2)))+TANGENT*n2.x+BINORMAL*n2.y;
 N=normalize(mix(N,bump,NORMAL_MAP_DEPTH));
 if(dot(N,VIEW)<0.)N=normalize(N+VIEW*(-dot(N,VIEW)+.021));
 vec3 H=normalize(VIEW+sun);
 float nv=clamp(dot(N,VIEW),.012,1.);
 float nl=max(.0,dot(N,sun));
 float nh=max(.0,dot(N,H));
 float vh=max(.0,dot(VIEW,H));
 float occlusion=shadow(point,.00034+.00087*(1.-nl));
 float a=max(.014,ROUGHNESS*ROUGHNESS),a2=a*a;
 float q=nh*nh*(a2-1.)+1.;
 float D=a2/(3.141593*q*q);
 float G=.5/max(.001,nl*sqrt(nv*nv*(1.-a2)+a2)+nv*sqrt(nl*nl*(1.-a2)+a2));
 vec3 F0=mix(vec3(.16*SPECULAR*SPECULAR),ALBEDO,METALLIC);
 vec3 F=mix(F0,vec3(1.),pow(1.-vh,5.));
 vec3 bounce=mix(vec3(.258,.204,.153),vec3(.369,.454,.62),N.y*.5+.5);
 vec3 key=illumination*light_warmth*vec3(1.93,1.732,1.547);
 vec3 lambert=ALBEDO*(1.-METALLIC);
 float wrap=SSS_STRENGTH*.26;
 vec3 through=SSS_STRENGTH*vec3(.08,.025,.014)*(.3+.7*nl);
 vec3 rgb=lambert*(bounce+key*occlusion*(nl+wrap)/(1.+wrap)+through);
 rgb+=D*G*F*key*3.141593*nl*occlusion;
 rgb+=bounce*mix(F0,vec3(.33),pow(1.-nv,5.))*(1.-.61*ROUGHNESS);
 rgb+=pow(1.-nv,3.)*RIM*ALBEDO;
 output_color=vec4(tone_curve(rgb),1.);
 if(debug_mode>.5)output_color=vec4(tone_curve(ALBEDO),1.);
 if(debug_mode>1.5)output_color=vec4(normalize(normal)*.5+.5,1.);
 if(debug_mode>2.5)output_color=vec4(N*.5+.5,1.);
 if(debug_mode>3.5)output_color=vec4(vec3(occlusion),1.);
 if(debug_mode>4.5)output_color=vec4(vec3(nl),1.);
 if(debug_mode>5.5)output_color=vec4(vec3(ROUGHNESS),1.);
 if(debug_mode>6.5)output_color=UV.x>1.1 ? vec4(.2,1.,.2,1.) : vec4(.36,.17,.17,1.);
}`
   const program=gl.createProgram()
   for(const [id,text] of [[gl.VERTEX_SHADER,vs],[gl.FRAGMENT_SHADER,fs]]){
    const obj=gl.createShader(id)
    gl.shaderSource(obj,text);gl.compileShader(obj)
    if(!gl.getShaderParameter(obj,gl.COMPILE_STATUS))throw Error(gl.getShaderInfoLog(obj))
    gl.attachShader(program,obj)
   }
   gl.linkProgram(program)
   if(!gl.getProgramParameter(program,gl.LINK_STATUS))throw Error(gl.getProgramInfoLog(program))
   gl.useProgram(program)
   gl.disable(gl.DITHER)
   gl.enable(gl.DEPTH_TEST)
   gl.depthFunc(gl.LEQUAL)
   const variables=new Map()
   const uniform=(key,...args)=>{
    if(!variables.has(key))variables.set(key,gl.getUniformLocation(program,key))
    const slot=variables.get(key)
    gl['uniform'+args.length+'f'](slot,...args)
   }
   const bank={}
   const slot=(tex,tag,unit)=>{
    gl.activeTexture(gl.TEXTURE0+unit)
    gl.bindTexture(gl.TEXTURE_2D,tex)
    gl.uniform1i(gl.getUniformLocation(program,tag),unit)
   }
   const create=(filter=gl.NEAREST)=>{
    const target=gl.TEXTURE_2D
    const obj=gl.createTexture()
    gl.bindTexture(target,obj)
    gl.texParameteri(target,gl.TEXTURE_MIN_FILTER,filter)
    gl.texParameteri(target,gl.TEXTURE_MAG_FILTER,gl.LINEAR_MIPMAP_LINEAR===filter?gl.LINEAR:filter)
    gl.texParameteri(target,gl.TEXTURE_WRAP_S,gl.CLAMP_TO_EDGE)
    gl.texParameteri(target,gl.TEXTURE_WRAP_T,gl.CLAMP_TO_EDGE)
    return obj
   }
   const atlas=gl.createFramebuffer()
   const size=1536
   const light=create()
   gl.texImage2D(gl.TEXTURE_2D,0,gl.DEPTH_COMPONENT24,size,size,0,gl.DEPTH_COMPONENT,gl.UNSIGNED_INT,null)
   gl.bindFramebuffer(gl.FRAMEBUFFER,atlas)
   gl.framebufferTexture2D(gl.FRAMEBUFFER,gl.DEPTH_ATTACHMENT,gl.TEXTURE_2D,light,0)
   gl.drawBuffers([gl.NONE])
   gl.readBuffer(gl.NONE)
   if(gl.checkFramebufferStatus(gl.FRAMEBUFFER)!==gl.FRAMEBUFFER_COMPLETE)throw Error('Shadow depth attachment')
   gl.bindFramebuffer(gl.FRAMEBUFFER,null)
   const targets={}
   window.addMaterial=({id,info,raw})=>{
    const obj=create(gl.LINEAR_MIPMAP_LINEAR)
    gl.texImage2D(gl.TEXTURE_2D,0,info.srgb?gl.SRGB8_ALPHA8:gl.RGBA8,info.width,info.height,0,
      gl.RGBA,gl.UNSIGNED_BYTE,Uint8Array.fromBase64(raw))
    gl.generateMipmap(gl.TEXTURE_2D)
    bank[id]=obj
    check()
   }
   window.addStreet=async raw=>{
    const bmp=await createImageBitmap(new Blob([Uint8Array.fromBase64(raw)],{type:'image/jpeg'}))
    bank.street=create(gl.LINEAR_MIPMAP_LINEAR)
    gl.texImage2D(gl.TEXTURE_2D,0,gl.SRGB8_ALPHA8,gl.RGBA,gl.UNSIGNED_BYTE,bmp)
    gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_WRAP_S,gl.REPEAT)
    gl.generateMipmap(gl.TEXTURE_2D)
    check()
   }
   window.addActor=({id,info,raw})=>{
    const vao=gl.createVertexArray()
    const buffer=Uint8Array.fromBase64(raw)
    gl.bindVertexArray(vao)
    for(const [n,[start,count]] of info.layout.entries()){
     const target=n===6?gl.ELEMENT_ARRAY_BUFFER:gl.ARRAY_BUFFER
     gl.bindBuffer(target,gl.createBuffer())
     gl.bufferData(target,buffer.subarray(start,start+count),gl.STATIC_DRAW)
     if(n===7||n===8){
      gl.enableVertexAttribArray(n-1)
      if(n===7)gl.vertexAttribIPointer(6,4,gl.INT,0,0)
      else gl.vertexAttribPointer(7,4,gl.FLOAT,false,0,0)
     }else if(n<6){
      gl.enableVertexAttribArray(n)
      gl.vertexAttribPointer(n,[3,3,4,2,2,4][n],gl.FLOAT,false,0,0)
     }
    }
    targets[id]={vao,info}
    check()
   }
   const unit=a=>a.map(x=>x/Math.hypot(...a))
   const delta=(a,b)=>a.map((x,i)=>x-b[i])
   const move=(a,b,s)=>a.map((x,i)=>x+s*b[i])
   const cross=([a,b,c],[x,y,z])=>[b*z-c*y,c*x-a*z,a*y-b*x]
   const baseIris=[[.33,.41,.44],[.32,.207,.14],[.41,.29,.166],[.32,.239,.172],[.32,.384,.309]]
   window.expose=({id=0,pilot=0,az=.12,el=.029,target=[.0,-.028,-.005],distance=.965,span=.318,
                sun=[-.63,.84,-.5],time=1.33,cadence=[.3,.092,1.],page=0,wetness=0,iris=baseIris[id%5],
                lightPower=1.,extras={},mask=false,eye,bind,dye=[1.,1.,1.],outdoor=false,pan=.4,horizon=0.,softness=1.,exposure_gain=.86,light_warmth=[1,1,1]})=>{
    const {vao,info}=targets[pilot]
    const aim=move(eye||info.eye,target,1.)
    const loc=move(aim,[Math.sin(az)*Math.cos(el),Math.sin(el),-Math.cos(az)*Math.cos(el)],distance)
    const dir=unit(delta(aim,loc)),U=unit(cross(dir,[0,1,0])),V=cross(U,dir)
    uniform('effort',0);uniform('debug_mode',0)
    uniform('U',...U);uniform('V',...V);uniform('eye',...loc);uniform('direction',...dir)
    uniform('sun',...unit(sun));uniform('origin',...(eye||info.eye))
    uniform('perspective',2*distance/span);uniform('aspect',width/height)
    uniform('focal_dist',distance);uniform('illumination',lightPower)
    uniform('animated',bind?1:0)
    if(bind)gl.uniformMatrix4fv(gl.getUniformLocation(program,'bones[0]'),false,new Float32Array(bind))
    uniform('pan',pan);uniform('horizon',horizon);uniform('softness',softness)
    uniform('exposure_gain',exposure_gain);uniform('light_warmth',...light_warmth)
    uniform('water_marks',0,0,-100,-100)
    uniform('portrait',id);uniform('field_time',time);uniform('cadence',...cadence)
    uniform('wetness',wetness);uniform('page_focus',page)
    uniform('head_frame',0,0,0,1);uniform('tint_glass',0);uniform('dye',...dye);uniform('iris_dye',...iris)
    for(const [key,val] of Object.entries(extras))uniform(key,...(Array.isArray(val)?val:[val]))
    if(mask)uniform('debug_mode',7)
    for(const [n,tag] of ['print_map','fibres','finish','portraits','skin_map'].entries()){
     const key=['cloth_'+pilot,'fibre','finish','portraits','skin'][n]
     slot(bank[key],tag,n)
    }
    gl.bindVertexArray(vao)
    slot(bank.street||bank.skin,'street',6)
    slot(bank.skin,'shadow_map',5)
    gl.bindFramebuffer(gl.FRAMEBUFFER,atlas)
    gl.viewport(0,0,size,size)
    gl.clear(gl.DEPTH_BUFFER_BIT)
    uniform('pass_index',0)
    gl.drawElements(gl.TRIANGLES,info.index_count,gl.UNSIGNED_INT,0)
    gl.bindFramebuffer(gl.FRAMEBUFFER,null)
    gl.viewport(0,0,width,height)
    gl.clearColor(.265,.277,.218,1)
    gl.clear(gl.COLOR_BUFFER_BIT|gl.DEPTH_BUFFER_BIT)
    slot(light,'shadow_map',5)
    if(outdoor){
     gl.disable(gl.DEPTH_TEST)
     uniform('pass_index',2)
     gl.drawArrays(gl.TRIANGLES,0,3)
     gl.enable(gl.DEPTH_TEST)
    }
    uniform('pass_index',1)
    gl.drawElements(gl.TRIANGLES,info.index_count,gl.UNSIGNED_INT,0)
    check()
    if(mask){
     // Count visible dome pixels after the real vertex deformation and depth test.
     const px=new Uint8Array(width*height*4)
     gl.readPixels(0,0,width,height,gl.RGBA,gl.UNSIGNED_BYTE,px)
     check()
     let iris=0,skin=0
     for(let k=0;k<px.length;k+=4){
      if(px[k+1]>200)iris++
      if(px[k]>80&&px[k+1]<50)skin++
     }
     return {iris,skin}
    }
    return canvas.toDataURL().split(',')[1]
   }
   return name
  },{...shader(fs.readFileSync(shaderFile,'utf8')),width,height})
  console.log(stats)
  const people=[...new Set(jobs.map(job=>job.pilot||0))]
  for(const id of ['portraits','skin','finish','fibre',...people.map(k=>'cloth_'+k)])
   await page.evaluate(input=>window.addMaterial(input),{id,info:texInfo[id],raw:fs.readFileSync(root+id+'.tex','base64')})
  if(jobs.some(job=>job.outdoor))await page.evaluate(raw=>window.addStreet(raw),fs.readFileSync('.work/cards/glass/sky.jpg','base64'))
  for(const id of people)
   await page.evaluate(input=>window.addActor(input),{id,info:geometry[id],raw:fs.readFileSync(root+'crew'+id+'.bin','base64')})
  const measures=[]
  for(const job of jobs){
   const png=await page.evaluate(input=>window.expose(input),job)
   if(job.mask){measures.push(png);continue}
   fs.writeFileSync(root+job.name+'.png',Buffer.from(png,'base64'))
   console.log('Frame',job.name)
  }
  return measures
 } finally { await browser.close() }
}
if(require.main===module){
 const {jobs,options}=read(process.argv[2]||'look')
 review(jobs,options).catch(e=>{console.error(e);process.exitCode=1})
}
module.exports={review}
