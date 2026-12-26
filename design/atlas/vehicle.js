// [FICTIONAL] Review the captured game frames at their original clock.
const v=$('film'), seek=$('seek'), split=$('split'), slide=$('slide')
const fps=30, pad=(n,k=2)=>String(n).padStart(k,'0')
const frame=()=>Math.min(total-1,Math.floor(v.currentTime*fps+.0001))
let part=-1,loop=false,ticket=0
function show(n){
 seek.value=n
 $('read').value=pad(n+1,4)+' / '+pad(total,4)
 const i=shots.findLastIndex(shot=>shot[0]<=n)
 const hit=shots[i][4]
 if($('event')){
  $('event').disabled=hit==null
  const tag=shots[i][5]
  $('event').textContent=tag??(hit==null?'Drive past':'At release')
  $('delta').textContent=hit==null?'':(n===hit?(tag??'Release'):((n>hit?'+':'')+(n-hit)+(Math.abs(n-hit)===1?' frame':' frames')))
 }
 if(part===i)return
 part=i
 const [start,model,label,note]=shots[i]
 $('number').textContent=pad(i+1)+' / '+pad(shots.length)
 $('name').textContent=models[model][0]
 $('note').textContent=note
 Array.from($('steps').children).forEach((b,j)=>b.setAttribute('aria-pressed',j===i))
}
function go(n,pause=true){
 if(pause)v.pause()
 n=Math.max(0,Math.min(n,total-1))
 v.currentTime=(n+.25)/fps
 show(n)
}
function play(){
 if(!v.paused){v.pause();return}
 if(frame()>=total-1)go(loop?shots[part][0]:0)
 v.play().catch(error=>{
  if(error.name!=='AbortError')$('status').textContent='Use the link below the shot list to open the movie directly.'
 })
}
function sync(){
 if(v.paused)return
 if(!v.seeking){
  const n=frame()
  if(loop&&n>=(shots[part+1]?.[0]??total))go(shots[part][0],false)
  else show(n)
 }
 ticket=requestAnimationFrame(sync)
}
function shotButtons(){
 $('steps').replaceChildren()
 for(const [n,k,title] of shots){
  const b=document.createElement('button'), t=document.createElement('span')
  t.textContent=pad(Math.floor(n/fps))+'·'+pad(n%fps)
  b.title=models[k][0]+' at frame '+(n+1)
  b.append(t,title)
  b.onclick=()=>go(n)
  $('steps').append(b)
 }
}
shotButtons()
if($('event'))$('event').onclick=()=>go(shots[part][4])
v.onplay=()=>{$('play').textContent='Pause';cancelAnimationFrame(ticket);sync()}
v.onpause=()=>{$('play').textContent='Play';cancelAnimationFrame(ticket)}
v.onended=()=>{if(loop){go(shots[part][0]);play()}else show(total-1)}
v.onseeked=()=>show(frame())
v.onloadedmetadata=()=>{if(Math.round(v.duration*fps)!==total)$('status').textContent='The local movie length has changed.'}
v.onerror=()=>{$('status').textContent='Keep the '+folder+' folder beside this page to play the film offline.'}
$('play').onclick=play
$('prev').onclick=()=>go(+seek.value-1)
$('next').onclick=()=>go(+seek.value+1)
$('speed').onchange=()=>{v.defaultPlaybackRate=v.playbackRate=Number($('speed').value)}
$('loop').onclick=()=>{loop=!loop;$('loop').setAttribute('aria-pressed',loop)}
seek.oninput=()=>go(+seek.value)
function divide(x){
 slide.value=x
 split.style.setProperty('--edgeX',x+'%')
 $('divider').hidden=x===0||x===100
 $('early').hidden=x<22
 $('late').hidden=x>78
 slide.setAttribute('aria-valuetext',Math.round(x)+'% '+($('old').dataset.label?.toLowerCase()??'earlier model'))
}
slide.oninput=()=>divide(+slide.value)
$('left').onclick=()=>divide(100)
$('middle').onclick=()=>divide(50)
$('right').onclick=()=>divide(0)
function select(k){
 const subject=models[k][0],key=models[k][2]??(firstKey+k)
 $('title').textContent=subject
 $('caption').textContent=models[k][1]
 Array.from($('models').children).forEach((b,j)=>b.setAttribute('aria-pressed',j===k))
 if(typeof comparisonViews==='function')comparisonViews(key,subject)
 else for(const [id,file,label] of [['old','old','Earlier'],['latest','new','Current']]){
  $(id).alt=($(id).dataset.label??label)+' '+subject
  $(id).src=folder+'/'+key+'-'+file+'.webp'
 }
 $('stills').replaceChildren(...Object.entries(details[key]).map(([suffix,label])=>{
  const a=document.createElement('a'),im=document.createElement('img')
  const stem=typeof stillSubject==='function'?stillSubject(key):key
  a.href=im.src=folder+'/'+stem+'-'+suffix+'.webp'
  im.alt=subject+' · '+label
  a.append(im,label+' ↗')
  return a
 }))
}
models.forEach(([name],k)=>{
 const b=document.createElement('button')
 b.textContent=name
 b.onclick=()=>select(k)
 $('models').append(b)
})
document.addEventListener('keydown',e=>{
 if(e.altKey||e.ctrlKey||e.metaKey||['INPUT','SELECT','VIDEO'].includes(e.target.tagName))return
 if(e.key==='ArrowLeft'||e.key==='ArrowRight')go(+seek.value+(e.key==='ArrowLeft'?-1:1))
 else if(e.code==='Space'&&e.target.tagName!=='BUTTON')play()
 else if(/^[0-9]$/.test(e.key)&&(+e.key||10)<=shots.length)go(shots[(+e.key||10)-1][0])
 else return
 e.preventDefault()
})
show(0)
select(0)
divide(43)
