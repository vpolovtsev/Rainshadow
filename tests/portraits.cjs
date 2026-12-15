// [FICTIONAL] Wet eyes, gaze and closure use the game's orbit geometry.
// Run after plates.py and the headless pipeline/people/study.gd export.
'use strict'
const {strict:assert}=require('node:assert')
const {review}=require('../pipeline/people/studio.cjs')
async function exercise(){
  const jobs=[],sets=[]
  const add=(pilot,id,az,el,side,phase,page=0)=>{
    const time=(2.95+(id%5)*.19+phase)/(.83+1.8*.092)-.3
    const i=jobs.length
    jobs.push({pilot,id,az,el,target:[.032*side,0,-.009],time,span:.064,mask:true,page})
    return i
  }
  const angles=[0,-.45,.45,-1.02,1.02]
  for(let k=0;k<4;k++){
    for(const el of [-.2,.04,.25])for(let j=0;j<angles.length;j++){
      const side=j%2?-1:1
      const go=t=>add(k,k*5+2,angles[j],el,side,t)
      sets.push([go(-.04),go(.076)])
    }
  }
  const curves=[]
  for(let i=0;i<20;i++){
    const go=(phase,page=0)=>add(i%4,i,0,.0,i%2?-1:1,phase,page)
    curves.push([go(-.064),go(.033),go(.076),go(.139),go(.245),go(-.064,1),go(.076,1)])
  }
  const samples=await review(jobs,{width:330,height:264})
  assert.equal(samples.length,jobs.length)
  let maxLeak=0
  for(const [open,closed] of sets){
    assert(samples[open].skin>21000&&samples[closed].skin>21000,'missing face')
    maxLeak=Math.max(maxLeak,samples[closed].iris)
  }
  console.log('Oblique views',sets.length,'max. exposed pixels on closure',maxLeak)
  const errors=[]
  for(const [open,closed] of sets){
    const gap=samples[open].iris
    if(gap<50||samples[closed].iris>0)errors.push([open,gap,samples[closed].iris])
  }
  for(const [n,curve] of curves.entries()){
    const px=curve.map(k=>samples[k].iris)
    const [open,fall,shut,lift,end,map,reading]=px
    if(shut||reading||Math.min(open,end)<550||fall<=0||fall>=open||lift<=0||lift>=end||map<=0||map>=open)
      errors.push(['curve '+n,px])
  }
  if(errors.length)console.log('Oblique view or blink failures',errors.length,JSON.stringify(errors.slice(0,16)))
  assert.equal(errors.length,0)
  console.log('PASS 20 faces, 4 meshes, 60 view pairs and 20 blink curves across',jobs.length,'frames')
}
exercise().catch(e=>{console.error(e);process.exitCode=1})
