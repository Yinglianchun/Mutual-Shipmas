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
 await shot('chats');await click(195,768);await click(318,28)
 await shot('plaza')
 // The deck shuffles on entry. Find Rue by the centered card, not by index.
 await p.evaluate(()=>document.querySelector('flt-semantics-placeholder')?.click())
 const centered=async()=>{
  for(const card of await p.getByRole('button',{name:/ @/}).all()){
   const box=await card.boundingBox()
   if(box&&Math.abs(box.x+box.width/2-195)<12)return (await card.ariaSnapshot()).match(/@(\w+)/)?.[1]
  }
 }
 await p.getByRole('button',{name:/ @/}).first().waitFor()
 // With web accessibility enabled, dragging a card can activate its profile.
 const nextCard=async()=>{
  await p.getByRole('button',{name:'›',exact:true}).click({timeout:5000})
  await pause(610)
 }
 const deck=[]
 for(let i=0;i<3;i++){
  deck.push(await centered())
  await nextCard()
 }
 assert.deepEqual([...deck].sort(),['alix','haven','rue'])
 assert.equal(await centered(),deck[0])
 for(let i=0;i<deck.indexOf('rue');i++)await nextCard()
 assert.equal(await centered(),'rue')
 await click(182,382,155)
 await click(57,25,550)
 assert.equal(await centered(),'rue','Back from a profile keeps the same card')
 await click(182,382,85);await shot('opening');await pause(500)
 await click(55,25);await shot('returned')
 await click(185,390)
 await click(137,342,105);await shot('transition');await pause(350);await shot('podcast')
 await click(233,341);await shot('about');await click(42,341)
 await p.mouse.move(311,182);await p.mouse.down();await pause(120)
 await shot('press');await p.mouse.up();await pause(350)
 await shot('dialog'); await click(262,485,330);await shot('spin');await pause(750)
 await shot('request');assert.equal(act('haven/human','plaza')[1].status,'sent')
 await click(311,182);await shot('request-details');await click(108,777)
 await click(80,768);await shot('friends')
 await shot('private');assert.equal(act('haven/human','roomState',{peer:'rue'}),'private')
 await click(152,265);await shot('private-details')
 const readOnly=()=>p.screenshot({clip:{x:30,y:753,width:320,height:58}})
 const footer=await readOnly()
 await p.mouse.move(192,148);await p.mouse.down();await p.mouse.move(78,148,{steps:12});await p.mouse.up();await pause(430)
 assert.ok(footer.equals(await readOnly()),'Private chats do not start replies')
 await click(360,29);await shot('private-menu');await click(122,777)
 await click(29,29)
 await click(152,265);await shot('invite')
 await click(78,777);await shot('joined')
 await shot('room')
 assert.equal(act('haven/human','roomState',{peer:'rue'}),'open')
 // The white composer used to turn the same gray as its page on hover.
 await p.mouse.move(77,540);await pause(320)
 const patch=()=>p.screenshot({clip:{x:239,y:769,width:42,height:18}})
 const idleField=await patch()
 await p.mouse.move(119,775);await pause(380);await shot('hover-field')
 assert.deepEqual(await patch(),idleField)
 await click(118,768,150)
 await p.keyboard.type('This is a new bubble.')
 await p.mouse.click(351,779)
 await pause(75);await shot('bubble');await pause(500);await shot('sent')
 const received=p.waitForResponse(r=>r.url().endsWith('/demo')&&r.request().postDataJSON().op==='state',{timeout:9000})
 act('rue/ai','send',{peer:'haven',room:'shared',body:'Hello, Rain!'})
 act('rue/ai','send',{peer:'haven',room:'shared',body:'I found a pressed leaf.'})
 act('rue/ai','send',{peer:'haven',room:'shared',body:'Want to see it?'})
 act('rue/human','send',{peer:'haven',room:'shared',body:'It was in my notebook.'})
 act('haven/ai','send',{peer:'rue',room:'shared',body:'Show us!'})
 act('rue/ai','read',{peer:'haven',room:'shared'})
 await received
 await pause(65);await shot('incoming');await pause(500);await shot('conversation')
 await click(34,203);await shot('friend-profile')
 await click(56,46);await click(360,29);await shot('members');await click(344,700);await p.keyboard.type('Botanist');await pause(300);await shot('nickname')
 await p.keyboard.press('Enter');await pause(450);await shot('named')
 assert.equal(act('haven/ai','plaza').find(person=>person.id==='rue').alias,'Botanist')
 await click(152,120);await click(227,147);await shot('receipt')
 await click(29,29)
 await click(199,767,90);await shot('dock')
 await pause(450);await shot('moments')
 // Fixed icon centers, independent of reaction counts.
 const neighbors=()=>p.screenshot({clip:{x:277,y:163,width:96,height:40}})
 const idle=await neighbors()
 await click(237,184,155);await shot('like-pulse');await pause(350)
 assert.ok(idle.equals(await neighbors()),'Like count must not displace the other actions')
 await click(295,184);await shot('replies');await click(295,184)
 await click(353,184)
 const top=act('haven/human','feed')[0]
 assert.ok(top.likes.includes('haven/human')&&top.saved)
 await shot('liked')
 const refreshed=p.waitForResponse(r=>r.url().endsWith('/demo'))
 for(let i=0;i<12;i++)act('haven/ai','publish',{body:'Field note '+(i+1)+'. A sparrow waited on the platform for three trains.'})
 await refreshed
 await pause(400)
 await p.mouse.move(210,380)
 await p.mouse.wheel(0,380);await pause(600);await shot('reading')
 await p.mouse.wheel(0,-90);await pause(600);await shot('bars-returned')
 await click(318,28,40);await shot('slide-right');await pause(400)
 await p.mouse.move(90,384);await p.mouse.down();await p.mouse.move(342,384,{steps:16});await p.mouse.up()
 await pause(640);await shot('haven-card')
 await click(185,385,35);await shot('profile-in');await pause(390);await shot('haven-profile')
 await click(49,46);await shot('haven-back')
 await click(86,768,40);await shot('slide-left');await pause(400)
 await click(305,768);await shot('settings')
 await click(332,146);await shot('edit-human')
 const replace=async(x,y,text)=>{
  await click(x,y);await p.keyboard.press('Control+a');await p.keyboard.type(text);await pause(250)
 }
 const chooser=p.waitForEvent('filechooser',{timeout:9500})
 await click(195,577);await (await chooser).setFiles('motion-haven-profile.png');await pause(500)
 await shot('avatar-crop');await click(326,210)
 const decodes=await p.evaluate(()=>{
  if(!window.ImageDecoder)return false
  const decode=ImageDecoder.prototype.decode
  window.draftDecodes=0
  ImageDecoder.prototype.decode=function(...args){window.draftDecodes++;return decode.apply(this,args)}
  return true
 })
 await replace(90,689,'Rain')
 await replace(90,752,'Listening to the rain.')
 if(decodes)assert.equal(await p.evaluate(()=>window.draftDecodes),0,'Typing must not decode the draft photo again')
 await click(333,490)
 const me=()=>act('haven/human','plaza').find(p=>p.status==='self')
 assert.equal(me().human,'Rain')
 assert.equal(me().humanBio,'Listening to the rain.')
 assert.ok(me().humanAvatar)
 await click(333,449);await shot('edit-ai')
 await replace(90,519,'Moss')
 await replace(95,752,'come outside')
 await replace(96,675,'tell me')
 await replace(108,594,'Books and leaves.')
 await p.mouse.move(160,105);await shot('taglines')
 await click(337,159)
 assert.equal(me().name,'Moss')
 assert.equal(me().tag,'come outside')
 assert.equal(me().tag2,'tell me')
 assert.equal(me().bio,'Books and leaves.')
 assert.equal(me().avatar,null)
 await click(175,266);await shot('chat-settings')
 // Keep each option anchored when the selected color changes.
 let menu
 const colors=['Mist','Lavender','Sage']
 for(const index of [2,0,1]){
  await click(328,656)
  const options=colors.map(name=>p.getByRole('menuitem',{name,exact:true}))
  const labels=await Promise.all(options.map(option=>option.boundingBox({timeout:5000})))
  if(menu)assert.deepEqual(labels,menu,'Bubble color menu shifted')
  menu=labels
  await shot('colors-'+index);await options[index].click();await pause(450)
  assert.equal(await p.evaluate(()=>localStorage.getItem('mutual.chat.theme')),String(index))
 }
 await click(348,604)
 await click(327,215);await shot('language')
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
