// [FICTIONAL] Offline landscape atlas. Load local files only in a disposable headless profile.
const {chromium}=require('playwright-core')
const assert=require('node:assert/strict')
const path=require('node:path')
const {pathToFileURL}=require('node:url')
;(async()=>{
 const exe=path.resolve(process.env['ProgramFiles(x86)'],'Microsoft/Edge/Application/msedge.exe')
 const browser=await chromium.launch({headless:true,executablePath:exe,args:['--disable-gpu','--disable-background-networking','--disable-sync','--no-first-run','--disable-features=msEdgeFirstRunExperience','--disable-extensions']})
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
  assert.deepEqual(errors,[])
  console.log('PASS 30 native images, pointer release, keyboard, frame links, narrow to 4K')
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
