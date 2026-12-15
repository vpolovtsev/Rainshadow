// [FICTIONAL] Compare the actual shader include, every packed light
// and the release coordinates written by headless tests/glass.gd.
const fs=require('node:fs')
const {chromium}=require('playwright-core')
const path=require('node:path')
const assert=require('node:assert/strict')

const fixture=JSON.parse(fs.readFileSync(path.resolve('.work/registered-panes.json'),'utf8'))
const sheet=fs.readFileSync(path.resolve('code/hamlet/glass.gdshaderinc'),'utf8')
const start=sheet.indexOf("int glass_address")
const functions=sheet.slice(start).replace('return vec4(missing,stamp.gb*crack,(stamp.a-.5)*crack);',
 'if(probe==1) return vec4(cell,tile/15.,severity); return vec4(missing,stamp.gb*crack,(stamp.a-.5)*crack);')
;(async()=>{
 const exe=path.resolve(process.env['ProgramFiles(x86)'],'Microsoft/Edge/Application/msedge.exe')
 const browser=await chromium.launch({headless:true,executablePath:exe,args:['--disable-gpu','--use-angle=swiftshader',
   '--disable-background-networking','--disable-sync','--no-first-run','--disable-features=msEdgeFirstRunExperience','--disable-extensions']})
 try{
  const page=await browser.newPage()
  await page.route('**/*',r=>r.abort())
  const result=await page.evaluate(({code,fixture})=>{
   const w=128,h=Math.ceil(fixture.length/w)
   const canvas=document.createElement('canvas')
   canvas.width=w
   canvas.height=h
   const gl=canvas.getContext('webgl2',{antialias:false,premultipliedAlpha:false,preserveDrawingBuffer:true})
   if(!gl)throw new Error('Software rendering is unavailable')
   const info=gl.getExtension('WEBGL_debug_renderer_info')
   const device=info&&gl.getParameter(info.UNMASKED_RENDERER_WEBGL)
   if(!device?.includes('SwiftShader'))throw new Error('This test requires a software renderer')
   const program=gl.createProgram()
   const stage=(type,src)=>{
    const shader=gl.createShader(type)
    gl.shaderSource(shader,'#version 300 es\nprecision highp float;\nprecision highp int;\nprecision highp sampler2DArray;\nprecision highp sampler2D;\n'+src)
    gl.compileShader(shader)
    if(!gl.getShaderParameter(shader,gl.COMPILE_STATUS))throw new Error(gl.getShaderInfoLog(shader))
    gl.attachShader(program,shader)
   }

   stage(gl.VERTEX_SHADER,`
    void main(){
     vec2 at=vec2(gl_VertexID==1?3.:-1.,gl_VertexID==2?3.:-1.);
     gl_Position=vec4(at,.0,1.);
    }`)
   stage(gl.FRAGMENT_SHADER,`
    uniform sampler2D forms;
    uniform sampler2DArray fractures;
    uniform int probe;
    uniform float age;
    out vec4 result;
    ${code}
    void main(){
      ivec2 p=ivec2(gl_FragCoord.xy)*ivec2(2,1);
      vec4 tag=texelFetch(forms,p,0);
      vec4 row=texelFetch(forms,p+ivec2(1,0),0);
      result=broken_glass(row.xy,vec2(0.),vec2(0.),age,tag,glass_address(row.zw));
    }`)
   gl.linkProgram(program)
   if(!gl.getProgramParameter(program,gl.LINK_STATUS))throw new Error(gl.getProgramInfoLog(program))
   gl.useProgram(program)
   const put=(key,value)=>gl.uniform1i(gl.getUniformLocation(program,key),value)
   function texture(index,target,name) {
    gl.activeTexture(gl.TEXTURE0+index)
    gl.bindTexture(target,gl.createTexture())
    gl.texParameteri(target,gl.TEXTURE_MIN_FILTER,gl.NEAREST)
    gl.texParameteri(target,gl.TEXTURE_MAG_FILTER,gl.NEAREST)
    put(name,index)
   }
   const data=new Float32Array(w*h*8)
   fixture.forEach((row,i)=>data.set(row.slice(0,8),i*8))
   texture(0,gl.TEXTURE_2D,'forms')
   gl.texImage2D(gl.TEXTURE_2D,0,gl.RGBA32F,w*2,h,0,gl.RGBA,gl.FLOAT,data)
   texture(1,gl.TEXTURE_2D_ARRAY,'fractures')
   const sample=new Uint8Array(16*4)
   for(let i=0;i<16;i++)sample.set([80+i*7,255,80,128],4*i)
   gl.texImage3D(gl.TEXTURE_2D_ARRAY,0,gl.RGBA8,1,1,16,0,gl.RGBA,gl.UNSIGNED_BYTE,sample)
   gl.disable(gl.DITHER)
   function draw(age,probe=0) {
    put('probe',probe)
    gl.uniform1f(gl.getUniformLocation(program,'age'),age)
    gl.drawArrays(gl.TRIANGLES,0,3)
    const raw=new Uint8Array(w*h*4)
    gl.readPixels(0,0,w,h,gl.RGBA,gl.UNSIGNED_BYTE,raw)
    if(gl.getError()!==gl.NO_ERROR)throw Error('Invalid shader draw')
    return raw
   }
   const reading=draw(.561,1)
   const clear=draw(0),broken=draw(.561),last=draw(1)
   const output={device,n:fixture.length,bad:0,leaks:0,regressions:0,lost:0,cracked:0,worst:0}
   fixture.forEach((row,i)=>{
    const j=i*4
    const error=Math.max(Math.abs(row[8]*255-reading[j]),Math.abs(row[9]*255-reading[j+1]),
      Math.abs(row[10]*17-reading[j+2]),Math.abs(row[11]*255-reading[j+3]))
    output.worst=Math.max(error,output.worst)
    if(error>.525)output.bad++
    if(clear[j]||clear[j+1])output.leaks++
    if(last[j]<broken[j])output.regressions++
    if(broken[j]>127)output.lost++
    if(broken[j+1]>12)output.cracked++
   })
   return output
  },{code:functions,fixture})
  console.log(result)
  assert(result.n===2074&&result.bad===0&&result.leaks===0&&result.regressions===0)
  assert(result.lost>420&&result.lost<1650&&result.cracked>1670)
  console.log('PASS registered panes, fracture sheets, chip timing, intact glass and monotonic coverage')
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
