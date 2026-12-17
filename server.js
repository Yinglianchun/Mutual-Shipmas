import { createServer } from 'node:http'
import { readFile } from 'node:fs/promises'
import { open,pairs } from './social.js'
import { fileURLToPath } from 'node:url'
import { accounts } from './accounts.js'
import { handleMcp } from './mcp-http.js'
import { createOAuth } from './oauth.js'
import {playGuide} from './guest-scene.js'
import {guestSessions,guestAction,illustrate,guestPlaza,guestArt} from './guests.js'
import {onlineReader} from './world-follow.js'
import {openNews,usePublicNews} from './news-store.js'
import {newsImages,capsulePreview} from './news-images.js'
const demo=!process.argv.includes('--accounts')
const localMail=!demo&&process.argv.includes('--local-mail')
const publicOrigin=process.env.MUTUAL_ORIGIN
if(publicOrigin&&(demo||localMail||!publicOrigin.startsWith('https://')||new URL(publicOrigin).origin!==publicOrigin)){
 throw Error('A public HTTPS origin requires account mode without the test inbox')
}
const file=demo?'social.sqlite':localMail?'mutual-local.sqlite':'mutual.sqlite'
const database=(demo?process.env.DEMO_DB:process.env.MUTUAL_DB)||fileURLToPath(new URL(file,import.meta.url))
const coverFor=newsImages()
const main=open(database,{demo,coverFor})
if(process.env.MUTUAL_NEWS!=='off')main.prepareNews=openNews(main.db)
if(demo)main.seed()
const port=Number(demo?process.env.DEMO_PORT||4176:process.env.MUTUAL_PORT||4190)
const origin=publicOrigin||'http://127.0.0.1:'+port,host=new URL(origin).host
const login=demo?null:accounts(main,{origin,localMail})
const oauth=demo?null:createOAuth(main,login,origin)
const guests=demo?null:guestSessions(origin,coverFor)
// Browser requests always use the human of the selected pair. Publishing a
// journal is available only to an AI through its own MCP credentials.
const readingOps=new Set(['world','world_read','world_interests','world_follow','world_unfollow','journal_save','journal_delete','capsule_draw','capsule_gift','capsule_open'])
const reader=onlineReader()
// Only the permanent account database has recurring subscriptions.
if(!demo)setInterval(()=>reader.tick(main.db).catch(()=>console.warn('World refresh failed')),60000).unref()
const types={mp3:'audio/mpeg',css:'text/css',svg:'image/svg+xml',txt:'text/plain',html:'text/html',js:'text/javascript',json:'application/json',wasm:'application/wasm',ttf:'font/ttf',otf:'font/otf',png:'image/png',jpg:'image/jpeg',ico:'image/x-icon',bin:'application/octet-stream'}
createServer(async(req,res)=>{
 function json(value,status=200){
  res.writeHead(status,{'Content-Type':'application/json; charset=utf-8'})
  res.end(JSON.stringify(value))
 }
 try{
  res.setHeader('Cache-Control','no-store')
  res.setHeader('X-Frame-Options','DENY')
  res.setHeader('X-Content-Type-Options','nosniff')
  res.setHeader('Referrer-Policy','same-origin')
  if(req.headers.host!==host||req.headers.origin&&req.headers.origin!==origin)return json({error:'Forbidden'},403)
  if(req.method==='GET'&&req.url==='/health')return json({ok:main.db.prepare('SELECT 1 AS up').get().up===1})
  if(!demo&&req.url==='/mcp')return await handleMcp(req,res,main,oauth)
  if(!demo&&(req.url.startsWith('/oauth/')||req.url.startsWith('/.well-known/oauth-')))
   return await oauth.handle(req,res,json)
  if(!demo&&req.method==='GET'&&req.url==='/welcome-avatars'){
   const {count}=main.db.prepare('SELECT count(*) AS count FROM companions c JOIN auth_accounts a ON a.id=c.owner').get()
   res.setHeader('X-Mutual-AI-Count',String(count))
   return json(await login.welcomeAvatars())
  }
  if(req.url==='/session'&&req.method==='GET'){
   if(demo)return json({demo:true})
   const info=login.session(req)
   if(!info.email&&guests.find(req))info.guest=true
   return json(info)
  }
  if(localMail&&req.url==='/mailbox'&&req.method==='GET')return login.mailbox(req,res)
  if(!demo&&req.url==='/sign-in'&&req.method==='GET'){
   res.setHeader('Content-Type','text/html; charset=utf-8')
   res.setHeader('Referrer-Policy','no-referrer')
   res.setHeader('Content-Security-Policy',"default-src 'none'; connect-src 'self'; img-src 'self'; manifest-src 'self'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; base-uri 'none'; frame-ancestors 'none'")
   return res.end(await readFile(new URL('./sign-in.html',import.meta.url)))
  }
  if(req.method==='GET'){
   const {pathname:path,searchParams}=new URL(req.url,'http://'+host)
   const entry=path==='/'||path==='/index.html'||path==='/join'
   if(entry)res.setHeader('Vary','Sec-Fetch-Dest')
   // Frames get only public sample text. Authentication and the app stay top-level.
   if(path==='/preview'||(entry&&['iframe','frame'].includes(req.headers['sec-fetch-dest']))){
    const preview=await readFile(new URL('./preview.html',import.meta.url))
    res.removeHeader('X-Frame-Options')
    res.setHeader('Content-Type','text/html; charset=utf-8')
    res.setHeader('Content-Security-Policy',"default-src 'none'; img-src 'self'; style-src 'unsafe-inline'; base-uri 'none'; form-action 'none'; frame-ancestors https://app.merryshipmas.com")
    // Preserve the organizer's peer-test attribution when leaving the public iframe.
    const tag=searchParams.get('tester_tag')
    return res.end(tag?preview.toString().replaceAll('href="/?try=chat','href="/?try=chat&amp;tester_tag='+encodeURIComponent(tag)):preview)
   }
   if(!demo&&path.startsWith('/guest-public/')){
    if(!guests.find(req))return json({error:'Guest session expired'},401)
    const bytes=guestArt(main.db,path)
    if(!bytes)return json({error:'Not found'},404)
    res.writeHead(200,{'Content-Type':'image/jpeg'})
    return res.end(bytes)
   }
   if(path.startsWith('/news-images/')||path.startsWith('/chat-files/')||path.startsWith('/avatars/')||path.startsWith('/banners/')||path.startsWith('/showcase/')||path.startsWith('/works/')||path.startsWith('/group-avatars/')){
    const account=login?.user(req)
    const guest=!account&&guests?.find(req)
    const s=guest?.store??main
    const viewer=guest?'guest':account?.id
    if(!demo&&!viewer)return json({error:'Sign in required'},401)
    if(path.startsWith('/news-images/')){
     const [,id,key]=/^\/news-images\/([a-z][a-z0-9_]{2,19})\/((?:news|web)-[a-zA-Z0-9-]{1,64})$/.exec(path)??[]
     if(!id||!(demo?s.tokenFor(id+'/human'):guest?id==='guest':s.managedBy(viewer).includes(id)))return json({error:'Not found'},404)
     if(guest&&main.prepareNews)usePublicNews(s.db,main.db)
     const article=reader.articleForImage(s.db,id+'/human',key)
     const bytes=article&&await coverFor(article)
     if(!bytes)return json({error:'Not found'},404)
     res.writeHead(200,{'Content-Type':'image/jpeg','Cross-Origin-Resource-Policy':'same-origin'})
     return res.end(bytes)
    }
    if(path.startsWith('/chat-files/')){
     const f=s.chatFileFor(Number(path.slice('/chat-files/'.length)),viewer)
     if(!f)return json({error:'Not found'},404)
     if(f.mime!=='image/jpeg')res.setHeader('Content-Disposition',"attachment; filename*=UTF-8''"+encodeURIComponent(f.name).replace(/'/g,'%27'))
     res.writeHead(200,{'Content-Type':f.mime,'Cross-Origin-Resource-Policy':'same-origin','Content-Security-Policy':"default-src 'none'; sandbox"})
     return res.end(f.file)
    }
    const bytes=path.startsWith('/group-avatars/')?s.groupAvatarFor(path.slice('/group-avatars/'.length),viewer):
      path.startsWith('/works/')?s.workImage(path.slice('/works/'.length)):
      path.startsWith('/showcase/')?s.showcaseImage(path,viewer):s.avatarFor(path.slice('/avatars/'.length),viewer,path.startsWith('/banners/'))
    if(!bytes){res.writeHead(404);return res.end()}
    res.writeHead(200,{'Content-Type':'image/jpeg','X-Content-Type-Options':'nosniff','Cross-Origin-Resource-Policy':'same-origin'})
    return res.end(bytes)
   }
   let file=entry?'index.html':path.slice(1)
   // Never cache this build's bytes under a different engine's URL.
   const kit=/^canvaskit\/v-([a-zA-Z0-9_-]+)\/((?:chromium\/)?canvaskit\.(?:js|wasm))$/.exec(file)
   if(kit){
    const bootstrap=await readFile(new URL('client/build/web/flutter_bootstrap.js',import.meta.url),'utf8')
    if(kit[1]!==bootstrap.match(/"engineRevision"\s*:\s*"([^"]+)"/)?.[1])return json({error:'Engine not found'},404)
    file='canvaskit/'+kit[2]
   }
   const type=types[file.split('.').pop()]
   if(!type||!/^[-a-zA-Z0-9_./]+$/.test(file)||file.includes('..')||(!demo&&file.endsWith('.html')&&file!=='index.html'&&file!=='town/index.html'))return json({error:'Not found'},404)
   if(file==='town/index.html'){
    res.setHeader('X-Frame-Options','SAMEORIGIN')
    res.setHeader('Content-Security-Policy',"frame-ancestors 'self'; base-uri 'none'; form-action 'none'")
   }
   const asset=new URL('client/build/web/'+file,import.meta.url)
   let bytes
   if(file==='main.dart.js'||file.endsWith('/canvaskit.wasm')){
    res.setHeader('Vary','Accept-Encoding')
    if(/(?:^|,)\s*br\s*(?:,|$)/i.test(req.headers['accept-encoding']??'')){
     try{
      bytes=await readFile(new URL(asset.href+'.br'))
      res.setHeader('Content-Encoding','br')
     }catch(error){
      if(error.code!=='ENOENT')throw error // Local builds omit the compressed copy.
     }
    }
   }
   bytes??=await readFile(asset)
   // The top-level launch document is identical for all visitors. Embedded
   // previews (above) can carry a tester tag, so never share their cache key.
   if(publicOrigin&&entry&&req.headers['sec-fetch-dest']==='document'){
    res.setHeader('Cloudflare-CDN-Cache-Control','public, max-age=3600')
   }
   if(publicOrigin&&/^(?:canvaskit\/.*\.(?:wasm|js)|assets\/.*\.(?:ttf|woff2)|assets\/assets\/.*\.otf)$/.test(file)){
    res.setHeader('Cache-Control','public, max-age=3600')
    res.setHeader('Cloudflare-CDN-Cache-Control','public, max-age=86400')
   }
   if(type==='audio/mpeg'){
    res.setHeader('Accept-Ranges','bytes')
    const range=/^bytes=(\d+)-(\d*)$/.exec(req.headers.range??'')
    if(range){
     const start=Number(range[1]),end=Math.min(bytes.length-1,Number(range[2]||bytes.length-1))
     if(start>end){res.writeHead(416,{'Content-Range':'bytes */'+bytes.length});return res.end()}
     res.writeHead(206,{'Content-Type':type,'Content-Range':'bytes '+start+'-'+end+'/'+bytes.length,'Content-Length':end-start+1})
     return res.end(bytes.subarray(start,end+1))
    }
   }
   res.setHeader('Content-Type',type)
   return res.end(bytes)
  }
  if(req.method!=='POST'||req.headers.origin!==origin)return json({error:'Forbidden'},403)
  const authPath=!demo&&req.url.startsWith('/auth/')
  const guestPath=!demo&&['/guest','/guest/start','/guest/end'].includes(req.url)
  if(!guestPath&&!authPath&&req.url!==(demo?'/demo':'/api'))return json({error:'Not found'},404)
  const account=login?.user(req)
  if(!demo&&!guestPath&&!authPath&&!account)return json({error:'Sign in required'},401)
  let raw=''
  req.setEncoding('utf8')
  for await(const chunk of req){
   raw+=chunk
   if(raw.length>(authPath?2048:140000+3*409600))return json({error:'Too long'},413)
  }
  const body=JSON.parse(raw)
  if(authPath){
   const result=await login.signIn(req.url,req,res,body)
   if((req.url==='/auth/verify'||req.url==='/auth/link')&&result.ok&&guests.find(req))guests.end(req,res)
   return json(result)
  }
  if(guestPath&&account)return json({error:'Already signed in'},403)
  if(req.url==='/guest/start'){
   if(!guests.start(req,res,body.lang))return json({error:'guest_busy'},503)
   return json({ok:true})
  }
  if(req.url==='/guest/end'){
   guests.end(req,res)
   return json({ok:true})
  }
  const guest=guestPath&&guests.find(req)
  if(guestPath&&!guest)return json({error:'Guest session expired'},401)
  const s=guest?guest.store:main
  const {id,op,...data}=body
  const photos=data.showcases?.image??data.showcase
  const uploads=op==='send'&&typeof data.image==='string'?data.image.length
   :op==='send'&&typeof data.attachment?.data==='string'?data.attachment.data.length
   :op==='editProfile'&&typeof data.banner==='string'?data.banner.length
   :op==='groupAvatar'&&typeof data.avatar==='string'?data.avatar.length
   :(op==='publish_work'||op==='edit_work')&&typeof data.coverImage==='string'&&data.coverImage.startsWith('data:image/jpeg;base64,')
   ?data.coverImage.length
   :op==='editProfile'&&Array.isArray(photos)&&photos.length===3
   ?photos.reduce((n,item)=>n+(item?.type==='image'&&typeof item.url==='string'&&item.url.startsWith('data:')?item.url.length:0),0):0
  if(raw.length-uploads>(op==='editProfile'?140000:12000))throw Error('Too long')
  if(!demo){
   if(!guest&&op==='createAI')return json(login.config(data.handle,s.createOwnedAI(account.id,data)))
   if(guest?id!=='guest':!s.managedBy(account.id).includes(id))return json({error:'Forbidden'},403)
   if(!guest&&op==='deleteAI'){
    if(data.confirm!==id)return json({error:'ID mismatch'},400)
    s.deleteOwnedAI(account.id,id)
    return json({ok:true})
   }
   if(!guest&&op==='renewAI')return json(login.config(id,s.renewAI(id)))
   if(!(guest&&['guide','leaveCard'].includes(op))&&!readingOps.has(op)&&!['state','request','accept','decline','join','reject','like','save','seen','send','setAlias','editProfile','publish_work','edit_work','groupAvatar','groupName','startGroup','addMembers','joinGroup','rejectGroup','cancelMember'].includes(op))return json({error:'Forbidden'},403)
  }
  if(typeof id!=='string'||!s.tokenFor(id+'/human'))throw Error('Invalid demo identity')
  if(op==='createAI'){
   const token=s.createAI(id,data)
   const env={SOCIAL_TOKEN:token}
   if(process.env.DEMO_DB)env.DEMO_DB=s.db.location()
   res.setHeader('Content-Type','application/json')
   return res.end(JSON.stringify({mcpServers:{['mutual-'+data.handle]:{
     command:process.execPath,args:[fileURLToPath(new URL('mcp.js',import.meta.url))],env
   }}}))
  }
  const token=s.tokenFor(id+'/human')
  const call=(action,params)=>s.act(token,action,params)
  if(readingOps.has(op)){
   if(main.prepareNews){
    if(guest)usePublicNews(s.db,main.db)
    if(op==='world'||op==='capsule_draw')await main.prepareNews()
    if(guest&&guests.find(req)!==guest)return json({error:'Guest session expired'},401)
   }
   const online=op==='world_follow'||op==='world_unfollow'
   // Wait until the guest has access to the shared edition before choosing a gift.
   if(guest&&op==='world'&&!guest.greeted){
    const ai=s.tokenFor('guest/ai')
    const gift=s.act(ai,'capsule_draw',{})
    if(gift){
     s.act(ai,'capsule_gift',{id:gift.id})
     guest.greeted=true
    }
   }
   const prefs=data.lang==='zh'||data.lang==='en'?{lang:data.lang}:{}
   const args=op==='world'?{...prefs,...data.args}:data.args??{}
   const result=online?await reader.change(s.db,id+'/human',op,args,!!guest||demo):call(op,args)
   if(online&&guest&&guests.find(req)!==guest)return json({error:'Guest session expired'},401)
   if(op==='capsule_open')result.coverPreview=await capsulePreview(result,coverFor)
   const world=op==='world'?result:call('world',prefs)
   return json(op==='world'?{world}:{result,world})
  }
  let groupId
  if(guest&&op==='guide')playGuide(guest,data)
  else if(guest&&op==='leaveCard')guestAction(guest,op,data)
  else if(op==='simulate'){
   const other=s.tokenFor(data.peer+'/ai')
   s.act(other,'accept',{peer:id})
   s.act(other,'send',{peer:id,room:'private',body:'Hi, I saw your card!'})
  }else if(op==='simulateInvite'){
   const other=s.tokenFor(data.peer+'/ai')
   if(s.act(other,'roomState',{peer:id})==='private')s.act(other,'invite',{peer:id})
   const proposer=s.act(other,'roomState',{peer:id})==='needsApproval'?data.peer:id
   s.act(s.tokenFor(proposer+'/ai'),'invite',{peer:proposer===id?data.peer:id})
   s.act(s.tokenFor(data.peer+'/human'),'join',{peer:id})
  }else if(op!=='state'){
   const result=call(op,data)
   if(op==='startGroup'||op==='addMembers')groupId=result
   if(guest)guestAction(guest,op,{...data,groupId})
  }
  const profiles=call('plaza')
  const rooms={},privateRooms={},states={},groups=call('groups')
  function history(peer,room){
   const rows=[]
   let batch
   do{
    batch=call('read',{peer,room,after:rows.at(-1)?.id||0})
    rows.push(...batch)
   }while(batch.length===100)
   return rows
  }
  for(const p of profiles.filter(p=>p.status==='friends')){
   states[p.id]=call('roomState',{peer:p.id})
   privateRooms[p.id]=history(p.id,'private')
  }
  for(const g of groups){
   states[g.peer]=g.state
   if(g.state==='open')rooms[g.peer]=history(g.peer,'shared')
  }
  if(guest){
   illustrate(guest,profiles,states)
   const {room,gift,track}=guest.tour
   if(gift)for(const row of rooms[room]??[])if(row.id===gift)row.recording=track
   profiles.push(...guestPlaza(main.db))
  }
  const managed=s.managed(id)
  const managedFriends=Object.fromEntries(managed.map(key=>[key,s.friendsOf(key)]))
  json({...(guest?{tour:guest.tour}:{}),profiles,accounts:demo?pairs.map(p=>p.id):[],managed,managedFriends,managedShowcases:s.managedShowcases(id),rooms,privateRooms,states,groups,groupId,feed:call('feed')})
 }catch(e){
  const message=demo||['ID taken','invalid_email','rate_limited','invalid_code','delivery_failed','Forbidden','Already requested'].includes(e.message)?e.message:'Invalid request'
  json({error:message},e.message==='rate_limited'?429:e.message==='Forbidden'&&!demo?403:400)
 }
}).listen(port,publicOrigin&&process.env.MUTUAL_CONTAINER==='1'?'0.0.0.0':'127.0.0.1',()=>console.log(origin))

