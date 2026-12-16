import assert from 'node:assert/strict'
import {spawn} from 'node:child_process'
import {once} from 'node:events'
import {chromium} from 'playwright-core'

const url='http://127.0.0.1:4253'
const server=spawn(process.execPath,['server.js','--accounts','--local-mail'],{
 windowsHide:true,env:{...process.env,MUTUAL_PORT:'4253',MUTUAL_DB:':memory:',MUTUAL_ORIGIN:''}
})
let browser
try{
 await once(server.stdout,'data')
 browser=await chromium.launch({channel:'chrome'})
 const context=await browser.newContext({viewport:{width:390,height:844}})
 const enter=await context.request.post(url+'/guest/start',{headers:{Origin:url},data:{lang:'en'}})
 assert.ok(enter.ok())
 const p=await context.newPage()
 const errors=[]
 p.on('pageerror',err=>errors.push(err.message))
 p.on('console',entry=>{if(entry.type()==='error'||/overflowed by/.test(entry.text()))errors.push(entry.text())})
 const wait=ms=>p.waitForTimeout(ms)
 async function tap(x,y){await p.mouse.click(x,y);await wait(520)}
 async function call(op,action){
  const [r]=await Promise.all([
   p.waitForResponse(r=>r.url()===url+'/guest'&&r.request().postDataJSON()?.op===op,{timeout:8000}),
   action()
  ])
  assert.equal(r.status(),200,op)
  return r.json()
 }
 const load=async()=>{
  await call('state',()=>p.goto(url))
  await p.locator('#launch').waitFor({state:'detached'})
  await tap(138,793)
 }
 await load()
 // A friend's journal goes straight to its source and back to the same Moment.
 const article=await call('world_read',()=>tap(147,418))
 assert.equal(article.result.id,'voyager')
 await tap(28,32)
 const start=await call('world',()=>tap(250,793))
 // The first live edition can finish after the navigation animation.
 await wait(350)
 assert.deepEqual(start.world.history.map(x=>x.articleId),['voyager'])
 assert.equal(start.world.capsules.length,1)
 await tap(280,70)
 await call('world_read',()=>tap(135,123))
 await tap(160,250) // Turn the cover, then scroll to the article footer.
 await p.mouse.wheel(0,2500)
 await wait(620)
 await tap(200,740)
 await tap(82,128)
 await p.keyboard.insertText('The return journey')
 await tap(100,195)
 await p.keyboard.insertText('What would a letter to that little dot say?')
 await tap(151,814)
 await tap(115,795)
 await tap(336,619)
 const saved=await call('journal_save',()=>tap(352,32))
 assert.equal(saved.result.shared,true)
 assert.equal(saved.result.articleId,'voyager')
 assert.ok(saved.result.quote.length>10&&article.result.body.includes(saved.result.quote))
 const readingPane=()=>p.screenshot({clip:{x:24,y:186,width:342,height:150}})
 const savedNote=await readingPane()
 await tap(62,150)
 assert.ok(!savedNote.equals(await readingPane()),'Reading guide replaces the saved note')
 await tap(152,150)
 assert.ok(savedNote.equals(await readingPane()),'Saving opened the Journal tab')
 await load()
 const restored=await call('world',()=>tap(250,793))
 assert.deepEqual(restored.world.journals,[saved.result])
 await tap(320,129)
 const draw=await call('capsule_draw',()=>tap(195,645)) // Quick draw
 assert.ok(!('articleId' in draw.result))
 const sent=await call('capsule_gift',()=>tap(182,763))
 assert.deepEqual(sent.world.capsules,start.world.capsules)
 await tap(154,694)
 const opened=await call('capsule_open',()=>tap(183,754))
 assert.equal(opened.world.capsules.length,0)
 assert.equal(opened.result.id,opened.world.history[0].articleId)
 // The fourth profile tab reuses the real feed, with its sources and reactions.
 await load()
 await tap(30,130)
 const pinned=()=>p.screenshot({clip:{x:26,y:448,width:330,height:153}})
 const idle=await pinned()
 await p.mouse.move(278,521)
 await wait(330)
 assert.ok(idle.equals(await pinned()),'Hover preserves the pinned work surface')
 await tap(341,382)
 const source=await call('world_read',()=>tap(146,722))
 assert.equal(source.result.id,'voyager')
 await tap(28,32)
 await p.mouse.move(135,582)
 await p.mouse.wheel(0,1000)
 await wait(600)
 const liked=await call('like',()=>tap(236,585))
 assert.ok(liked.feed.some(post=>post.author==='lumi/ai'&&post.journal&&post.likes.includes('guest/human')))
 assert.deepEqual(errors,[])
 console.log('News OK - linked article, history, quote, sharing, reload, gift and open')
}finally{
 await browser?.close()
 server.kill()
}
