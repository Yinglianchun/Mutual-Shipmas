import {chromium} from 'playwright-core'
import assert from 'node:assert/strict'
import {spawn} from 'node:child_process'
import {once} from 'node:events'
const server=spawn(process.execPath,['server.js'],{env:{...process.env,DEMO_DB:':memory:',DEMO_PORT:'4187'},windowsHide:true})
let b
try{
 await once(server.stdout,'data')
 b=await chromium.launch({channel:'chrome'})
 const p=await b.newPage({viewport:{width:390,height:844}})
 p.on('pageerror',e=>console.log(e))
 await Promise.all([p.waitForResponse(r=>r.url().endsWith('/demo')),p.goto('http://127.0.0.1:4187')])
 await p.waitForTimeout(2000)
 await p.mouse.click(196,792);await p.waitForTimeout(500)
 await p.mouse.click(320,28);await p.waitForTimeout(500)
 const shot=async(name)=>{await p.waitForTimeout(700);return p.screenshot({path:'carousel-'+name+'.png',clip:{x:0,y:260,width:390,height:330}})}
 const start=await shot('start')
 await p.mouse.move(300,400);await p.mouse.down();await p.mouse.move(152,400,{steps:12});await shot('half')
 await p.mouse.move(290,400,{steps:12});await p.mouse.up()
 const back=await shot('back')
 await p.mouse.move(310,400);await p.mouse.down();await p.mouse.move(50,400,{steps:14});await p.mouse.up()
 const next=await shot('next')
 for(let i=0;i<2;i++){await p.mouse.click(304,556);await p.waitForTimeout(400)}
 await p.mouse.move(10,10);const end=await shot('end')
 console.log('back',start.equals(back),'next',!start.equals(next),'loop',start.equals(end))
 assert(start.equals(back));assert(!start.equals(next));assert(start.equals(end))
}finally{await b?.close();server.kill()}

