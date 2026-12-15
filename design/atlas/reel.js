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
