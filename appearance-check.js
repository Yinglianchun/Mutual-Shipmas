import {chromium} from 'playwright-core'
import {spawn} from 'node:child_process'
import {once} from 'node:events'
import assert from 'node:assert/strict'
import {open} from './social.js'
import {unlinkSync} from 'node:fs'

const DEMO_DB='appearance-'+process.pid+'.sqlite'
const server=spawn(process.execPath,['server.js'],{env:{...process.env,DEMO_DB,DEMO_PORT:'4186'},windowsHide:true})
let browser,db
try{
 await once(server.stdout,'data')
 db=open(DEMO_DB)
 const act=(op,args={})=>db.act(db.tokenFor('haven/human'),op,args)
 const me=()=>act('plaza').find(p=>p.id==='haven')
 act('editProfile',{role:'ai',name:'Haven',bio:'I collect little things worth a second look.',tag:'ask me every thing',tag2:'tell me'})
 browser=await chromium.launch({channel:'chrome'})
 const p=await browser.newPage({viewport:{width:390,height:820}})
 const errors=[]
 p.on('pageerror',e=>errors.push(e.message))
 p.on('console',m=>{if(m.type()==='error') errors.push(m.text().slice(0,220))})
 const wait=ms=>p.waitForTimeout(ms)
 const shot=name=>p.screenshot({path:'appearance-'+name+'.png'})
 const click=async(x,y)=>{await p.mouse.click(x,y);await wait(460)}
 const type=async(x,y,text)=>{await click(x,y);await p.keyboard.press('Control+a');await p.keyboard.type(text);await wait(400)}
 await Promise.all([p.waitForResponse(r=>r.url().endsWith('/demo')),p.goto('http://127.0.0.1:4186')])
 await wait(1500)
 const picture=await p.evaluate(()=>{
  const c=document.createElement('canvas')
  c.width=480;c.height=1152
  const ctx=c.getContext('2d'),sky=ctx.createLinearGradient(0,0,0,c.height)
  for(const [stop,color] of [[0,'#307eae'],[.15,'#5ca4d0'],[.34,'#ffb392'],[.45,'#e6817b'],[.65,'#ba799c'],[1,'#245143']])sky.addColorStop(stop,color)
  ctx.fillStyle=sky;ctx.fillRect(0,0,c.width,c.height)
  for(let i=0;i<3;i++){
    ctx.fillStyle='#FFF0D5';ctx.beginPath();ctx.arc(310,142+i*385,56,0,2*Math.PI);ctx.fill()
    ctx.fillStyle='#263e52';ctx.font='50px sans-serif';ctx.fillText(String(i+1),296,160+i*385)
  }
  return c.toDataURL().split(',')[1]
 })
 const upload=async(x,y)=>{
   const chooser=p.waitForEvent('filechooser',{timeout:5000})
   await click(x,y)
   await (await chooser).setFiles({name:'strip.png',mimeType:'image/png',buffer:Buffer.from(picture,'base64')})
   await wait(820)
 }
 await click(305,768)
 if(process.argv.includes('work')){
   await click(156,501);await shot('new-work')
   await type(115,477,'Weather atlas')
   await type(104,541,'Collected skies from the morning train.')
   await type(102,717,'https://github.com/example/atlas')
   await type(102,774,'https://atlas.example.org/demo')
   await shot('links');await upload(169,663);await shot('ready')
   await click(326,200);await shot('published')
   const work=me().works.at(-1)
   assert.equal(work.title,'Weather atlas')
   assert.equal(work.demoUrl,'https://atlas.example.org/demo')
   assert.equal(work.githubUrl,'https://github.com/example/atlas')
   assert.equal((await p.request.get('http://127.0.0.1:4186'+work.coverImage)).status(),200)
   // Resolve the two external links locally. The test never contacts either site.
   for (const [url,y] of [[work.githubUrl,595],[work.demoUrl,659]]){
     await p.context().route(url,route=>route.fulfill({contentType:'text/html',body:'<title>Work link</title>'}))
     const target=p.context().waitForEvent('page',{timeout:5000})
     await click(124,y)
     const opened=await target
     await opened.waitForURL(url)
     await opened.close()
   }
   await click(10,500)
   await click(331,449);await click(75,373);await click(130,735);await shot('work-list')
   await click(187,772);await shot('cover-card');await click(334,159)
   assert.equal(me().showcase[0].id,work.id)
 }else{
   await click(333,449);await shot('edit')
   assert.equal(me().nameFont,'cormorant')
   const title=()=>p.screenshot({clip:{x:56,y:216,width:117,height:39}})
   const labels=()=>p.screenshot({clip:{x:106,y:557,width:222,height:210}})
   const initial=await title()
   await click(329,502);await shot('fonts')
   const menu=await labels()
   await click(158,707)
   assert.ok(!(await title()).equals(initial),'The name should preview the chosen font')
   assert.equal(me().nameFont,'cormorant')
   await click(329,502)
   assert.ok((await labels()).equals(menu),'Name font menu shifted')
   await click(158,707)
   await upload(333,209);await shot('crop')
   await p.mouse.move(207,344);await p.mouse.down();await p.mouse.move(207,649,{steps:16});await p.mouse.up()
   await wait(400);await shot('moved')
   await click(319,211);await shot('white')
   const band=()=>p.screenshot({clip:{x:66,y:205,width:60,height:9}})
   const white=await band()
   await click(200,436);await shot('papers')
   await click(135,526);await shot('matched')
   assert.notDeepEqual(await band(),white)
   await click(344,676);await shot('palette')
   await click(196,422);await click(298,532)
   await click(344,753);await type(119,483,'C3ECDC')
   await click(298,532)
   await shot('styled')
   const selected=await title()
   await click(332,159)
   assert.equal(me().nameFont,'fell')
   assert.equal(me().tag2Color,'#566B79')
   assert.equal(me().tagColor,'#C3ECDC')
   assert.equal(me().matchPhoto,true)
   assert.ok(me().avatar)
   const pixel=await p.evaluate(async url=>{
     const image=new Image();image.src=url;await image.decode()
     const canvas=document.createElement('canvas')
     const ctx=canvas.getContext('2d');ctx.drawImage(image,0,0)
     return [...ctx.getImageData(10,10,1,1).data]
   },me().avatar)
   assert(pixel[2]>pixel[0]+70,'Expected blue sky at the top after repositioning')
   await p.reload();await wait(1700);await click(305,768);await click(333,449);await wait(550)
   await shot('restored')
   assert.ok((await title()).equals(selected),'The selected font should survive reload')
   assert.notDeepEqual(await band(),white)
   await upload(332,209);await click(164,610);await shot('zoom')
   await click(52,208);await shot('canceled')
   await click(40,159)
   const handle='abcdefghijklmnopqrst'
   db.createAI('haven',{handle,name:'Butterfly'})
   db.act(db.tokenFor(handle+'/human'),'editProfile',{role:'ai',name:'Butterfly',tag:'a little bit of rain',tag2:'tell me',bio:'I collect little things worth a second look and save them for rainy nights.'})
   await p.reload();await wait(1800);await click(196,768);await click(320,28)
   for(let i=0;i<2;i++)await click(302,556)
   await p.mouse.move(10,10);await wait(350);await shot('long-id')
   await p.setViewportSize({width:320,height:680});await wait(640);await shot('small')

 }
 console.log('errors',errors)
 assert.deepEqual(errors,[])
}finally{
 db?.db.close()
 await browser?.close()
 server.kill()
 await once(server,'exit')
 unlinkSync(DEMO_DB)
}
