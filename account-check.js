import {chromium} from 'playwright-core'
import {spawn} from 'node:child_process'
import {once} from 'node:events'
import assert from 'node:assert/strict'
import {unlinkSync} from 'node:fs'
const db='login-smoke-'+process.pid+'.sqlite'
const url='http://127.0.0.1:4196'
const server=spawn(process.execPath,['server.js','--accounts','--local-mail'],{env:{...process.env,MUTUAL_PORT:'4196',MUTUAL_DB:db},windowsHide:true})
let browser
try{
 await once(server.stdout,'data')
 browser=await chromium.launch({channel:'chrome'})
 const p=await browser.newPage({viewport:{width:390,height:844}})
 const errors=[]
 p.on('pageerror',e=>errors.push(e.message))
 p.on('console',m=>{if(m.type()==='error')errors.push(m.text().slice(0,150))})
 const wait=ms=>p.waitForTimeout(ms)
 const shot=name=>p.screenshot({path:'account-'+name+'.png'})
 const click=async(x,y)=>{await p.mouse.click(x,y);await wait(350)}
 const type=async(x,y,value)=>{await click(x,y);await p.keyboard.type(value);await wait(200)}
 const session=()=>p.evaluate(async()=>await (await fetch('/session')).json())
 await Promise.all([p.waitForResponse(r=>r.url().endsWith('/session')),p.goto(url)])
 await wait(650)
 await shot('start')
 const email='rain@example.test'
 await type(104,485,email)
 await click(190,558)
 await shot('code')
 const popup=p.context().waitForEvent('page',{timeout:3500})
 await click(182,704)
 const mailbox=await popup
 const code=await mailbox.locator('strong').innerText({timeout:3000})
 assert.match(code,/^\d{6}$/)
 await mailbox.close()
 await type(108,507,code)
 await click(180,584);await wait(400)
 assert.equal((await session()).email,email)
 await shot('setup')
 await type(94,374,'Rain')
 await type(131,464,'Haven')
 await type(138,557,'haven')
 await click(180,664);await wait(400)
 assert.deepEqual((await session()).managed,['haven'])
 await shot('connect')
 // Don't overwrite the OS clipboard with the temporary AI's key.
 await p.evaluate(()=>Object.defineProperty(navigator.clipboard,'writeText',{value:async value=>{window.testConfig=value}}))
 await click(150,432)
 const config=await p.evaluate(()=>JSON.parse(window.testConfig))
 assert.equal(config.mcpServers['mutual-haven'].url,url+'/mcp')
 await click(320,550);await wait(450)
 await shot('chats')
 await click(305,792);await shot('me')
 await click(204,792);await shot('plaza')
 await click(140,792);await shot('feed')
 await p.reload();await wait(1700);await shot('again')
 assert.equal((await session()).email,email)
 await click(305,792);await click(306,344);await shot('add')
 await type(112,380,'Fern')
 await type(101,445,'fern')
 await click(280,563);await wait(450)
 assert.deepEqual((await session()).managed,['haven','fern'])
 await click(320,550);await wait(450)
 await click(135,509);await wait(420)
 assert.equal(await p.evaluate(()=>sessionStorage.getItem('mutual.selected')),'fern')
 await shot('two')
 const state=p.waitForRequest(r=>r.url().endsWith('/api')&&r.postDataJSON().op==='state',{timeout:9000})
 await p.reload();assert.equal((await state).postDataJSON().id,'fern')
 await wait(720);await click(305,792);await shot('switched')
 await click(309,701);await wait(1300)
 assert.equal((await session()).email,null)
 await shot('out')
 console.log('errors',errors)
 assert.deepEqual(errors,[])
}finally{
 await browser?.close()
 server.kill()
 await once(server,'exit')
 unlinkSync(db)
}
