// [FICTIONAL] Offscreen checks of the terrain material, independent of the
// engine's display driver. First export tests/banks.gd -- --swatches --materials.
// Add --draw to produce material proofs using all 21 texture layers.
'use strict'
const fs=require('node:fs')
const assert=require('node:assert/strict')
const {withRenderer,loadMaterials,shade,plan,root}=require('../pipeline/terrain/soil_gl.cjs')
const draw=process.argv.includes('--draw')
async function test(){
 await withRenderer(draw,async page=>{
  const geometry=await page.evaluate(topology)
  fs.writeFileSync(root+'geometry.json',JSON.stringify(geometry,null,2))
  console.log(geometry.samples,geometry.seams)
  assert.ok(geometry.samples.mound<.006&&geometry.samples.err<.0025,'contact heights disagree')
  for(const s of geometry.seams){
   assert.equal(s.open,0,'unmatched tile edge')
   assert.ok(s.gap<.00012,'height mismatch on a shared edge')
   assert.equal(s.inverted,0,'folded triangle')
  }
  console.log('PASS surface, contact samples and continuous terrain across all three qualities')
  if(draw)await proof(page)
 })
}

function topology(){
 const {gl,idx,refs,set,check,cfg,plan,samples,grid,buffer,useTiles}=globalThis.lab
 function feedback(n,instances){
  const out=new Float32Array(n*instances*4)
  const data=buffer(gl.TRANSFORM_FEEDBACK_BUFFER,out.byteLength,gl.DYNAMIC_COPY)
  gl.bindBufferBase(gl.TRANSFORM_FEEDBACK_BUFFER,0,data)
  gl.enable(gl.RASTERIZER_DISCARD)
  gl.beginTransformFeedback(gl.POINTS)
  gl.drawArraysInstanced(gl.POINTS,0,n,instances)
  gl.endTransformFeedback()
  gl.disable(gl.RASTERIZER_DISCARD)
  gl.getBufferSubData(gl.TRANSFORM_FEEDBACK_BUFFER,0,out)
  gl.bindBufferBase(gl.TRANSFORM_FEEDBACK_BUFFER,0,null)
  gl.deleteBuffer(data)
  check()
  return out
 }
 cfg(plan.views[1])
 gl.bindVertexArray(samples)
 set('query',1)
 const measured=feedback(refs.length/4,1)
 let err=0,mound=0
 for(let i=0;i<refs.length;i+=4){
  err=Math.max(err,Math.abs(refs[i+2]-measured[i]))
  mound=Math.max(mound,Math.abs(refs[i+3]-measured[i+1]))
 }
 set('query',0)
 const seams=[]
 for(const v of plan.views){
  cfg(v)
  useTiles(v.tiles)
  const N=65*65
  const arr=feedback(N,v.tiles.length)
  const edges=new Map()
  let inverted=0,pairs=0,gap=0,triangles=0
  function edge(i,j){
   let a=i*4,b=j*4
   if(arr[a]===arr[b]&&arr[a+2]===arr[b+2]){
    gap=Math.max(gap,Math.abs(arr[a+1]-arr[b+1]))
    return
   }
   if(arr[a]>arr[b]||arr[a+2]>arr[b+2])[a,b]=[b,a]
   const x=.5*(arr[a]+arr[b])-plan.center[0],z=.5*(arr[a+2]+arr[b+2])-plan.center[1]
   if(x*x+z*z>19.*19.)return
   const key=[arr[a],arr[a+2],arr[b],arr[b+2]].join('/')
   if(!edges.has(key)){edges.set(key,[a,b]);return}
   const [u,v]=edges.get(key)
   gap=Math.max(gap,Math.abs(arr[a+1]-arr[u+1]),Math.abs(arr[b+1]-arr[v+1]))
   pairs++
   edges.delete(key)
  }
  for(let k=0;k<v.tiles.length;k++){
   const first=k*N
   for(let i=0;i<64;i++){
    const a=first+i,b=first+i*65
    edge(a,a+1);edge(a+4160,a+4161)
    edge(b,b+65);edge(b+64,b+129)
   }
   for(let i=0;i<idx.length;i+=3){
    const a=4*(first+idx[i]),b=4*(first+idx[i+1]),c=4*(first+idx[i+2])
    const det=(arr[b]-arr[a])*(arr[c+2]-arr[a+2])-(arr[c]-arr[a])*(arr[b+2]-arr[a+2])
    if(!Number.isFinite(det)||!Number.isFinite(arr[a+1]))throw Error('Invalid vertex')
    if(det< -1e-9)inverted++
    if(det>1e-9)triangles++
   }
  }
  seams.push({mode:v.mode,inverted,triangles,gap,pairs,open:edges.size,edges:[...edges.keys()].slice(0,3)})
 }
 gl.bindVertexArray(grid)
 return {samples:{n:refs.length/4,err,mound},seams}
}

test().catch(e=>{console.error(e);process.exitCode=1})

async function proof(page){
 await loadMaterials(page)
 const focus=plan.focus
 for(const [label,mode,eye,center,fov,time] of [
  ['high',1,[98.375,2.9,-99.875],[96.1,-.32,-96.3],40],
  ['air',2,[98.375,2.9,-99.875],[96.1,-.17,-96.3],40,.57],
  ['after',2,[98.375,2.9,-99.875],[96.1,-.32,-96.3],40,2.],
  ['sod',2,focus.view.eye,focus.spot,30],
  ['rim',2,[98.3,1.1,-101.12],[97.7,.07,-99.15],33],
  ['bank',2,[97.75,.85,-99.96],[97.32,-.12,-98.55],38],
  ['fast',0,[98.375,2.9,-99.875],[96.1,-.32,-96.3],40]
 ]){
  const img=await page.evaluate(shade,{mode,eye,center,fov,time,side:label==='sod'})
  fs.writeFileSync(root+label+'.png',Buffer.from(img.split(',')[1],'base64'))
  console.log('PASS',label)
 }
}
