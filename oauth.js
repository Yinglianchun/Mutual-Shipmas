import {createHash, randomBytes, randomUUID} from 'node:crypto'
import {readFile} from 'node:fs/promises'

// Only ChatGPT may receive our codes. Never fetch a user-supplied client URL.
const clientURL='https://chatgpt.com/oauth/client.json'
const callback='https://chatgpt.com/connector_platform_oauth_redirect'
const allowedRedirect=uri=>uri===callback||/^https:\/\/chatgpt\.com\/connector\/oauth\/[A-Za-z0-9_-]{1,180}$/.test(uri)
const secret=()=>randomBytes(32).toString('base64url')
const digest=value=>createHash('sha256').update(value).digest('base64url')
const hour=3600000
const methods=['none','client_secret_post','client_secret_basic']
const grants=['authorization_code','refresh_token']
const scopes=['mutual','offline_access']

function requireParam(ok,error='invalid_request'){
 if(!ok)throw Object.assign(new Error(error),{oauth:error})
}
function fields(params){
 const result=Object.fromEntries(params)
 requireParam(Object.keys(result).length===params.size)
 return result
}
async function body(req,format){
 requireParam(req.headers['content-type']?.split(';')[0].trim().toLowerCase()===format)
 let text=''
 req.setEncoding('utf8')
 for await(const part of req){
  text+=part
  requireParam(text.length<=16384)
 }
 if(format==='application/x-www-form-urlencoded')return fields(new URLSearchParams(text))
 const data=JSON.parse(text)
 requireParam(data&&typeof data==='object'&&!Array.isArray(data))
 return data
}

export function createOAuth(s,login,origin,{now=Date.now,fetchMetadata=fetch}={}){
 const {db}=s,resource=origin+'/mcp'
 const get=(sql,...args)=>db.prepare(sql).get(...args)
 const run=(sql,...args)=>db.prepare(sql).run(...args)
 // A grant belongs to a particular AI, not to a reusable handle or its current API key.
 db.exec('PRAGMA foreign_keys=ON')
 db.exec('CREATE TABLE IF NOT EXISTS oauth_clients(id TEXT PRIMARY KEY, redirects TEXT NOT NULL, method TEXT NOT NULL, secret TEXT)')
 db.exec('CREATE TABLE IF NOT EXISTS oauth_grants(id TEXT PRIMARY KEY, ai TEXT NOT NULL REFERENCES companions(id) ON DELETE CASCADE, client TEXT NOT NULL, redirect TEXT NOT NULL, scope TEXT NOT NULL, challenge TEXT, code TEXT UNIQUE, expires INTEGER NOT NULL, access TEXT UNIQUE, accessUntil INTEGER, refresh TEXT UNIQUE, created INTEGER NOT NULL)')
 db.exec('CREATE TABLE IF NOT EXISTS oauth_spent(digest TEXT PRIMARY KEY, grantId TEXT NOT NULL REFERENCES oauth_grants(id) ON DELETE CASCADE)')
 const metadata={
  issuer:origin,authorization_endpoint:origin+'/oauth/authorize',token_endpoint:origin+'/oauth/token',
  registration_endpoint:origin+'/oauth/register',revocation_endpoint:origin+'/oauth/revoke',
  authorization_response_iss_parameter_supported:true,client_id_metadata_document_supported:true,
  token_endpoint_auth_methods_supported:methods,revocation_endpoint_auth_methods_supported:methods,
  scopes_supported:scopes,response_types_supported:['code'],grant_types_supported:grants,code_challenge_methods_supported:['S256']
 }
 let metadataUntil=0
 async function verifyChatGPT(){
  if(metadataUntil>now())return
  const response=await fetchMetadata(clientURL,{redirect:'error',signal:AbortSignal.timeout(6000)})
  requireParam(response.ok,'temporarily_unavailable')
  const meta=await response.json()
  requireParam(meta.client_id===clientURL&&meta.redirect_uris?.includes(callback)&&
   meta.token_endpoint_auth_methods_supported?.includes('none'),'invalid_client')
  metadataUntil=now()+hour
 }
 function client(id){
  requireParam(typeof id==='string','invalid_client')
  if(id===clientURL)return {method:'none',redirects:[callback]}
  const row=get('SELECT * FROM oauth_clients WHERE id=?',id)
  requireParam(row,'invalid_client')
  return {...row,redirects:JSON.parse(row.redirects)}
 }
 // DCR fallback for clients using the older ChatGPT registration screen.
 let registrationWindow=now()
 const registrations=new Map()
 function register(data,ip){
  const {redirect_uris:uris,token_endpoint_auth_method:method='client_secret_basic'}=data
  requireParam(Array.isArray(uris)&&uris.length>0&&uris.length<=4&&uris.every(u=>typeof u==='string'&&allowedRedirect(u)),'invalid_redirect_uri')
  requireParam(methods.includes(method)&&(!data.grant_types||Array.isArray(data.grant_types)&&data.grant_types.every(t=>grants.includes(t)))&&
   (!data.response_types||Array.isArray(data.response_types)&&data.response_types.every(t=>t==='code')),'invalid_client_metadata')
  // Anonymous registration writes persistent records. Limit writes without expiring existing clients.
  if(now()-registrationWindow>=60000){registrationWindow=now();registrations.clear()}
  const count=registrations.get(ip)||0
  requireParam(count<30&&registrations.size<1000,'rate_limited')
  registrations.set(ip,count+1)
  const id=randomUUID(),key=method==='none'?null:secret()
  run('INSERT INTO oauth_clients VALUES(?,?,?,?)',id,JSON.stringify(uris),method,key&&digest(key))
  return {client_id:id,client_name:'ChatGPT',redirect_uris:uris,token_endpoint_auth_method:method,
   grant_types:grants,response_types:['code'],...(key?{client_secret:key,client_secret_expires_at:0}:{})}
 }
 function authenticate(req,data){
  let id=data.client_id,key=data.client_secret,method=key===undefined?'none':'client_secret_post'
  if(req.headers.authorization){
   const match=/^Basic ([A-Za-z0-9+/=]+)$/i.exec(req.headers.authorization)
   requireParam(match&&key===undefined,'invalid_client')
   const pair=Buffer.from(match[1],'base64').toString().split(':')
   requireParam(pair.length===2&&(!id||id===pair[0]),'invalid_client')
   id=pair[0]
   key=pair[1]
   method='client_secret_basic'
  }
  const c=client(id)
  requireParam(method===c.method&&(method==='none'||digest(key)===c.secret),'invalid_client')
  return id
 }
 async function authorization(params){
  const p=fields(params)
  requireParam(p.response_type==='code'&&p.code_challenge_method==='S256'&&/^[A-Za-z0-9_-]{43}$/.test(p.code_challenge))
  requireParam(client(p.client_id).redirects.includes(p.redirect_uri),'invalid_redirect_uri')
  requireParam(p.resource===undefined||p.resource===resource,'invalid_target')
  requireParam(!p.state||p.state.length<=4096)
  p.scope=p.scope||'mutual'
  requireParam(p.scope.split(' ').every(x=>scopes.includes(x))&&p.scope.split(' ').includes('mutual'),'invalid_scope')
  if(p.client_id===clientURL)await verifyChatGPT()
  return p
 }
 function decide(account,p,data){
  const location=new URL(p.redirect_uri)
  if(p.state!==undefined)location.searchParams.set('state',p.state)
  location.searchParams.set('iss',origin)
  if(data.decision==='deny')location.searchParams.set('error','access_denied')
  else{
   requireParam(data.decision==='allow'&&typeof data.ai==='string'&&s.managedBy(account.id).includes(data.ai),'access_denied')
   const code=secret(),time=now()
   run('DELETE FROM oauth_grants WHERE expires<=?',time)
   run('INSERT INTO oauth_grants(id,ai,client,redirect,scope,challenge,code,expires,created) VALUES(?,?,?,?,?,?,?,?,?)',
    randomUUID(),data.ai,p.client_id,p.redirect_uri,p.scope,p.code_challenge,digest(code),time+120000,time)
   location.searchParams.set('code',code)
  }
  return {redirect:location.href}
 }
 function exchange(id,p){
  requireParam(p.resource===undefined||p.resource===resource,'invalid_target')
  const time=now(),refreshing=p.grant_type==='refresh_token'
  requireParam(grants.includes(p.grant_type),'unsupported_grant_type')
  const input=refreshing?p.refresh_token:p.code
  requireParam(input,'invalid_grant')
  const key=digest(input)
  const row=get('SELECT * FROM oauth_grants WHERE '+(refreshing?'refresh':'code')+'=? AND client=? AND expires>?',key,id,time)
  if(!row&&refreshing){
   // A rotated token was reused. Invalidate only its own token family.
   run('DELETE FROM oauth_grants WHERE client=? AND id IN (SELECT grantId FROM oauth_spent WHERE digest=?)',id,key)
  }
  requireParam(row,'invalid_grant')
  if(!refreshing){
   requireParam(row.redirect===p.redirect_uri&&/^[A-Za-z0-9._~-]{43,128}$/.test(p.code_verifier)&&digest(p.code_verifier)===row.challenge,'invalid_grant')
  }
  requireParam(p.scope===undefined||p.scope===row.scope,'invalid_scope')
  const access='mt_access_'+secret(),refresh='mt_refresh_'+secret()
  db.exec('BEGIN IMMEDIATE')
  try{
   if(refreshing)run('INSERT INTO oauth_spent VALUES(?,?)',key,row.id)
   const result=run('UPDATE oauth_grants SET code=NULL,challenge=NULL,access=?,accessUntil=?,refresh=?,expires=? WHERE id=? AND '+(refreshing?'refresh':'code')+'=?',
    digest(access),time+hour,digest(refresh),time+30*24*hour,row.id,key)
   requireParam(result.changes,'invalid_grant')
   db.exec('COMMIT')
  }catch(e){db.exec('ROLLBACK');throw e}
  return {access_token:access,token_type:'Bearer',expires_in:3600,refresh_token:refresh,scope:row.scope}
 }
 function resolve(token){
  const row=get('SELECT ai FROM oauth_grants WHERE access=? AND accessUntil>?',digest(token),now())
  return row&&s.tokenFor(row.ai+'/ai')
 }
 async function handle(req,res,json){
  res.setHeader('Referrer-Policy','no-referrer')
  try{
   const {pathname:path,searchParams}=new URL(req.url,origin)
   if(req.method==='GET'){
    if(path==='/.well-known/oauth-protected-resource/mcp'||path==='/.well-known/oauth-protected-resource')
     return json({resource,authorization_servers:[origin],scopes_supported:scopes,bearer_methods_supported:['header']})
    if(path==='/.well-known/oauth-authorization-server')return json(metadata)
    if(path==='/oauth/authorize'||path==='/oauth/connections'){
     if(path==='/oauth/authorize')await authorization(searchParams)
     res.setHeader('Content-Type','text/html; charset=utf-8')
     res.setHeader('Content-Security-Policy',"default-src 'none'; connect-src 'self'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; frame-ancestors 'none'; base-uri 'none'; form-action 'none'")
     return res.end(await readFile(new URL('./oauth.html',import.meta.url)))
    }
    if(path==='/oauth/session'){
     const account=login.user(req)
     if(!account)return json({signedIn:false})
     const ais=db.prepare("SELECT c.id,coalesce(p.name,c.name) AS name FROM companions c LEFT JOIN profiles p ON p.actor=c.id||'/ai' WHERE c.owner=? ORDER BY c.rowid").all(account.id)
     const connections=db.prepare('SELECT g.id,ai,created FROM oauth_grants g JOIN companions c ON c.id=g.ai WHERE c.owner=? AND g.refresh IS NOT NULL AND g.expires>? ORDER BY created DESC').all(account.id,now())
     return json({signedIn:true,ais,connections})
    }
   }
   if(req.method==='POST'){
    if(path==='/oauth/register')return json(register(await body(req,'application/json'),req.headers['x-real-ip']||req.socket.remoteAddress),201)
    if(path==='/oauth/token'||path==='/oauth/revoke'){
     const p=await body(req,'application/x-www-form-urlencoded')
     const id=authenticate(req,p)
     if(path==='/oauth/token')return json(exchange(id,p))
     requireParam(p.token)
     const key=digest(p.token)
     run('DELETE FROM oauth_grants WHERE client=? AND (access=? OR refresh=?)',id,key,key)
     return json({})
    }
    if(path==='/oauth/decision'||path==='/oauth/disconnect'){
     requireParam(req.headers.origin===origin,'access_denied')
     const data=await body(req,'application/json')
     const account=login.user(req)
     requireParam(account,'access_denied')
     if(path==='/oauth/disconnect'){
      requireParam(typeof data.id==='string'&&run('DELETE FROM oauth_grants WHERE id=? AND ai IN (SELECT id FROM companions WHERE owner=?)',data.id,account.id).changes,'access_denied')
      return json({ok:true})
     }
     requireParam(typeof data.query==='string')
     return json(decide(account,await authorization(new URLSearchParams(data.query)),data))
    }
   }
   return json({error:'not_found'},404)
  }catch(e){
   const error=e.oauth||'invalid_request'
   return json({error},error==='access_denied'?403:error==='temporarily_unavailable'?503:error==='rate_limited'?429:400)
  }
 }
 return {handle,resolve,challenge:'Bearer resource_metadata="'+origin+'/.well-known/oauth-protected-resource/mcp", scope="mutual"'}
}
