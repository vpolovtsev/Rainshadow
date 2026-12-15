// [FICTIONAL] Four woodland studies at field speed. No image warping.
// Run after record.gd and the terrain material export from tests/banks.gd.
// Pass --proof for the contact sheets or --slice 0 through 3 for one take.
'use strict'
const {forest,studio}=require('./wood_gl.cjs')
const fs=require('node:fs')
const keys=['lime','oak','fir','alder']
const dir='.work/cards/woodland/'
const soft=t=>t<0?0:t>1?1:t*t*(3-2*t)
const mix=(a,b,d)=>a.map((v,i)=>v+d*(b[i]-v))
const follow=(x,y,z,guide)=>[guide[0]+x,guide[1]+y,guide[2]+z]
function setup(n){
 const i=Math.floor(n/96),key=keys[i]
 const t=n-i*96,r=t/95
 const time=t/24-[.42,.17,.27,.19][i]
 const f=forest[key],impact=soft((time-.41)/1.62)
 const {pin,cut,top}=f.frames.at(-1)
 let eye,center,span,fov,sun
 let meadow=0,pan=.062,haze=.84,gain=.93
 switch(i){
  case 0:
   eye=[99.84+r*2.62,2.43-.61*r,-106.84+r*.96]
   center=[99.74+3.35*impact,3.16-1.94*impact,-96.07]
   span=11.6;fov=43-7.73*impact
   sun=[.4,.82,-.43]
   meadow=2;pan=.003;gain=.93
   break
  case 1:
   eye=follow(-1.28+.74*r,1.024-.19*r,-1.61-.17*r,pin)
   center=follow(.02+.17*impact,.18-.117*impact,.0,pin)
   span=3.16;fov=31.2-3.58*r
   sun=[-.37,.68,-.66]
   haze=.51
   break
  case 2:
   eye=[104.68+1.92*r,2.15+.53*r,-104.92+r*.45]
   center=[100.77+2.95*impact,3.08-2.35*impact,-96.]
   fov=45.14-12.51*impact
   meadow=1;pan=.113;gain=.98
   span=10.4;sun=[-.41,.53,-.79]
   break
  case 3:
   eye=follow(.57-1.636*r,1.99-.79*r,-3.196-.39*r,cut)
   center=follow(.81*impact,.97-.62*impact,.0,cut)
   span=5.73;fov=43.-11.3*r
   sun=[-.41,.63,-.59]
   haze=.54;pan=.14
   break
 }
 return {key,time,eye,center,span,fov,sun,pan,haze,gain,meadow}
}
async function main(){
 const argv=process.argv.slice(2)
 const proof=argv.includes('--proof')
 const slice=argv.indexOf('--slice')
 const which=slice<0?[0,1,2,3]:[Number(argv[slice+1])]
 if(!which.every(a=>Number.isInteger(a)&&keys[a]))throw Error('Bad take')
 fs.mkdirSync(dir,{recursive:true})
 await studio(which.map(i=>keys[i]),async shot=>{
  const indices=proof?[2,25,36,49,80]:Array.from({length:96},(_,i)=>i)
  for(const i of which)for(const j of indices){
   const n=i*96+j
   const path=dir+(proof?'proof':'wood')+('00'+n).slice(-3)+'.png'
   if(!proof&&argv.includes('--resume')&&fs.existsSync(path)&&fs.statSync(path).size>5000)continue
   const then=Date.now()
   const frame=await shot(setup(n))
   fs.writeFileSync(path,frame)
   if(j%8===0||proof||j===95)console.log(keys[i],n,Date.now()-then,frame.length)
  }
 },proof?864:1536)
}
main().catch(e=>{console.error(e);process.exitCode=1})
