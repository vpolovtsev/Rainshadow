// [FICTIONAL] Run the vehicle shader functions as written on SwiftShader.
// First run tests/bodywork.gd to decode the shipped BC7 and sample all subjects.
const fs=require('node:fs')
const path=require('node:path')
const assert=require('node:assert/strict')
const {chromium}=require('playwright-core')
const fixture=JSON.parse(fs.readFileSync('.work/panel-samples.json','utf8'))
const atlas=fs.readFileSync('.work/creases.rgba').toString('base64')
const lod=fs.readFileSync('.work/creases-lod2.rgba').toString('base64')
const source=fs.readFileSync('code/column/crease.gdshaderinc','utf8')
const functions=source.slice(source.indexOf('int panel_tile'))
;(async()=>{
 const exe=path.resolve(process.env['ProgramFiles(x86)'],'Microsoft/Edge/Application/msedge.exe')
 const browser=await chromium.launch({headless:true,executablePath:exe,args:['--disable-gpu','--use-angle=swiftshader',
   '--disable-background-networking','--disable-sync','--no-first-run','--disable-features=msEdgeFirstRunExperience','--disable-extensions']})
 try{
  const page=await browser.newPage()
  await page.route('**/*',r=>r.abort())
  const result=await page.evaluate(({code,fixture,atlas,lod})=>{
   const w=128,h=128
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

   const common=`
    uniform sampler2DArray creases;
    uniform float loss,fire_seed,depth;
    uniform vec3 cab_axis;
    uniform vec4 strike0,strike1,strike2,strike3;
    uniform int selected;
    ${code.slice(0,code.indexOf('void fold_finish'))}
    // Each point hits one exact texel centre in the low-pass vertex mip.
    vec3 position_at(vec2 at,mat3 frame,vec4 mark){
      return mark.xyz+frame*vec3(at/128.-.5,depth)*(1.29*mark.w);
    }`
   stage(gl.VERTEX_SHADER,common+`
    flat out float height;
    void main(){
      vec2 at=vec2(gl_VertexID%128,gl_VertexID/128)+.5;
      vec4 mark=panel_mark(selected);
      mat3 frame=panel_axes(mark.xyz);
      vec3 p=position_at(at,frame,mark);
      height=dot(fold_body(p)-p,frame[2])/(1.29*mark.w);
      gl_PointSize=1.;
      gl_Position=vec4(at/64.-1.,0.,1.);
    }`)
   stage(gl.FRAGMENT_SHADER,common+`
    flat in float height;
    uniform int inverted;
    out vec4 color;
    ${code.slice(code.indexOf('void fold_finish'))}
    void main(){
      vec4 mark=panel_mark(selected);
      mat3 frame=panel_axes(mark.xyz);
      vec3 p=position_at(gl_FragCoord.xy,frame,mark);
      vec3 normal=(inverted==1?-1.:1.)*frame[2];
      vec3 albedo=vec3(.12);
      float gloss=.91,metallic=.0,coat=.0;
      if(loss>.0) fold_finish(p,frame[2],mat3(1.),.5,frame[2],frame[2],normal,albedo,gloss,metallic,coat);
      color=vec4((128.+744.*height)/255.,metallic,.91-gloss,length(normal-frame[2]));
    }`)
   gl.linkProgram(program)
   if(!gl.getProgramParameter(program,gl.LINK_STATUS))throw Error(gl.getProgramInfoLog(program))
   gl.useProgram(program)
   const at=name=>gl.getUniformLocation(program,name)
   const bytes=encoded=>{
    const raw=atob(encoded)
    const data=new Uint8Array(raw.length)
    for(let i=0;i<data.length;i++)data[i]=raw.charCodeAt(i)
    return data
   }
   const compressed=bytes(lod)
   const target=gl.TEXTURE_2D_ARRAY
   gl.activeTexture(gl.TEXTURE0)
   gl.bindTexture(target,gl.createTexture())
   gl.texParameteri(target,gl.TEXTURE_MIN_FILTER,gl.LINEAR_MIPMAP_LINEAR)
   gl.texParameteri(target,gl.TEXTURE_MAG_FILTER,gl.LINEAR)
   gl.texParameteri(target,gl.TEXTURE_WRAP_S,gl.CLAMP_TO_EDGE)
   gl.texParameteri(target,gl.TEXTURE_WRAP_T,gl.CLAMP_TO_EDGE)
   gl.uniform1i(at("creases"),0)
   gl.texImage3D(target,0,gl.RGBA8,512,512,16,0,gl.RGBA,gl.UNSIGNED_BYTE,bytes(atlas))
   gl.generateMipmap(target)
   gl.texSubImage3D(target,2,0,0,0,w,h,16,gl.RGBA,gl.UNSIGNED_BYTE,compressed)
   gl.disable(gl.DITHER)
   const marks=['strike0','strike1','strike2','strike3'].map(at)
   const result={device,n:0,layers:0,clean:0,leaks:0,bad:0,displaced:0,peeled:0,rolled:0,polished:0,worst:0,inverted:0,flipped:0}
   const tiles=new Set()
   const buffer=new Uint8Array(4*w*h)
   function draw(loss,depth) {
    gl.uniform1f(at('loss'),loss)
    gl.uniform1f(at('depth'),depth)
    gl.drawArrays(gl.POINTS,0,w*h)
    gl.readPixels(0,0,w,h,gl.RGBA,gl.UNSIGNED_BYTE,buffer)
    if(gl.getError()!==gl.NO_ERROR)throw new Error('Invalid panel draw')
   }
   for(const row of fixture){
    gl.uniform1f(at('fire_seed'),row.seed)
    for(let j=0;j<4;j++){
     gl.uniform1i(at('selected'),j)
     const mark=row.marks[j]
     marks.forEach((id,k)=>gl.uniform4fv(id,k===j?mark:[0,0,0,0]))
     const tile=(Math.floor(Math.fround(row.seed)*17+.125)+5*j)&15
     const offset=4*w*h*tile
     tiles.add(tile)
     if(j===0){
      for(const [loss,depth] of [[0,0],[.47,.549]]){
       draw(loss,depth)
       for(let p=0;p<buffer.length;p+=4){
        if(buffer[p]!==128||buffer[p+1]||buffer[p+2]||buffer[p+3]>1)result.leaks++
        result.clean++
       }
      }
     }
     if(j===0){
      gl.uniform1i(at('inverted'),1)
      draw(.47,0)
      for(let p=0;p<buffer.length;p+=4){
       if(buffer[p]>=90)continue
       result.inverted++
       if(buffer[p+3]>5)result.flipped++
      }
      gl.uniform1i(at('inverted'),0)
     }
     draw(.47,0)
     for(let p=0;p<buffer.length;p+=4){
      const x=((p/4)%w+.5)/w-.5
      const y=(Math.floor(p/4/w)+.5)/h-.5
      let height=(compressed[p+offset]-128)/744
      if(x*x+y*y>.25)height=0
      const bend=height*1.29*mark[3]
      const ref=128+744*height/Math.sqrt(1+6*bend*bend)
      const error=Math.abs(buffer[p]-ref)
      if(error>1.15)result.bad++
      result.worst=Math.max(result.worst,error)
      if(buffer[p]<100)result.displaced++
      if(buffer[p+1]>60)result.peeled++
      if(buffer[p+2]>55)result.polished++
      if(buffer[p+3]>61)result.rolled++
      result.n++
     }
    }
   }
   result.layers=tiles.size
   return result
  },{code:functions,fixture,atlas,lod})
  console.log(result)
  assert(result.n===24*4*128*128&&result.layers===16)
  assert(result.clean>700000&&result.leaks===0&&result.bad===0)
  assert(result.inverted>16000&&result.flipped===0)
  assert(result.peeled>12000&&result.polished>12000&&result.displaced>80000&&result.rolled>60000)
  console.log('PASS crease projection, signed height, primer, gloss, gradients, neutral and recessed surfaces')
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
