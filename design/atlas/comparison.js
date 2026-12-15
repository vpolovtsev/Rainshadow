// [FICTIONAL] Interaction for paired exposures in the local field atlas.
const get=id=>document.getElementById(id),buttons=get('scenes'),nav=document.querySelector('nav')
const frame=get('frame'),split=get('split'),screenShot=get('screen'),hybrid=get('hybrid')
let active=0,mode=0,peek=false
function compare(){
 const i=peek?1:mode
 const photo=typeof closeView==='function'&&closeView(i)
 frame.className=photo?'photo':['split','screen','hybrid','diff'][i]
 frame.style.setProperty('--edge',split.value+'%')
 split.hidden=i!==0
 get('readout').textContent=i===0?split.value+'%':i===3&&!photo?'Absolute difference ×4':modes[i]
 for(const [index,b] of [...nav.children].entries())b.setAttribute('aria-pressed',index===i)
 frame.dispatchEvent(new Event('viewchange'))
}
function show(i){
 active=i
 if(typeof prepareModes==='function')prepareModes(i)
 const [id,short,name,note]=views[i]
 const url=key=>typeof fileFor==='function'?fileFor(id,key):folder+'/'+id+'-'+key+'.webp'
 get('leftFile').href=screenShot.src=url(files[0])
 get('rightFile').href=hybrid.src=url(files[1])
 screenShot.alt=name+' · '+modes[1]
 hybrid.alt=name+' · '+modes[2]
 get('title').textContent=name
 get('note').textContent=note
 get('place').textContent=section(i)+'  /  '+String(i+1).padStart(2,'0')
 for(const [index,b] of [...buttons.children].entries())b.setAttribute('aria-pressed',index===i)
 compare()
 frame.dispatchEvent(new Event('scenechange'))
}
for(const [i,[file,title]] of views.entries()){
 const b=document.createElement('button')
 const icon=typeof fileFor==='function'?fileFor(file,files[1]):folder+'/'+file+'-'+files[1]+'.webp'
 b.innerHTML='<img alt="" src="'+icon+'"><span>'+title+'</span>'
 b.onclick=()=>show(i)
 buttons.append(b)
}
for(const [i,title] of modes.entries()){
 const b=document.createElement('button')
 b.textContent=title
 b.onclick=()=>{peek=false;mode=i;compare()}
 nav.append(b)
}
function drag(e){
 const bounds=frame.getBoundingClientRect()
 split.value=Math.round((e.clientX-bounds.left)/bounds.width*100)
 compare()
}
frame.onpointerdown=e=>{if(mode!==0||peek)return;frame.setPointerCapture(e.pointerId);drag(e)}
frame.onpointermove=e=>{if(frame.hasPointerCapture(e.pointerId))drag(e)}
split.oninput=compare
window.onkeydown=e=>{
 if(e.ctrlKey||e.altKey||e.metaKey)return
 if(/^[1-9]$/.test(e.key)&&Number(e.key)<=views.length)show(Number(e.key)-1)
 else if(e.code==='KeyB'){peek=true;compare()}
 else return
 e.preventDefault()
}
function release(){if(peek){peek=false;compare()}}
window.onkeyup=e=>{if(e.code==='KeyB')release()}
window.onblur=release
show(0)
