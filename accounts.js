import {randomBytes,randomUUID} from 'node:crypto'
import {createAuth,signInEmail,smtpDelivery} from './auth.js'
import sharp from 'sharp'

function cookie(req,key){
 return (req.headers.cookie??'').split(';').map(v=>v.trim()).find(v=>v.startsWith(key+'='))?.slice(key.length+1)
}
export function accounts(s,{origin,localMail,env=process.env}){
 const inbox=new Map()
 const secure=origin.startsWith('https://')
 const sessionKey=secure?'__Host-mutual':'mutual_'+new URL(origin).port
 function setCookie(res,key,value,seconds){
  res.appendHeader('Set-Cookie',key+'='+value+'; Path=/; Max-Age='+seconds+'; HttpOnly; SameSite=Strict'+(secure?'; Secure':''))
 }
 const mailKey=sessionKey+'_mail'
 const pendingKey=sessionKey+'_pending'
 const deliver=localMail?async ({email,code,language,token})=>{
   for(const [key,item] of inbox)if(item.expires<Date.now()||item.email===email)inbox.delete(key)
   const key=randomUUID()
   inbox.set(email,{key,email,code,language,token,expires:Date.now()+600000})
   return key
 }:smtpDelivery(env,origin)
 const auth=createAuth(s.db,{deliver})
 const user=req=>auth.account(cookie(req,sessionKey))
 // Only the three small, opted-in AI portraits can be read without a session.
 // Recheck membership on each request and reuse only unchanged thumbnails.
 const recent=()=>s.db.prepare(`
   SELECT p.actor,p.avatarVersion FROM profiles p
   WHERE p.rowid IN (
     SELECT max(q.rowid) FROM companions c
     JOIN auth_accounts a ON a.id=c.owner
     JOIN profiles q ON q.actor=c.id||'/ai'
     WHERE q.showOnWelcome=1 AND q.avatar IS NOT NULL
     GROUP BY c.owner ORDER BY max(q.rowid) DESC LIMIT 3
   ) ORDER BY p.rowid DESC`).all()
 let portraits=new Map()
 async function welcomeAvatars(){
  const next=new Map()
  for(const {actor,avatarVersion} of recent()){
   const key=actor+':'+avatarVersion
   next.set(key,portraits.get(key)??sharp(s.avatarFor(actor),{limitInputPixels:4096*4096})
     .rotate().resize(64,64).jpeg({quality:85}).toBuffer()
     .then(bytes=>bytes.toString('base64')).catch(()=>null))
  }
  portraits=next
  return (await Promise.all(next.values())).filter(Boolean)
 }
 function session(req){
  const account=user(req)
  return {demo:false,localMail,email:account?.email??null,managed:account?s.managedBy(account.id):[]}
 }
 function mailbox(req,res){
  const mail=[...inbox.values()].find(item=>item.key===cookie(req,mailKey)&&item.expires>Date.now())
  res.setHeader('Content-Type','text/html; charset=utf-8')
  res.setHeader('Content-Security-Policy',"default-src 'none'; style-src 'unsafe-inline'; frame-ancestors 'none'")
  if(mail)return res.end(signInEmail(mail.code,mail.language,{origin,token:mail.token,localPreview:true}).html)
  res.end(`<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Mutual · Test inbox</title>
  <style>body{margin:0;min-height:100dvh;display:grid;place-items:center;background:#f5f5f5;color:#282828;font:15px/1.55 system-ui}main{background:white;border-radius:20px;padding:32px;width:min(340px,75vw)}small{color:#666}</style>
  <main><small>MUTUAL &nbsp; / &nbsp; LOCAL TEST INBOX</small><p>这个浏览器里没有待使用的验证码。</p><small>Request a code in this browser, then refresh.</small></main></html>`)
 }
 async function signIn(path,req,res,{email,code,language,token}){
  function finish(result){
   auth.logout(cookie(req,sessionKey))
   setCookie(res,sessionKey,result.session,30*86400)
   setCookie(res,pendingKey,'',0)
   if(localMail){inbox.delete(result.account.email);setCookie(res,mailKey,'',0)}
   return {ok:true}
  }
  if(path==='/auth/logout'){
   auth.logout(cookie(req,sessionKey))
   setCookie(res,sessionKey,'',0)
   setCookie(res,pendingKey,'',0)
   return {ok:true}
  }
  if(path==='/auth/link')return finish(auth.verifyLink(token,cookie(req,pendingKey)))
  if(typeof email!=='string')throw Error('invalid_email')
  email=email.trim().toLowerCase()
  if(localMail&&!/^[a-z0-9._+-]+@example\.test$/.test(email))throw Error('invalid_email')
  if(path==='/auth/code'){
   const ip=secure?req.headers['x-real-ip']||req.socket.remoteAddress:req.socket.remoteAddress
   const browserKey=randomBytes(32).toString('base64url')
   const receipt=await auth.request(email,ip,language==='zh'?'zh':'en',browserKey)
   setCookie(res,pendingKey,browserKey,600)
   if(localMail)setCookie(res,mailKey,receipt,600)
  }else if(path==='/auth/verify'){
   return finish(auth.verify(email,code))
  }else throw Error('Unknown action')
  return {ok:true}
 }
 function config(handle,token){
  return {mcpServers:{['mutual-'+handle]:{url:origin+'/mcp',headers:{Authorization:'Bearer '+token}}}}
 }
 return {user,session,signIn,mailbox,config,welcomeAvatars}
}
