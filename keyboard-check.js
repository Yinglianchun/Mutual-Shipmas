import {chromium} from 'playwright-core'
import {spawn} from 'node:child_process'
import {once} from 'node:events'
import assert from 'node:assert/strict'
import {open} from './social.js'
import {unlinkSync} from 'node:fs'
const DEMO_DB='resume-'+process.pid+'.sqlite'
const server=spawn(process.execPath,['server.js'],{env:{...process.env,DEMO_DB,DEMO_PORT:'4794'},windowsHide:true})
let browser,db
try{
 await once(server.stdout,'data')
 db=open(DEMO_DB)
 const act=(actor,op,args)=>db.act(db.tokenFor(actor),op,args)
 const a={peer:'rue',room:'shared'},b={peer:'haven',room:'shared'}
 act('haven/human','request',a);act('rue/ai','accept',b)
 act('haven/ai','invite',a);act('rue/ai','invite',b)
 act('haven/human','join',a);act('rue/human','join',b)
 act('rue/ai','send',{...b,body:'How was the walk?'})
 browser=await chromium.launch({channel:'chrome'})
 const ua='Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/155.0.0.0 Mobile Safari/537.36'
 const p=await browser.newPage({isMobile:true,hasTouch:true,userAgent:ua,viewport:{width:390,height:834},deviceScaleFactor:2})
 const cdp=await p.context().newCDPSession(p)
 await cdp.send('Emulation.setUserAgentOverride',{userAgent:ua,platform:'Linux armv8l'})
 const pause=ms=>p.waitForTimeout(ms)
 const shot=name=>p.screenshot({path:'keyboard-'+name+'.png',scale:'css'})
 const tap=async(x,y)=>{await p.touchscreen.tap(x,y);await pause(410)}
 const errors=[]
 p.on('pageerror',e=>errors.push(e.message.slice(0,100)))
 p.on('console',m=>{if(m.type()==='error'&&!m.text().includes('Failed to load resource'))errors.push(m.text().slice(0,170))})
 await p.goto('http://127.0.0.1:4794/')
 await p.locator('#launch').waitFor({state:'detached'});await pause(450)
 const keyboard=(height,notify=true)=>p.evaluate(({height,notify})=>{
  Object.defineProperty(visualViewport,'height',{configurable:true,get:()=>height})
  if(notify)visualViewport.dispatchEvent(new Event('resize'))
 },{height,notify})
 const visible=show=>p.evaluate(show=>{
  Object.defineProperty(document,'visibilityState',{configurable:true,get:()=>show?'visible':'hidden'})
  Object.defineProperty(document,'hidden',{configurable:true,get:()=>!show})
  document.dispatchEvent(new Event('visibilitychange'))
 },show)
 const screenHeight=()=>p.locator('flutter-view').evaluate(view=>view.getBoundingClientRect().height)
 const dock=()=>p.screenshot({clip:{x:48,y:755,width:293,height:55},scale:'css'})
 const resume=async delayed=>{
  await keyboard(495);await pause(420)
  await visible(false);await pause(120)
  // The browser reports an intermediate IME size but drops its last resize.
  await keyboard(162);await pause(150)
  if(delayed){await visible(true);await pause(175)}
  await keyboard(834,false)
  if(!delayed)await visible(true)
  await pause(750)
  assert.equal(await screenHeight(),834,'The app fills the restored screen')
 }
 const original=await dock()
 await tap(120,102)
 assert.equal(await p.evaluate(()=>document.activeElement.tagName),'INPUT')
 await resume(false)
 await shot('back')
 assert.deepEqual(await dock(),original,'Navigation returns below the inbox')
 await tap(150,261)
 await tap(112,796)
 const draft='Still here after switching apps'
 await p.keyboard.insertText(draft)
 await resume(true)
 await shot('draft-back')
 await tap(118,796)
 assert.equal(await p.evaluate(()=>document.activeElement.value),draft,'The draft survives a late keyboard dismissal')
 await p.keyboard.press('End');await p.keyboard.insertText('!')
 assert.equal(await p.evaluate(()=>document.activeElement.value),draft+'!')
 assert.deepEqual(errors,[])
 console.log('Android resume, inbox dock and editable chat draft OK')
}finally{
 db?.db.close()
 await browser?.close()
 server.kill()
 await once(server,'exit')
 unlinkSync(DEMO_DB)
}
