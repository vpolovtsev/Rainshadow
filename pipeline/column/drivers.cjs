// [FICTIONAL] Daylight driver review through the vehicle's moving glass.
// Reads the exported truck, portrait, road and seated motion fixtures.
// Uses CPU WebGL to check composition independently of the Windows player.
'use strict'
const {open,put,shader}=require('./lights_gl.cjs')
const {interior,work}=require('./seated_gl.cjs')
const fs=require('node:fs'),path=require('node:path')
const output='.work/cards/drivers/'
const slate=process.argv.indexOf('--shoot')
const args=process.argv.slice(2).map(Number)
const first=slate>0?Number(process.argv[slate+1]):0
const last=slate>0?Number(process.argv[slate+2]):479
const takes=slate>0?Array.from({length:last+1-first},(_,i)=>first+i):args.length?args:[0,27,57,95,98,120,172,192,226,274,304,352,384,442,479]
const full=slate>0||process.env.DRIVER_FULL==='1'
const width=full?1536:1024
const height=full?960:640
async function review(page){
 if(slate>0)fs.mkdirSync(output,{recursive:true})
 const ids=[...new Set(takes.map(i=>[90,91,92,93,92][Math.floor(i/96)]))]
 await page.evaluate(require('./portrait_light.cjs'))
 await interior(page,ids)
 await page.evaluate(require('./rainfall_gl.cjs'),{source:shader('code/atmos/precipitation.gdshader'),count:17280,gain:.68})
 await page.evaluate(async raw=>{
  // The same overcast street used for the outdoor portrait session.
  // Only the environment moves. All cab reflections, glass and seats
  // still come from the actual 3D surfaces in front of it.
  const bmp=await createImageBitmap(new Blob([Uint8Array.fromBase64(raw)],{type:'image/jpeg'}))
  const far=compile(`
   void main(){
    vec2 p=vec2((gl_VertexID<<1)&2,gl_VertexID&2);
    gl_Position=vec4(p*2.-1.,1.,1.);
   }`,`
    uniform mat4 INV_VIEW_MATRIX;
    uniform vec2 lens;
    uniform vec3 travel;
    uniform sampler2D avenue;
    uniform float wet;
    out vec4 result;
    void main(){
     vec2 uv=gl_FragCoord.xy/vec2(${w}.,${h}.);
     vec3 ray=normalize(mat3(INV_VIEW_MATRIX)*vec3((uv*2.-1.)/lens,-1.));
     float a=travel.z;
     vec2 road=mat2(cos(a),-sin(a),sin(a),cos(a))*ray.xz;
     road+=.021*travel.xy;
     vec2 pos=vec2(.294+atan(road.x,road.y)*.15915494,.494-asin(ray.y)*.31830989);
     vec3 value=vec3(.0);
     for(int i=0;i<8;i++){
      float angle=float(i)*2.39996;
      vec2 offset=vec2(cos(angle),sin(angle)*2.)*.00234*sqrt(float(i)+.5);
      value+=textureLod(avenue,pos+offset,3.13).rgb*.125;
     }
     value=mix(value,vec3(dot(value,vec3(.31,.55,.14))),.23+wet*.31);
     value=(value*1.86+vec3(.066,.081,.092))*(1.-.194*wet);
     result=vec4(pow(min(vec3(1.),value),vec3(.457)),1.);
    }`)
  gl.activeTexture(gl.TEXTURE8)
  gl.bindTexture(gl.TEXTURE_2D,gl.createTexture())
  gl.texImage2D(gl.TEXTURE_2D,0,gl.SRGB8_ALPHA8,gl.RGBA,gl.UNSIGNED_BYTE,bmp)
  gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MIN_FILTER,gl.LINEAR_MIPMAP_LINEAR)
  gl.generateMipmap(gl.TEXTURE_2D)
  gl.uniform1i(far('avenue'),8)
  globalThis.distant=({camera,pose,wet})=>{
   far.use()
   frame(...camera,far)
   gl.uniform3fv(far('travel'),pose.travel)
   gl.uniform1f(far('wet'),wet)
   gl.drawArrays(gl.TRIANGLES,0,3)
   check()
  }
 },fs.readFileSync('.work/cards/glass/sky.jpg','base64'))
 await page.evaluate(()=>{
  function shell(spec,pane){
   const {id,t,camera,pose,wet,evening}=spec
   cab.use()
   setRig(cab,id)
   frame(...camera)
   gl.uniformMatrix4fv(cab('MODEL_MATRIX'),false,pose.body)
   gl.uniform1f(cab('wetness'),wet)
   gl.uniform1f(cab('evening'),evening)
   gl.uniform1f(cab('field_time'),t)
   gl.uniform1f(cab('patina'),(41+id*3)*.61803399%1)
   gl.uniform2f(cab('handwheel'),pose.angle,1)
   if(pane){
    gl.enable(gl.BLEND)
    gl.blendFunc(gl.SRC_ALPHA,gl.ONE_MINUS_SRC_ALPHA)
    gl.depthMask(false)
   }
   for(const {geometry,tag,paint} of truck[id]){
    if((tag==='glazing')!==pane)continue
    gl.activeTexture(gl.TEXTURE0)
    gl.bindTexture(gl.TEXTURE_2D,all[paint])
    gl.activeTexture(gl.TEXTURE1)
    gl.bindTexture(gl.TEXTURE_2D,all[tag==='textile'?'canvas':'enamel'])
    gl.uniform1i(cab('trim'),tag==='trim')
    gl.uniform1i(cab('textile'),tag==='textile')
    gl.uniform1i(cab('glass'),pane)
    gl.uniform1i(cab('existing_wheel'),id===93&&tag==='paint0')
    gl.bindVertexArray(geometry.mesh)
    gl.drawElements(gl.TRIANGLES,geometry.count,gl.UNSIGNED_INT,0)
   }
   gl.bindVertexArray(null)
   if(pane){
    gl.disable(gl.BLEND)
    gl.depthMask(true)
   }
   check()
  }
  function add(q,v){return q.map((x,i)=>x+v[i])}
  function picture(i){
   const take=Math.floor(i/96),id=[90,91,92,93,92][take]
   const index=i%96,s=index/95
   const pose=cars[id].poses[index],t=pose.time
   let wet=take%2?.91:.077,evening=.09
   let camera
   if(!take)camera=[add(pose.eye,[.147-.066*s,-.058,.0]),[-1.45+.79*s,.12,-3.8],1.91-.84*s]
   if(take===1)camera=[add(pose.eye,[.016,-.036,.0]),[-.713+.82*s,.22,-2.69],1.01-.345*s]
   if(take===2)camera=[add(pose.eye,[.0,-.167,-.116]),[-2.9,.013+.119*s,.52-.684*s],1.31-.517*s]
   if(take===3)camera=[add(pose.eye,[.07,-.117,.0]),[-.13+.79*s,.126,-3.52],1.47-.503*s]
   if(take===4)camera=[add(cars[id].hub,[.112,.104,-.019]),[.739,.416,.344],.86-.223*s]
   return {id,camera,pose,t,wet,evening}
  }
  function opaque(spec){
   shell(spec,false)
   room(spec)
   driver(spec)
  }
  globalThis.capture=i=>{
   const spec=picture(i)
   shadowPass(spec,opaque)
   gl.clearColor(.65,.714,.802,1)
   gl.clear(gl.COLOR_BUFFER_BIT|gl.DEPTH_BUFFER_BIT)
   gl.enable(gl.DEPTH_TEST)
   gl.depthFunc(gl.LEQUAL)
   opaque(spec)
   lamps({...spec,body:spec.pose.body,signals:spec.pose.signals,power:spec.wet>.57?.376:.0})
   distant(spec)
   shell(spec,true)
   if(spec.wet>.57)rain({...spec,travel:spec.pose.travel})
   return canvas.toDataURL('image/png').split(',')[1]
  }
 })
 for(const i of takes){
  const data=await page.evaluate(i=>capture(i),i)
  const name='drivecab'+String(i).padStart(3,'0')+'.png'
  fs.writeFileSync(path.join(slate>0?output:work,name),Buffer.from(data,'base64'))
  if(slate<0||i%24===0||i===last)console.log('frame',i)
 }
}
open(width,height,review).catch(error=>{console.error(error);process.exitCode=1})
