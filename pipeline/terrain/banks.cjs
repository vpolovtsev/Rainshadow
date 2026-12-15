// [FICTIONAL] Local material study with the released vertex, material and
// clod motion functions. A single sun, light map and lens replace the game
// sky and camera. Export tests/banks.gd -- --swatches --materials first.
'use strict'
const fs=require('node:fs')
const path=require('node:path')
const {spawnSync}=require('node:child_process')
const {withRenderer,loadMaterials,shade,plan}=require('./soil_gl.cjs')
const args=process.argv.slice(2)
const root='.work/cards/banks/'
const count=288
const pace=24
fs.mkdirSync(root,{recursive:true})

function pose(i){
 const shot=Math.floor(i/96)
 const x=(i%96)/95
 const p=x*x*(3-2*x)
 const drift=.51*x+.49*p
 const mode=2
 if(shot===0)return {mode,eye:[98.13+drift*.46,3.16-.33*drift,-100.18+.12*drift],
  center:[96.27-.15*x,-.22-.115*drift,-96.51+.238*drift],fov:42-4.8*drift,time:i/48}
 if(shot===1){
  const {spot,bearing}=plan.focus
  const angle=bearing+.55-.544*drift
  const slope=.364+.056*drift
  const range=2.02-.5*drift
  const eye=[spot[0]+Math.sin(angle)*Math.cos(slope)*range,
    spot[1]+Math.sin(slope)*range,spot[2]+Math.cos(angle)*Math.cos(slope)*range]
  return {mode,eye,center:spot,fov:29.-4.*drift,time:2.+i/pace,side:true}
 }
 return {mode,eye:[97.85+.66*drift,1.155-.30*drift,-101.17+.41*drift],
  center:[97.34+.51*drift,.115-.073*drift,-99.2-.13*drift],fov:31.8-.7*drift,time:3.+i/pace}
}
const filename=(i,preview)=>root+(preview?'trial':'bank')+String(i).padStart(3,'0')+'.png'
async function render(){
 const preview=!args.includes('--film')
 const jobs=preview?args.filter(x=>/^\d+$/.test(x)).map(Number):Array.from({length:count},(_,i)=>i)
 if(!jobs.length||jobs.some(i=>i<0||i>=count))throw Error('Use --film, --pack or frame numbers 0 to 287')
 await withRenderer(true,async page=>{
  await loadMaterials(page)
  for(const i of jobs){
   const dest=filename(i,preview)
   if(args.includes('--resume')&&fs.existsSync(dest))continue
   const then=performance.now()
   const image=await page.evaluate(shade,pose(i))
   const bytes=Buffer.from(image.split(',')[1],'base64')
   fs.writeFileSync(dest+'.part',bytes)
   fs.renameSync(dest+'.part',dest)
   console.log('Frame',i,'duration',((performance.now()-then)*.001).toFixed(3))
  }
 },true)
}
function pack(){
 const folder='.work/video19/imageio_ffmpeg/binaries'
 const exe=path.resolve(folder,fs.readdirSync(folder).find(k=>k.startsWith('ffmpeg')&&k.endsWith('.exe')))
 for(let i=0;i<count;i++)if(!fs.existsSync(filename(i,false)))throw Error('Missing image '+i)
 const tmp=root+'check.mp4'
 const cmd=['-loglevel','error','-y','-framerate',String(pace),'-i',root+'bank%03d.png','-frames:v',String(count),
  '-pix_fmt','yuv420p','-c:v','libx264','-crf','14','-preset','slow','-threads','8','-movflags','faststart',tmp]
 const r=spawnSync(exe,cmd,{windowsHide:true,stdio:'inherit'})
 if(r.status!==0)throw Error('Encoder failed '+r.status)
 fs.renameSync(tmp,'.work/cards/Bank-study.mp4')
}
if(args.includes('--pack'))pack()
else render().catch(e=>{console.error(e);process.exitCode=1})
