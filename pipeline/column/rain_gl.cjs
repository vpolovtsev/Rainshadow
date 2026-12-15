// [FICTIONAL] Local, software-only rendering of the moving glass shaders.
// Prepare the runtime buffers with pipeline/column/cab_rain.gd first.
'use strict'
const fs=require('node:fs')
const {shader,put,open:stage}=require('../studio.cjs')
const work='.work/rain48/'
const rigs=JSON.parse(fs.readFileSync(work+'cabs.json','utf8'))

async function open(w,h,workload){
 return stage(w,h,async page=>{
  await put(page,'sweep',work+'sweep.rgba',true)
  return workload(page)
 },{rigs,wash:shader('code/column/wash.gdshaderinc')})
}
module.exports={work,rigs,open,shader,put}
