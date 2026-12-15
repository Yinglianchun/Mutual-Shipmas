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
 page.on('request',r=>{if(r.url()===url+'/guest/start')starts.push(r.postDataJSON().lang)})
 async function guest(op,action){
  const [res]=await Promise.all([
   page.waitForResponse(r=>r.url()===url+'/guest'&&r.request().postDataJSON()?.op===op),
   action()
  ])
  assert.equal(res.status(),200)
  return res.json()
 }
 await page.route('**/flutter_bootstrap.js',r=>r.abort(),{times:2})
 await page.goto(url)
 await page.getByRole('button',{name:'Retry'}).waitFor()
 await page.locator('#sample').click()
 await page.getByText('Reply as a guest').waitFor()
 assert.deepEqual(starts,[])
 await page.goto(url)
 await Promise.all([page.waitForResponse(url+'/session'),page.getByRole('button',{name:'Retry'}).click()])
 await page.locator('#launch').waitFor({state:'detached'})
 await page.waitForTimeout(700)
 const initial=await guest('state',()=>page.mouse.click(185,461))
 assert.match(initial.rooms.alix.at(-1).body,/Birdsong/)
 await page.waitForTimeout(700)
 await page.mouse.click(130,806)
 await page.keyboard.type('Birdsong')
 await page.waitForTimeout(350)
 const reply=await guest('send',()=>page.mouse.click(352,806))
 assert.match(reply.rooms.alix.at(-1).body,/first note/)
 const reopened=await guest('state',()=>page.goto(url+'/?try=chat'))
 assert.equal(reopened.rooms.alix.at(-1).body,reply.rooms.alix.at(-1).body)
 assert.equal(page.url(),url+'/')
 assert.deepEqual(starts,['en'])
 await page.context().clearCookies()
 const zh=await guest('state',()=>page.goto(url+'/?try=chat&lang=zh'))
 assert.match(zh.rooms.alix.at(-1).body,/鸟鸣/)
 assert.deepEqual(starts,['en','zh'])
 assert.equal(page.url(),url+'/')
 console.log('Entry OK: startup recovery, sample preview, guest chat, return visit and Chinese link')
}finally{
 await browser?.close()
 server.kill()
 await once(server,'exit')
}
