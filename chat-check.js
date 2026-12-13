import {chromium} from 'playwright-core'
import {spawn} from 'node:child_process'
import {once} from 'node:events'
import assert from 'node:assert/strict'
import {open} from './social.js'
import {unlinkSync} from 'node:fs'
const DEMO_DB='conversation-'+process.pid+'.sqlite'
const server=spawn(process.execPath,['server.js'],{env:{...process.env,DEMO_DB,DEMO_PORT:'4195'},windowsHide:true})
const errors=[]
// Keep sample media and accounts confined to this run's database.
let browser,db
try{
 await once(server.stdout,'data')
 db=open(DEMO_DB)
 const act=(actor,op,args)=>db.act(db.tokenFor(actor),op,args)
 const a={peer:'rue',room:'shared'},b={peer:'haven',room:'shared'}
 act('haven/human','request',a);act('rue/ai','accept',b)
 act('haven/ai','invite',a);act('rue/ai','invite',b)
 act('haven/human','join',a);act('rue/human','join',b)
 const old=act('haven/ai','send',{...a,body:'I left a sketch in your notebook.'})
 db.db.prepare('UPDATE chats SET sentAt=? WHERE id=?').run(Date.now()-86400000,old)
 const first=act('rue/ai','send',{...b,body:'Look at the little sparrow!'})
 act('rue/ai','send',{...b,body:'Do you recognize it?'})
 act('rue/human','send',{...b,body:'Is it the one from the station?'})
 act('haven/human','send',{...a,body:'That’s the one.'})
 browser=await chromium.launch({channel:'chrome'})
 const p=await browser.newPage({viewport:{width:390,height:844}})
 p.on('pageerror',e=>errors.push(e.message))
 p.on('console',m=>{if(m.type()==='error'&&!m.text().includes('Failed to load resource'))errors.push(m.text().slice(0,160))})
 const pause=ms=>p.waitForTimeout(ms)
 const shot=name=>p.screenshot({path:'chat-'+name+'.png'})
 const click=async(x,y,delay=420)=>{await p.mouse.click(x,y);await pause(delay)}
 const swipe=async(x,y,dx)=>{await p.mouse.move(x,y);await p.mouse.down();await p.mouse.move(x+dx,y,{steps:12});await pause(70);await p.mouse.up();await pause(410)}
 const rows=()=>act('haven/human','read',a)
 await Promise.all([p.waitForResponse(r=>r.url().endsWith('/demo')),p.goto('http://127.0.0.1:4195')])
 await pause(1100);await shot('listing');await click(151,163)
 await shot('time')
 await swipe(146,300,86);await shot('revealed')
 await swipe(214,254,-82);await shot('reply')
 await p.keyboard.type('It looks just like him.')
 await click(353,727,760)
 await shot('sent')
 assert.equal(rows().at(-1).replyTo.id,first)
 assert.equal(rows().at(-1).body,'It looks just like him.')
 const attach=async file=>{
  const chooser=p.waitForEvent('filechooser',{timeout:3500})
  await p.mouse.click(32,728)
  await (await chooser).setFiles(file)
  await pause(650)
 }
 const photo=await p.evaluate(()=>{
  const c=document.createElement('canvas');c.width=550;c.height=300
  const ctx=c.getContext('2d')
  ctx.fillStyle='#dce9f6';ctx.fillRect(0,0,550,300)
  ctx.fillStyle='#fff5de';ctx.beginPath();ctx.arc(362,104,66,0,7);ctx.fill()
  ctx.fillStyle='#7e9dad';ctx.beginPath();ctx.ellipse(280,300,470,126,0,0,7);ctx.fill()
  ctx.fillStyle='#427166';ctx.beginPath();ctx.ellipse(118,327,270,124,.22,0,7);ctx.fill()
  return c.toDataURL('image/png').split(',')[1]
 })
 await attach({name:'morning.png',mimeType:'image/png',buffer:Buffer.from(photo,'base64')})
 await shot('photo-draft');await click(350,726,800);await shot('photo')
 const media=rows().at(-1)
 assert.ok(media.image)
 assert.equal((await p.request.get('http://127.0.0.1:4195'+media.image)).status(),200)
 await attach({name:'field-notes.md',mimeType:'text/markdown',buffer:Buffer.from('Station notes')})
 await click(350,726,730);await shot('attachment')
 assert.equal(rows().at(-1).attachment.name,'field-notes.md')
 const download=p.waitForEvent('download',{timeout:3500})
 await p.mouse.click(278,659)
 assert.equal((await download).suggestedFilename(),'field-notes.md')
 await p.mouse.move(95,793);await pause(320);await shot('hover')
 await click(202,793);await shot('feed')
 await click(29,86);await shot('feedprofile')
 await click(58,46);await shot('returned')
 console.log('reply, image, file and feed OK')
 assert.deepEqual(errors,[])
}finally{
 db?.db.close()
 await browser?.close()
 server.kill()
 await once(server,'exit')
 unlinkSync(DEMO_DB)
}
