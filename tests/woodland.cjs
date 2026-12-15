// [FICTIONAL] Probe the displaced trunk and leaf vertices on the same
// bank as tests/banks.cjs. Uses software GL transform feedback, no window.
'use strict'
const {forest,studio}=require('../pipeline/growth/wood_gl.cjs')
const names=['fir','spruce','alder','lime','oak','hedge','stone']
async function run(){
 let total=0,under=0,most=0
 await studio(names,async(_,page)=>{
  for(const key of names){
   const f=forest[key]
   for(const index of [Math.ceil(f.impact*60),f.frames.length-1]){
    const result=await page.evaluate(o=>globalThis.stand.contacts(o),{key,sample:f.frames[index],time:index/60})
    for(const [i,row] of result.entries()){
     total+=row.valid
     most=Math.min(most,row.lowest)
     under+=row.buried
     console.log(key+(i?'_cap':''),index,row.valid,Math.round(row.lowest*1000),row.buried,Math.round(row.highest*1000),row.compressed)
    }
   }
  }
 },96,true)
 if(total<2000000||under)throw Error(under+' vertices below bank of '+total)
 console.log('PASS',total,'wood, brush and rock vertices at contact and at rest. Worst depth (mm)',most*1000)
}
run().catch(e=>{console.error(e);process.exitCode=1})
