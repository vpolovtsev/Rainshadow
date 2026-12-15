// [FICTIONAL] Shared native-pixel viewer for the offline 4K comparisons.
const mapBox=get('map'),bounds=get('bounds'),zoom=get('zoom')
let lastScene=-1,at=[.5,.5],detail=false
function place(){
 const dims=[3840,2160],area=[frame.clientWidth,frame.clientHeight]
 for(let i=0;i<2;i++){
  const from=Math.round(Math.max(0,Math.min(dims[i]-area[i],dims[i]*at[i]-area[i]/2)))
  frame.style.setProperty(i?'--oy':'--ox',-from+'px')
  bounds.style[i?'top':'left']=from*100/dims[i]+'%'
  bounds.style[i?'height':'width']=area[i]*100/dims[i]+'%'
 }
}
function crop(state){
 detail=state
 document.documentElement.classList.toggle('native',detail)
 mapBox.hidden=!detail
 zoom.setAttribute('aria-pressed',detail)
 zoom.textContent=detail?'Full frame':'See detail'
 get('hint').textContent=detail?'Drag inside the small view or focus it and use the arrow keys. Both frames move together.':'Drag the divider to compare. Double-click an area to inspect it at one image pixel per CSS pixel.'
 place()
}
function centre(e){
 const r=e.currentTarget.getBoundingClientRect()
 at=[(e.clientX-r.x)/r.width,(e.clientY-r.y)/r.height].map(x=>Math.max(0,Math.min(1,x)))
 place()
}
mapBox.onpointerdown=e=>{mapBox.setPointerCapture(e.pointerId);centre(e)}
mapBox.onpointermove=e=>{if(mapBox.hasPointerCapture(e.pointerId))centre(e)}
mapBox.onkeydown=e=>{
 const d={ArrowUp:[0,-1],ArrowDown:[0,1],ArrowLeft:[-1,0],ArrowRight:[1,0]}[e.key]
 if(d){e.preventDefault();at=at.map((x,i)=>Math.max(0,Math.min(1,x+d[i]*.064)));place()}
}
frame.ondblclick=e=>{if(!detail)centre(e);crop(!detail)}
zoom.onclick=()=>crop(!detail)
frame.addEventListener('viewchange',()=>{
 const photo=frame.classList.contains('photo')
 const extra=typeof focusPoint==='function'?focusPoint():null
 const key=active*10+(photo?mode:extra?2:0)
 if(key!==lastScene){
  at=extra||(photo?angles[active][mode-3]:views[active]).slice(-2)
  lastScene=key
  place()
 }
 const url=(photo?get('macro'):frame.classList.contains('screen')?screenShot:hybrid).src
 if(mapBox.firstElementChild.src!==url)mapBox.firstElementChild.src=url
})
new ResizeObserver(place).observe(frame)
document.addEventListener('keydown',e=>{
 if(e.ctrlKey||e.altKey||e.metaKey||e.target.tagName==='SELECT'||e.repeat)return
 if(e.code==='KeyZ')crop(!detail)
})
show(0)
