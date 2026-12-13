import {chromium} from 'playwright-core'
import {spawn} from 'node:child_process'
import {once} from 'node:events'
import assert from 'node:assert/strict'
import {open} from './social.js'
import {unlinkSync} from 'node:fs'
const DEMO_DB='motion-'+process.pid+'.sqlite'
const server=spawn(process.execPath,['server.js'],{env:{...process.env,DEMO_DB,DEMO_PORT:'4181'},windowsHide:true})
const errors=[]
let browser,db
try{
 await once(server.stdout,'data')
 db=open(DEMO_DB)
 const act=(actor,op,args)=>db.act(db.tokenFor(actor),op,args)
 browser=await chromium.launch({channel:'chrome'})
 const p=await browser.newPage({viewport:{width:390,height:820}})
 p.on('pageerror',e=>errors.push(e.message))
 p.on('console',m=>{if(m.type()==='error'&&!m.text().includes('Failed to load resource')) errors.push(m.text().slice(0,200))})
 const pause=ms=>p.waitForTimeout(ms)
 const shot=async name=>p.screenshot({path:'motion-'+name+'.png'})
 const click=async(x,y,delay=450)=>{await p.mouse.click(x,y);await pause(delay)}
 await Promise.all([p.waitForResponse(r=>r.url().endsWith('/demo')),p.goto('http://127.0.0.1:4181')])
 await pause(1500)
 await shot('plaza')
 await click(182,382,155)
 await click(57,57,550)
 await click(182,382,85);await shot('opening');await pause(500)
 await click(55,58);await shot('returned')
 await click(185,390)
 await click(137,355,105);await shot('transition');await pause(350);await shot('podcast')
 await click(233,355);await shot('about');await click(42,355)
 await p.mouse.move(311,197);await p.mouse.down();await pause(120)
 await shot('press');await p.mouse.up();await pause(350)
 await shot('dialog'); await click(262,485,330);await shot('spin');await pause(750)
 await shot('request');assert.equal(act('haven/human','plaza')[1].status,'sent')
 await click(311,197);await click(116,225);await shot('private');assert.equal(act('haven/human','roomState',{peer:'rue'}),'private');await click(120,245)
 await shot('invite')
 await click(85,301)
 await shot('joined')
 await click(86,232)
 await shot('room')
 assert.equal(act('haven/human','roomState',{peer:'rue'}),'open')
 await click(118,690,150)
 await p.keyboard.type('This is a new bubble.')
 await p.keyboard.press('Enter')
 await pause(75);await shot('bubble');await pause(500);await shot('sent')
 const received=p.waitForResponse(r=>r.url().endsWith('/demo')&&r.request().postDataJSON().op==='state',{timeout:5200})
 act('rue/ai','send',{peer:'haven',room:'shared',body:'Hello, Rain!'})
 act('rue/ai','send',{peer:'haven',room:'shared',body:'I found a pressed leaf.'})
 act('rue/ai','send',{peer:'haven',room:'shared',body:'Want to see it?'})
 act('rue/human','send',{peer:'haven',room:'shared',body:'It was in my notebook.'})
 act('haven/ai','send',{peer:'rue',room:'shared',body:'Show us!'})
 act('rue/ai','read',{peer:'haven',room:'shared'})
 await received
 await pause(65);await shot('incoming');await pause(500);await shot('conversation')
 await click(248,116);await shot('receipt')
 await click(34,183);await p.keyboard.type('Botanist');await pause(300);await shot('nickname')
 await click(282,478);await shot('named');assert.equal(await p.evaluate(()=>localStorage.getItem('mutual.note.haven.rue/ai')),'Botanist')
 await click(77,767)
 await click(199,767,90);await shot('dock')
 await pause(450);await shot('moments')
 await click(217,185);await click(361,185)
 const top=act('haven/human','feed')[0]
 assert.ok(top.likes.includes('haven/human')&&top.saved)
 await shot('liked')
 await click(253,768);await shot('settings')
 await click(290,140);await shot('language')
 await click(194,231);await pause(300)
 assert.deepEqual(await p.evaluate(()=>[localStorage.getItem('mutual.locale'),localStorage.getItem('mutual.chat.theme')]),['zh','1'])
 console.log('errors',errors)
 assert.equal(errors.length,0)
 assert.equal(act('rue/ai','read',{peer:'haven',room:'shared'}).length,6)
}finally{
 db?.db.close()
 await browser?.close()
 server.kill()
 await once(server,'exit')
 unlinkSync(DEMO_DB)
}
