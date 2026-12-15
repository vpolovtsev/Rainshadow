// [FICTIONAL] Render the actual lens meshes & actual fragment shader.
// Run night_drive.gd / rain_print.py --street first (plus rain/glass prerequisites).
'use strict'
const {open,setup}=require('../pipeline/column/lights_gl.cjs')
const ids=[90,91,92,93,131,140,150]
open(688,344,async page=>{
 await setup(page,ids)
 const result=await page.evaluate(ids=>{
  gl.enable(gl.DEPTH_TEST)
  const raw=new Uint8Array(w*h*4)
  let pixels=0,channels=0,isolated=0,worst=1e9,bleed=0
  for(const id of ids)for(const end of [0,1]){
   const rig=plans[id],pos=rig[end?'rear':'front'][0]
   const camera=[[0,pos[1]+(end?.067:.147),pos[2]],[.0,.01,end?6:-6],2.91]
   function draw(options){
    gl.clear(gl.COLOR_BUFFER_BIT|gl.DEPTH_BUFFER_BIT)
    lamps({id,camera,t:.42,wet:.0,probe:2,...options})
    gl.readPixels(0,0,w,h,gl.RGBA,gl.UNSIGNED_BYTE,raw)
    check()
   }
   draw({probe:1})
   const masks={}
   for(let j=0;j<raw.length;j+=4){
    if(raw[j]===255&&raw[j+2]===255)throw Error('Invalid normal or colour '+id)
    const kind=raw[j]-1,side=raw[j+1]-1
    if(kind>=1&&Number(kind>=4)===end)(masks[kind*2+side]??=[]).push(j)
   }
   function read(overrides={}){
    draw(overrides)
    const x={}
    for(const key in masks){
     const mask=masks[key]
     const rgb=[0,0,0]
     for(const j of mask)for(let c=0;c<3;c++)rgb[c]+=raw[j+c]
     x[key]=rgb.map(value=>value/mask.length)
    }
    return x
   }
   const off=read({power:0}),rain=read({power:.376}),night=read()
   const stop=read({signals:[1,0,0,0]}),reverse=read({signals:[0,1,0,0]})
   const flashes=[read({signals:[0,0,1,0]}),read({signals:[0,0,0,1]})]
   const all=read({signals:[1,1,1,1]})
   const lost=Array.from({length:4},(_,i)=>read({signals:[1,1,1,1],intact:[0,1,2,3].map(k=>+(k!==i))}))
   for(const [,,,kind,side] of rig.marks){
    if(Number(kind>=4)!==end)continue
    const k=kind*2+side,n=masks[k]?.length||0
    function checkSignal(yes,what){
     if(!yes)throw Error([id,end,kind,side,what,n,JSON.stringify([off[k],rain[k],night[k],stop[k],reverse[k],all[k],lost[2*end+side][k]])].join(' '))
    }
    checkSignal(n>27,'missing lens')
    pixels+=n
    channels++
    if(kind===1||kind===3){
     checkSignal(rain[k][0]>off[k][0]+7&&night[k][0]>rain[k][0]+8,'dimmer')
    }
    if(kind===4||kind===7)checkSignal(stop[k][0]>night[k][0]+27&&stop[k][0]>stop[k][1]*3,'brake')
    if(kind===6)checkSignal(reverse[k][2]>night[k][2]+42&&stop[k][2]===night[k][2],'reverse')
    if(kind===2||kind===5)checkSignal(flashes[side][k][1]>night[k][1]+27&&flashes[1-side][k][1]===night[k][1],'amber')
    for(let j=0;j<4;j++){
     const delta=all[k][0]-lost[j][k][0]
     if(j===2*end+side){
      checkSignal(delta>19,'damaged bulb')
      worst=Math.min(worst,delta)
     }else{
      bleed=Math.max(bleed,Math.abs(delta))
      checkSignal(Math.abs(delta)<.025,'neighbour changed')
      isolated++
     }
    }
   }
  }
  return {pixels,channels,isolated,minDrop:worst.toFixed(1),bleed}
 },ids)
 console.log('PASS lamp shader, seven layouts at both ends',result)
}).catch(error=>{console.error(error);process.exitCode=1})
