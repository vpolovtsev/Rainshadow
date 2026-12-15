// [FICTIONAL] Run pipeline/column/cab_rain.gd before this software test.
// Run the actual shader over both mesh levels and compare it with a
// rotation about the pane normal. Trace the middle of the rubber strip
// over the *exported* time table, including its second pass near the pin.
'use strict'
const assert=require('node:assert/strict')
const {work,rigs,open,shader,put}=require('../pipeline/column/rain_gl.cjs')

async function articulation(page){
 await page.evaluate(()=>{
  const at=compile(wash+`
    layout(location=0) in vec3 value;
    layout(location=1) in vec3 axis;
    layout(location=2) in vec2 tag;
    layout(location=3) in vec4 paint;
    uniform vec3 state;
    uniform vec3 clocking;
    uniform bool sample_surface;
    out vec4 position;
    out vec3 direction;
    void main(){
     vec3 p=value, n=axis;
     float key=.0;
     if(sample_surface) {
      p=wash_trace(p.xy,clocking);
     } else if(motor_running(state.x,state.y,state.z)) {
      if(tag.y < -30.5) {
       key=tag.y > -31.5 ? 1. : 2.;
       wash_driven(p,n,key==1.,clocking);
      } else if(tag.y > -29.5) key=wash_motion(p,n,paint.r,clocking);
     }
     position=vec4(p,key);
     direction=n;
     gl_Position=vec4(p,1.);
    }`, 'out vec4 result;void main(){result=vec4(0.);}', ['position','direction'])
  bind(at,'passes',0,'sweep',2304,1024)
  gl.enable(gl.RASTERIZER_DISCARD)
  const result=gl.createBuffer()
  const output=gl.TRANSFORM_FEEDBACK_BUFFER
  function sample(n,phase,wet=.91,damage=.0,loose=.0,surface=false){
   const feedback=new Float32Array(7*n)
   gl.uniform3f(at('state'),wet,damage,loose)
   gl.uniform3f(at('clocking'),phase*.605,.605,1.91)
   gl.uniform1i(at('sample_surface'),surface?1:0)
   gl.bindBuffer(output,result)
   gl.bufferData(output,feedback.byteLength,gl.DYNAMIC_READ)
   gl.bindBufferBase(output,0,result)
   gl.beginTransformFeedback(gl.POINTS)
   gl.drawArrays(gl.POINTS,0,n)
   gl.endTransformFeedback()
   gl.getBufferSubData(output,0,feedback)
   gl.bindBufferBase(output,0,null)
   check()
   return feedback
  }
  const sub=(a,b)=>a.map((v,i)=>v-b[i])
  const add=(a,b)=>a.map((v,i)=>v+b[i])
  const mul=(a,k)=>a.map(v=>v*k)
  const dot=(a,b)=>a[0]*b[0]+a[1]*b[1]+a[2]*b[2]
  const cross=([x,y,z],[i,j,k])=>[y*k-z*j,z*i-x*k,x*j-y*i]
  const delta=(a,b)=>Math.hypot(...sub(a,b))
  function solver(id,fraction){
   const [h,z,r,s,a,b,u]=setRig(at,id)
   const pane=(x,y,d)=>[s*x,h+y,z+r*y+u*x-d]
   const base=pane(.78,-.018,.055),joint=pane(.485,.098,.058)
   const n=mul([-u/s,-r,1],1/Math.hypot(u/s,r,1))
   function rotate(v,angle){
    const t=-angle*(.5-.5*Math.cos(Math.PI*Math.min(2,fraction)))
    return add(add(mul(v,Math.cos(t)),mul(cross(n,v),Math.sin(t))),mul(n,dot(v,n)*(1-Math.cos(t))))
   }
   const lift=add(base,rotate(sub(joint,base),a))
   function turn(v,sign,arm=false,unit=false){
    const flip=([x,y,z])=>[x*sign,y,z]
    const value=flip(v)
    const dir=rotate(unit?value:sub(value,joint),arm?a:b)
    return flip(unit?dir:add(lift,dir))
   }
   function rubber(t,sign){
    const point=turn(pane(.168+.697*t,.084+.029*t,.035),1)
    const v=sub(point,mul(n,dot(sub(point,pane(0,0,0)),n)))
    return [v[0]*sign,v[1],v[2]]
   }
   return {turn,rubber}
  }
  function testCab(id,donor,fine,clips=false){
   const {verts,indices,attrib:[p,n],drop}=upload(buffers.cab)
   const breakdown=[0,0,0]
   let difference=0,rotated=0
   const solve=solver(id,.741)
   const moved=sample(verts,.741)
   for(let i=0;i<verts;i++){
    const j=i*7, k=i*3, key=moved[j+3]
    breakdown[key]++
    if(!key){
     for(let d=0;d<3;d++){
      if(p[k+d]!==moved[j+d]||n[k+d]!==moved[j+4+d])throw Error('Fixed trim moved')
     }
     continue
    }
    const side=Math.sign(p[k])
    difference=Math.max(difference,delta(solve.turn([...p.subarray(k,k+3)],side,key===1),moved.subarray(j,j+3)))
    rotated=Math.max(rotated,delta(solve.turn([...n.subarray(k,k+3)],side,key===1,true),moved.subarray(j+4,j+7)))
   }
   for(let i=0;i<indices.length;i+=3){
    const one=moved[7*indices[i]+3]
    for(let k=1;k<3;k++)if(moved[7*indices[i+k]+3]!==one)throw Error('Split triangle on '+id)
   }
   if(donor===id)for(const args of [[.08,0,0],[.23,0,0],[.91,.78,0],[.91,.07,1],[.91,.999,0]]){
    const still=sample(verts,.67,...args)
    for(let i=0;i<verts;i++){
     if(still[i*7+3]!==0)throw Error('Disabled wiper is running')
     for(let k=0;k<3;k++)if(still[i*7+k]!==p[i*3+k])throw Error('Parked position moved')
    }
   }
   drop()
   if(clips){
    if(!breakdown.every(n=>n>30))throw Error('Incomplete trim '+breakdown)
    return {difference,rotated,verts,moving:breakdown[1]+breakdown[2]}
   }
   const want=donor===90?[0,0]:!fine?[96,192]:({91:[144,432],92:[96,240],93:[144,384]})[donor]
   if(breakdown[1]!==want[0]||breakdown[2]!==want[1])throw Error('Vertex selection '+id+' '+fine+' '+breakdown)
   return {difference,rotated,verts,moving:breakdown[1]+breakdown[2]}
  }
  function testSurface(){
   gl.bindVertexArray(null)
   const vbo=gl.createBuffer()
   gl.bindBuffer(gl.ARRAY_BUFFER,vbo)
   gl.enableVertexAttribArray(0)
   gl.vertexAttribPointer(0,3,gl.FLOAT,false,0,0)
   let minimum=1,lip=1,points=0
   for(const id of [91,92,93]){
    for(let step=0;step<=64;step++){
     const phase=step/32
     const {rubber}=solver(id,phase)
     const xyz=[]
     for(let k=0;k<=32;k++)for(const sign of [1,-1])xyz.push(...rubber(k/32,sign))
     gl.bufferData(gl.ARRAY_BUFFER,new Float32Array(xyz),gl.DYNAMIC_DRAW)
     const film=sample(xyz.length/3,phase,.91,0,0,true)
     for(let p=0;p<film.length;p+=7){
      minimum=Math.min(minimum,film[p])
      lip=Math.min(lip,film[p+1])
      points++
     }
    }
   }
   gl.disableVertexAttribArray(0)
   gl.deleteBuffer(vbo)
   gl.deleteBuffer(result)
   gl.disable(gl.RASTERIZER_DISCARD)
   check()
   return {minimum,lip,points}
  }
  Object.assign(globalThis,{testCab,testSurface})
 })
 let difference=0,rotated=0,moving=0,verts=0
 for(const [id,donor] of rigs)for(const fine of [false,true]){
  await put(page,'cab',work+'body'+id+'_trim'+(fine?'_fine':'')+'.bin')
  const row=await page.evaluate(args=>testCab(...args),[id,donor,fine])
  difference=Math.max(difference,row.difference)
  rotated=Math.max(rotated,row.rotated)
  moving+=row.moving
  verts+=row.verts
 }
 for(const id of [91,92,93]){
  await put(page,'cab',work+'body'+id+'_springs.bin')
  const row=await page.evaluate(id=>testCab(id,id,false,true),id)
  difference=Math.max(difference,row.difference)
  rotated=Math.max(rotated,row.rotated)
  moving+=row.moving
  verts+=row.verts
 }
 const surface=await page.evaluate(()=>testSurface())
 console.log({verts,moving,difference,rotated,...surface})
 assert.equal(rigs.length,16)
 assert.ok(difference<.00008&&rotated<.00012)
 assert.ok(surface.minimum>.999&&surface.lip>.985)
}

// [FICTIONAL] Exercise moving and pinned drops on exactly the same
// charts as the building glass. There should be no residual film where
// a pane is absent, nor a time-dependent pattern on a paused field.
async function water(page){
 const result=await page.evaluate(({source,layout})=>{
  const at=compile(`void main(){
   vec2 q=vec2((gl_VertexID<<1)&2,gl_VertexID&2);
   gl_Position=vec4(q*2.-1.,0.,1.);
  }`,source+`
    uniform vec4 setting;
    uniform vec4 tag;
    uniform float number;
    uniform bool wipe;
    out vec4 colour;
    void main(){
     vec2 q=gl_FragCoord.xy/vec2(320.,200.);
     vec4 v=rain_window(q,tag,37,setting.w,setting.y,setting.x,setting.z);
     if(wipe)v=rain_glass(q*vec2(.48,.3),.3,setting.x,number,vec3(setting.w,0.,0.),setting.z);
     if(any(isnan(v))||any(isinf(v))||min(v.z,v.w)<.0||v.z>1.||v.w>1.21||max(abs(v.x),abs(v.y))>.87)
      colour=vec4(.0,1.,1.,1.);
     else colour=vec4(v.xy*.5+.5,v.z+.49*v.w,1.);
    }`)
  gl.uniform4fv(at('tag'),layout[0].slice(1))
  function capture(time,wet=.91,pixel=.0015,cut=0,wipe=false,number=2.865){
   gl.uniform4f(at('setting'),time,wet,pixel,cut)
   gl.uniform1i(at('wipe'),wipe?1:0)
   gl.uniform1f(at('number'),number)
   gl.drawArrays(gl.TRIANGLES,0,3)
   const image=new Uint8Array(w*h*4)
   gl.readPixels(0,0,w,h,gl.RGBA,gl.UNSIGNED_BYTE,image)
   check()
   let n=0,sum=0
   for(let k=0;k<image.length;k+=4){
    if(!image[k]&&image[k+1]===255)throw Error('Water beyond range')
    if(image[k+2]>7)n++
    sum+=image[k+2]
   }
   return {image,n,sum}
  }
  function diff(a,b){
   let delta=0
   for(let k=0;k<a.image.length;k+=4)if(Math.abs(a.image[k+2]-b.image[k+2])>10)delta++
   return delta/(w*h)
  }
  const fields=[]
  for(const row of layout){
   gl.uniform4fv(at('tag'),row.slice(1))
   const dry=capture(12,.08),snow=capture(12,.23),broken=capture(12,.91,.0015,1),far=capture(12,.91,.018)
   const wet=capture(12),next=capture(12.69),paused=capture(12)
   if(dry.sum+snow.sum+broken.sum+far.sum||diff(wet,paused))throw Error('Water outside opening '+row[0])
   fields.push({id:row[0],n:wet.n/(w*h),changed:diff(wet,next)})
  }
  const swatch=(x,num)=>capture(11,.91,.0015,x,true,num)
  const wet=swatch(0),cleared=swatch(1),second=swatch(0,3.109)
  return {fields,wiped:cleared.sum/wet.sum,diversity:diff(wet,second)}
 },{source:shader('code/hamlet/glass.gdshaderinc')+'\n'+shader('code/hamlet/rain.gdshaderinc'),
    layout:JSON.parse(require('node:fs').readFileSync('.work/occupied/layouts.json','utf8'))})
 const values=result.fields.map(x=>x.n),changes=result.fields.map(x=>x.changed)
 console.log('rain on',values.length,'frames, coverage',Math.min(...values),Math.max(...values),
  'moving',Math.min(...changes),Math.max(...changes),'after pass',result.wiped,'different panes',result.diversity)
 assert.equal(values.length,21)
 assert.ok(values.every(v=>v>.014&&v<.5))
 assert.ok(changes.every(v=>v>.009&&v<.25)&&result.diversity>.07)
 assert.ok(result.wiped<.01)
}

open(320,200,async page=>{
 await articulation(page)
 await water(page)
 console.log('PASS rigid blades, pane coverage, rain, sweep, empty glass, distance and pause')
}).catch(e=>{console.error(e);process.exitCode=1})
