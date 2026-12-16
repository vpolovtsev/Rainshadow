// [FICTIONAL] Display lossless crops at one common frame index.
const $=s=>document.querySelector(s)
const labels=[
 ['edges','2× MSAA','Independent frames'],
 ['temporal','TAA','Default'],
 ['fidelity','FSR 2','Native resolve']
]
const byId=new Map()
const statusLine=$('#status'), slider=$('#frames'), play=$('#play')
const buttons=labels.map(([key,title,tag],idx)=>{
 const button=document.createElement('button')
 button.className='view'
 button.setAttribute('aria-pressed','false')
 button.innerHTML='<span class="title"><b>'+title+'</b><span>'+tag+'</span></span>'+
  '<canvas width="424" height="256"></canvas><span class="numbers">Pan flicker <b></b></span>'
 button.onclick=()=>enlarge(idx)
 $('#panels').append(button)
 return button
})
let films=[],place='roof',still=9,active=-1,running=false,epoch=0,serial=0
function draw(canvas,img){
 canvas.getContext('2d',{alpha:false}).drawImage(img,424*(still%4),256*Math.floor(still/4),424,256,0,0,424,256)
}
function show(frame){
 if(!films.length)return
 still=(frame+40)%40
 for(let i=0;i<3;i++)draw(buttons[i].querySelector('canvas'),films[i])
 if(active>=0)draw($('#large'),films[active])
 slider.value=still
 $('#counter').textContent=String(still+1).padStart(2,'0')+' / 40'
}
function enlarge(i){
 if(!films.length)return
 active=i===active?-1:i
 buttons.forEach((b,k)=>b.setAttribute('aria-pressed',k===active))
 $('.detail').hidden=active<0
 if(active>=0){
  $('#caption').textContent=labels[active][1]+' · '+(place==='roof'?'Lodge':'Field')+' · Pixel detail'
  show(still)
  if(innerWidth<735) $('.detail').scrollIntoView({block:'center'})
 }
}
function stop(){
 cancelAnimationFrame(epoch)
 play.textContent='Play'
 running=false
}
function run(){
 if(running)return stop()
 if(!films.length)return
 running=true
 play.textContent='Pause'
 const offset=still,start=performance.now()
 const tick=now=>{
  const next=(offset+Math.floor(Math.max(0,now-start)*.03*Number($('#rate').value)))%40
  if(next!==still)show(next)
  if(running)epoch=requestAnimationFrame(tick)
 }
 epoch=requestAnimationFrame(tick)
}
function step(n){stop();show(n)}
async function load(key){
 stop()
 const nonce=++serial
 const controls=[play,slider,$('#back'),$('#forward'), ...buttons]
 controls.forEach(b=>b.disabled=true)
 statusLine.textContent='Reading lossless frames…'
 try{
  const pack=await Promise.all(labels.map(async ([mode])=>{
   const id=mode+'-'+key
   if(!byId.has(id)){
    const img=new Image()
    img.src='sampling/'+id+'.webp'
    await img.decode()
    if(img.naturalWidth!==1696||img.naturalHeight!==2560)throw Error('size')
    byId.set(id,img)
   }
   return byId.get(id)
  }))
  if(nonce!==serial)return
  place=key
  films=pack
  document.querySelectorAll('[data-place]').forEach(b=>b.setAttribute('aria-pressed',b.dataset.place===key))
  $('#hint').textContent=(key==='roof'?'Watch the diagonal railing and the edges of the windows.':'Follow individual branches and patches of grass against the snow.')+
    ' Select a panel for a closer look.'
  buttons.forEach((b,i)=>{
   b.querySelector('.numbers b').textContent=metrics[labels[i][0]+'-'+key][2].toFixed(3)
  })
  controls.forEach(b=>b.disabled=false)
  if(active>=0)$('#caption').textContent=labels[active][1]+' · '+(place==='roof'?'Lodge':'Field')+' · Pixel detail'
  show(still)
  statusLine.textContent='424 × 256 pixels per panel · Lossless RGB · Camera turns from frame 11'
 }catch{
  if(nonce===serial)statusLine.textContent='Could not read the capture. Keep the sampling folder beside this page and retry.'
 }
}
document.querySelectorAll('[data-place]').forEach(b=>b.onclick=()=>load(b.dataset.place))
play.onclick=run
$('#rate').onchange=()=>{if(running){stop();run()}}
$('#forward').onclick=()=>step(still+1)
$('#back').onclick=()=>step(still-1)
slider.oninput=()=>step(Number(slider.value))
$('#close').onclick=()=>{const old=active;enlarge(-1);buttons[old]?.focus()}
document.addEventListener('visibilitychange',()=>{if(document.hidden)stop()})
document.addEventListener('keydown',e=>{
 if(!films.length||e.altKey||e.ctrlKey||e.metaKey||e.target.tagName==='SELECT')return
 if(e.code==='Space'&&e.target.tagName!=='BUTTON')run()
 else if(e.key==='ArrowLeft'||e.key===',')step(still-1)
 else if(e.key==='ArrowRight'||e.key==='.')step(still+1)
 else if(e.key==='Escape')enlarge(-1)
 else if(['1','2','3'].includes(e.key))enlarge(Number(e.key)-1)
 else return
 e.preventDefault()
})
load('roof')
