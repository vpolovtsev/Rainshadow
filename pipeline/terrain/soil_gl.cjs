// [FICTIONAL] Studio rig for the real terrain and debris shader bodies.
// Inputs are exported with tests/banks.gd -- --swatches --materials.
'use strict'
const {chromium}=require('playwright-core')
const fs=require('node:fs')
const path=require('node:path')
const root='.work/soil/'
const plan=JSON.parse(fs.readFileSync(root+'plan.json','utf8'))
plan.focus=JSON.parse(fs.readFileSync(root+'focus.json','utf8'))
const read=name=>fs.readFileSync('code/terrain/'+name,'utf8')
const convert=s=>s
 .replace('#include "res://code/atmos/trajectory.gdshaderinc"',()=>fs.readFileSync('code/atmos/trajectory.gdshaderinc','utf8'))
 .replace(/#include "res:\/\/code\/terrain\/([^"]+)"/g,(_,name)=>read(name))
 .replace(/^(shader_type|render_mode)[^\n]+/gm,'')
 .replace(/^(global |instance )?uniform ([^:;=\n]+)[^;\n]*;/gm,'uniform $2;')
const source=convert(read('surface.gdshader'))
const chips=convert(fs.readFileSync('code/atmos/fragments.gdshader','utf8'))
const files={grit:'assets/units/column/enamel.png'}
for(const name of ['grass','dirt'])for(const sub of ['','-faces','-draw'])files[name+sub]=root+name+sub+'.raw'
for(const name of ['edits','positions','indices','shape'])files[name]=root+name+'.raw'
for(const name of ['spoil','forms','loam','survey','parcels'])files[name]='assets/terrain/'+name+'.bin'
for(const name of ['weathering',...Array.from({length:21},(_,i)=>['photos'+i,'detail'+i]).flat()])files[name]=root+name+'.rgba'

async function withRenderer(draw,work,big=false,assets={}){
 const resources={...files,...assets}
 const exe=path.resolve(process.env['ProgramFiles(x86)'],'Microsoft/Edge/Application/msedge.exe')
 const browser=await chromium.launch({headless:true,executablePath:exe,args:['--disable-gpu','--use-angle=swiftshader',
   '--disable-background-networking','--disable-sync','--no-first-run','--disable-features=msEdgeFirstRunExperience','--disable-extensions']})
 try {
  const page=await browser.newPage()
  // Intercept a private test origin. Never send a request to a real host.
  const base='https://soil.invalid/'
  await page.route('**/*',route=>{
   const url=route.request().url()
   if(url===base)return route.fulfill({status:200,contentType:'text/html',body:'<!doctype html><title>Terrain test</title>'})
   const key=url.slice(base.length)
   if(!url.startsWith(base)||!Object.hasOwn(resources,key))return route.abort()
   return route.fulfill({status:200,path:resources[key],contentType:'application/octet-stream'})
  })
  await page.goto(base)
  const device=await page.evaluate(prepare,{source,plan,draw,big})
  console.log(device)
  await work(page)
 }finally{await browser.close()}
}

async function prepare({source,plan,draw,big}){
 const canvas=document.createElement('canvas')
 canvas.width=Number.isInteger(big)?big:big?2560:(draw?1024:16)
 canvas.height=Number.isInteger(big)?big*5/8:big?1600:(draw?640:16)
 const gl=canvas.getContext('webgl2',{antialias:false,premultipliedAlpha:false,preserveDrawingBuffer:true})
 if(!gl)throw Error('No GL software device')
 const info=gl.getExtension('WEBGL_debug_renderer_info')
 const device=info&&gl.getParameter(info.UNMASKED_RENDERER_WEBGL)
 if(!device?.includes('SwiftShader'))throw Error('This check requires software rendering')
 const get=async key=>{
  const result=await fetch('/'+key)
  if(!result.ok)throw Error(key+' missing')
  return result.arrayBuffer()
 }
 const check=()=>{const e=gl.getError(); if(e)throw Error('Software GL '+e)}
 const prefix=`#version 300 es
 precision highp float;
 precision highp int;
 precision highp sampler2DArray;
 precision highp sampler2D;
 const float PI=3.14159265359;
 const float TAU=6.28318530718;
 `
 function link(vs,fs,outputs=[]){
  const program=gl.createProgram()
  for(const [type,text] of [[gl.VERTEX_SHADER,vs],[gl.FRAGMENT_SHADER,fs]]) {
   const src=gl.createShader(type)
   gl.shaderSource(src,prefix+text)
   gl.compileShader(src)
   if(!gl.getShaderParameter(src,gl.COMPILE_STATUS))throw Error(gl.getShaderInfoLog(src))
   gl.attachShader(program,src)
  }
  if(outputs.length)gl.transformFeedbackVaryings(program,outputs,gl.INTERLEAVED_ATTRIBS)
  gl.linkProgram(program)
  if(!gl.getProgramParameter(program,gl.LINK_STATUS))throw Error(gl.getProgramInfoLog(program))
  return program
 }
 const uniforms=source.slice(0,source.indexOf('void vertex()'))
 const vertex=source.slice(source.indexOf('void vertex()'),source.indexOf('struct Layer'))
 const fragment=source.slice(source.indexOf('struct Layer'))
 const transform=uniforms.replace(/^varying /gm,'out ')+`
 vec3 VERTEX;
 mat4 MODEL_MATRIX;
 layout(location=0) in vec3 position;
 layout(location=1) in vec3 tile;
 layout(location=2) in vec4 probe;
 uniform bool query;
 uniform mat4 camera;
 out vec4 world;
 `+vertex+`
 void main(){
  if(query){
   vec3 m=rs_damage(probe.xy);
   world=vec4(m.x,textureLod(rs_mounds,probe.xy*.125,0.).r-.5,0.,0.);
   gl_Position=vec4(0.,0.,0.,1.);
  }else{
   MODEL_MATRIX=mat4(tile.z);
   VERTEX=vec3(tile.x,0.,tile.y)+position*tile.z;
   vertex();
   world=vec4(ground,soil_grade.w);
   gl_Position=camera*vec4(ground,1.);
  }
  gl_PointSize=1.;
 }`
 const lighting=`
 uniform sampler2D depth_test;
 uniform mat4 light_view;
 uniform bool only_shadow;
 uniform vec3 sun;
 out vec4 frame;
 float visible_sun(vec3 place,vec3 n) {
    vec3 p=(light_view*vec4(place,1.)).xyz*.5+.5;
    if(max(abs(p.x-.5),abs(p.y-.5))>.498)return 1.;
    float delta=(.58+.84*(1.-max(dot(n,sun),0.)))/2304.;
    float reach=0.;
    for(int i=-1;i<=1;i++){
     for(int j=-1;j<=1;j++){
      vec2 at=p.xy+vec2(float(i),float(j))*(.91/2304.);
      float z=texture(depth_test,at).r;
      reach+=smoothstep(-.00024,.00012,z+delta*.41-p.z);
     }
    }
    return reach/9.;
 }
 vec4 illuminate(vec3 place,vec3 eye,vec3 n,vec3 base,float specular,float rough,float ao) {
    vec3 direction=normalize(eye-place);
    float shadow=visible_sun(place,n);
    float ndotl=max(dot(n,sun),0.);
    float spec=pow(max(dot(n,normalize(direction+sun)),0.),mix(114.,11.,rough))*specular;
    vec3 ambient=vec3(.421,.557,.685)*(.67+.33*n.y)*ao;
    vec3 direct=vec3(2.06,1.827,1.538)*ndotl;
    vec3 linear=base*(ambient+direct*shadow)+.13*spec*shadow;
    vec4 color=vec4(pow(max(linear,vec3(0.)),vec3(1./2.2)),1.);
    if(any(isinf(color))||any(isnan(color)))color=vec4(1.,0.,1.,1.);
    return color;
 }
 `
 const output=uniforms.replace(/^varying /gm,'in ')+`
 const mat4 VIEW_MATRIX=mat4(1.);
 vec3 NORMAL,ALBEDO;
 float ROUGHNESS,AO,SPECULAR;
 `+fragment+lighting+`
 void main(){
  if(only_shadow)return;
  fragment();
  frame=illuminate(ground,observer,NORMAL,ALBEDO,SPECULAR,ROUGHNESS,AO);
 }`
 const pass=link(transform,output,['world'])
 gl.useProgram(pass)
 const u=k=>gl.getUniformLocation(pass,k)
 const set=(k,value)=>gl.uniform1i(u(k),value)
 const f=(k,value)=>gl.uniform1f(u(k),value)
 const cfg=v=>{
  gl.uniform3fv(u('observer'),v.eye)
  f('density',v.density)
  set('quality',v.mode)
 }
 const buffer=(target,content,mode=gl.STATIC_DRAW)=>{
  const bin=gl.createBuffer()
  gl.bindBuffer(target,bin)
  gl.bufferData(target,content,mode)
  return bin
 }
 const attribute=(i,size,values,divisor=0)=>{
  const bin=buffer(gl.ARRAY_BUFFER,values)
  gl.enableVertexAttribArray(i)
  gl.vertexAttribPointer(i,size,gl.FLOAT,false,0,0)
  gl.vertexAttribDivisor(i,divisor)
  return bin
 }
 const pos=new Float32Array(await get('positions'))
 const idx=new Uint32Array(await get('indices'))
 if(pos.length!==4225*3||pos[0]!==.5||idx.length!==24576)throw Error('Regenerate the 64 by 64 plane')
 const refs=new Float32Array(await get('shape'))
 const grid=gl.createVertexArray()
 gl.bindVertexArray(grid)
 attribute(0,3,pos)
 const table=attribute(1,3,3*4*2048,1)
 buffer(gl.ELEMENT_ARRAY_BUFFER,idx)
 const samples=gl.createVertexArray()
 gl.bindVertexArray(samples)
 attribute(2,4,refs)
 const useTiles=tiles=>{
  gl.bindVertexArray(grid)
  gl.bindBuffer(gl.ARRAY_BUFFER,table)
  gl.bufferSubData(gl.ARRAY_BUFFER,0,new Float32Array(tiles.flat()))
 }
 const slots=['rs_network','rs_earthworks','rs_mounds','rs_forms','rs_elevation','rs_cover',
  'rut_index','rut_pages','photos','detail','rut_grain','spoil_slope','survey','weathering','shelter','mosaic']
 const texture=(key,side,format,mode,kind,bytes,options={})=>{
  const idx=slots.indexOf(key)
  if(idx<0)throw Error('No slot '+key)
  const target=options.layers?gl.TEXTURE_2D_ARRAY:gl.TEXTURE_2D
  set(key,idx)
  gl.activeTexture(gl.TEXTURE0+idx)
  gl.bindTexture(target,gl.createTexture())
  for(const edge of [gl.TEXTURE_WRAP_S,gl.TEXTURE_WRAP_T])
   gl.texParameteri(target,edge,options.wrap?gl.REPEAT:gl.CLAMP_TO_EDGE)
  gl.texParameteri(target,gl.TEXTURE_MIN_FILTER,options.nearest?gl.NEAREST:options.mips?gl.LINEAR_MIPMAP_LINEAR:gl.LINEAR)
  gl.texParameteri(target,gl.TEXTURE_MAG_FILTER,options.nearest?gl.NEAREST:gl.LINEAR)
  if(options.layers)gl.texImage3D(target,0,format,side,side,options.layers,0,mode,kind,bytes)
  else gl.texImage2D(target,0,format,side,options.height||side,0,mode,kind,bytes)
  if(options.mips&&!options.layers)gl.generateMipmap(target)
  check()
 }
 gl.pixelStorei(gl.UNPACK_ALIGNMENT,1)
 const edits=new Float32Array(await get('edits'))
 texture('rs_network',256,gl.RGBA32F,gl.RGBA,gl.FLOAT,null,{nearest:true,height:16})
 texture('rs_earthworks',256,gl.RGBA32F,gl.RGBA,gl.FLOAT,edits,{nearest:true,height:edits.length/1024})
 texture('rs_forms',1024,gl.RGBA16F,gl.RGBA,gl.HALF_FLOAT,new Uint16Array(await get('forms')))
 texture('rs_mounds',512,gl.RG8,gl.RG,gl.UNSIGNED_BYTE,new Uint8Array(await get('spoil')),{wrap:true})
 for(const key of slots.slice(4))texture(key,1,gl.RGBA8,gl.RGBA,gl.UNSIGNED_BYTE,null,
  {layers:['photos','detail','rut_pages'].includes(key)?1:0})
 set('rs_region',1)
 f('field_span',2048)
 f('forest_edge',1014)
 gl.uniform2f(u('freight_yard'),289.,-304.)
 gl.uniform3f(u('sun'),.58,.58,.572713)
 gl.uniformMatrix4fv(u('camera'),false,new Float32Array([1,0,0,0,0,1,0,0,0,0,1,0,0,0,0,1]))
 check()
 globalThis.lab={gl,pass,link,lighting,idx,refs,set,f,u,check,cfg,plan,samples,grid,buffer,useTiles,get,texture,canvas}
 return device
}

// Set up the same two meshes and shared motion function as the game.
async function debris({source}){
 const {gl,check,link,pass,lighting,get,set,texture,buffer}=globalThis.lab
 const uniforms=source.slice(0,source.indexOf('void vertex()'))
 const start=source.indexOf('void vertex()')
 const end=source.indexOf('\n}',start)+2
 const vertex=source.slice(start,end)
 const fragment=source.slice(end)
 const vs=uniforms.replace(/^varying /gm,'out ')+`
 layout(location=0) in vec3 point;
 layout(location=1) in vec3 shape;
 layout(location=2) in vec2 uv;
 layout(location=3) in vec2 tags;
 layout(location=4) in mat4 MODEL_MATRIX;
 layout(location=8) in vec4 pigment;
 layout(location=9) in vec4 INSTANCE_CUSTOM;
 out vec4 COLOR;
 out vec2 UV,UV2;
 out vec3 world_pos;
 vec3 NORMAL,VERTEX;
 int INSTANCE_ID;
 uniform mat4 camera;
 uniform vec3 observer;
 const mat4 VIEW_MATRIX=mat4(1.);
 #define CAMERA_POSITION_WORLD observer
 `+vertex+`
 void main() {
    VERTEX=point;
    NORMAL=shape;
    UV=uv;
    UV2=tags;
    COLOR=pigment;
    INSTANCE_ID=gl_InstanceID;
    vertex();
    world_pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    gl_Position=camera*vec4(world_pos,1.);
 }`
 const fs=uniforms.replace(/^varying /gm,'in ')+`
 const mat4 VIEW_MATRIX=mat4(1.);
 in vec4 COLOR;
 in vec2 UV,UV2;
 in vec3 world_pos;
 uniform vec3 observer;
 vec3 ALBEDO,NORMAL,VIEW,VERTEX;
 float ROUGHNESS,AO,SPECULAR;
 `+fragment+lighting+`
 void main() {
    if(only_shadow)return;
    VERTEX=world_pos;
    VIEW=normalize(observer-world_pos);
    AO=1.;
    fragment();
    frame=illuminate(world_pos,observer,NORMAL,ALBEDO,SPECULAR,ROUGHNESS,AO);
 }`
 const program=link(vs,fs)
 const u=k=>gl.getUniformLocation(program,k)
 gl.useProgram(program)
 gl.uniform1i(u('soil'),1)
 gl.uniform1i(u('heights'),11)
 gl.uniform1i(u('deposits'),8)
 gl.uniform1i(u('surface_map'),6)
 gl.uniform1i(u('depth_test'),10)
 const surfaces={}
 for(const name of ['dirt','grass']){
  const arr=gl.createVertexArray()
  gl.bindVertexArray(arr)
  const data=await get(name),indices=await get(name+'-faces'),copies=await get(name+'-draw')
  buffer(gl.ELEMENT_ARRAY_BUFFER,indices)
  buffer(gl.ARRAY_BUFFER,data)
  for(const [index,n,skip] of [[0,3,0],[1,3,3],[2,2,6],[3,2,8]]){
   gl.enableVertexAttribArray(index)
   gl.vertexAttribPointer(index,n,gl.FLOAT,false,40,skip*4)
  }
  buffer(gl.ARRAY_BUFFER,copies)
  for(let i=0;i<6;i++){
   gl.enableVertexAttribArray(i+4)
   gl.vertexAttribPointer(i+4,4,gl.FLOAT,false,96,i*16)
   gl.vertexAttribDivisor(i+4,1)
  }
  surfaces[name]={arr,count:indices.byteLength/4,instances:copies.byteLength/96}
 }
 gl.useProgram(pass)
 const powder=await createImageBitmap(new Blob([await get('grit')],{type:'image/png'}),{colorSpaceConversion:'none',premultiplyAlpha:'none'})
 const off=new OffscreenCanvas(powder.width,powder.height)
 const c=off.getContext('2d')
 c.drawImage(powder,0,0)
 const raw=c.getImageData(0,0,powder.width,powder.height).data
 if(powder.width!==powder.height)throw Error('Square powder atlas expected')
 texture('rut_index',powder.width,gl.RGBA8,gl.RGBA,gl.UNSIGNED_BYTE,new Uint8Array(raw.buffer),{wrap:true,mips:true})
 // This quiet cut has neither a forest mask nor live wheel marks.
 set('rut_grain',14)
 set('rut_index',14)
 set('depth_test',10)
 gl.activeTexture(gl.TEXTURE10)
 const depth=gl.createTexture()
 gl.bindTexture(gl.TEXTURE_2D,depth)
 gl.texImage2D(gl.TEXTURE_2D,0,gl.DEPTH_COMPONENT24,2304,2304,0,gl.DEPTH_COMPONENT,gl.UNSIGNED_INT,null)
 for(const edge of [gl.TEXTURE_WRAP_S,gl.TEXTURE_WRAP_T])gl.texParameteri(gl.TEXTURE_2D,edge,gl.CLAMP_TO_EDGE)
 gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MIN_FILTER,gl.NEAREST)
 gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MAG_FILTER,gl.NEAREST)
 const shadow=gl.createFramebuffer()
 gl.bindFramebuffer(gl.FRAMEBUFFER,shadow)
 gl.framebufferTexture2D(gl.FRAMEBUFFER,gl.DEPTH_ATTACHMENT,gl.TEXTURE_2D,depth,0)
 gl.drawBuffers([gl.NONE])
 gl.readBuffer(gl.NONE)
 if(gl.checkFramebufferStatus(gl.FRAMEBUFFER)!==gl.FRAMEBUFFER_COMPLETE)throw Error('Depth framebuffer')
 gl.bindFramebuffer(gl.FRAMEBUFFER,null)
 gl.bindTexture(gl.TEXTURE_2D,null)
 check()
 Object.assign(globalThis.lab,{chips:{program,u,surfaces},depth,shadow})
}

// [FICTIONAL] Material evidence only. The model and surface functions are
// the game shaders, lit by a single studio sun here. No engine sky or GI.
async function loadMaterials(page){
 await page.evaluate(async()=>{
  const {gl,set,get,texture,check}=globalThis.lab
  for(const [key,file] of [['rs_cover','parcels'],['spoil_slope','loam'],['survey','survey'],['weathering','weathering']]){
   const img=new Uint8Array(await get(file))
   texture(key,2048,gl.RGBA8,gl.RGBA,gl.UNSIGNED_BYTE,img,{wrap:true,mips:true})
  }
  for(const key of ['photos','detail']){
   const slot=gl.TEXTURE_2D_ARRAY
   texture(key,1024,key==='photos'?gl.SRGB8_ALPHA8:gl.RGBA8,gl.RGBA,gl.UNSIGNED_BYTE,null,{wrap:true,mips:true,layers:21})
   for(let i=0;i<21;i++){
    const bytes=new Uint8Array(await get(key+i))
    if(bytes.length!==4194304)throw Error('decode all packed surfaces')
    gl.texSubImage3D(slot,0,0,0,i,1024,1024,1,gl.RGBA,gl.UNSIGNED_BYTE,bytes)
   }
   gl.generateMipmap(slot)
   check()
  }
  set('rs_region',0)
  gl.enable(gl.DEPTH_TEST)
  gl.depthFunc(gl.LESS)
  gl.disable(gl.DITHER)
 })
 await page.evaluate(debris,{source:chips})
}
function shade({mode,eye,center,fov,time=2.,side=false,forest=null}){
 const {gl,cfg,plan,pass,shadow,depth,chips,grid,canvas,check,useTiles,idx,u}=globalThis.lab
 const v=side?plan.focus.view:plan.views[mode]
 const range=forest?18:9
 cfg({...v,eye})
 useTiles(v.tiles.filter(([x,z,s])=>Math.hypot(x-96,z+96)<range+s*.72))
 const n=v.tiles.filter(([x,z,s])=>Math.hypot(x-96,z+96)<range+s*.72).length
 function norm(a){const d=Math.hypot(...a);return a.map(v=>v/d)}
 const z=norm(eye.map((c,i)=>c-center[i]))
 const x=norm([z[2],0,-z[0]])
 const y=[z[1]*x[2],z[2]*x[0]-z[0]*x[2],-z[1]*x[0]]
 const dot=(v,p)=>v.reduce((s,c,i)=>s+c*p[i],0)
 const dy=1/Math.tan(fov*Math.PI/360),dx=dy*canvas.height/canvas.width
 const far=46,near=.06,a=(far+near)/(near-far),b=2*far*near/(near-far)
 const matrix=[]
 for(let i=0;i<3;i++)matrix.push(x[i]*dx,y[i]*dy,z[i]*a,-z[i])
 matrix.push(-dot(x,eye)*dx,-dot(y,eye)*dy,-a*dot(z,eye)+b,dot(z,eye))
 const sun=norm(forest?.sun||[.53,.59,-.66])
 const right=norm([sun[2],0,-sun[0]])
 const up=[sun[1]*right[2],sun[2]*right[0]-sun[0]*right[2],-sun[1]*right[0]]
 const light=[]
 const pivot=forest?center:[96.,.0,-96.]
 const span=forest?.span||7.6
 for(let i=0;i<3;i++)light.push(right[i]/span,up[i]/span,-sun[i]/25.,0.)
 light.push(-dot(right,pivot)/span,-dot(up,pivot)/span,dot(sun,pivot)/25.,1.)
 function uniforms(at,shadowed){
  gl.uniform3fv(at('observer'),eye)
  gl.uniform3fv(at('sun'),sun)
  gl.uniform1f(at('field_time'),time)
  gl.uniform1i(at('only_shadow'),shadowed?1:0)
  gl.uniformMatrix4fv(at('camera'),false,new Float32Array(shadowed?light:matrix))
  gl.uniformMatrix4fv(at('light_view'),false,new Float32Array(light))
 }
 gl.activeTexture(gl.TEXTURE10)
 for(const shadowed of [true,false]){
  gl.bindTexture(gl.TEXTURE_2D,shadowed?null:depth)
  gl.bindFramebuffer(gl.FRAMEBUFFER,shadowed?shadow:null)
  gl.viewport(0,0,shadowed?2304:canvas.width,shadowed?2304:canvas.height)
  if(shadowed){
   gl.enable(gl.POLYGON_OFFSET_FILL)
   gl.polygonOffset(1.64,2.)
  }else{
   gl.disable(gl.POLYGON_OFFSET_FILL)
   gl.clearColor(.14,.16,.18,1.)
  }
  gl.clear(gl.COLOR_BUFFER_BIT|gl.DEPTH_BUFFER_BIT)
  if(forest&&!shadowed)globalThis.stand.sky({x,y,z,dx,dy,forest})
  gl.useProgram(pass)
  gl.bindVertexArray(grid)
  uniforms(u,shadowed)
  gl.drawElementsInstanced(gl.TRIANGLES,idx.length,gl.UNSIGNED_INT,0,n)
  check()
  if(mode===2&&time>=0.){
   gl.useProgram(chips.program)
   uniforms(chips.u,shadowed)
   for(const [key,piece] of Object.entries(chips.surfaces)){
    gl.uniform1i(chips.u('turf'),key==='grass'?1:0)
    gl.bindVertexArray(piece.arr)
    gl.drawElementsInstanced(gl.TRIANGLES,piece.count,gl.UNSIGNED_INT,0,piece.instances)
    check()
   }
  }
  if(forest)globalThis.stand.draw({forest,shadowed,uniforms,x,y,z,eye,time})
  gl.activeTexture(gl.TEXTURE10)
 }
 gl.useProgram(pass)
 const raw=new Uint8Array(canvas.width*canvas.height*4)
 gl.readPixels(0,0,canvas.width,canvas.height,gl.RGBA,gl.UNSIGNED_BYTE,raw)
 check()
 let invalid=0,energy=0
 for(let a=0;a<raw.length;a+=4){
  if(raw[a]===255&&raw[a+1]===0&&raw[a+2]===255)invalid++
  energy+=raw[a]+raw[a+1]+raw[a+2]
 }
 if(invalid||energy/raw.length<7)throw Error('Invalid material proof, invalid pixels '+invalid)
 if(canvas.width===1024)return canvas.toDataURL('image/png')
 const proof=document.createElement('canvas')
 proof.width=1024
 proof.height=640
 const ctx=proof.getContext('2d')
 ctx.imageSmoothingQuality='high'
 ctx.drawImage(canvas,0,0,1024,640)
 return proof.toDataURL('image/png')
}


module.exports={withRenderer,loadMaterials,shade,plan,root}
