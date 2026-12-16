// [FICTIONAL] Offline moving edge test. Load local files only in a disposable headless profile.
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
  const file=path.resolve('design','atlas','sampling.html')
  await page.addInitScript(()=>{
   // Local file canvases restrict pixel reads. Compare the complete draw calls.
   const draw=CanvasRenderingContext2D.prototype.drawImage
   CanvasRenderingContext2D.prototype.drawImage=function(img,...rect){
    const result=draw.call(this,img,...rect)
    this.canvas.lastDraw=[img.src,...rect]
    return result
   }
  })
  await page.goto(pathToFileURL(file).href)
  async function awaitPlace(place){
   await page.waitForFunction(k=>document.querySelector('[data-place='+k+']').getAttribute('aria-pressed')==='true'&&
    document.querySelector('#status').textContent.includes('Lossless RGB'),place)
   assert.equal(await page.locator('.view').count(),3)
  }
  async function frame(n){
   assert.equal(await page.locator('#counter').innerText(),String(n+1).padStart(2,'0')+' / 40')
   assert.equal(await page.locator('#frames').inputValue(),String(n))
  }
  async function checkPixels(){
   await page.evaluate(()=>{
    const panels=[...document.querySelectorAll('.view canvas')]
    const got=document.querySelector('#large').lastDraw
    const k=panels.findIndex(c=>c.parentNode.getAttribute('aria-pressed')==='true')
    const n=Number(document.querySelector('#frames').value)
    const place=document.querySelector('[data-place][aria-pressed=true]').dataset.place
    for(let i=0;i<3;i++){
     const [src,...rect]=panels[i].lastDraw
     if(!src.endsWith(['edges','temporal','fidelity'][i]+'-'+place+'.webp'))throw Error('wrong movie')
     if(rect.join()!=[424*(n%4),256*Math.floor(n/4),424,256,0,0,424,256].join())throw Error('wrong frame')
    }
    if(k<0||got.join()!=panels[k].lastDraw.join())throw Error('wrong crop')
   })
  }
  await awaitPlace('roof')
  await frame(9)
  await page.keyboard.press('ArrowRight')
  await frame(10)
  await page.keyboard.press('2')
  await checkPixels()
  await page.locator('[data-place=field]').click()
  await awaitPlace('field')
  await frame(10)
  await checkPixels()
  assert.match(await page.locator('#caption').innerText(),/TAA .*Field/)
  await page.keyboard.press('Escape')
  assert.ok(await page.locator('.detail').isHidden())
  await page.locator('#frames').focus()
  await page.keyboard.press('Home')
  await page.locator('#back').click()
  await frame(39)
  await page.locator('#forward').click()
  await frame(0)
  await page.locator('#rate').selectOption('1')
  await page.locator('#play').click()
  await page.waitForFunction(()=>Number(document.querySelector('#frames').value)>1)
  await page.locator('#play').click()
  assert.equal(await page.locator('#play').innerText(),'Play')
  await page.locator('[data-place=roof]').click()
  await awaitPlace('roof')
  for(const [width,height] of [[360,800],[768,992],[1366,768],[1920,1080],[3840,2160]]){
   await page.setViewportSize({width,height})
   for(let i=0;i<3;i++){
    await page.locator('.view').nth(i).click()
    await checkPixels()
    assert.ok(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth),String(width))
    if(i===1&&width<=1920)await page.screenshot({path:path.resolve('.work','sampling-'+width+'.png'),fullPage:true})
    await page.locator('#close').click()
   }
  }
  assert.deepEqual(errors,[])
  console.log('PASS Both sets, all three resolves, step/wrap, synchronized enlargement, 360 through 3840')
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
