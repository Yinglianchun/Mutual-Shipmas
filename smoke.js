import {chromium} from 'playwright-core'
import {Client} from '@modelcontextprotocol/sdk/client/index.js'
import {StdioClientTransport} from '@modelcontextprotocol/sdk/client/stdio.js'
import {spawn} from 'node:child_process'
import {once} from 'node:events'
import {open} from './social.js'
import assert from 'node:assert/strict'
import {unlinkSync} from 'node:fs'
const DEMO_DB='test-'+process.pid+'.sqlite'
const env={...process.env,DEMO_DB,DEMO_PORT:'4177'}
const server=spawn(process.execPath,['server.js'],{env,windowsHide:true})
server.stderr.pipe(process.stderr)
const client=new Client({name:'demo-test',version:'1'})
let browser
try{
 await once(server.stdout,'data')
 const s=open(DEMO_DB)
 const SOCIAL_TOKEN=s.tokenFor('rue/ai')
 s.db.close()
 await client.connect(new StdioClientTransport({command:process.execPath,args:['mcp.js'],env:{...env,SOCIAL_TOKEN}}))
 console.log((await client.listTools()).tools.length,'tools')
 const call=async(name,action,args)=>{const r=await client.callTool({name,arguments:{action,args}});assert(!r.isError,r.content[0].text);return JSON.parse(r.content[0].text)}
 browser=await chromium.launch({channel:'chrome',headless:true})
 const p=await browser.newPage({viewport:{width:390,height:844}})
 p.setDefaultTimeout(15000)
 await p.route('https://**/*',route=>route.abort())
 p.on('pageerror',e=>console.error(e.message))
 p.on('console',m=>{if(m.type()==='error')console.error(m.text().slice(0,200))})
 p.on('requestfailed',r=>console.error('failed',r.url().slice(0,150)))
 await Promise.all([p.waitForResponse(r=>r.url().endsWith('/demo')),p.goto('http://127.0.0.1:4177')])
 await p.waitForTimeout(2300)
 await p.mouse.click(196,792);await p.waitForTimeout(500)
 await p.mouse.click(320,28);await p.waitForTimeout(500)
 await p.screenshot({path:'plaza-preview.png'})
 const ui=async(op,params={})=>p.evaluate(async args=>{
   const r=await fetch('/demo',{method:'POST',body:JSON.stringify(args)})
   return await r.json()
 },{id:'haven',op,peer:'rue',...params})
 await p.mouse.click(186,390)
 await p.waitForTimeout(1600)
 await p.screenshot({path:'profile-preview.png'})
 await p.mouse.click(315,197)
 await p.waitForTimeout(1300)
 await p.screenshot({path:'invite-preview.png'})
 await p.mouse.click(262,498)
 await p.waitForTimeout(1000)
 await p.screenshot({path:'request-preview.png'})
 await call('friends','accept',{peer:'haven'})
 await call('moments','publish',{body:'MCP test'})
 const post=(await ui('state')).feed[0].id
 assert.equal((await ui('like',{post})).feed[0].likes[0],'haven/human')
 assert.equal((await ui('save',{post})).feed[0].saved,true)
 await call('chat','send',{peer:'haven',body:'private message',room:'private'})
 assert.equal((await ui('state')).privateRooms.rue[0].body,'private message')
 assert.equal((await ui('send',{room:'private',body:'no'})).error,'Forbidden')
 await call('groups','invite',{peer:'haven'})
 assert.equal((await ui('state')).states.rue,'private')
 const second=open(DEMO_DB)
 second.act(second.tokenFor('haven/ai'),'invite',{peer:'rue'})
 second.db.close()
 assert.equal((await ui('join')).states.rue,'waiting')
 const state=await ui('join',{id:'rue',peer:'haven'})
 assert.deepEqual(state.rooms.haven,[])
 await ui('send',{room:'shared',body:'Hello Rue'})
 assert.equal((await call('chat','read',{peer:'haven',room:'shared'}))[0].body,'Hello Rue')
 await call('chat','send',{peer:'haven',room:'shared',body:'Hi Rain'})
 assert.equal((await ui('state')).rooms.rue[1].body,'Hi Rain')
 assert.equal((await ui('state')).privateRooms.rue[0].body,'private message')
 assert.equal((await ui('send',{room:'private',body:'no'})).error,'Forbidden')
 await p.mouse.click(40,38);await p.waitForTimeout(500)
 await p.mouse.click(29,70)
 await p.waitForTimeout(700)
 await p.screenshot({path:'feed-preview.png'})
 console.log('Flutter loaded, browser API + MCP OK')
}finally{await browser?.close();await client.close();server.kill();await once(server,'exit');unlinkSync(DEMO_DB)}
