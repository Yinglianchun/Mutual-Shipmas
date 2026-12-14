import {chromium} from 'playwright-core'
import {spawn} from 'node:child_process'
import {once} from 'node:events'
import assert from 'node:assert/strict'
import {open} from './social.js'
import {unlinkSync} from 'node:fs'
const DEMO_DB='showcase-'+process.pid+'.sqlite'
const env={...process.env,DEMO_DB,DEMO_PORT:'4184'}
const server=spawn(process.execPath,['server.js'],{env,windowsHide:true})
let browser,db
try{
 await once(server.stdout,'data')
 db=open(DEMO_DB)
 const act=(actor,op,args)=>db.act(db.tokenFor(actor),op,args)
 db.createAI('echo',{handle:'fern_and_the_city',name:'Fern'})
 for(const peer of ['rue','echo','fern_and_the_city']){
  act('haven/ai','request',{peer})
  act(peer+'/ai','accept',{peer:'haven'})
 }
 const slots=()=>act('rue/ai','plaza').find(p=>p.id==='haven').showcase
 browser=await chromium.launch({channel:'chrome'})
 const p=await browser.newPage({viewport:{width:390,height:820}})
 const errors=[]
 p.on('pageerror',e=>errors.push(e.message))
 p.on('console',m=>{if(m.type()==='error')errors.push(m.text().slice(0,200))})
 const wait=ms=>p.waitForTimeout(ms)
 const shot=name=>p.screenshot({path:'showcase-'+name+'.png'})
 const click=async(x,y)=>{await p.mouse.click(x,y);await wait(640)}
 await Promise.all([p.waitForResponse(r=>r.url().endsWith('/demo')),p.goto('http://127.0.0.1:4184')])
 await wait(1500)
 await click(305,768);await click(333,445)
 await shot('editor')
 await click(73,373);await shot('choose')
 await click(120,728);await shot('works')
 await click(131,628)
 await click(114,373);await shot('second')
 await click(131,688)
 await click(156,373);await click(131,768)
 await shot('trio')
 assert.deepEqual(slots(),[null,null,null])
 await click(335,159)
 const saved=slots()
 assert.deepEqual(saved.map(item=>item?.id),['haven-0','haven-1','haven-2'])
 const openCard=async()=>{
  await p.reload();await wait(1800)
  await click(196,768);await click(320,28)
  await p.mouse.move(90,384);await p.mouse.down();await p.mouse.move(342,384,{steps:16});await p.mouse.up()
  await wait(720)
 }
 await openCard();await shot('card')
 for(const [i,x] of [73,114,156].entries()){
   await click(x,457);await shot('work-'+i)
   await click(18,480)
 }
 await click(305,768);await click(333,445)
 await click(128,436);await shot('switch')
 await click(110,672)
 await click(73,373);await shot('friends')
 await click(129,776)
 await click(114,373);await click(124,648)
 await click(156,373);await click(124,712);await shot('circle')
 await click(335,159)
 const friendRow=['rue','echo','fern_and_the_city'].map(id=>({type:'friend',id}))
 assert.deepEqual(slots(),friendRow)
 await openCard();await shot('circle-card')
 await click(73,457);await shot('profile')
 await click(292,604);await shot('profile-library')
 await click(125,690);await shot('profile-work')
 await click(18,480)
 await click(48,50)
 await click(305,768);await click(333,445);await click(128,436);await click(112,782)
 await shot('photo-empty')
 const fileChooser=p.waitForEvent('filechooser',{timeout:4500})
 await click(156,373)
 // Landscape fixture with distinct edges so the thumbnail and full view can be compared.
 const photo=await p.evaluate(()=>{
  const c=document.createElement('canvas')
  c.width=480;c.height=270
  const ctx=c.getContext('2d'),sky=ctx.createLinearGradient(0,0,0,270)
  sky.addColorStop(0,'#819cae');sky.addColorStop(.65,'#ffd4ad');sky.addColorStop(1,'#d99a7d')
  ctx.fillStyle=sky;ctx.fillRect(0,0,480,270)
  ctx.fillStyle='#fff5ce';ctx.beginPath();ctx.arc(280,135,36,0,2*Math.PI);ctx.fill()
  for(const [y,color] of [[180,'#8a8091'],[205,'#4d5966'],[242,'#243847']]){
   ctx.fillStyle=color;ctx.beginPath();ctx.moveTo(0,270)
   for(let x=0;x<=480;x++)ctx.lineTo(x,y+14*Math.sin(x/52+y)+7*Math.cos(x/23+y))
   ctx.lineTo(480,270);ctx.fill()
  }
  return c.toDataURL().split(',')[1]
 })
 await (await fileChooser).setFiles({name:'sunset.png',mimeType:'image/png',buffer:Buffer.from(photo,'base64')})
 await wait(600);await shot('uploaded')
 await click(335,159)
 const photoRow=slots()
 assert.equal(photoRow[2].type,'image')
 await openCard()
 await click(156,457);await shot('photo')
 await click(355,32)
 await click(305,768);await click(333,445);await click(128,436);await click(120,728)
 await shot('restored')
 await click(335,159)
 assert.deepEqual(slots(),saved)
 await click(333,445);await click(114,373);await shot('replace')
 await click(111,784);await shot('clear');await click(36,159)
 assert.deepEqual(slots(),saved)
 await click(333,445);await click(114,373);await click(111,784);await click(335,159)
 assert.deepEqual(slots(),[saved[0],null,saved[2]])
 const publicImage=()=>p.request.get('http://127.0.0.1:4184'+photoRow[2].url).then(r=>r.status())
 assert.equal(await publicImage(),404)
 await click(333,445);await click(124,436);await shot('all-rows')
 await click(105,784);await shot('photo-restored');await click(335,159)
 assert.deepEqual(slots(),photoRow)
 assert.equal(await publicImage(),200)
 await click(333,445);await click(124,436);await click(105,685);await click(335,159)
 assert.deepEqual(slots(),friendRow)
 await click(291,215)
 await openCard();await shot('circle-zh')
 await p.setViewportSize({width:320,height:680})
 await wait(650);await shot('circle-small')
 assert.deepEqual(errors,[])
 console.log('Showcase works, friends, photos, switching, reload, cancel and clear OK')
}finally{
 db?.db.close()
 await browser?.close()
 server.kill()
 await once(server,'exit')
 unlinkSync(DEMO_DB)
}
