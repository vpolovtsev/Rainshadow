// [FICTIONAL] Offline landscape atlas. Load local files only in a disposable headless profile.
const {chromium}=require('playwright-core')
const assert=require('node:assert/strict')
const path=require('node:path')
const {pathToFileURL}=require('node:url')
;(async()=>{
 const exe=path.resolve(process.env['ProgramFiles(x86)'],'Microsoft/Edge/Application/msedge.exe')
 const browser=await chromium.launch({headless:true,executablePath:exe,args:['--mute-audio','--disable-gpu','--disable-background-networking','--disable-sync','--no-first-run','--disable-features=msEdgeFirstRunExperience','--disable-extensions']})
 try{
  const page=await browser.newPage({viewport:{width:1480,height:900}})
  page.setDefaultTimeout(8500)
  const errors=[]
  page.on('pageerror',e=>errors.push(e.message))
  page.on('console',m=>{if(m.type()==='error')errors.push(m.text())})
  await page.route('**/*',r=>r.request().url().startsWith('file:')?r.continue():r.abort())
  const file=path.resolve('design','atlas','index.html')
  await page.goto(pathToFileURL(file).href)
  const selector=page.locator('#frame')
  async function verify(name){
   await selector.evaluate(async im=>await im.decode())
   const frame=await selector.evaluate(im=>[im.naturalWidth,im.naturalHeight,im.src.split('/').pop(),im.closest('a').href===im.src])
   assert.deepEqual(frame,[1920,1080,name+'.webp',true])
   for(const host of ['aside','nav'])assert.equal(await page.locator(host+' [aria-pressed=true]').count(),1)
  }
  const peek=page.locator('#peek')
  for(const region of ['Village','Forest','City','Desert','Tundra']){
   await page.locator('aside button').filter({hasText:region}).click()
   await page.locator('nav button').first().click()
   await verify('plan-'+region)
   await peek.hover()
   await page.mouse.down()
   await verify('before-'+region)
   await page.mouse.move(0,0)
   await page.mouse.up()
   await verify('plan-'+region)
   for(const [i,view] of ['quarter','house','break','cut'].entries()){
    await page.locator('nav button').nth(i+1).click()
    await verify(view+'-'+region)
    assert.equal(await peek.isVisible(),false)
   }
  }
  await page.keyboard.press('ArrowRight')
  await page.keyboard.press('ArrowDown')
  await verify('plan-Village')
  await page.keyboard.down('b')
  await verify('before-Village')
  await page.keyboard.up('b')
  await verify('plan-Village')
  await page.keyboard.press('ArrowUp')
  await page.keyboard.press('ArrowLeft')
  await verify('cut-Tundra')
  await page.keyboard.press('ArrowRight')
  for(const [width,height] of [[390,844],[1280,720],[3840,2160]]){
   await page.setViewportSize({width,height})
   const issues=await page.evaluate(async()=>{
    await document.fonts.ready
    const warnings=[]
    if(document.documentElement.scrollWidth>innerWidth)warnings.push('Width')
    for(const im of document.images)if(!im.complete||!im.naturalWidth)warnings.push(im.src)
    for(const el of document.querySelectorAll('button,aside strong,h1,h2,footer a')){
     if(!el.hidden&&el.scrollWidth>el.clientWidth+1)warnings.push(el.textContent)
    }
    return warnings
   })
   assert.deepEqual(issues,[])
   if(process.argv.includes('--screens'))await page.screenshot({path:path.resolve('.work','atlas-'+width+'.png'),fullPage:true})
  }
  await page.locator('footer a[href="lighting.html"]').click()
  await page.waitForURL('**/lighting.html',{waitUntil:'load'})
  await page.locator('#scenes button[aria-pressed=true]').waitFor()
  const frame=page.locator('#frame')
  for(const [i,key] of ['arrival','passing','road','facade','breach','sample'].entries()){
   await page.keyboard.press(String(i+1))
   for(const label of ['screen','hybrid']){
    const shot=page.locator('#'+label)
    await shot.evaluate(async img=>await img.decode())
    assert.deepEqual(await shot.evaluate(img=>[img.src.split('/').pop(),img.naturalWidth,img.naturalHeight]),[key+'-'+label+'.webp',1920,1080])
   }
   for(const [j,mode] of ['split','screen','hybrid','diff'].entries()){
    await page.locator('nav button').nth(j).click()
    assert.equal(await frame.getAttribute('class'),mode)
    assert.equal(await page.locator('#split').isVisible(),j===0)
   }
  }
  await page.keyboard.down('b')
  assert.equal(await frame.getAttribute('class'),'screen')
  await page.keyboard.up('b')
  assert.equal(await frame.getAttribute('class'),'diff')
  await page.locator('nav button').first().click()
  await page.locator('#scenes button').first().click()
  for(const [width,height] of [[390,844],[1280,720],[3840,2160]]){
   await page.setViewportSize({width,height})
   assert.equal(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth),true)
   await frame.scrollIntoViewIfNeeded()
   const r=await frame.boundingBox()
   await page.mouse.move(r.x+.24*r.width,r.y+.6*r.height)
   await page.mouse.down()
   await page.mouse.move(r.x+.65*r.width,r.y+.66*r.height)
   await page.mouse.up()
   assert.ok(Math.abs(Number(await page.inputValue('#split'))-65)<=1)
   if(process.argv.includes('--screens'))await page.screenshot({path:path.resolve('.work','gloss-'+width+'.png'),fullPage:true})
  }
  await page.locator('footer a[href="parked.html"]').click()
  await page.waitForURL('**/parked.html',{waitUntil:'load'})
  await page.locator('#scenes button[aria-pressed=true]').waitFor()
  let number=0
  for(const body of ['saloon','wagon','van']){
   for(const view of ['nose','rear','shell']){
    await page.keyboard.press(String(++number))
    for(const [panel,era] of [['screen','old'],['hybrid','new']]){
     const picture=page.locator('#'+panel)
     await picture.evaluate(async img=>await img.decode())
     assert.deepEqual(await picture.evaluate(img=>[img.src.split('/').pop(),img.naturalWidth,img.naturalHeight]),[view+'-'+body+'-'+era+'.webp',1920,1080])
    }
    assert.equal(await page.locator('#scenes button[aria-pressed=true]').count(),1)
    assert.equal(await page.locator('#new').textContent(),'Revised')
   }
  }
  await page.locator('nav button').last().click()
  await page.keyboard.down('b')
  assert.equal(await frame.getAttribute('class'),'screen')
  await page.keyboard.up('b')
  assert.equal(await frame.getAttribute('class'),'hybrid')
  await page.locator('nav button').first().click()
  await page.locator('#scenes button').first().click()
  for(const [width,height] of [[360,812],[1000,755],[1440,900],[3840,2160]]){
   await page.setViewportSize({width,height})
   assert.equal(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth),true)
   if(process.argv.includes('--screens'))await page.screenshot({path:path.resolve('.work','street-'+width+'.png'),fullPage:true})
  }
  await page.locator('footer a[href="earth.html"]').click()
  await page.waitForURL('**/earth.html',{waitUntil:'load'})
  await page.locator('#scenes button[aria-pressed=true]').waitFor()
  for(const [i,key] of ['saloon','wagon','van','rim','clods','horizon'].entries()){
   await page.keyboard.press(String(i+1))
   for(const [panel,era] of [['screen','old'],['hybrid','new']]){
    const picture=page.locator('#'+panel)
    await picture.evaluate(async img=>await img.decode())
    const size=i<3?[1920,1080]:[3840,2160]
    assert.deepEqual(await picture.evaluate(img=>[img.src.split('/').pop(),img.naturalWidth,img.naturalHeight]),[key+'-'+era+'.webp',...size])
    assert.equal(await picture.evaluate(img=>img.src),await page.locator(era==='old'?'#leftFile':'#rightFile').evaluate(a=>a.href))
   }
  }
  await page.keyboard.down('b')
  assert.equal(await frame.getAttribute('class'),'screen')
  await page.keyboard.up('b')
  assert.equal(await frame.getAttribute('class'),'split')
  for(const [width,height] of [[360,812],[1280,720],[3840,2160]]){
   await page.setViewportSize({width,height})
   assert.equal(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth),true)
   if(process.argv.includes('--screens'))await page.screenshot({path:path.resolve('.work','earth-'+width+'.png'),fullPage:true})
  }
  await page.locator('footer a[href="salvage.html"]').click()
  await page.waitForURL('**/salvage.html',{waitUntil:'load'})
  await page.locator('#scenes button[aria-pressed=true]').waitFor()
  for(const [i,key] of ["marks-carrier","release-tracked","drop-tracked","release-carrier","drop-carrier","settled-carrier","release-service","drop-service","settled-service"].entries()){
   await page.keyboard.press(String(i+1))
   for(const [panel,era] of [['screen','old'],['hybrid','new']]){
    const picture=page.locator('#'+panel)
    await picture.evaluate(async img=>await img.decode())
    const size=[1920,1080]
    assert.deepEqual(await picture.evaluate(img=>[img.src.split('/').pop(),img.naturalWidth,img.naturalHeight]),[key+'-'+era+'.webp',...size])
    assert.equal(await picture.evaluate(img=>img.src),await page.locator(era==='old'?'#leftFile':'#rightFile').evaluate(a=>a.href))
   }
  }
  await page.keyboard.down('b')
  assert.equal(await frame.getAttribute('class'),'screen')
  await page.keyboard.up('b')
  assert.equal(await frame.getAttribute('class'),'split')
  for(const [width,height] of [[360,812],[1280,720],[3840,2160]]){
   await page.setViewportSize({width,height})
   assert.equal(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth),true)
   if(process.argv.includes('--screens'))await page.screenshot({path:path.resolve('.work','salvage-'+width+'.png'),fullPage:true})
  }
  await page.locator('footer a[href="rooms.html"]').click()
  await page.waitForURL('**/rooms.html',{waitUntil:'load'})
  await page.locator('#topics button[aria-pressed=true]').waitFor()
  const regions=[["City",["estate","flats","town","shop","works"]],["Village",["lime","chapel","byre","stone"]],["Forest",["birch","pine","timber"]],["Desert",["sand","adobe","plaza"]],["Tundra",["lodge","tin"]],["Light",["balanced","full"]]]
  for(const [i,[region,keys]] of regions.entries()){
   const selected=page.locator('#topics button').nth(i)
   await selected.click()
   assert.equal(await selected.textContent(),region)
   assert.equal(await selected.getAttribute('aria-pressed'),'true')
   assert.equal(await page.locator('#scenes button:visible').count(),keys.length)
   for(const [j,key] of keys.entries()){
    await page.keyboard.press(String(j+1))
    for(const [id,era] of [['screen','old'],['hybrid','new']]){
     const picture=page.locator('#'+id)
     await picture.evaluate(async img=>await img.decode())
     assert.deepEqual(await picture.evaluate(img=>[img.src.split('/').pop(),img.naturalWidth,img.naturalHeight]),[key+'-'+era+'.webp',1920,1080])
     assert.equal(await picture.evaluate(img=>img.src),await page.locator(era==='old'?'#leftFile':'#rightFile').evaluate(a=>a.href))
    }
   }
   await page.keyboard.press('ArrowRight')
   assert.equal(await page.locator('#screen').evaluate(img=>img.src.split('/').pop()),keys[0]+'-old.webp')
  }
  await page.keyboard.press('ArrowDown')
  assert.equal(await page.locator('#topics button[aria-pressed=true]').textContent(),'City')
  await page.keyboard.down('b')
  assert.equal(await frame.getAttribute('class'),'screen')
  await page.keyboard.up('b')
  assert.equal(await frame.getAttribute('class'),'split')
  await page.evaluate(()=>{location.hash='lodge'})
  await page.waitForFunction(()=>document.querySelector('#screen').src.endsWith('/lodge-old.webp'))
  assert.equal(await page.locator('#topics button[aria-pressed=true]').textContent(),'Tundra')
  for(const [width,height] of [[360,812],[1280,720],[3840,2160]]){
   await page.setViewportSize({width,height})
   assert.equal(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth),true)
   if(process.argv.includes('--screens'))await page.screenshot({path:path.resolve('.work','rooms-'+width+'.png'),fullPage:true})
  }
  await page.locator('footer a[href="fall.html"]').click()
  await page.waitForURL('**/fall.html',{waitUntil:'load'})
  await page.setViewportSize({width:1320,height:870})
  const movie=page.locator('#strip')
  const reel=page.locator('#moving')
  const clips=[['estate',53],['shop',200],['lodge',48]]
  async function atFrame(t){
   await page.waitForFunction(n=>document.getElementById('moving').dataset.frame===String(n),t)
   assert.equal(await page.locator('#scrub').inputValue(),String(t))
   assert.equal(await reel.isVisible(),true)
  }
  for(const [i,[clipName,opening]] of clips.entries()){
   if(i)await page.locator('#scenes button').nth(i).click()
   await atFrame(opening)
   assert.deepEqual(await movie.evaluate(m=>[m.videoWidth,m.videoHeight,m.duration,m.paused,m.src.split('/').pop()]),[2560,720,9,true,clipName+'.mp4'])
   await page.locator('#rear').click()
   await atFrame(166)
   await page.keyboard.press(',')
   await atFrame(165)
   await page.keyboard.press('.')
   await atFrame(166)
   await page.locator('#wall').click()
   await atFrame(21)
   await page.locator('#ahead').click()
   await atFrame(22)
   await page.locator('#back').click()
   await atFrame(21)
   await page.locator('#speed').selectOption('1')
   await page.locator('#play').click()
   await page.waitForFunction(()=>Number(document.getElementById('moving').dataset.frame)>27)
   await page.keyboard.press('k')
   await page.waitForFunction(()=>document.getElementById('strip').paused&&!document.getElementById('strip').seeking)
   await page.locator('#scrub').fill('61')
   await atFrame(61)
   await page.keyboard.down('b')
   assert.equal(await frame.getAttribute('class'),'screen')
   await page.keyboard.up('b')
   assert.equal(await frame.getAttribute('class'),'split')
   assert.equal(await page.locator('#filmLink').getAttribute('href'),'fall/'+clipName+'.mp4')
  }
  const piles=['front-estate','full-estate','full-shop','front-works','full-works','front-timber','full-lodge','front-adobe','full-chapel']
  for(const [i,name] of piles.entries()){
   await page.locator('#scenes button').nth(i+3).click()
   for(const [id,ending] of [['screen','old'],['hybrid','new']]){
    const picture=page.locator('#'+id)
    await picture.evaluate(async im=>await im.decode())
    assert.deepEqual(await picture.evaluate(im=>[im.naturalWidth,im.naturalHeight,im.src.split('/').pop()]),[1920,1080,name+'-'+ending+'.webp'])
   }
   assert.equal(await page.locator('#controls').isVisible(),false)
   assert.equal(await page.locator('#moving').isVisible(),false)
  }
  await page.keyboard.press('ArrowRight')
  await atFrame(53)
  for(const [width,height] of [[360,812],[1366,850],[3840,2160]]){
   await page.setViewportSize({width,height})
   assert.equal(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth),true)
   if(process.argv.includes('--screens'))await page.screenshot({path:path.resolve('.work','fall-'+width+'.png'),fullPage:true})
  }
  console.log('PASS three synchronized 270-frame movies, frame stepping, timing, nine paired ruins and mobile to 4K')
  await page.locator('footer a[href="verges.html"]').click()
  await page.waitForURL('**/verges.html',{waitUntil:'load'})
  assert.equal(await page.locator('#topics button').count(),3)
  const sites=['Village','Forest','City','Desert','Tundra']
  const atVerge=async(lens,landscape)=>{
   for(const [id,era,file] of [['screen','old','leftFile'],['hybrid','new','rightFile']]){
    const image=page.locator('#'+id)
    await image.evaluate(async im=>await im.decode())
    const name=lens+'-'+landscape+'-'+era+'.webp'
    assert.deepEqual(await image.evaluate(im=>[im.naturalWidth,im.naturalHeight,im.src.split('/').pop()]),[1920,1080,name])
    assert.equal(await page.locator('#'+file).getAttribute('href'),'verges/'+name)
   }
  }
  for(const [group,lens] of ['close','road','wide'].entries()){
   await page.locator('#topics button').nth(group).click()
   assert.equal(await page.locator('#scenes button:visible').count(),5)
   for(const [j,site] of sites.entries()){
    await page.locator('#scenes button:visible').nth(j).click()
    await atVerge(lens,site)
   }
  }
  await page.keyboard.press('ArrowUp')
  await atVerge('road','Tundra')
  await page.keyboard.press('ArrowRight')
  await atVerge('road','Village')
  await page.keyboard.press('4')
  await page.keyboard.press('ArrowDown')
  await atVerge('wide','Desert')
  await page.keyboard.down('b')
  assert.equal(await frame.getAttribute('class'),'screen')
  await page.keyboard.up('b')
  assert.equal(await frame.getAttribute('class'),'split')
  await page.goto(pathToFileURL(path.resolve('design','atlas','verges.html')).href+'#close-City')
  await page.waitForSelector('#screen[src="verges/close-City-old.webp"]')
  await atVerge('close','City')
  for(const [width,height] of [[360,812],[820,1100],[1366,850],[3840,2160]]){
   await page.setViewportSize({width,height})
   assert.equal(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth),true)
   if(process.argv.includes('--screens'))await page.screenshot({path:path.resolve('.work','verges-'+width+'.png'),fullPage:true})
  }
  console.log('PASS 15 verge pairs, landscape retained through changes of lens, full frames, anchor and narrow to 4K')
  await page.locator('footer a[href="joinery.html"]').click()
  await page.waitForURL('**/joinery.html',{waitUntil:'load'})
  await page.setViewportSize({width:1280,height:800})
  const crews=[['bench',126,7,7,41,'nail'],['trestle',246,78,23,145,'plank'],['scaffold',366,218,183,241,'cradle']]
  const sample=page.locator('#sample')
  await sample.evaluate(audio=>{audio.muted=true})
  for(const [i,[clip,length,poster,start,end,effect]] of crews.entries()){
   if(i)await page.locator('#scenes button').nth(i).click()
   await atFrame(poster)
   const dims=await movie.evaluate(m=>[m.videoWidth,m.videoHeight,Math.round(m.duration*30),m.paused,m.src.split('/').pop()])
   assert.deepEqual(dims,[2560,720,length,true,clip+'.mp4'])
   await page.locator('#wall').click()
   await atFrame(start)
   await page.locator('#rear').click()
   await atFrame(end)
   await page.keyboard.press('.')
   await atFrame(end+1)
   await page.locator('#scrub').fill(String(length-1))
   await atFrame(length-1)
   await page.locator('#play').click()
   await page.waitForFunction(()=>!document.getElementById('strip').paused&&Number(document.getElementById('moving').dataset.frame)<20)
   await page.keyboard.press('k')
   for(let j=0;j<3;j++){
    await page.locator('#cue').click()
    await page.waitForFunction(name=>{
     const a=document.getElementById('sample')
     return a.readyState>=2&&a.currentSrc.endsWith(name)&&a.duration>.35
    },effect+j+'.wav')
   }
  }
  const details=['bench-a','bench-c','bench-f','collect','carry','deliver','climb','guide','release']
  for(const [i,name] of details.entries()){
   await page.locator('#scenes button').nth(i+3).click()
   for(const [id,tag] of [['screen','old'],['hybrid','new']]){
    const art=page.locator('#'+id)
    await art.evaluate(async el=>await el.decode())
    assert.deepEqual(await art.evaluate(el=>[el.naturalWidth,el.naturalHeight,el.src.split('/').pop()]),[1920,1080,name+'-'+tag+'.webp'])
   }
   assert.equal(await sample.evaluate(a=>a.paused),true)
   assert.equal(await reel.isVisible(),false)
  }
  await page.keyboard.press('ArrowRight')
  await atFrame(7)
  for(const [width,height] of [[360,812],[820,1100],[1366,850],[3840,2160]]){
   await page.setViewportSize({width,height})
   assert.equal(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth),true)
   if(process.argv.includes('--screens'))await page.screenshot({path:path.resolve('.work','joinery-'+width+'.png'),fullPage:true})
  }
  console.log('PASS 738 paired worksite frames, variable movie lengths, nine native pairs and nine Foley samples')
  await page.setViewportSize({width:1366,height:850})
  await page.locator('footer a[href="optics.html"]').click()
  {
   const first=page.locator('#a'),second=page.locator('#b'),lensMap=page.locator('#map')
   const names=['road','flowers','seat','stroke','walk','place']
   for(const [i,name] of names.entries()){
    await page.locator('#scenes button').nth(i).click()
    for(const setting of ['field','cinema','clear']){
     await second.selectOption(setting)
     for(const [id,tag,link] of [['screen','old','leftFile'],['hybrid',setting,'rightFile']]){
      const art=page.locator('#'+id)
      await art.evaluate(async el=>await el.decode())
      const src=tag==='old'&&i>1?'joinery/'+name+'.webp':'optics/'+name+'-'+tag+'.webp'
      assert.deepEqual(await art.evaluate(el=>[el.naturalWidth,el.naturalHeight,el.getAttribute('src')]),[3840,2160,src])
      assert.equal(await page.locator('#'+link).getAttribute('href'),src)
     }
    }
   }
   await first.selectOption('clear')
   assert.equal(await second.inputValue(),'old')
   await first.selectOption('old')
   await second.selectOption('field')
   await page.locator('#scenes button').first().click()
   await page.locator('#zoom').click()
   assert.equal(await lensMap.isVisible(),true)
   const offset=async()=>page.locator('#frame img').evaluateAll(els=>els.map(el=>getComputedStyle(el).objectPosition))
   const before=await offset()
   assert.equal(before[0],before[1])
   await lensMap.click({position:{x:128,y:66}})
   const after=await offset()
   assert.equal(after[0],after[1])
   assert.notEqual(after[0],before[0])
   await lensMap.press('ArrowLeft')
   assert.notEqual((await offset())[0],after[0])
   await page.keyboard.press('o')
   assert.equal(await second.inputValue(),'cinema')
   await page.keyboard.press('z')
   assert.equal(await lensMap.isVisible(),false)
   await second.selectOption('field')
   await page.locator('#scenes button').first().click()
   for(const [width,height] of [[360,812],[820,1100],[1366,850],[3840,2160]]){
    await page.setViewportSize({width,height})
    for(const detail of [false,true]){
     assert.equal(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth),true)
     if(process.argv.includes('--screens'))await page.screenshot({path:path.resolve('.work','optics-'+width+(detail?'-detail':'')+'.png'),fullPage:true})
     await page.locator('#zoom').click()
    }
   }
   console.log('PASS 24 lens frames at 4K, native navigation, lens switching and scene links')
  }
  await page.setViewportSize({width:1366,height:850})
  await page.locator('footer a[href="workwear.html"]').click()
  await page.waitForURL('**/workwear.html',{waitUntil:'load'})
  {
   const scenes=[['seat','settled','crown'],['stroke','under','top'],['walk','lifted','shelf'],['place','seat-board','empty']]
   const nav=page.locator('nav button')
   const lensMap=page.locator('#map')
   const picture=async(id,name,link)=>{
    const image=page.locator('#'+id)
    await image.evaluate(el=>el.decode())
    assert.deepEqual(await image.evaluate(el=>[el.naturalWidth,el.naturalHeight,el.getAttribute('src')]),[3840,2160,name])
    assert.equal(await page.locator('#'+link).getAttribute('href'),name)
    assert.equal(await image.isVisible(),true)
   }
   for(const [i,[key,hand,back]] of scenes.entries()){
    await page.locator('#scenes button').nth(i).click()
    await picture('screen','optics/'+key+'-clear.webp','leftFile')
    await picture('hybrid','workwear/'+key+'-new.webp','rightFile')
    await page.keyboard.press('h')
    await picture('macro','workwear/'+hand+'.webp','photoFile')
    await page.keyboard.press('z')
    assert.ok((await lensMap.locator('img').getAttribute('src')).endsWith(hand+'.webp'))
    await page.keyboard.down('b')
    assert.equal(await page.locator('#macro').isVisible(),false)
    await page.keyboard.up('b')
    await nav.nth(4).click()
    await picture('macro','workwear/'+back+'.webp','photoFile')
    assert.ok((await lensMap.locator('img').getAttribute('src')).endsWith(back+'.webp'))
    await page.keyboard.press('h')
    await page.keyboard.press('z')
    assert.equal(await page.locator('#frame').getAttribute('class'),'split')
    assert.equal(await page.locator('#split').isVisible(),true)
   }
   for(const [width,height] of [[360,812],[820,1100],[1366,850],[3840,2160]]){
    await page.setViewportSize({width,height})
    for(const i of [0,4]){
     await page.locator('#scenes button').nth(i===0?0:2).click()
     await nav.nth(i).click()
     if(i===4)await page.locator('#zoom').click()
     assert.equal(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth),true)
     if(process.argv.includes('--screens'))await page.screenshot({path:path.resolve('.work','workwear-'+width+'-'+i+'.png'),fullPage:true})
     if(i===4)await page.locator('#zoom').click()
    }
   }
   await page.locator('#reel summary').click()
   const crew=page.locator('#crew')
   await page.waitForFunction(()=>document.querySelector('#crew').readyState>=1)
   assert.deepEqual(await crew.evaluate(el=>[el.videoWidth,el.videoHeight,Math.round(30*el.duration)]),[1920,1080,738])
   for(const [i,time] of [0,4.2,12.4].entries()){
    await page.locator('#clips button').nth(i).click()
    await page.waitForFunction(t=>{
     const el=document.querySelector('#crew')
     return !el.paused && el.currentTime>=t && el.currentTime<t+1.7
    },time)
   }
   await page.locator('#reel summary').click()
   await page.waitForFunction(()=>document.querySelector('#crew').paused)
   console.log('PASS four 4K workwear comparisons, eight close angles, native detail and all three reel chapters')
  }
  // Each still names the original image. A detail belongs to the
  // corresponding pair. Chapter times use the same clock as the film.
  const fieldReels={
    costume:{
      scenes:[
        ["look0-old","look0-new","look0-near","look0-high","look0-low"],
        ["look1-old","look1-new","look1-near","look1-high","look1-low"],
        ["look2-old","look2-new","look2-near","look2-high","look2-low"],
        ["look3-old","look3-new","look3-near","look3-high","look3-low"],
        ["look0-step-old","look0-step-new","look0-chest"],
        ["look1-step-old","look1-step-new","look1-chest"],
        ["look2-step-old","look2-step-new","look2-chest"],
        ["look3-step-old","look3-step-new","look3-chest"],
        ["look0-group-old","look0-group-new","case"]
      ],chapters:[0,2.533333,5.066667,7.6],frames:304
    },
    winter:{
      scenes:[
        ["ice-plain","ice","tips","glow","rim"],
        ["lodge-plain","lodge","ridge","pass"],
        ["church-plain","church","steps"],
        ["court-plain","court","chimney"],
        ["eaves-plain","eaves","cabin"],
        ["thaw-plain","thaw"],
        ["peel","fall","powder","fracture","partial"],
        ["bank-plain","bank","fold","clear"],
        ["built","works-front","timber","works-back","restored"]
      ],chapters:[0,3.2,6.066667,10.133333,14.733333],frames:536
    }
  }
  for(const folder of ['streets','corners','packs','faces','fittings','skyline','yards','tyres','plumes','cinders',...Object.keys(fieldReels)]){
   await page.setViewportSize({width:1366,height:850})
   await page.locator(`footer a[href="${folder}.html"]`).click()
   await page.waitForURL(`**/${folder}.html`,{waitUntil:'load'})
   const streets=folder==='streets'
   const foot=folder==='packs'
   const faces=folder==='faces'
   const fittings=folder==='fittings'
   const skyline=folder==='skyline'
   const yards=folder==='yards'
   const tyres=folder==='tyres'
   const plumes=folder==='plumes'
   const cinders=folder==='cinders'
   const field=fieldReels[folder]
   const scenes=field?field.scenes:cinders?[
    ["hot-without","hot-new","wake","rise"],
    ["near-old","near-new"],
    ["rim-old","rim-new"],
    ["blue-old","blue-new","bed"],
    ["stream-without","stream-new"],
    ["night-old","night-new"],
    ["crosswind-without","crosswind-new","along","drain"],
    ["rest-without","rest-new","fold"],
    ["cut-without","cut-new"]
   ]:plumes?[
    ["roof-old","roof-new","near","rim","first"],
    ["rise-old","rise-new","below","glare","inspect"],
    ["column-old","column-new","wide","field","far"],
    ["turn-old","turn-new","toward","crown","inside"],
    ["above-old","above-new","morning","lamp","eight"],
    ["bank-old","bank-new","blue","dawn"],
    ["night-old","night-new","window","lane","green"],
    ["halo-old","halo-new","dim"],
    ["cool-old","cool-new","ash","drift","cold"]
   ]:tyres?[
    ["axle-first-old","axle-first-new","study-deck","study-roll"],
    ["axle-low-old","axle-low-new","study-nick","study-flat"],
    ["axle-bounce-old","axle-bounce-new","axle-wide","axle-cut","axle-lift"],
    ["axle-strip-old","axle-strip-new","axle-rim","axle-late"],
    ["wheel-first-old","wheel-first-new","wheel-low","wheel-lift","dish"],
    ["wheel-bounce-old","wheel-bounce-new","wheel-rim","wheel-late"],
    ["wheel-strip-old","wheel-strip-new","study-fall","study-rest"],
    ["van-bounce-old","van-bounce-new","van-first","van-cut","van-lift"],
    ["van-late-old","van-late-new","van-rim","van-strip"]
   ]:yards?[
    ["vegetables-old","vegetables-new","leaf","parishes"],
    ["farm-old","farm-new","hay","wrap"],
    ["west-old","west-new","rind","reel"],
    ["wards-old","wards-new","stalls","selection"],
    ["bays-old","bays-new","parking-flight","parking-after"],
    ["goods-old","goods-new","bins","stack"],
    ["yard-old","yard-new","shade","vine"],
    ["patio-old","patio-new","trellis-flight","trellis-after"],
    ["winter-old","winter-new","rack","sheds"]
   ]:skyline?[
    ['dawn-old','dawn-new','blue','first'],
    ['mid-old','mid-new','high','west'],
    ['late-old','late-new','long','last'],
    ['after-old','after-new','lunar','dark'],
    ['clearing-old','clearing-new','forest','bluehill'],
    ['town-old','town-new','street','time'],
    ['dust-old','dust-new','canyon','study-time'],
    ['peak-old','peak-new','ice','snow'],
    ['rain-old','rain-new','squall','sun']
   ]:fittings?[
    ['fitted-old','fitted-new','right','wire'],
    ['left-old','left-new','plug'],
    ['tip-old','tip-new','foam'],
    ['jaw-old','jaw-new','clip'],
    ['band-old','band-new','hem'],
    ['top-old','top-new','crown3'],
    ['nape-old','nape-new','rim'],
    ['wardrobe1-old','wardrobe1-new','crown1','glasses'],
    ['side2-old','side2-new','wardrobe3']
   ]:faces?[
    ['lashes-old','lashes-new','brow','look'],['glance-old','glance-new','away'],
    ['lower-old','lower-new','open'],['seal-old','seal-new','edge','rise'],
    ['corner-old','corner-new','profile'],['portrait-old','portrait-new','jaw'],
    ['cast12-old','cast12-new','cast14'],['cast22-old','cast22-new','cast20'],
    ['cast33-old','cast33-new','cast34']
   ]:foot?[
    ['day-old','day-new','stitch','pocket'],['haul-old','haul-new'],
    ['roll-old','roll-new','return'],['run-old','run-new','rest'],
    ['long0-old','long0-new','slider'],['long1-old','long1-new','lash'],
    ['long2-old','long2-new','straps'],['long3-old','long3-new','piping'],
    ['group-old','group-new','face']
   ]:streets?[
    ['standing','down','falling','arm','rest','both'],
    ['lit','dark','bow','pair','shattered','daylight'],
    ['glass','light','span','palette'],
    ...['Village','Forest','City','Desert','Tundra'].map(name=>['street-'+name,'marker-'+name])
   ]:[
    ['square-old','square-new'],['along-old','along-new','wet'],['ramp-old','ramp-new'],
    ['zebra-old','zebra-new'],['kerb-old','kerb-new','channel'],['inlet','drain'],['cover','iron'],
    ['before-old','before-new'],['before-new','after-new','lift'],['after-old','after-new'],
    ['chips-old','chips-new','lip','binder'],['joint-old','joint-new','slab'],
    ['twice-old','twice-new'],['cut-old','cut-new'],['along-new','wet']
   ]
   const chapters=field?field.chapters:cinders?[0,4.133333,7.9,12.033333]:plumes?[0,4.9,8.266667,12.4,15.033333]:tyres?[0,5.3,9.6,13.9]:yards?[0,4.1,7.2,10.3]:skyline?[0,4.6,8.8]:fittings?[0,3.5,5.9,8.6]:faces?[0,3.6,6,7.8]:foot?[0,3.4,5.8,7.8]:streets?[0,3.9,8.53333]:[0,1,3.966667]
   assert.equal(await page.locator('#scenes button').count(),scenes.length)
   const picture=async(id,key,link)=>{
    const image=page.locator('#'+id)
    await image.evaluate(el=>el.decode())
    assert.equal(await image.isVisible(),true)
    assert.deepEqual(await image.evaluate(el=>[el.naturalWidth,el.naturalHeight,el.getAttribute('src')]),[3840,2160,folder+'/'+key+'.webp'])
    assert.equal(await page.locator('#'+link).getAttribute('href'),folder+'/'+key+'.webp')
   }
   const nav=page.locator('nav button')
   const map=page.locator('#map img')
   const split=page.locator('#split')
   for(const [i,[a,b,...details]] of scenes.entries()){
    if(i<9)await page.keyboard.press(String(i+1))
    else await page.locator('#scenes button').nth(i).click()
    const separate=streets&&i>=3
    assert.equal(await split.isVisible(),!separate)
    await picture('screen',a,'leftFile')
    if(separate)await nav.nth(2).click()
    await picture('hybrid',b,'rightFile')
    await page.keyboard.press('z')
    assert.ok((await map.getAttribute('src')).endsWith('/'+b+'.webp'))
    for(const [k,key] of details.entries()){
     await nav.nth(3+k).click()
     await picture('macro',key,'photoFile')
     assert.ok((await map.getAttribute('src')).endsWith('/'+key+'.webp'))
    }
    await page.keyboard.down('b')
    assert.equal(await page.locator('#frame').getAttribute('class'),'screen')
    assert.ok((await map.getAttribute('src')).endsWith('/'+a+'.webp'))
    await page.keyboard.up('b')
    assert.equal(await page.locator('#frame').getAttribute('class'),details.length?'photo':separate?'hybrid':'split')
    await page.keyboard.press('z')
   }
   for(const [width,height] of [[360,812],[820,1100],[1366,850],[3840,2160]]){
    await page.setViewportSize({width,height})
    const detailIndex=foot||faces||fittings||skyline||yards||tyres||plumes||cinders||field?0:streets?1:10
    for(const i of foot||faces||fittings||skyline||yards||tyres||plumes||cinders||field?[4,0,8]:streets?[0,1,7]:[0,10,14]){
     await page.locator('#scenes button').nth(i).click()
     if(i===detailIndex){
      await nav.nth(streets?6:4).click()
      await page.locator('#zoom').click()
     }
     assert.equal(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth),true)
     if(process.argv.includes('--screens'))await page.screenshot({path:path.resolve('.work',folder+'-'+width+'-'+i+'.png'),fullPage:true})
     if(i===detailIndex)await page.locator('#zoom').click()
    }
   }
   await page.locator('#reel summary').click()
   const movie=page.locator('#release')
   await page.waitForFunction(()=>document.querySelector('#release').readyState>=1)
   assert.deepEqual(await movie.evaluate(el=>[el.videoWidth,el.videoHeight,Math.round(30*el.duration)]),[1920,1080,field?field.frames:cinders?487:plumes?547:tyres?567:yards?402:skyline?363:fittings?315:faces?300:foot?324:streets?379:254])
   for(const [i,time] of chapters.entries()){
    await page.locator('#clips button').nth(i).click()
    await page.waitForFunction(t=>{
     const el=document.querySelector('#release')
     return !el.paused && el.currentTime>=t && el.currentTime<t+1.7
    },time)
    await page.waitForFunction(j=>document.querySelectorAll('#clips button')[j].hasAttribute('aria-current'),i)
    assert.equal(await page.locator('#clips [aria-current=true]').count(),1)
    assert.equal(await page.locator('#clips button').nth(i).getAttribute('aria-current'),'true')
   }
   await movie.evaluate(el=>{el.pause();el.currentTime=.5/30})
   await page.waitForFunction(()=>document.querySelector('#reel-prev').disabled&&!document.querySelector('#release').seeking)
   await page.locator('#reel-next').click()
   await page.waitForFunction(()=>!document.querySelector('#release').seeking)
   assert.ok(await movie.evaluate(el=>el.paused&&Math.floor(el.currentTime*30)===1))
   await page.keyboard.press('.')
   await page.keyboard.press(',')
   await page.waitForFunction(()=>!document.querySelector('#release').seeking)
   assert.ok((await page.locator('#reel-position').textContent()).startsWith('Frame 2 / '))
   await page.locator('#reel-prev').click()
   assert.equal(await page.locator('#reel-prev').isDisabled(),true)
   for(const [i,rate] of [.25,.5,1].entries()){
    const control=page.locator('#reel-rate-'+i)
    await control.click()
    assert.equal(await movie.evaluate(el=>el.playbackRate),rate)
    assert.equal(await control.getAttribute('aria-pressed'),'true')
   }
   await movie.evaluate(el=>{el.currentTime=el.duration-.5/30})
   await page.waitForFunction(()=>document.querySelector('#reel-next').disabled&&!document.querySelector('#release').seeking)
   await page.setViewportSize({width:360,height:812})
   assert.ok(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth))
   if(process.argv.includes('--screens')&&folder==='plumes')await page.screenshot({path:path.resolve('.work','shuttle-mobile.png'),fullPage:true})
   await page.setViewportSize({width:1366,height:850})
   if(process.argv.includes('--screens')&&folder==='plumes')await page.screenshot({path:path.resolve('.work','shuttle-desktop.png'),fullPage:true})
   await page.locator('#reel summary').click()
   await page.waitForFunction(()=>document.querySelector('#release').paused)
   console.log('PASS',folder,scenes.length,'views, all angles and',chapters.length,'reel chapters')
  }
  assert.deepEqual(errors,[])
  console.log('PASS 30 landscape, 12 lighting, 18 street, 12 earth, 18 salvage and 38 room frames, comparison controls, frame links, narrow to 4K')
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
