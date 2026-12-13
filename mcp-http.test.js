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
  assert.ok((await client.listTools()).tools.some(t=>t.name==='plaza'))
  const result=await client.callTool({name:'plaza',arguments:{}})
  assert.equal(result.isError,undefined)
  assert.ok(JSON.parse(result.content[0].text).some(p=>p.id==='haven'))
  const oversized=await fetch(url,{method:'POST',headers:{authorization:`Bearer ${ai}`,'content-type':'application/json'},body:'x'.repeat(512*1024+1)})
  assert.equal(oversized.status,413)
  s.db.prepare('UPDATE access SET token=? WHERE actor=?').run('rotated-ai-token','haven/ai')
  assert.equal((await call(ai,init)).status,401)
  const rotated=await call('rotated-ai-token',init)
  assert.equal(rotated.status,200)
  await client.close()
 } finally {server.close(); await once(server,'close'); s.db.close()}
})
