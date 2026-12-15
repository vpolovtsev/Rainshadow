// [FICTIONAL] Player footage controls.
const reel=get('reel'),clip=get('release')
reel.addEventListener('toggle',()=>{if(!reel.open)clip.pause()})
for(const chapter of get('clips').children)chapter.onclick=()=>{
 clip.currentTime=Number(chapter.dataset.time)
 clip.play().catch(()=>clip.focus())
}
function guide(){
 if(detail)get('hint').textContent='Drag in the small view or focus it and use the arrow keys to move.'
 else if(frame.classList.contains('split'))get('hint').textContent='Drag the divider to compare. Double-click to see the original pixels.'
 else get('hint').textContent='Double-click an area to inspect it at full resolution. Hold B to see the first view.'
}
frame.addEventListener('viewchange',guide)
zoom.addEventListener('click',guide)
frame.addEventListener('dblclick',guide)
document.addEventListener('keydown',guide)
guide()

// [FICTIONAL] Cameras record at 30 Hz. Seek to the middle of the
// requested frame so rounding cannot select the preceding one.
{
 const marks=Array.from(get('clips').children)
 const bar=document.createElement('div')
 bar.id='shuttle'
 bar.setAttribute('role','group')
 bar.setAttribute('aria-label','Inspect the animation')
 const label=document.createElement('span')
 label.id='reel-position'
 const add=(id,text,hint,act)=>{
  const b=document.createElement('button')
  b.id=id
  b.type='button'
  b.textContent=text
  b.title=hint
  b.setAttribute('aria-label',hint)
  b.onclick=act
  bar.append(b)
  return b
 }
 const count=()=>Number.isFinite(clip.duration)?Math.round(clip.duration*30):0
 const frameNumber=()=>Math.max(0,Math.min(count()-1,Math.floor(clip.currentTime*30+.001)))
 const step=by=>{
  if(!count())return
  clip.pause()
  const nextFrame=Math.max(0,Math.min(count()-1,frameNumber()+by))
  clip.currentTime=(nextFrame+.5)/30
  refresh()
 }
 const previous=add('reel-prev','−1 frame','Previous frame',()=>step(-1))
 const next=add('reel-next','+1 frame','Next frame',()=>step(1))
 bar.append(label)
 const rates=[.25,.5,1]
 const options=rates.map((rate,i)=>add('reel-rate-'+i,rate+'×','Play at '+rate+' times speed',()=>{
  clip.playbackRate=rate
  refresh()
 }))
 let shown=-1
 function refresh(time){
  const total=count(),f=typeof time==='number'?Math.min(total-1,Math.round(time*30)):frameNumber()
  if(typeof time==='number'&&shown===f)return
  shown=f
  previous.disabled=f<=0
  next.disabled=f>=total-1
  label.textContent=total?'Frame '+(f+1)+' / '+total:'Preparing'
  for(const [i,b] of options.entries())b.setAttribute('aria-pressed',rates[i]===clip.playbackRate)
  for(const [i,b] of marks.entries()){
   const from=Math.round(Number(b.dataset.time)*30)
   const to=marks[i+1]?Math.round(Number(marks[i+1].dataset.time)*30):total
   if(f>=from&&f<to)b.setAttribute('aria-current','true')
   else b.removeAttribute('aria-current')
  }
 }
 if('requestVideoFrameCallback' in clip){
  const presented=(_now,metadata)=>{
   if(!clip.paused&&!clip.seeking)refresh(metadata.mediaTime)
   clip.requestVideoFrameCallback(presented)
  }
  clip.requestVideoFrameCallback(presented)
 }
 for(const event of ['loadedmetadata','timeupdate','seeking','seeked','ended','pause','ratechange'])clip.addEventListener(event,refresh)
 reel.addEventListener('keydown',e=>{
  if(e.ctrlKey||e.altKey||e.metaKey||e.shiftKey||!reel.open||!['.',','].includes(e.key))return
  e.preventDefault()
  step(e.key==='.'?1:-1)
 })
 reel.append(bar)
 refresh()
}
