// [FICTIONAL] Group paired scenes by place or by lens.
const pages=get('topics'),options=[...buttons.children]
const regions=[...new Set(views.map(item=>item[4]))]
function topic(id,index){
 const selected=regions[id]
 for(const [i,b] of [...pages.children].entries())b.setAttribute('aria-pressed',i===id)
 for(const [i,b] of options.entries())b.hidden=views[i][4]!==selected
 const group=views.filter(v=>v[4]===selected)
 const previous=views.filter(v=>v[4]===views[active][4]).indexOf(views[active])
 const column=byColumn?Math.min(previous,group.length-1):0
 show(index??views.indexOf(group[column]))
 if(get('caption'))get('caption').textContent=captionForGroup(selected)
}
for(const [i,label] of regions.entries()){
 const b=document.createElement('button')
 b.textContent=label
 b.onclick=()=>topic(i)
 pages.appendChild(b)
}
function fromAnchor(){
 const index=Math.max(0,views.findIndex(v=>v[0]===location.hash.slice(1)))
 topic(regions.indexOf(views[index][4]),index)
}
window.addEventListener('hashchange',fromAnchor)
window.addEventListener('keydown',e=>{
 if(e.ctrlKey||e.altKey||e.metaKey||(e.target===split&&!/^[1-9]$/.test(e.key)))return
 const group=regions.indexOf(views[active][4])
 const here=options.filter(b=>!b.hidden)
 const pos=here.indexOf(options[active])
 if(e.key==='ArrowDown'||e.key==='ArrowUp'){
  topic((group+(e.key==='ArrowDown'?1:-1)+regions.length)%regions.length)
 }else if(e.key==='ArrowRight'||e.key==='ArrowLeft'){
  const next=(pos+(e.key==='ArrowRight'?1:-1)+here.length)%here.length
  here[next].click()
 }else if(/^[1-9]$/.test(e.key)){
  const b=here[Number(e.key)-1]
  if(b)b.click()
 }else return
 e.preventDefault()
 e.stopImmediatePropagation()
},true)
fromAnchor()
