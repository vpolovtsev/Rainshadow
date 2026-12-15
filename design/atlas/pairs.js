// [FICTIONAL] Keep the current pair and alternate angles together.
const fileFor=(id,key)=>folder+'/'+pairs[views.findIndex(v=>v[0]===id)][key]+'.webp'
function prepareModes(i){
 const [, ,first,last]=pairs[i]
 mode=0
 split.value=dividers[i]
 peek=false
 modes.splice(1,6,first,last,...(angles[i]||[]).map(a=>a[1]))
 for(const [k,b] of [...nav.children].entries()){
  b.hidden=k>=modes.length
  b.textContent=modes[k]||''
 }
 get('leftFile').textContent=first+' ↗'
 get('rightFile').textContent=last+' ↗'
 get('old').textContent=first
 get('new').textContent=last
}
function closeView(i){
 const photo=i>=3,link=get('photoFile')
 const [, ,title,note]=photo?angles[active][i-3]:views[active]
 link.hidden=!photo
 if(photo){
  link.href=get('macro').src=folder+'/'+angles[active][i-3][0]+'.webp'
  get('macro').alt=title
  link.textContent=modes[i]+' ↗'
 }
 get('title').textContent=title
 get('note').textContent=note
 return photo
}
