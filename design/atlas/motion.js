// [FICTIONAL] Keep both camera views on the same decoded video frame.
// The fallback images are native stills from the selected instant.
const strip=get('strip'), moving=get('moving'), controls=get('controls'), scrub=get('scrub')
const paint=['earlier','later'].map(id=>get(id).getContext('2d',{alpha:false}))
const rate=30
let reelInfo=null, lastFrame=0
let ready=false, nextPaint=0, wanted=0, revision=0

function clockAt(n){
 scrub.value=n
 get('clock').textContent=String(n+1).padStart(3,'0')+' / '+reelInfo.frames+' · '+(n/rate).toFixed(2)+' s'
 get('phase').textContent=reelInfo.phase(n)
}
function render(time){
 if(!ready||strip.readyState<2||strip.seeking)return
 for(const [i,ctx] of paint.entries()){
  ctx.drawImage(strip,i*1280,0,1280,720,0,0,1280,720)
 }
 get('images').hidden=true
 moving.hidden=false
 frame.setAttribute('aria-busy','false')
 const actual=Math.min(lastFrame,Math.floor(time*rate+.0001))
 clockAt(actual)
 moving.dataset.frame=actual
}
function animate(){
 if(!ready||strip.paused||nextPaint)return
 if('requestVideoFrameCallback' in strip){
  nextPaint=strip.requestVideoFrameCallback((_,info)=>{
   nextPaint=0
   if(!strip.paused){render(info.mediaTime);animate()}
  })
 }else{
  nextPaint=requestAnimationFrame(()=>{
   nextPaint=0
   if(!strip.paused){render(strip.currentTime);animate()}
  })
 }
}
function halt(){
 if(nextPaint){
  if('cancelVideoFrameCallback' in strip)strip.cancelVideoFrameCallback(nextPaint)
  else cancelAnimationFrame(nextPaint)
 }
 nextPaint=0
 get('play').textContent='Play'
 strip.pause()
}
function seek(n){
 halt()
 wanted=Math.max(0,Math.min(n,lastFrame))
 clockAt(wanted)
 if(!ready)return
 // Land inside the requested interval even for a rounded media clock.
 strip.currentTime=(wanted+.25)/rate
}
async function toggle(){
 if(!ready)return
 if(!strip.paused){
  halt()
  seek(Number(scrub.value))
  return
 }
 if(Number(scrub.value)===lastFrame)seek(0)
 const job=revision
 try{
  await strip.play()
  if(job!==revision||strip.paused)return
  get('play').textContent='Pause'
  animate()
 }catch(e){
  if(job===revision&&e.name!=='AbortError')unavailable()
 }
}
function unavailable(){
 halt()
 ready=false
 moving.hidden=controls.hidden=true
 get('images').hidden=false
 frame.setAttribute('aria-busy','false')
 const notice=get('notice')
 notice.replaceChildren('Showing the native stills. This browser could not play the ')
 const link=document.createElement('a')
 link.href=get('filmLink').href
 link.textContent='paired video'
 notice.append(link,'.')
 notice.hidden=false
}
function loadScene(){
 halt()
 revision++
 ready=false
 get('notice').hidden=moving.hidden=controls.hidden=true
 get('images').hidden=false
 delete moving.dataset.frame
 frame.setAttribute('aria-busy','false')
 strip.onloadedmetadata=strip.onseeked=strip.onerror=strip.onended=null
 frame.setAttribute('aria-label',views[active][2])
 const [key,,,,marker]=views[active]
 if(marker===undefined){
  get('caption').textContent='Native 1920 × 1080 stills from the same lot and camera. Hold B to see the earlier frame.'
  return
 }
 const job=revision
 reelInfo=timelineFor(key)
 lastFrame=reelInfo.frames-1
 scrub.max=String(lastFrame)
 get('wall').textContent=reelInfo.first[0]
 get('rear').textContent=reelInfo.second[0]
 const url=folder+'/'+key+'.mp4'
 get('caption').textContent=movieNote
 frame.setAttribute('aria-busy','true')
 get('filmLink').href=url
 wanted=marker
 clockAt(marker)
 strip.onloadedmetadata=()=>{
  if(revision!==job)return
  if(strip.videoWidth!==2560||strip.videoHeight!==720||Math.abs(strip.duration-reelInfo.frames/rate)>.01){
   unavailable()
   return
  }
  ready=true
  controls.hidden=false
  strip.playbackRate=Number(get('speed').value)
  seek(wanted)
 }
 strip.onseeked=()=>{if(revision===job)render(strip.currentTime)}
 strip.onended=()=>{halt();render(strip.currentTime)}
 strip.onerror=()=>{if(revision===job)unavailable()}
 strip.src=url
 strip.load()
}
scrub.oninput=()=>seek(Number(scrub.value))
get('play').onclick=toggle
get('back').onclick=()=>seek(Number(scrub.value)-1)
get('ahead').onclick=()=>seek(Number(scrub.value)+1)
get('wall').onclick=()=>seek(reelInfo.first[1])
get('rear').onclick=()=>seek(reelInfo.second[1])
get('speed').onchange=e=>{strip.playbackRate=Number(e.target.value)}
frame.addEventListener('scenechange',loadScene)
window.addEventListener('keydown',e=>{
 if(e.defaultPrevented||e.ctrlKey||e.metaKey||e.altKey||e.target.matches('select'))return
 if(['ArrowLeft','ArrowRight'].includes(e.key)&&!e.target.matches('input')){
  show((active+(e.key==='ArrowLeft'?-1:1)+views.length)%views.length)
 }else if(!ready)return
 else if(e.code==='KeyK'){if(!e.repeat)toggle()}
 else if(e.key===','||e.key==='.')seek(Number(scrub.value)+(e.key===','?-1:1))
 else return
 e.preventDefault()
})
document.addEventListener('visibilitychange',()=>{if(document.hidden)halt()})
loadScene()
