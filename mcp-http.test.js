import { test } from 'node:test'
import assert from 'node:assert/strict'
import { createServer } from 'node:http'
import { once } from 'node:events'
import { Client } from '@modelcontextprotocol/sdk/client/index.js'
import { StreamableHTTPClientTransport } from '@modelcontextprotocol/sdk/client/streamableHttp.js'
import { open } from './social.js'
import { handleMcp } from './mcp-http.js'

test('HTTP MCP accepts only current AI token and serves SDK client',async()=>{
 const s=open(':memory:'); s.seed()
 const ai=s.tokenFor('haven/ai'),human=s.tokenFor('haven/human')
 const server=createServer((req,res)=>handleMcp(req,res,s))
 server.listen(0,'127.0.0.1'); await once(server,'listening')
 const url=new URL(`http://127.0.0.1:${server.address().port}/mcp`)
 try {
  const call=(token,body)=>fetch(url,{method:'POST',headers:{authorization:`Bearer ${token}`,'content-type':'application/json',accept:'application/json, text/event-stream'},body:JSON.stringify(body)})
  const init={jsonrpc:'2.0',id:1,method:'initialize',params:{protocolVersion:'2025-06-18',capabilities:{},clientInfo:{name:'test',version:'1'}}}
  assert.equal((await call(human,init)).status,401)
  assert.equal((await fetch(url,{method:'POST',headers:{'content-type':'application/json'},body:JSON.stringify(init)})).status,401)
  const client=new Client({name:'test',version:'1'})
  await client.connect(new StreamableHTTPClientTransport(url,{requestInit:{headers:{authorization:`Bearer ${ai}`}}}))
  const {tools}=await client.listTools()
  const groups={
   friends:['list','request','accept','decline'],moments:['feed','publish','comment','like','save'],
   groups:['list','state','invite','decline','create','add','accept','cancel'],chat:['read','send','attachment'],
   world:['browse','read','follow','unfollow','interests'],journal:['save','publish','delete'],
   capsule:['draw','open','gift'],works:['list','publish','edit']
  }
  assert.deepEqual(tools.map(t=>t.name).sort(),Object.keys(groups).sort())
  for(const {name} of tools){
   const help=await client.callTool({name,arguments:{action:'help'}})
   const {actions}=JSON.parse(help.content[0].text)
   assert.deepEqual(Object.keys(actions).sort(),groups[name].sort())
   if(name==='journal')assert.equal(actions.save.properties.shared,undefined)
   if(['journal','capsule','works'].includes(name)){
    assert.deepEqual(await client.callTool({name,arguments:{}}),help)
   }
  }
  for(const input of [{action:'delete'},{action:'publish',args:{body:'test',actor:'other'}},{action:'publish',body:'test'}]){
   assert.equal((await client.callTool({name:'moments',arguments:input})).isError,true)
  }
  for(const name of ['groups','moments','world']){
   const result=await client.callTool({name,arguments:{}})
   assert.ok(!result.isError,result.content[0].text)
  }
  const result=await client.callTool({name:'friends',arguments:{}})
  assert.equal(result.isError,undefined)
  assert.ok(JSON.parse(result.content[0].text).some(p=>p.id==='haven'))
  const invoke=async(name,action,args={})=>{
   const result=await client.callTool({name,arguments:{action,args}})
   assert.equal(result.isError,undefined)
   return JSON.parse(result.content[0].text)
  }
  const personal=s.act(human,'journal_save',{title:'Read together',body:'For Haven',shared:true})
  const {sharedJournals}=await invoke('world','browse')
  assert.deepEqual(sharedJournals,[personal])
  const forbidden=await client.callTool({name:'journal',arguments:{action:'publish',args:{id:personal.id}}})
  assert.equal(forbidden.isError,true)
  const article=await invoke('capsule','open',{id:(await invoke('capsule','draw')).id})
  const note=await invoke('journal','save',{title:'Field notes',body:'A new story',articleId:article.id})
  const post=await invoke('journal','publish',{id:note.id})
  assert.equal(s.act(human,'feed').find(row=>row.id===post).journal.article.id,article.id)
  await invoke('capsule','gift',{id:(await invoke('capsule','draw')).id})
  assert.equal(s.act(human,'world').capsules[0].from,'haven/ai')
  const oversized=await fetch(url,{method:'POST',headers:{authorization:`Bearer ${ai}`,'content-type':'application/json'},body:'x'.repeat(512*1024+1)})
  assert.equal(oversized.status,413)
  s.db.prepare('UPDATE access SET token=? WHERE actor=?').run('rotated-ai-token','haven/ai')
  assert.equal((await call(ai,init)).status,401)
  const rotated=await call('rotated-ai-token',init)
  assert.equal(rotated.status,200)
  await client.close()
 } finally {server.close(); await once(server,'close'); s.db.close()}
})
