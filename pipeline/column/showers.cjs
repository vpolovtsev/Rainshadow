// [FICTIONAL] A local 24 fps material study with the shipped shaders,
// imported cab geometry and a software studio light. This is independent
// of the Windows renderer. It does not measure gameplay frame times.
// Prerequisites: cab_rain.gd, rain_print.py, tests/interiors.gd --swatches.
'use strict'
const {work,open,shader,put}=require('./rain_gl.cjs')
const fs=require('node:fs'),path=require('node:path')
const palette=JSON.parse(fs.readFileSync(work+'palette.json','utf8'))
for(const key in palette.surfaces)palette.surfaces[key].push(['body'+key+'_springs','depot','trim'])
const output='.work/cards/showers/'
const slate=process.argv.indexOf('--shoot')
const picked=process.argv.slice(2).map(Number)
const first=slate>0?Number(process.argv[slate+1]):0
const last=slate>0?Number(process.argv[slate+2]):383
const takes=slate>0?Array.from({length:last+1-first},(_,i)=>i+first):picked.length?picked:[0,50,115,159,202,262,290,329]
const full=slate>0||process.env.RAIN_FULL==='1'
const width=full?1536:1024
const height=full?960:640

async function review(page){
 if(slate>0)fs.mkdirSync(output,{recursive:true})
 const chosen=new Set(takes.map(i=>[92,91,93,0][Math.floor(i/96)]))
 for(const id of chosen) if(id)
  for(const [stem] of palette.surfaces[id])await put(page,stem,work+stem+'.bin')
 for(const name in palette.swatches) if(!name.startsWith('body')||chosen.has(Number(name.slice(4,6))))
  await put(page,name,work+name+'.rgba',true)
 for(const name of ['courtyard','finishes','fractures'])
  await put(page,name,'.work/occupied/'+name+'.rgba',true)
 await page.evaluate(require('./cab_stage.cjs'),{source:shader('code/column/finish.gdshader'),material:palette})
 await page.evaluate(({sheet})=>{
  function vehicle(id,t,u){
   cab.use()
   gl.enable(gl.DEPTH_TEST)
   gl.depthFunc(gl.LEQUAL)
   setRig(cab,id)
   let seed=.364
   if(id===92){
    frame([.346+.203*u,2.386+.077*u,-3.103],[.891-.51*u,.379,-2.23],1.544-.503*u)
    seed=.419
   }
   if(id===91){
    frame([-.536+.14*u,1.93+.021*u,-1.29],[.31-.38*u,.061,-1.42],.439+.077*u)
    seed=.827
   }
   if(id===93){
    frame([-.29+.523*u,2.225,-2.379],[-1.161-.24*u,.76-.384*u,-3.047],1.74-.151*u)
    seed=.237
   }
   gl.uniform1f(cab('patina'),seed)
   gl.uniform1f(cab('field_time'),t)
   for(const {geometry,tag,paint} of truck[id]){
    gl.activeTexture(gl.TEXTURE0)
    gl.bindTexture(gl.TEXTURE_2D,all[paint])
    gl.activeTexture(gl.TEXTURE1)
    gl.bindTexture(gl.TEXTURE_2D,all[tag==='textile'?'canvas':'enamel'])
    gl.uniform1i(cab('trim'),tag==='trim')
    gl.uniform1i(cab('textile'),tag==='textile')
    gl.uniform1i(cab('glass'),tag==='glazing')
    gl.bindVertexArray(geometry.mesh)
    gl.drawElements(gl.TRIANGLES,geometry.count,gl.UNSIGNED_INT,0)
    check()
   }
   gl.bindVertexArray(null)
  }
  const quad=`void main(){
   vec2 q=vec2((gl_VertexID<<1)&2,gl_VertexID&2);
   gl_Position=vec4(q*2.-1.,0.,1.);
  }`
  const room=compile(quad,`
   const float TAU=6.283185307;
   const mat4 MODELVIEW_MATRIX=mat4(1.);
   const mat4 INV_VIEW_MATRIX=mat4(1.);
   vec2 UV;vec3 NORMAL,VERTEX,VIEW,ALBEDO,EMISSION;
   float ROUGHNESS,SPECULAR,ALPHA;
   uniform float passage;
   out vec4 result;
   ${sheet}
   ${tone}
   void main(){
    vec2 uv=gl_FragCoord.xy/vec2(${w}.,${h}.);
    uv.y=1.-uv.y;
    UV=(uv-.5)*vec2(.283,.171)+vec2(.163+.18*passage,.694+.041*passage);
    NORMAL=vec3(.0,.0,1.);
    VERTEX=vec3((.5-UV)*vec2(1.24,1.47),-1.19);
    VIEW=normalize(vec3((uv-.5)*vec2(-.42,.25)+vec2(.31-.32*passage,-.227),1.));
    vertex();
    fragment();
    vec3 inside=textureLod(courtyard,vec3(UV*vec2(1.1,.69)+vec2(.279,.012),.0),.82).rgb;
    vec3 body=inside*(.21+inside*1.21);
    vec3 c=mix(body,ALBEDO*.72+EMISSION,ALPHA);
    result=vec4(grade(c*1.17),1.);
   }
  `)
  bind(room,'fractures',3,'fractures',256,256,{mip:true})
  bind(room,'courtyard',4,'courtyard',128,128,{srgb:true,mip:true,repeat:true})
  bind(room,'finishes',5,'finishes',128,128,{mip:true,repeat:true})
  gl.uniform1i(room('building_id'),86)
  gl.uniform4f(room('frame_tag'),5,63,2,2)
  gl.uniform1f(room('wetness'),.91)
  function sash(t,u){
   room.use()
   gl.disable(gl.DEPTH_TEST)
   gl.uniform1f(room('field_time'),t)
   gl.uniform1f(room('passage'),u)
   gl.drawArrays(gl.TRIANGLES,0,3)
   check()
  }
  globalThis.frameCapture=i=>{
   const shot=Math.floor(i/96)
   const id=[92,91,93,0][shot]
   const t=i/24+.17,u=(i%96)/95
   gl.clearColor(.75,.81,.85,1)
   gl.clear(gl.COLOR_BUFFER_BIT|gl.DEPTH_BUFFER_BIT)
   if(id)vehicle(id,t,u)
   else sash(t,u)
   return canvas.toDataURL('image/png').split(',')[1]
  }
 },{sheet:shader('code/hamlet/sheet.gdshader')})
 for(const i of takes){
  const data=await page.evaluate(i=>frameCapture(i),i)
  const name='shower'+String(i).padStart(3,'0')+'.png'
  fs.writeFileSync(path.join(slate>0?output:work,name),Buffer.from(data,'base64'))
  if(slate<0||i%24===0||i===last)console.log('frame',i)
 }
}
open(width,height,review).catch(error=>{console.error(error);process.exitCode=1})
