// [FICTIONAL] Software test for the two occupied-window shaders. First run
// Godot --headless --script res://tests/interiors.gd -- --swatches.
// One quad covers the daylight bake, and one covers each of the 21 sashes.
// Keep the material functions intact. Only the engine bindings are supplied.
'use strict'
const fs=require('node:fs')
const {chromium}=require('playwright-core')
const path=require('node:path')
const assert=require('node:assert/strict')

const root='.work/occupied/'
const layouts=JSON.parse(fs.readFileSync(root+'layouts.json','utf8'))
const source=name=>fs.readFileSync(name,'utf8').replace(/^#include "res:\/\/(.+)".*$/gm,(_,p)=>source(p))
function shader(name) {
 const text=source('code/hamlet/'+name+'.gdshader')
 return text.replace(/^(shader_type|render_mode)[^\n]+/gm,'')
  .replace(/^(global |instance )?uniform ([^:;=\n]+)[^;\n]*;/gm,'uniform $2;')
  .replace(/^varying (flat )?/gm,'')
}
;(async()=>{
 assert.equal(layouts.length,21)
 const exe=path.resolve(process.env['ProgramFiles(x86)'],'Microsoft/Edge/Application/msedge.exe')
 const browser=await chromium.launch({headless:true,executablePath:exe,args:['--disable-gpu','--use-angle=swiftshader',
   '--disable-background-networking','--disable-sync','--no-first-run','--disable-features=msEdgeFirstRunExperience','--disable-extensions']})
 try {
  const page=await browser.newPage()
  await page.route('**/*',r=>r.abort())
  for (const name of ['paper0','paper1','paper2','paper3','paper4','stone','relief','fractures','courtyard','finishes']){
   const data=fs.readFileSync(root+name+'.rgba').toString('base64')
   await page.evaluate(({name,data})=>{
    globalThis.assets??={}
    globalThis.assets[name]=Uint8Array.fromBase64(data)
   },{name,data})
  }
  const result=await page.evaluate(({interior,sheet,layouts})=>{
   const w=160,h=160
   const canvas=document.createElement('canvas')
   canvas.width=w
   canvas.height=h
   const gl=canvas.getContext('webgl2',{antialias:false,premultipliedAlpha:false,preserveDrawingBuffer:true})
   if(!gl)throw Error('No software GL')
   const info=gl.getExtension('WEBGL_debug_renderer_info')
   const device=info&&gl.getParameter(info.UNMASKED_RENDERER_WEBGL)
   if(!device?.includes('SwiftShader')) throw Error('Need the software renderer')
   gl.disable(gl.DITHER)
   const check=()=>{const e=gl.getError(); if(e)throw Error('Software GL '+e)}
   const vs=`void main() {
    vec2 v=vec2((gl_VertexID<<1)&2,gl_VertexID&2);
    gl_Position=vec4(v*2.-1.,0.,1.);
   }`
   function compile(body){
    const program=gl.createProgram()
    for(const [type,text] of [[gl.VERTEX_SHADER,vs],[gl.FRAGMENT_SHADER,body]]) {
     const src=gl.createShader(type)
     gl.shaderSource(src,'#version 300 es\nprecision highp float;\nprecision highp int;\nprecision highp sampler2DArray;\nprecision highp sampler2D;\n'+text)
     gl.compileShader(src)
     if(!gl.getShaderParameter(src,gl.COMPILE_STATUS))throw Error(gl.getShaderInfoLog(src))
     gl.attachShader(program,src)
    }
    gl.linkProgram(program)
    if(!gl.getProgramParameter(program,gl.LINK_STATUS))throw Error(gl.getProgramInfoLog(program))
    gl.useProgram(program)
    return name=>gl.getUniformLocation(program,name)
   }
   function bind(at,key,n,file,size,srgb,wrap){
    const bytes=assets[file],z=bytes.length/(size*size*4)
    const target=z>1?gl.TEXTURE_2D_ARRAY:gl.TEXTURE_2D
    gl.uniform1i(at(key),n)
    gl.activeTexture(gl.TEXTURE0+n)
    gl.bindTexture(target,gl.createTexture())
    gl.texParameteri(target,gl.TEXTURE_WRAP_S,wrap?gl.REPEAT:gl.CLAMP_TO_EDGE)
    gl.texParameteri(target,gl.TEXTURE_WRAP_T,wrap?gl.REPEAT:gl.CLAMP_TO_EDGE)
    gl.texParameteri(target,gl.TEXTURE_MIN_FILTER,gl.LINEAR_MIPMAP_LINEAR)
    gl.texParameteri(target,gl.TEXTURE_MAG_FILTER,gl.LINEAR)
    const format=srgb?gl.SRGB8_ALPHA8:gl.RGBA8
    if(z>1)gl.texImage3D(target,0,format,size,size,z,0,gl.RGBA,gl.UNSIGNED_BYTE,bytes)
    else gl.texImage2D(target,0,format,size,size,0,gl.RGBA,gl.UNSIGNED_BYTE,bytes)
    gl.generateMipmap(target)
    check()
   }
   function stats(at,time,age,probe=0){
    gl.uniform2f(at('room_time'),time,age)
    gl.uniform1i(at('probe'),probe)
    gl.drawArrays(gl.TRIANGLES,0,3)
    const pix=new Uint8Array(w*h*4)
    gl.readPixels(0,0,w,h,gl.RGBA,gl.UNSIGNED_BYTE,pix)
    check()
    let alpha=0,empty=0,energy=0,squared=0,invalid=0
    for(let i=0;i<pix.length;i+=4){
     if(pix[i]===255&&pix[i+1]===0&&pix[i+2]===255&&pix[i+3]===255)invalid++
     const a=pix[i+3],brightness=(pix[i]+pix[i+1]+pix[i+2])/3
     alpha+=a
     empty+=a<=3
     energy+=brightness
     squared+=brightness*brightness
    }
    if(invalid)throw Error('Invalid shader result at '+invalid+' samples')
    const n=w*h,mean=energy/n
    return {mean,sd:Math.sqrt(Math.max(0,squared/n-mean*mean)),alpha:alpha/n,empty:empty/n}
   }
   const header=`
    const float TAU=6.283185307;
    const mat4 MODELVIEW_MATRIX=mat4(1.);
    const mat4 INV_VIEW_MATRIX=mat4(1.);
    vec2 UV,UV2;
    vec3 NORMAL,VERTEX,VIEW,ALBEDO,EMISSION;
    vec4 COLOR;
    float ROUGHNESS,SPECULAR,METALLIC,AO,ALPHA;
    uniform int probe;
    uniform vec2 tag;
    uniform bool oblique;
    out vec4 displayed;
   `
   const tail=`
    void main(){
     UV=gl_FragCoord.xy/vec2(160.);
     UV2=UV+tag;
     COLOR=vec4(.96,.91,.94,1.);
     NORMAL=vec3(0.,0.,1.);
     VIEW=normalize(oblique?vec3(.94,.0,.18):vec3(.65*(UV-.5),1.));
     VERTEX=vec3(UV-.5,-1.);
     ALPHA=1.;
     EMISSION=ALBEDO=vec3(0.);
     vertex();
     fragment();
     vec3 light=probe==1?ALBEDO:probe==2?NORMAL*.5+.5:probe==3?vec3(ROUGHNESS):EMISSION;
     displayed=vec4(light,ALPHA);
     if(any(isnan(displayed))||any(isinf(displayed))||abs(length(NORMAL)-1.)>.001||ROUGHNESS<.1||ROUGHNESS>1.||ALPHA<0.||ALPHA>1.)
      displayed=vec4(1.,0.,1.,1.);
    }
   `
   let at=compile(header+interior+tail)
   bind(at,'pigments',0,'stone',128,true,true)
   bind(at,'relief',1,'relief',128,false,true)
   bind(at,'stationery',2,'paper4',1024,true,false)
   const bakes=[]
   for(let k=0;k<4;k++){
    bind(at,'exposure',3,'paper'+k,1024,false,false)
    gl.uniform3fv(at('desk_light'),k<2?[1,.79,.53]:[.84,.92,1])
    gl.uniform2f(at('tag'),3,0)
    const daylight=stats(at,0,0),lamp=stats(at,1,0),soot=stats(at,1,1)
    const shaded=stats(at,0,0,1),surface=stats(at,0,0,2),wood=stats(at,0,0,3)
    gl.uniform2f(at('tag'),3,3)
    const enamel=stats(at,0,0,3)
    gl.uniform2f(at('tag'),3,4)
    const bulb=stats(at,0,0),bright=stats(at,1,0)
    gl.uniform2f(at('tag'),3,8)
    const sheet=stats(at,0,0,1)
    bakes.push({daylight,lamp,soot,shaded,surface,wood,enamel,bulb,bright,sheet})
   }
   at=compile(header+sheet+tail)
   bind(at,'fractures',0,'fractures',256,false,false)
   bind(at,'courtyard',1,'courtyard',128,true,true)
   bind(at,'finishes',2,'finishes',128,false,true)
   const panes=[]
   for(let i=0;i<layouts.length;i++){
    const [key,...tag]=layouts[i]
    gl.uniform4fv(at('frame_tag'),tag)
    gl.uniform1i(at('building_id'),i*11+3)
    gl.uniform1i(at('oblique'),0)
    gl.uniform1f(at('wetness'),0)
    const clear=stats(at,0,0),dusk=stats(at,1,0),broken=stats(at,0,.55),gone=stats(at,0,1)
    gl.uniform1i(at('oblique'),1)
    const side=stats(at,0,0)
    gl.uniform1i(at('oblique'),0)
    gl.uniform1f(at('wetness'),1)
    const wet=stats(at,0,0)
    panes.push({key,clear,dusk,broken,gone,side,wet})
   }
   return {device,bakes,panes,samples:(10*bakes.length+6*panes.length)*w*h}
  },{interior:shader('interior'),sheet:shader('sheet'),layouts})
  fs.writeFileSync(root+'check.json',JSON.stringify(result,null,2))
  for(const b of result.bakes){
   assert.ok(b.daylight.sd>1&&b.lamp.sd>1&&b.shaded.sd>1,'Daylight, lamp and occlusion must have shape')
   assert.ok(b.soot.mean<.38*b.lamp.mean,'Surface damage must attenuate interior light')
   assert.ok(b.sheet.sd>10&&b.sheet.mean>1,'Stationery atlas')
   assert.ok(b.wood.mean>b.enamel.mean+70,'Enamel must be smoother than timber')
   assert.ok(b.bright.mean>b.bulb.mean+35,'Night practical')
  }
  for(const p of result.panes){
   assert.ok(p.clear.empty===0&&p.clear.alpha>75&&p.clear.alpha<160,p.key+' clear depth')
   assert.ok(p.side.alpha>p.clear.alpha+18&&p.wet.alpha>p.clear.alpha,p.key+' reflection and wetness')
   assert.ok(p.dusk.alpha<p.clear.alpha-30&&p.dusk.mean<.13*p.clear.mean,p.key+' window after sunset')
   assert.ok(p.gone.empty>.36&&p.gone.empty>p.broken.empty,p.key+' lost panes')
  }
  console.log('PASS',result.device)
  console.log('PASS',result.bakes.length,'interior light sheets and',result.panes.length,'opening layouts across',result.samples,'software shader samples')
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
