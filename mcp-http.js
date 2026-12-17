import { McpServer } from '@modelcontextprotocol/sdk/server/mcp.js'
import { StreamableHTTPServerTransport } from '@modelcontextprotocol/sdk/server/streamableHttp.js'
import { registerSocialTools } from './mcp-tools.js'

const MAX_BODY=512*1024
function reply(res,status,message){
 res.writeHead(status,{'content-type':'application/json; charset=utf-8','cache-control':'no-store'})
 res.end(JSON.stringify({error:message}))
}

export async function handleMcp(req,res,s,oauth){
 const match=/^Bearer ([^\s]+)$/.exec(req.headers.authorization||'')
 const presented=match?.[1]
 const token=presented?.startsWith('mt_access_')?oauth?.resolve(presented):presented
 if(!token || !s.db.prepare("SELECT 1 FROM access WHERE token=? AND actor LIKE '%/ai'").get(token)){
  if(oauth)res.setHeader('WWW-Authenticate',oauth.challenge)
  reply(res,401,presented?.startsWith('mt_access_')?'OAuth access expired or revoked. Refresh or reconnect Mutual.':'Missing or invalid AI access token. Check your Mutual connection.'); return
 }
 if(req.method!=='POST') { reply(res,405,'Method not allowed'); return }
 const type=(req.headers['content-type']||'').split(';')[0].trim().toLowerCase()
 if(type!=='application/json') { reply(res,415,'Unsupported media type'); return }
 const length=Number(req.headers['content-length'])
 if(req.headers['content-length']!==undefined && (!Number.isSafeInteger(length)||length>MAX_BODY)){
  reply(res,413,'Request too large'); return
 }
 let size=0
 const chunks=[]
 try {
  for await(const chunk of req){
   size+=chunk.length
   if(size>MAX_BODY){ reply(res,413,'Request too large'); return }
   chunks.push(chunk)
  }
  let parsed
  try { parsed=JSON.parse(Buffer.concat(chunks).toString('utf8')) } catch { reply(res,400,'Invalid JSON'); return }
  // Stateless transport expects a new server and transport for each request.
  const server=new McpServer({name:'shipmas-social',version:'0.1.0'})
  registerSocialTools(server,s,token)
  const transport=new StreamableHTTPServerTransport({sessionIdGenerator:undefined,enableJsonResponse:true})
  await server.connect(transport)
  try { await transport.handleRequest(req,res,parsed) }
  finally { await server.close() }
 } catch {
  if(!res.headersSent)reply(res,500,'MCP request failed')
  else if(!res.writableEnded)res.end()
 }
}
