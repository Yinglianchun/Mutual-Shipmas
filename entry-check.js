// Run after flutter build web. Uses a temporary guest database and no external model.
import assert from 'node:assert/strict'
import {spawn} from 'node:child_process'
import {once} from 'node:events'
import {chromium} from 'playwright-core'
const url='http://127.0.0.1:4257'
const server=spawn(process.execPath,['server.js','--accounts','--local-mail'],{
 windowsHide:true,env:{...process.env,MUTUAL_PORT:'4257',MUTUAL_DB:':memory:',MUTUAL_ORIGIN:'',MUTUAL_NEWS:'off'}
})
let browser
try{
 await once(server.stdout,'data')
 browser=await chromium.launch({channel:process.argv[2]||'chrome'})
 const page=await browser.newPage({viewport:{width:390,height:844}})
 page.setDefaultTimeout(15000)
 const starts=[]
 // Hold the ink at its starting position and inspect the actual painted pixels.
 await page.addInitScript(()=>{
  document.addEventListener('DOMContentLoaded',()=>{
   if(location.hash==='#first-paint')for(const a of document.getAnimations()){a.pause();a.currentTime=0}
  })
 })
 await page.goto(url+'/#first-paint',{waitUntil:'domcontentloaded'})
 const {default:sharp}=await import('sharp')
 const logo=await page.locator('#monogram').screenshot()
 const pixels=await sharp(logo).greyscale().raw().toBuffer()
 assert.ok(pixels.filter(x=>x<210).length>1000,'First paint must show the M before the animated strokes start')
 page.on('request',r=>{if(r.url()===url+'/guest/start')starts.push(r.postDataJSON().lang)})
 async function guest(op,action){
  const [res]=await Promise.all([
   page.waitForResponse(r=>r.url()===url+'/guest'&&r.request().postDataJSON()?.op===op),
   action()
  ])
  assert.equal(res.status(),200)
  return res.json()
 }
 // A cached first frame must leave time for the stroke joining the two rooms.
 await page.route('**/main.dart.js',r=>r.fulfill({
  contentType:'application/javascript',
  body:`window.joined=false
   document.addEventListener('animationend',e=>{if(e.target.matches('#join-ink path')) window.joined=true})
   window.dispatchEvent(new Event('mutual-ready'))`
 }),{times:1})
 await page.goto(url+'/?fast=1')
 await page.locator('#launch').waitFor({state:'detached'})
 assert.equal(await page.evaluate(()=>window.joined),true)
 // Flutter can paint its empty first frame while the session is still loading.
 let release
 const pending=new Promise(resolve=>{release=resolve})
 await page.route('**/session',async r=>{await pending;await r.continue()},{times:1})
 await page.route('**/optional-counter.js',r=>r.abort(),{times:1})
 await page.goto(url,{waitUntil:'domcontentloaded'})
 // A blocked analytics script or an unrelated rejection must not interrupt startup.
 await page.evaluate(async()=>{
  const script=document.createElement('script')
  script.src='/optional-counter.js'
  await new Promise(resolve=>{script.onerror=resolve;document.head.append(script)})
  await new Promise(resolve=>{
   window.addEventListener('unhandledrejection',resolve,{once:true})
   Promise.reject(new Error('Optional counter unavailable'))
  })
 })
 await page.locator('#sample').waitFor({state:'visible'})
 assert.equal(await page.locator('#launch').getAttribute('class'),'waiting')
 release()
 await page.locator('#launch').waitFor({state:'detached'})
 const startup=await page.evaluate(()=>performance.getEntriesByType('resource').map(r=>r.name))
 assert.ok(startup.includes(url+'/assets/assets/interface-sc.ttf'))
 assert.ok(!startup.some(path=>/NotoSansSC\.ttf|card-song\.otf|cormorant-|fonts\.gstatic\.com/.test(path)),
  'Login must not wait for full CJK, card faces or external fonts')
 assert.ok(!startup.includes(url+'/flutter_bootstrap.js'))
 const engine=await page.evaluate(()=>window._flutter.buildConfig.engineRevision)
 assert.ok(engine)
 const kit=startup.filter(path=>/\/canvaskit\.(js|wasm)$/.test(path))
 const base=url+'/canvaskit/v-'+engine+'/'+(kit[0]?.includes('/chromium/')?'chromium/':'')
 assert.deepEqual(kit.sort(),[base+'canvaskit.js',base+'canvaskit.wasm'])
 for(const variant of ['','chromium/']){
  const script='/canvaskit/'+variant+'canvaskit.js'
  const current=await page.request.get(url+'/canvaskit/v-'+engine+'/'+variant+'canvaskit.js')
  assert.equal(current.status(),200)
  assert.equal(await current.text(),await (await page.request.get(url+script)).text())
  const other=await page.request.get(url+'/canvaskit/v-other-engine/'+variant+'canvaskit.wasm')
  assert.equal(other.status(),404)
  assert.equal(other.headers()['cache-control'],'no-store')
 }
 assert.equal(startup.filter(path=>path===url+'/main.dart.js').length,1)
 for(const [resource,response] of [
  ['canvaskit.js'], ['canvaskit.wasm'],
  ['canvaskit.wasm',{status:404,body:'Not found'}],
  ['canvaskit.wasm',{contentType:'application/wasm',body:'invalid'}],
 ]){
  await page.route('**/'+resource,r=>response?r.fulfill(response):r.abort(),{times:1})
  await page.goto(url,{waitUntil:'domcontentloaded'})
  await page.locator('#launch.failed #retry').waitFor({timeout:5000})
 }
 const failMain=r=>r.abort()
 await page.route('**/main.dart.js',failMain)
 await page.goto(url)
 await page.locator('#launch.failed #retry').waitFor({timeout:5000})
 await page.locator('#sample').click()
 await page.locator('a.join[href="/?try=chat"]').waitFor()
 await page.getByRole('heading',{name:'One Big Happy Family'}).waitFor()
 const portraits=page.locator('article section img')
 assert.deepEqual(await portraits.evaluateAll(nodes=>nodes.map(n=>n.getAttribute('src'))),['/guest-art/haven.jpg','/guest-art/alix.jpg'])
 await page.locator('header a[href="#zh"]').click()
 await page.getByRole('heading',{name:'相亲相爱一家人'}).waitFor()
 await page.locator('a.join[href="/?try=chat&lang=zh"]').waitFor()
 assert.deepEqual(starts,[])
 await page.goto(url)
 await page.getByRole('button',{name:'Retry'}).waitFor()
 await page.unroute('**/main.dart.js',failMain)
 await Promise.all([page.waitForResponse(url+'/session'),page.getByRole('button',{name:'Retry'}).click()])
 await page.locator('#launch').waitFor({state:'detached'})
 await page.waitForTimeout(700)
 // The full font can stay in flight while a guest enters a conversation.
 let finishFont
 const blockedFont=new Promise(resolve=>{finishFont=resolve})
 const fullFont=url+'/assets/NotoSansSC.ttf'
 await page.route(fullFont,async r=>{await blockedFont;await r.continue()},{times:1})
 const requestedFont=page.waitForRequest(fullFont)
 const initial=await guest('state',()=>page.mouse.click(185,564))
 await requestedFont
 assert.equal(initial.tour.step,'request')
 assert.match(initial.profiles.find(p=>p.id==='haven').friendRequest.message,/your guide/)
 await page.waitForTimeout(700)
 const reply=await guest('accept',()=>page.mouse.click(148,395))
 assert.equal(reply.states.haven,'private')
 assert.match(reply.privateRooms.haven[0].body,/your guide/)
 const loadedFont=page.waitForResponse(fullFont)
 finishFont()
 assert.equal((await loadedFont).status(),200)
 const reopened=await guest('state',()=>page.goto(url+'/?try=chat'))
 assert.equal(reopened.privateRooms.haven[0].body,reply.privateRooms.haven[0].body)
 assert.equal(page.url(),url+'/')
 assert.deepEqual(starts,['en'])
 await page.context().clearCookies()
 const zh=await guest('state',()=>page.goto(url+'/?try=chat&lang=zh'))
 assert.equal(zh.tour.step,'request')
 assert.match(zh.profiles.find(p=>p.id==='haven').friendRequest.message,/试玩向导/)
 assert.deepEqual(starts,['en','zh'])
 assert.equal(page.url(),url+'/')
 // An invitation opens real registration even while a temporary demo is still active.
 await page.goto(url+'/join')
 await page.locator('#launch').waitFor({state:'detached'})
 assert.equal((await (await page.request.get(url+'/session')).json()).guest,true)
 await page.mouse.click(100,478)
 await page.keyboard.type('invite@example.test')
 const requested=page.waitForResponse(url+'/auth/code')
 await page.keyboard.press('Enter')
 assert.equal((await requested).status(),200)
 assert.deepEqual(starts,['en','zh'])
 console.log('Entry OK: startup recovery, sample preview, guest chat, return visit and Chinese link')
}finally{
 await browser?.close()
 server.kill()
 await once(server,'exit')
}
