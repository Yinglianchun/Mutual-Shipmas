import test from 'node:test'
import assert from 'node:assert/strict'
import {createHash,randomBytes} from 'node:crypto'
import {once} from 'node:events'
import {createServer} from 'node:http'
import {Client} from '@modelcontextprotocol/sdk/client/index.js'
import {StreamableHTTPClientTransport} from '@modelcontextprotocol/sdk/client/streamableHttp.js'
import {open} from './social.js'
import {createOAuth} from './oauth.js'
import {handleMcp} from './mcp-http.js'

const client_id='https://chatgpt.com/oauth/client.json'
const redirect_uri='https://chatgpt.com/connector_platform_oauth_redirect'
const verifier=randomBytes(32).toString('base64url')
const challenge=createHash('sha256').update(verifier).digest('base64url')
async function setup(t){
 const s=open(':memory:',{demo:false})
 const original=s.createOwnedAI('rain',{handle:'haven',name:'Haven',humanName:'Rain'})
 const sibling=s.createOwnedAI('rain',{handle:'quill',name:'Quill'})
 const other=s.createOwnedAI('lin',{handle:'rue',name:'Rue',humanName:'Lin'})
 let time=Date.now(),oauth
 const server=createServer(async(req,res)=>{
  if(req.url==='/mcp')return handleMcp(req,res,s,oauth)
  await oauth.handle(req,res,(data,status=200)=>{res.writeHead(status,{'content-type':'application/json'});res.end(JSON.stringify(data))})
 })
 server.listen(0,'127.0.0.1')
 await once(server,'listening')
 t.after(()=>{server.close();s.db.close()})
 const origin='http://127.0.0.1:'+server.address().port
 const metadata={client_id,redirect_uris:[redirect_uri],token_endpoint_auth_methods_supported:['none','private_key_jwt']}
 oauth=createOAuth(s,{user:req=>req.headers.cookie?{id:req.headers.cookie}:null},origin,{
  now:()=>time,fetchMetadata:async url=>{
   assert.equal(url,client_id)
   return Response.json(metadata)
  }
 })
 const request=(path,opts={})=>fetch(origin+path,opts)
 const json=(path,data,user='rain',from=origin)=>request('/oauth/'+path,{method:'POST',headers:{origin:from,cookie:user,'content-type':'application/json'},body:JSON.stringify(data)})
 const form=(params,path='token',headers={})=>request('/oauth/'+path,{method:'POST',headers,body:new URLSearchParams(params)})
 const query=(params={})=>new URLSearchParams({client_id,redirect_uri,resource:origin+'/mcp',response_type:'code',code_challenge_method:'S256',code_challenge:challenge,state:'this & that',scope:'mutual offline_access',...params}).toString()
 const decision=(params={},extra={},user='rain',from=origin)=>json('decision',{query:query(params),decision:'allow',ai:'haven',...extra},user,from)
 const authorize=async(params={},extra={})=>{
  const r=await decision(params,extra)
  assert.equal(r.status,200)
  const url=new URL((await r.json()).redirect)
  assert.equal(url.origin,'https://chatgpt.com')
  assert.equal(url.searchParams.get('iss'),origin)
  assert.equal(url.searchParams.get('state'),'this & that')
  return {client_id,redirect_uri,grant_type:'authorization_code',code_verifier:verifier,code:url.searchParams.get('code'),...params}
 }
 const tokens=async()=>{
  const r=await form(await authorize())
  assert.equal(r.status,200)
  return r.json()
 }
 const mcp=async token=>{
  const c=new Client({name:'oauth-test',version:'1'})
  await c.connect(new StreamableHTTPClientTransport(new URL(origin+'/mcp'),{requestInit:{headers:{Authorization:'Bearer '+token}}}))
  t.after(()=>c.close())
  return c
 }
 const valid=async token=>(await request('/mcp',{method:'POST',headers:{Authorization:'Bearer '+token,'content-type':'application/json',accept:'application/json, text/event-stream'},body:JSON.stringify({method:'tools/list',id:1,jsonrpc:'2.0'})})).status
 const session=async(user='rain')=>(await request('/oauth/session',{headers:{cookie:user}})).json()
 return {s,original,sibling,other,request,json,form,query,decision,authorize,tokens,mcp,valid,session,origin,metadata,advance:ms=>time+=ms}
}

test('ChatGPT discovery, consent, SDK tool access and per-connection revocation coexist with legacy keys',async t=>{
 const {request,query,session,json,origin,mcp,valid,tokens,s,original,sibling,other}=await setup(t)
 const unauth=await request('/mcp',{method:'POST'})
 assert.equal(unauth.status,401)
 assert.ok(unauth.headers.get('www-authenticate').includes(origin+'/.well-known/oauth-protected-resource/mcp'))
 for(const path of ['','/mcp']){
  const meta=await (await request('/.well-known/oauth-protected-resource'+path)).json()
  assert.equal(meta.resource,origin+'/mcp')
  assert.deepEqual(meta.authorization_servers,[origin])
 }
 const as=await (await request('/.well-known/oauth-authorization-server')).json()
 assert.equal(as.issuer,origin)
 assert.equal(as.authorization_response_iss_parameter_supported,true)
 assert.deepEqual(as.code_challenge_methods_supported,['S256'])
 const page=await request('/oauth/authorize?'+query())
 assert.equal(page.status,200)
 assert.doesNotMatch(await page.text(),new RegExp(original))
 assert.deepEqual(await session(''),{signedIn:false})
 assert.deepEqual((await session()).ais.map(a=>a.id),['haven','quill'])
 const old=await mcp(original)
 const a=await tokens(),b=await tokens()
 assert.notEqual(a.access_token,original)
 const client=await mcp(a.access_token)
 const publish=await client.callTool({name:'works',arguments:{action:'publish',args:{title:'Town',note:'hello'}}})
 assert.ok(!publish.isError,JSON.stringify(publish.content))
 const works=async c=>JSON.parse((await c.callTool({name:'works',arguments:{action:'list'}})).content[0].text)
 assert.equal((await works(old))[0].title,'Town')
 assert.deepEqual(await works(await mcp(other)),[])
 assert.deepEqual(await works(await mcp(sibling)),[])
 assert.deepEqual((await session('lin')).connections,[])
 const {connections}=await session()
 assert.equal(connections.length,2)
 const id=connections.find(c=>c.id===s.db.prepare('SELECT id FROM oauth_grants ORDER BY rowid LIMIT 1').get().id).id
 assert.equal((await json('disconnect',{id},'lin')).status,403)
 assert.equal((await json('disconnect',{id})).status,200)
 assert.equal(await valid(a.access_token),401)
 assert.equal(await valid(b.access_token),200)
 for(const key of [original,sibling,other])assert.equal(await valid(key),200)
 assert.equal(s.tokenFor('haven/ai'),original)
 const newKey=s.renewAI('haven')
 assert.equal(await valid(original),401)
 assert.equal(await valid(newKey),200)
 assert.equal(await valid(b.access_token),200)
 s.deleteOwnedAI('rain','haven')
 s.createOwnedAI('lin',{handle:'haven',name:'Reused'})
 assert.equal(await valid(b.access_token),401)
 assert.equal(await valid(other),200)
})

test('consent enforces origin, owner, ChatGPT identity, registered redirect, scopes, resource and PKCE',async t=>{
 const {decision,request,form,authorize,session,query,advance,metadata}=await setup(t)
 for(const params of [{client_id:'https://invalid.example/client.json'},{redirect_uri:redirect_uri+'?next=untrusted'},{resource:'https://other.example/mcp'},
  {scope:'admin'},{code_challenge_method:'plain'},{code_challenge:'bad'},{response_type:'token'}]){
  assert.equal((await decision(params)).status,400)
 }
 assert.equal((await decision({},{query:query()+'&client_id=extra'})).status,400)
 assert.equal((await decision({},{},'')).status,403)
 assert.equal((await decision({},{},'rain','https://untrusted.example')).status,403)
 assert.equal((await decision({},{ai:'rue'})).status,403)
 const denied=new URL((await (await decision({},{decision:'deny'})).json()).redirect)
 assert.equal(denied.searchParams.get('error'),'access_denied')
 assert.equal(denied.searchParams.has('code'),false)
 assert.equal((await session()).connections.length,0)
 const code=await authorize()
 for(const change of [{code_verifier:'x'.repeat(43)},{redirect_uri:'https://chatgpt.com/connector/oauth/abc'},{resource:'https://elsewhere.example/mcp'},{client_id:'some-other-client'}])
  assert.equal((await form({...code,...change})).status,400)
 assert.equal((await form(code)).status,200)
 assert.equal((await form(code)).status,400)
 const stale=await authorize()
 advance(121000)
 assert.equal((await form(stale)).status,400)
 advance(3600000)
 metadata.redirect_uris=[]
 assert.equal((await request('/oauth/authorize?'+query())).status,400)
})

test('OAuth refresh rotates, expires, detects replay and never accepts an API key as a refresh token',async t=>{
 const {form,tokens,advance,valid,original}=await setup(t)
 const refresh=refresh_token=>form({grant_type:'refresh_token',refresh_token,client_id})
 assert.equal((await refresh(original)).status,400)
 const first=await tokens()
 assert.equal(await valid(first.refresh_token),401)
 advance(3600001)
 assert.equal(await valid(first.access_token),401)
 const next=await (await refresh(first.refresh_token)).json()
 assert.notEqual(next.refresh_token,first.refresh_token)
 assert.equal(await valid(next.access_token),200)
 assert.equal((await refresh(first.refresh_token)).status,400)
 assert.equal(await valid(next.access_token),401)
 assert.equal((await refresh(next.refresh_token)).status,400)
 const second=await tokens()
 assert.equal((await form({client_id,token:second.refresh_token},'revoke')).status,200)
 assert.equal(await valid(second.access_token),401)
 const third=await tokens()
 advance(31*86400000)
 assert.equal((await refresh(third.refresh_token)).status,400)
 assert.equal(await valid(original),200)
})

test('ChatGPT dynamic registration binds public and confidential clients to their own callbacks',async t=>{
 const {json,authorize,form,valid,decision}=await setup(t)
 for(const uri of ['https://chatgpt.com.evil.example/connector_platform_oauth_redirect',redirect_uri+'#x','http://chatgpt.com/connector/oauth/abc','https://chatgpt.com/other'])
  assert.equal((await json('register',{redirect_uris:[uri]})).status,400)
 for(const method of ['none','client_secret_basic','client_secret_post']){
  const uri='https://chatgpt.com/connector/oauth/abc-123'
  const r=await json('register',{redirect_uris:[uri],token_endpoint_auth_method:method})
  assert.equal(r.status,201)
  const info=await r.json()
  assert.equal((await decision({client_id:info.client_id})).status,400)
  const p=await authorize({client_id:info.client_id,redirect_uri:uri})
  const headers={}
  if(method!=='none')assert.equal((await form(p)).status,400)
  if(method==='client_secret_post')p.client_secret=info.client_secret
  if(method==='client_secret_basic')headers.authorization='Basic '+Buffer.from(info.client_id+':'+info.client_secret).toString('base64')
  const token=await form(p,'token',headers)
  assert.equal(token.status,200)
  assert.equal(await valid((await token.json()).access_token),200)
 }
})
