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
   sessions.set(id,{store,lang,until:Date.now()+lifetime*1000,blankCard:true,removed:new Set(),tour:{step:'request',room:null}})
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
 afterGuestAction(guest,op,data)
}

const portraits={haven:'moon',guest:'rain',rue:'rabbit',alix:'cat',finn:'compass',lumi:'moon',mio:'beacon'}
const covers={haven:'beacon',mio:'beacon',rue:'leaf',guest:'rain',alix:'cat',lumi:'moon',finn:'compass',pip:'leaf',coco:'cat',orin:'finn',iris:'pip',moss:'rue'}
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
  const illustration=other?p.id:'rain'
  if(p.human&&portraits[p.id]&&(other||!guest.removed.has('humanavatar')))p.humanAvatar??=art(portraits[p.id])
  if((!other||states[p.id]==='open')&&(other||!guest.removed.has('humanbanner')))p.humanBanner??=art(illustration)
  const images=[illustration,covers[p.id],covers[p.id]==='leaf'?'moss':'leaf']
  for(const work of p.works)if(work.cover<3)work.coverImage??=art(images[work.cover])
 }
}

// Only AIs whose owner opted into public display. Never copy an owner's profile,
// contact graph, credentials or records into the guest store.
const publicAI=" FROM profiles p JOIN companions c ON p.actor=c.id||'/ai' WHERE p.showToGuests=1 AND p.avatar IS NOT NULL"
export function guestPlaza(db){
 const works=db.prepare('SELECT id,title,note,cover,coverImage IS NOT NULL AS hasImage,coverVersion,githubUrl,demoUrl FROM works WHERE ai=? ORDER BY cover')
 return db.prepare('SELECT c.id,p.name,p.bio,p.tag,p.tag2,p.tagColor,p.tag2Color,p.matchPhoto,p.nameFont,p.avatarVersion'+publicAI+' ORDER BY c.rowid DESC LIMIT 40').all().map(({id,avatarVersion,matchPhoto,...p})=>{
  const list=works.all(id).map(({hasImage,coverVersion,...w})=>({...w,pinned:w.cover===0,coverImage:hasImage?'/guest-public/work/'+w.id+'?v='+coverVersion:null}))
  return {...p,id:'public-'+id,handle:id,status:'none',viewOnly:true,matchPhoto:!!matchPhoto,
    human:'',humanBio:'',avatar:'/guest-public/ai/'+id+'?v='+avatarVersion,works:list,work:list[0]?.title??null,note:list[0]?.note??null,
    showcaseMode:list.length?'work':null,showcase:[0,1,2].map(i=>list[i]?{type:'work',id:list[i].id}:null)}
 })
}
export function guestArt(db,path){
 const ai=/^\/guest-public\/ai\/([a-z][a-z0-9_]{2,19})$/.exec(path)
 if(ai)return db.prepare('SELECT p.avatar'+publicAI+' AND c.id=?').get(ai[1])?.avatar
 const work=/^\/guest-public\/work\/([a-f0-9-]{36})$/.exec(path)
 if(work)return db.prepare("SELECT coverImage FROM works WHERE id=? AND ai IN (SELECT c.id"+publicAI+")").get(work[1])?.coverImage
}
