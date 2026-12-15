// [FICTIONAL] Exercise exactly the local reflection and wake functions in
// a headless software context. A geometry fixture makes false hits measurable.
// This checks shader arithmetic, not driver integration, lighting or GPU speed.
const fs=require('node:fs')
const {chromium}=require('playwright-core')
const path=require('node:path')
const assert=require('node:assert/strict')
const file=name=>fs.readFileSync(path.resolve('code/terrain/'+name+'.gdshaderinc'),'utf8')
const sheet=file('shallow')
const functions=file('reflection')+'\n'+sheet.slice(sheet.indexOf('vec2 shower('),sheet.indexOf('void fragment()'))
;(async()=>{
 const exe=path.resolve(process.env['ProgramFiles(x86)'],'Microsoft/Edge/Application/msedge.exe')
 const browser=await chromium.launch({headless:true,executablePath:exe,args:['--disable-gpu','--use-angle=swiftshader',
   '--disable-background-networking','--disable-sync','--no-first-run','--disable-features=msEdgeFirstRunExperience','--disable-extensions']})
 try{
  const page=await browser.newPage()
  await page.route('**/*',r=>r.abort())
  const result=await page.evaluate(code=>{
   const w=480,h=300,fy=1.38,fx=fy*h/w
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
    gl.shaderSource(shader,'#version 300 es\nprecision highp float;\nprecision highp sampler2D;\n'+src)
    gl.compileShader(shader)
    if(!gl.getShaderParameter(shader,gl.COMPILE_STATUS))throw new Error(gl.getShaderInfoLog(shader))
    gl.attachShader(program,shader)
   }
   stage(gl.VERTEX_SHADER,`
   void main(){
    gl_Position=vec4(gl_VertexID==1?3.:-1.,gl_VertexID==2?3.:-1.,0.,1.);
   }`)
   stage(gl.FRAGMENT_SHADER,`
   uniform sampler2D water_depth;
   uniform sampler2D water_scene;
   uniform mat4 project;
   uniform float pool_clock;
   uniform int mode;
   out vec4 result;
   `+code+`
   void main() {
    vec2 st=gl_FragCoord.xy/vec2(480.,300.);
    if(mode==1) {
     vec2 p=(st-.5)*vec2(4.8,3.);
     vec2 a=wake(p,vec4(0.,0.,0.,.72));
     vec2 b=shower(p*2.36,pool_clock);
     result=vec4(min(1.,length(a)*2.),min(1.,length(b)*8.),0.,1.);
     return;
    }
    vec3 dir=vec3((st*2.-1.)/vec2(project[0].x,project[1].y),-1.);
    result=vec4(0.);
    if(dir.y>=-.01)return;
    vec3 point=dir*(-.65/dir.y);
    vec3 up=vec3(0.,1.,0.);
    result=water_return(point,reflect(normalize(point),up),up,project,inverse(project));
   }`)
   gl.linkProgram(program)
   if(!gl.getProgramParameter(program,gl.LINK_STATUS))throw new Error(gl.getProgramInfoLog(program))
   gl.useProgram(program)
   const key=name=>gl.getUniformLocation(program,name)
   // A centred infinite reversed-depth camera. Vertical rectangles stand in
   // for two wet legs and a bank. The foreground strip stops above the water.
   gl.uniformMatrix4fv(key('project'),false,new Float32Array([fx,0,0,0,0,fy,0,0,0,0,0,-1,0,0,.05,0]))
   const write=(unit,name,depth,data)=>{
    gl.activeTexture(gl.TEXTURE0+unit)
    gl.bindTexture(gl.TEXTURE_2D,gl.createTexture())
    gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MIN_FILTER,gl.NEAREST)
    gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MAG_FILTER,gl.NEAREST)
    gl.texImage2D(gl.TEXTURE_2D,0,depth?gl.R32F:gl.RGBA8,w,h,0,depth?gl.RED:gl.RGBA,depth?gl.FLOAT:gl.UNSIGNED_BYTE,data)
    gl.uniform1i(key(name),unit)
   }
   const draw=(mode,t)=>{
    gl.uniform1i(key('mode'),mode)
    gl.uniform1f(key('pool_clock'),t)
    gl.drawArrays(gl.TRIANGLES,0,3)
    const pixels=new Uint8Array(w*h*4)
    gl.readPixels(0,0,w,h,gl.RGBA,gl.UNSIGNED_BYTE,pixels)
    if(gl.getError()!=gl.NO_ERROR)throw new Error('Failed to read software result')
    return pixels
   }
   function scene(obstructed){
    const depth=new Float32Array(w*h)
    const color=new Uint8Array(w*h*4)
    for(let row=0;row<h;row++)for(let col=0;col<w;col++){
     const x=((col+.5)*2/w-1)/fx,y=((row+.5)*2/h-1)/fy,i=row*w+col
     let z=y<0?-.92/y:Infinity,channel=-1
     const panel=(at,left,right,bottom,top,paint)=>{
      if(z>at && x*at>=left && x*at<=right && y*at>=bottom && y*at<=top){z=at;channel=paint}
     }
     panel(2.85,-.28,.28,-.65,.9,0)
     panel(2.38,.61,1.19,-.65,.7,1)
     panel(3.24,-1.93,-1.18,-.65,.93,2)
     if(obstructed)panel(.85,-.60,-.27,-.225,.62,1)
     depth[i]=.05/z
     if(channel>=0)color[4*i+channel]=255
     color[4*i+3]=255
    }
    write(0,'water_depth',true,depth)
    write(1,'water_scene',false,color)
    return draw(0,0)
   }
   const clear=scene(false),blocked=scene(true)
   const stats={tested:0,hits:0,wrong:0,occluded:0,leaks:0,misses:0,phantoms:0}
   for(let j=0;j<h/2;j++)for(let i=0;i<w;i++){
    const x=((i+.5)*2/w-1)/fx,y=((j+.5)*2/h-1)/fy,d=-.65/y,k=4*(j*w+i)
    if(d<1.34||d>2.19)continue
    const expected=Math.abs(x)<.081?0:(x>.29&&x<.46?1:(x<-.405&&x>-.55?2:-1))
    if(expected>=0){
     stats.tested++
     if(clear[k+3]>92&&clear[k+expected]>225)stats.hits++
     if(clear[k+3]>32&&clear[k+expected]<225)stats.wrong++
     if(expected===2){
      stats.occluded++
      if(blocked[k+3]>25)stats.leaks++
     }
    }else if(x>.131&&x<.218){
     stats.misses++
     if(clear[k+3]>25)stats.phantoms++
    }
   }
   function ring(t){
    const frame=draw(1,t)
    let crest=0,weight=0,rain=0
    for(let j=0;j<h;j++)for(let i=0;i<w;i++){
     const pos=4*(j*w+i)
     const radius=Math.hypot(i+.5-w*.5,j+.5-h*.5)*.01
     crest+=frame[pos]*radius
     weight+=frame[pos]
     rain+=frame[pos+1]
    }
    return {t,radius:crest/Math.max(weight,1),weight,rain}
   }
   return {device,stats,rings:[.105,.52,1.15,1.66].map(ring)}
  },functions)
  const {stats:s,rings:r}=result
  console.log(result.device)
  console.log('Reflection samples',s)
  console.log('Ring radii',r.map(x=>x.radius.toFixed(3)).join(' '))
  assert(s.tested>3500&&s.hits/s.tested>.96&&s.wrong===0)
  assert(s.occluded>1000&&s.leaks===0)
  assert(s.misses>480&&s.phantoms===0)
  assert(r[0].radius>.1&&r[1].radius>r[0].radius+.28&&r[2].radius>r[1].radius+.5)
  assert(r[3].weight===0&&r.every(x=>x.rain>1000)&&new Set(r.map(x=>x.rain)).size===r.length)
  console.log('PASS software water samples, clear and obstructed views, rain, spreading and fading waves')
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
