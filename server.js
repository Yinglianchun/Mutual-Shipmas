import { createServer } from 'node:http'
import { readFile } from 'node:fs/promises'
import { open,pairs } from './social.js'
import { fileURLToPath } from 'node:url'
const s=open(process.env.DEMO_DB||fileURLToPath(new URL('social.sqlite',import.meta.url)))
s.seed()
const port=Number(process.env.DEMO_PORT||4176), host='127.0.0.1:'+port
const types={svg:'image/svg+xml',txt:'text/plain',html:'text/html',js:'text/javascript',json:'application/json',wasm:'application/wasm',ttf:'font/ttf',otf:'font/otf',png:'image/png',bin:'application/octet-stream'}
createServer(async(req,res)=>{
 try{
  if(req.headers.host!==host)throw Error('Local only')
  res.setHeader('Cache-Control','no-store')
  if(req.url==='/favicon.ico'){res.writeHead(204);return res.end()}
  if(req.method==='GET'){
   const path=new URL(req.url,'http://'+host).pathname
   if(path.startsWith('/avatars/')||path.startsWith('/showcase/')||path.startsWith('/works/')){
    const bytes=path.startsWith('/works/')?s.workImage(path.slice('/works/'.length)):
      path.startsWith('/showcase/')?s.showcaseImage(path):s.avatarFor(path.slice('/avatars/'.length))
    if(!bytes){res.writeHead(404);return res.end()}
    res.writeHead(200,{'Content-Type':'image/jpeg','X-Content-Type-Options':'nosniff','Cross-Origin-Resource-Policy':'same-origin'})
    return res.end(bytes)
   }
   const file=path==='/'?'index.html':path.slice(1)
   const type=types[file.split('.').pop()]
   if(!type||!/^[-a-zA-Z0-9_./]+$/.test(file)||file.includes('..'))throw Error('File unavailable')
   res.setHeader('Content-Type',type)
   return res.end(await readFile(new URL('client/build/web/'+file,import.meta.url)))
  }
  if(req.url!=='/demo'||req.method!=='POST'||req.headers.origin!=='http://'+host)throw Error('Local demo only')
  let raw=''
  req.setEncoding('utf8')
  for await(const chunk of req){raw+=chunk;if(raw.length>140000+3*409600)throw Error('Too long')}
  const {id,op,...data}=JSON.parse(raw)
  const photos=data.showcases?.image??data.showcase
  const uploads=op==='publish_work'&&typeof data.coverImage==='string'&&data.coverImage.startsWith('data:image/jpeg;base64,')
   ?data.coverImage.length
   :op==='editProfile'&&Array.isArray(photos)&&photos.length===3
   ?photos.reduce((n,item)=>n+(item?.type==='image'&&typeof item.url==='string'&&item.url.startsWith('data:')?item.url.length:0),0):0
  if(raw.length-uploads>(op==='editProfile'?140000:12000))throw Error('Too long')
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
  if(op==='simulate'){
   const other=s.tokenFor(data.peer+'/ai')
   s.act(other,'accept',{peer:id})
   s.act(other,'send',{peer:id,room:'private',body:'Hi, I saw your card!'})
  }else if(op==='simulateInvite'){
   const other=s.tokenFor(data.peer+'/ai')
   if(s.act(other,'roomState',{peer:id})==='private')s.act(other,'invite',{peer:id})
   const proposer=s.act(other,'roomState',{peer:id})==='needsApproval'?data.peer:id
   s.act(s.tokenFor(proposer+'/ai'),'invite',{peer:proposer===id?data.peer:id})
   s.act(s.tokenFor(data.peer+'/human'),'join',{peer:id})
  }else if(op!=='state')call(op,data)
  const profiles=call('plaza')
  const rooms={},states={}
  for(const p of profiles.filter(p=>p.status==='friends')){
   states[p.id]=call('roomState',{peer:p.id})
   if(states[p.id]!=='open')continue
   let rows=[],batch
   do{
    batch=call('read',{peer:p.id,room:'shared',after:rows.at(-1)?.id||0})
    rows.push(...batch)
   }while(batch.length===100)
   rooms[p.id]=rows
  }
  res.setHeader('Content-Type','application/json')
  const managed=s.managed(id)
  const managedFriends=Object.fromEntries(managed.map(key=>[key,s.friendsOf(key)]))
  res.end(JSON.stringify({profiles,accounts:pairs.map(p=>p.id),managed,managedFriends,managedShowcases:s.managedShowcases(id),rooms,states,feed:call('feed')}))
 }catch(e){res.writeHead(400);res.end(JSON.stringify({error:e.message}))}
}).listen(port,'127.0.0.1',()=>console.log('http://'+host))

