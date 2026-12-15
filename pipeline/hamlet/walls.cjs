// [FICTIONAL] Close study of the actual facade, material arrays, break
// geometry, mask and flight data in a separate software daylight rig.
'use strict'
const fs=require('node:fs'),path=require('node:path')
const {open,put}=require('../studio.cjs')
const program=require('./wall_gl.cjs')
const work='.work/walls51/'
const output='.work/cards/facades/'
const maps=JSON.parse(fs.readFileSync(work+'maps.json','utf8'))
const plans=JSON.parse(fs.readFileSync(work+'shots.json','utf8'))
const slate=process.argv.indexOf('--shoot')
const args=process.argv.slice(2).map(Number)
const first=slate>0?Number(process.argv[slate+1]):0
const last=slate>0?Number(process.argv[slate+2]):479
const takes=slate>0?Array.from({length:last+1-first},(_,i)=>first+i):args.length?args:[12,21,74,112,130,185,210,219,270,302,313,359,401,416,462]
const subjects=[['station0',1],['adobe',2],['station3',0],['station2',1],['station1',2]]
const full=slate>0||process.env.WALL_FULL==='1'
const width=full?1536:960,height=full?960:600
async function show(page){
 const include=new Set(takes.map(i=>Math.floor(i/96)))
 const shots={}
 for(const id of include){
  const [key,index]=subjects[id]
  const {poses,...pose}=plans[key]
  const record=poses[index]
  shots[id]={...pose,...record,key}
  for(const file of [key,'rim'+record.art,'fall'+record.art]){
   await put(page,file,work+file+'.mesh')
  }
 }
 const passes=['chipped','mortar'].map(name=>[program(name),program(name,true)])
 await page.evaluate(programs=>{
  globalThis.groups=programs.map(pair=>pair.map(p=>compile(...p)))
  console.log(device)
 },passes)
 for(const key of Object.keys(maps)){
  await put(page,key,work+key+'.rgba',true)
 }
 await put(page,'clouds',work+'dust.raw',true)
 await page.evaluate(require('./powder_gl.cjs'),fs.readFileSync('code/atmos/billows.gdshader','utf8'))
 await put(page,'cut_mask','assets/structures/chips/cuts.bin',true)
 await page.evaluate(({maps,shots})=>{
  const [wall,loose]=groups
  const programs=groups.flat()
  const flight=new Float32Array(128*2*4)
  const fbo=gl.createFramebuffer()
  gl.bindFramebuffer(gl.FRAMEBUFFER,fbo)
  const depth=gl.createTexture(),size=1536
  const target=gl.TEXTURE_2D
  function nearest(unit,tex){
   gl.activeTexture(gl.TEXTURE0+unit)
   gl.bindTexture(target,tex)
   gl.texParameteri(target,gl.TEXTURE_MIN_FILTER,gl.NEAREST)
   gl.texParameteri(target,gl.TEXTURE_MAG_FILTER,gl.NEAREST)
   gl.texParameteri(target,gl.TEXTURE_WRAP_S,gl.CLAMP_TO_EDGE)
   gl.texParameteri(target,gl.TEXTURE_WRAP_T,gl.CLAMP_TO_EDGE)
  }
  nearest(13,depth)
  gl.texImage2D(target,0,gl.DEPTH_COMPONENT24,size,size,0,gl.DEPTH_COMPONENT,gl.UNSIGNED_INT,null)
  gl.framebufferTexture2D(gl.FRAMEBUFFER,gl.DEPTH_ATTACHMENT,target,depth,0)
  gl.drawBuffers([gl.NONE]);gl.readBuffer(gl.NONE)
  if(gl.checkFramebufferStatus(gl.FRAMEBUFFER)!==gl.FRAMEBUFFER_COMPLETE)throw Error('Studio depth')
  gl.bindTexture(target,null)
  gl.bindFramebuffer(gl.FRAMEBUFFER,null)
  nearest(12,gl.createTexture())
  gl.texImage2D(target,0,gl.RGBA32F,128,2,0,gl.RGBA,gl.FLOAT,flight)
  const names=[...Object.keys(maps),'cut_mask']
  let unit=0
  wall[0].use()
  for(const [key,[res,count,srgb,repeat]] of Object.entries(maps)){
   bind(wall[0],key,unit++,key,res,res,{repeat,srgb,mip:true})
   delete assets[key]
  }
  bind(wall[0],'cut_mask',unit,'cut_mask',1280,1280)
  delete assets.cut_mask
  const shapes={}
  for(const [key,bytes] of Object.entries(buffers)){
   shapes[key]=upload(bytes,key.startsWith('rim')?[3,3,2,2,4]:[3,3,2,2,4,4])
   delete buffers[key]
  }
  const neutral=[1,0,0,0,0,1,0,0,0,0,1,0,0,0,0,1]
  for(const at of programs){
   at.use()
   names.forEach((name,i)=>gl.uniform1i(at(name),i))
   gl.uniform1i(at('landings'),12)
   gl.uniform1i(at('window_marks'),8)
   gl.uniform1i(at('window_row'),-1)
   gl.uniform1i(at('sunDepth'),13)
   gl.uniform1f(at('built'),1)
   gl.uniform1f(at('loadout'),-1)
   gl.uniform1f(at('fall_time'),-10)
   gl.uniform1f(at('patina'),1)
   gl.uniform2f(at('screen'),w,h)
   gl.uniform4f(at('cloth'),.3,.39,.45,1)
  }
  gl.frontFace(gl.CW)
  gl.enable(gl.DEPTH_TEST)
  gl.depthFunc(gl.LEQUAL)
  check()
  function normalize(v){const len=Math.hypot(...v);return v.map(x=>x/len)}
  function cross([x,y,z],[a,b,c]){return [y*c-z*b,z*a-x*c,x*b-y*a]}
  function dot(a,b){return a[0]*b[0]+a[1]*b[1]+a[2]*b[2]}
  function plus(a,b,k=1){return a.map((v,i)=>v+b[i]*k)}
  function frame(aim,offset,span,ortho=false){
   const eye=plus(aim,offset)
   const back=normalize(offset),along=normalize(cross([0,1,0],back)),up=cross(back,along)
   const inv=[...along,0,...up,0,...back,0,...eye,1]
   const view=[0,1,2].flatMap(i=>[along[i],up[i],back[i],0]).concat(-dot(eye,along),-dot(eye,up),-dot(eye,back),1)
   const f=2*(ortho?1:Math.hypot(...offset))/span
   return {view,inv,lens:[f,f*(ortho?1:w/h)]}
  }
  let active=-1
  globalThis.capture=i=>{
   const id=Math.floor(i/96),t=(i-id*96)/24
   const {key,art,chart,tone,times,address,center,x,y,n,radius}=shots[id]
   if(active!==id){
    gl.activeTexture(gl.TEXTURE12)
    flight.set(times)
    gl.texSubImage2D(target,0,0,0,128,2,gl.RGBA,gl.FLOAT,flight)
    active=id
   }
   const basis=[...x,0,...y,0,...n,0,...center,1]
   const axis=(a,b,c)=>x.map((v,k)=>v*a+y[k]*b+n[k]*c)
   const approach=id%2?-1:1
   const a=[-.257,.391,-.086,.019,.328][id]+t*[.103,-.202,.162,-.146,-.192][id]
   const pitch=[.336,.461,-.137,.078,.762][id]+t*[-.11,-.066,.169,.187,-.216][id]
   const dolly=id===2?1.81-.178*t:1
   const out=axis(dolly*3.1*Math.sin(a),pitch,dolly*3.1*Math.cos(a))
   const follow=Math.exp(-Math.pow((t-1.43)*3.31,2))
   const aim=plus(center,axis(id===0?-.146:id===2?(.564-.161*t):.046*approach,-.174*follow+(id===2?.311-.089*t:0),.03))
   const camera=frame(aim,out,dolly*radius*([2.912,3.29,3.19,3.167,3.688][id]-.276*t+.19*follow))
   const day=normalize(axis([-.701,-.625,.511,.342,-.536][id],.658,.797))
   const sun=frame(center,day.map(v=>v*16),radius*4.31,true)
   const elapsed=t-.79
   function common(at,view,model){
    at.use()
    gl.uniformMatrix4fv(at('MODEL_MATRIX'),false,model)
    gl.uniformMatrix4fv(at('VIEW_MATRIX'),false,view.view)
    gl.uniformMatrix4fv(at('INV_VIEW_MATRIX'),false,view.inv)
    gl.uniformMatrix4fv(at('MAIN_CAM_INV_VIEW_MATRIX'),false,camera.inv)
    gl.uniformMatrix4fv(at('sunMatrix'),false,sun.view)
    gl.uniform3fv(at('daylight'),day)
    gl.uniform2fv(at('sunLens'),sun.lens)
    gl.uniform2fv(at('lens'),view.lens)
    gl.uniform1f(at('field_time'),t)
    gl.uniform1f(at('wetness'),id===3?.618:0)
   }
   function render(mesh){
    const part=shapes[mesh]
    gl.bindVertexArray(part.mesh)
    gl.drawElements(gl.TRIANGLES,part.count,gl.UNSIGNED_INT,0)
   }
   function draw(pass,view){
    let at=wall[pass]
    common(at,view,neutral)
    gl.enable(gl.CULL_FACE)
    gl.uniform4fv(at('loss0'),elapsed<0?[0,0,0,0]:address)
    render(key)
    if(elapsed<0)return
    gl.disable(gl.CULL_FACE)
    at=loose[pass]
    common(at,view,basis)
    gl.uniform1f(at('scale_y'),radius)
    gl.uniform1i(at('flight_row'),-1)
    render('rim'+art)
    gl.uniform1i(at('flight_row'),0)
    gl.uniform4fv(at('face_uv'),chart)
    gl.uniform3fv(at('face_tone'),tone)
    gl.uniform1f(at('released'),.79)
    render('fall'+art)
   }
   gl.activeTexture(gl.TEXTURE13)
   gl.bindTexture(target,null)
   gl.bindFramebuffer(gl.FRAMEBUFFER,fbo)
   gl.viewport(0,0,size,size)
   gl.clear(gl.DEPTH_BUFFER_BIT)
   draw(1,sun)
   gl.bindFramebuffer(gl.FRAMEBUFFER,opaqueTarget)
   gl.viewport(0,0,w,h)
   gl.bindTexture(target,depth)
   gl.clearColor(.636,.694,.731,1)
   gl.clear(gl.COLOR_BUFFER_BIT|gl.DEPTH_BUFFER_BIT)
   draw(0,camera)
   dust(camera,shots[id].clouds[i%96],id===3?.618:0)
   check()
   return canvas.toDataURL('image/png').split(',')[1]
  }
 },{maps,shots})
 if(slate>0)fs.mkdirSync(output,{recursive:true})
 for(const i of takes){
  const bytes=await page.evaluate(i=>capture(i),i)
  const file='flake'+String(i).padStart(3,'0')+'.png'
  fs.writeFileSync(path.join(slate>0?output:work,file),Buffer.from(bytes,'base64'))
  if(slate<0||i%24===0||i===last)console.log('frame',i)
 }
}
open(width,height,show).catch(e=>{console.error(e);process.exitCode=1})
