// [FICTIONAL] Night road, four virtual cameras in a software studio.
// Run night_drive.gd, rain_print.py --street and the rain/glass prerequisites.
// Uses the exported meshes and shader functions. No gameplay timing here.
'use strict'
const {open,setup,put,shader,work}=require('./lights_gl.cjs')
const fs=require('node:fs'),path=require('node:path')
const output='.work/cards/headlights/'
const slate=process.argv.indexOf('--shoot')
const picked=process.argv.slice(2).map(Number)
const first=slate>0?Number(process.argv[slate+1]):0
const last=slate>0?Number(process.argv[slate+2]):383
const takes=slate>0?Array.from({length:last+1-first},(_,i)=>i+first):picked.length?picked:[0,50,115,159,202,262,290,329]
const full=slate>0||process.env.DRIVE_FULL==='1'
const width=full?1536:1024
const height=full?960:640

async function review(page){
 if(slate>0)fs.mkdirSync(output,{recursive:true})
 const roll=[93,92,150,90]
 const ids=[...new Set(takes.map(i=>roll[Math.floor(i/96)]))]
 await setup(page,ids,true)
 await put(page,'tyre',work+'tyre.bin')
 await put(page,'survey','assets/terrain/survey.bin',true)
 for(const name of ['photos','detail','beam','weathering'])await put(page,name,work+name+'.rgba',true)
 await page.evaluate(require('./tyres_gl.cjs'),shader('code/column/rolling.gdshader'))
 await page.evaluate(require('./rainfall_gl.cjs'),{source:shader('code/atmos/precipitation.gdshader'),count:24600,gain:.79})
 const road=shader('code/terrain/surface.gdshader')
 const part=(a,b)=>road.slice(road.indexOf(a),road.indexOf(b,road.indexOf(a)))
 const ground=part('struct Layer','};')+'};\n'+part('Layer scan(','Layer field(')
   +part('Layer macadam(','void fragment()').replace('stratum(15.,','stratum(1.,').replace('stratum(7.0,','stratum(0.,')
 const soaking=part('float bed = .61','vec2 waves').replace('mat.grain','tar.grain')
 await page.evaluate(require('./road_gl.cjs'),{ground,soaking})
 await page.evaluate(roll=>{
  function vehicle(spec){
   const {id,t,body,camera,pose,wet,evening}=spec
   gl.enable(gl.DEPTH_TEST)
   gl.depthFunc(gl.LEQUAL)
   cab.use()
   setRig(cab,id)
   frame(...camera)
   gl.uniformMatrix4fv(cab('MODEL_MATRIX'),false,body)
   gl.uniform1f(cab('wetness'),wet)
   gl.uniform1f(cab('evening'),evening)
   gl.uniform1f(cab('field_time'),t)
   gl.uniform1f(cab('patina'),id*.61803399%1)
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
   rubber(camera,pose,evening,wet)
   lamps(spec)
  }
  function flip([x,y,z]){return [x,-y,z]}
  function sweep(x){let t=Math.max(0,Math.min(1,x));return t*t*(3-2*t)}
  globalThis.frameCapture=i=>{
   const take=Math.floor(i/96),id=roll[take]
   const s=i%96,t=s/24+.15,u=s/95
   const pose=plans[id].take[s]
   const {signals,body,travel}=pose
   const intact=[1,1,1,1]
   let camera,power=1,evening=.98,wet=.91
   if(!take){
    camera=[[-.45+.22*u,1.445+.056*u,-2.92],[-1.57+1.88*u,.141-.277*u,-4.753],3.38-.75*u]
    evening=.757+.239*sweep(u*1.46)
    power=.376+.624*sweep(u*1.46)
   }
   if(take===1){
    camera=[[-.07,1.09-.114*u,-3.07],[-5.2+2.974*u,.263+.24*u,-7.7],7.61-.89*u]
   }
   if(take===2){
    camera=[[-.22-.419*u,.686+.17*u,3.115],[-1.87+.939*u,.197-.093*u,4.013],4.62-2.419*u]
    evening=.948
   }
   if(take===3){
    camera=[[-.04-.57*u,1.11-.029*u,-2.27],[.39-1.27*u,.341-.194*u,-3.69+2.1*u],2.53-1.61*u]
    evening=.859
    intact[0]=1.-sweep((u-.396)*5.5)*(.91+.09*Math.sin(s*.93))
    if(u>.641)intact[0]=0
   }
   const spec={id,camera,t,pose,signals,intact,travel,body,evening,power,wet}
   mirror.begin()
   vehicle({...spec,camera:[flip(camera[0]),flip(camera[1]),camera[2]]})
   mirror.develop()
   main.begin()
   backdrop(spec)
   vehicle(spec)
   rain(spec)
   main.develop()
   screenGrade(spec)
   return canvas.toDataURL('image/png').split(',')[1]
  }
 },roll)
 for(const i of takes){
  const data=await page.evaluate(i=>frameCapture(i),i)
  const name='drive'+String(i).padStart(3,'0')+'.png'
  fs.writeFileSync(path.join(slate>0?output:work,name),Buffer.from(data,'base64'))
  if(slate<0||i%24===0||i===last)console.log('frame',i)
 }
}
open(width,height,review).catch(error=>{console.error(error);process.exitCode=1})
