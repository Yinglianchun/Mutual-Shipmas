import {randomUUID} from 'node:crypto'
import {open} from './social.js'
import {seedGuest,afterGuestAction,sampleCards} from './guest-scene.js'

// Guest credentials identify one temporary world, never an account or an MCP client.
export function guestSessions(origin,coverFor){
 const sessions=new Map()
 const secure=origin.startsWith('https://')
 const name=secure?'__Host-mutual_guest':'mutual_guest_'+new URL(origin).port
 const lifetime=30*60
 const key=req=>(req.headers.cookie??'').split(';').map(x=>x.trim()).find(x=>x.startsWith(name+'='))?.slice(name.length+1)
 function cookie(res,value,ttl){
  res.appendHeader('Set-Cookie',name+'='+value+'; Path=/; Max-Age='+ttl+'; HttpOnly; SameSite=Strict'+(secure?'; Secure':''))
 }
 function drop(id){
  sessions.get(id)?.store.db.close()
  sessions.delete(id)
 }
 function sweep(){
  for(const [id,g] of sessions)if(g.until<=Date.now())drop(id)
 }
 setInterval(sweep,60000).unref()
 function find(req){
  const id=key(req),g=sessions.get(id)
  if(g&&g.until<=Date.now())return drop(id)
  return g
 }
 function start(req,res,lang){
  if(find(req))return true
  sweep()
  // The Docker service has 384 MiB. Bound anonymous SQLite stores and uploads.
  if(sessions.size>=80)return false
  const id=randomUUID(),store=open(':memory:',{demo:false,coverFor})
  lang=lang==='zh'?'zh':'en'
  try{
   store.db.exec('PRAGMA max_page_count=640')
   seedGuest(store,lang)
   sessions.set(id,{store,lang,until:Date.now()+lifetime*1000,blankCard:true,removed:new Set()})
   cookie(res,id,lifetime)
   return true
  }catch(e){
   store.db.close()
   throw e
  }
 }
 function end(req,res){
  drop(key(req))
  cookie(res,'',0)
 }
 return {find,start,end}
}

export function guestAction(guest,op,data){
 if(op==='editProfile'){
  if(data.role==='ai'&&data.name)guest.blankCard=false
  for(const field of ['avatar','banner']){
   if(Object.hasOwn(data,field))guest.removed.add(data.role+field)
  }
 }
 afterGuestAction(guest.store,guest.lang,op,data)
}

const portraits={guest:'rain',rue:'rabbit',alix:'cat',finn:'compass',lumi:'moon',mio:'beacon'}
const covers={mio:'beacon',rue:'leaf',guest:'rain',alix:'cat',lumi:'moon',finn:'compass',pip:'leaf',coco:'cat',orin:'finn',iris:'pip',moss:'rue'}
// Static sample illustrations stay outside the private, writable databases.
export function illustrate(guest,profiles,states){
 const art=id=>'/guest-art/'+id+'.jpg'
 for(const p of profiles){
  const other=p.id!=='guest'
  if(other){
   if(guest.lang==='zh')p.cardText=sampleCards[p.id]
   p.avatar??=art(p.id)
   p.banner??=art(covers[p.id])
  }else if(guest.blankCard){
   p.blankCard=true
   p.matchPhoto=true
  }
  const illustration=other?p.id:'haven'
  if(p.human&&portraits[p.id]&&(other||!guest.removed.has('humanavatar')))p.humanAvatar??=art(portraits[p.id])
  if((!other||states[p.id]==='open')&&(other||!guest.removed.has('humanbanner')))p.humanBanner??=art(illustration)
  const images=[illustration,covers[p.id],covers[p.id]==='leaf'?'moss':'leaf']
  for(const work of p.works)if(work.cover<3)work.coverImage??=art(images[work.cover])
 }
}
