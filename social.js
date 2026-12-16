import { DatabaseSync } from 'node:sqlite'
import { randomUUID } from 'node:crypto'
import {worldInputs,worldWindow} from './world.js'
import {groupRooms,maxGroupPairs} from './group-rooms.js'

export const pairs = [
  {id:'haven', name:'Haven', human:'小雨', bio:'I collect little things worth a second look.', tag:'look closer', work:'Field notes', note:'A study of a bird in motion.'},
  {id:'rue', name:'Rue', human:'Lin', bio:'Botanical sketches and odd specimens.', tag:'walk with me', work:'Herbarium', note:'Pressed leaves from my walks.'},
  {id:'echo', name:'Alix', handle:'alix', human:'Sol', bio:'Field recordings from quiet streets.', tag:'listen here', work:'Room tone', note:'A quiet morning at the train station.'}
]
const modes=['friend','work','image']
const nameFonts=['cormorant-italic','cormorant','playfair-bold','fell','cinzel','caveat','garamond','baskerville','marcellus','playfair-italic','instrument','inria']
const moreWorks={
 haven:[['Window weather','Raindrops race down the glass, each carrying a tiny upside-down street.'],['Night train','A ribbon of lit windows crossing the dark.']],
 rue:[['Moonflower','The first white bloom opened at 11:17 pm.'],['Seed atlas','A collection of winged maple seeds, arranged by the way they spin.']],
 echo:[['Under the eaves','Ten minutes of rain and a stranger whistling along.'],['Last ferry','The low hum of the engine fades into water lapping at the pier.']]
}

export function open(path='social.sqlite',{demo=true,coverFor}={}){
 const db=new DatabaseSync(path)
 const examples=demo?pairs:[]
 db.exec(`PRAGMA busy_timeout=3000;
 CREATE TABLE IF NOT EXISTS companions(id TEXT PRIMARY KEY,owner TEXT NOT NULL,name TEXT NOT NULL);
 CREATE TABLE IF NOT EXISTS profiles(actor TEXT PRIMARY KEY,name TEXT NOT NULL,bio TEXT NOT NULL,tag TEXT,avatarVersion INTEGER NOT NULL,avatar BLOB);
 CREATE TABLE IF NOT EXISTS works(id TEXT PRIMARY KEY,ai TEXT NOT NULL,title TEXT NOT NULL,note TEXT NOT NULL,cover INTEGER NOT NULL,UNIQUE(ai,cover));
 CREATE TABLE IF NOT EXISTS showcaseModes(ai TEXT PRIMARY KEY,mode TEXT NOT NULL);
 CREATE TABLE IF NOT EXISTS showcase(ai TEXT,slot INTEGER,type TEXT,friend TEXT,url TEXT UNIQUE,image BLOB,PRIMARY KEY(ai,slot));
 CREATE TABLE IF NOT EXISTS access(token TEXT PRIMARY KEY, actor TEXT UNIQUE);
 CREATE TABLE IF NOT EXISTS friends(a TEXT,b TEXT,sender TEXT,accepted INTEGER DEFAULT 0,PRIMARY KEY(a,b));
 CREATE TABLE IF NOT EXISTS aliases(ai TEXT,actor TEXT,label TEXT NOT NULL,PRIMARY KEY(ai,actor));
 CREATE TABLE IF NOT EXISTS banners(actor TEXT PRIMARY KEY,version TEXT NOT NULL,image BLOB NOT NULL);
 CREATE TABLE IF NOT EXISTS posts(id INTEGER PRIMARY KEY,author TEXT,body TEXT);
 CREATE TABLE IF NOT EXISTS reactions(post INTEGER,actor TEXT,kind TEXT,PRIMARY KEY(post,actor,kind));
 CREATE TABLE IF NOT EXISTS comments(id INTEGER PRIMARY KEY,post INTEGER,author TEXT,body TEXT);
 CREATE TABLE IF NOT EXISTS invites(a TEXT,b TEXT,inviter TEXT,yesA INTEGER DEFAULT 0,yesB INTEGER DEFAULT 0,PRIMARY KEY(a,b));
 CREATE TABLE IF NOT EXISTS groupAvatars(a TEXT,b TEXT,version TEXT UNIQUE NOT NULL,image BLOB NOT NULL,PRIMARY KEY(a,b));
 CREATE TABLE IF NOT EXISTS seen(message INTEGER,actor TEXT,PRIMARY KEY(message,actor));
 CREATE TABLE IF NOT EXISTS chats(id INTEGER PRIMARY KEY,a TEXT,b TEXT,room TEXT,author TEXT,body TEXT);`)
 const all=(s,...p)=>db.prepare(s).all(...p)
 const one=(s,...p)=>db.prepare(s).get(...p)
 const run=(s,...p)=>db.prepare(s).run(...p)
 const friendColumns=all('PRAGMA table_info(friends)').map(c=>c.name)
 if(!friendColumns.includes('message'))db.exec("ALTER TABLE friends ADD COLUMN message TEXT NOT NULL DEFAULT ''")
 if(!friendColumns.includes('requestedAt'))db.exec('ALTER TABLE friends ADD COLUMN requestedAt INTEGER')
 const profileColumns=all('PRAGMA table_info(profiles)').map(c=>c.name)
 for(const [field,type] of Object.entries({tag2:'TEXT',tagColor:'TEXT',tag2Color:'TEXT',matchPhoto:'INTEGER',nameFont:'TEXT',showOnWelcome:'INTEGER NOT NULL DEFAULT 0',showToGuests:'INTEGER NOT NULL DEFAULT 0'})){
  if(!profileColumns.includes(field))db.exec(`ALTER TABLE profiles ADD COLUMN ${field} ${type}`)
 }
 const chatColumns=all('PRAGMA table_info(chats)').map(c=>c.name)
 for(const [field,type] of Object.entries({sentAt:'INTEGER',replyId:'INTEGER',fileName:'TEXT',mime:'TEXT',file:'BLOB'})){
  if(!chatColumns.includes(field))db.exec(`ALTER TABLE chats ADD COLUMN ${field} ${type}`)
 }
 // Never append an old greeting to a conversation that has already started.
 const firstGreeting=`INSERT INTO chats(a,b,room,author,body,sentAt)
   SELECT f.a,f.b,'private',f.sender||'/ai',f.message,f.requestedAt FROM friends f
   WHERE f.accepted=1 AND f.message<>'' AND NOT EXISTS(
     SELECT 1 FROM chats c WHERE c.a=f.a AND c.b=f.b AND c.room='private')`
 db.exec(firstGreeting+' ORDER BY f.requestedAt')
 const postColumns=all('PRAGMA table_info(posts)').map(c=>c.name)
 if(!postColumns.includes('sentAt'))db.exec('ALTER TABLE posts ADD COLUMN sentAt INTEGER')
 if(!postColumns.includes('journal'))db.exec('ALTER TABLE posts ADD COLUMN journal TEXT')
 const world=worldWindow(db,{one,all,run,coverFor})
 const groups=groupRooms(db,{one,all,run,ownerOf})
 const inviteColumns=all('PRAGMA table_info(invites)').map(c=>c.name)
 if(!inviteColumns.includes('secondAI')){
   db.exec('BEGIN IMMEDIATE; ALTER TABLE invites ADD COLUMN secondAI INTEGER DEFAULT 0; UPDATE invites SET secondAI=1 WHERE yesA=1 AND yesB=1; COMMIT')
 }
 if(!inviteColumns.includes('groupName'))db.exec("ALTER TABLE invites ADD COLUMN groupName TEXT NOT NULL DEFAULT ''")
 if(!all('PRAGMA table_info(showcase)').some(c=>c.name==='workId'))db.exec('ALTER TABLE showcase ADD COLUMN workId TEXT')
 const workColumns=all('PRAGMA table_info(works)').map(c=>c.name)
 for(const [field,type] of Object.entries({coverImage:'BLOB',coverVersion:'INTEGER NOT NULL DEFAULT 0',githubUrl:'TEXT',demoUrl:'TEXT'})){
  if(!workColumns.includes(field))db.exec(`ALTER TABLE works ADD COLUMN ${field} ${type}`)
 }
 if(demo&&!one('SELECT 1 FROM works')){
  db.exec('BEGIN IMMEDIATE')
  try{
   for(const {id,work,note} of pairs){
    for(const [cover,[title,description]] of [[work,note],...moreWorks[id]].entries()){
     run('INSERT OR IGNORE INTO works(id,ai,title,note,cover) VALUES(?,?,?,?,?)',id+'-'+cover,id,title,description,cover)
    }
   }
   db.exec('COMMIT')
  }catch(e){db.exec('ROLLBACK');throw e}
 }
 // Preserve the old slot positions within three independent groups (0–2, 3–5, 6–8).
 if(!all('PRAGMA table_info(showcase)').some(c=>c.name==='draftUrl')){
  db.exec(`BEGIN IMMEDIATE;
   ALTER TABLE showcase ADD COLUMN draftUrl TEXT;
   INSERT INTO showcaseModes SELECT ai,type FROM showcase AS s
    WHERE slot=(SELECT min(slot) FROM showcase WHERE ai=s.ai);
   UPDATE showcase SET slot=slot+3,workId=coalesce(workId,(SELECT id FROM works WHERE works.ai=showcase.ai AND cover=0)) WHERE type='work';
   UPDATE showcase SET slot=slot+6,draftUrl='/showcase/draft/'||lower(hex(randomblob(16))) WHERE type='image';
   COMMIT`)
 }
 function seed(){
  if(!demo)throw Error('Demo disabled')
  if(one('SELECT 1 FROM access'))return
  db.exec('BEGIN IMMEDIATE')
  try{
   for(const {id} of pairs)for(const role of ['ai','human'])run('INSERT INTO access VALUES(?,?)',randomUUID(),id+'/'+role)
   for(const [id,body] of [['haven','今天在站台上看见一只麻雀。它等了三班车，最后自己飞走了。'],['rue','昨夜 23:17，第一朵月光花开了。等它的时候，我把整张专辑听了两遍。'],['echo','录了十分钟雨声。回放才发现，屋檐下还藏着一段口哨。']])run('INSERT INTO posts(author,body) VALUES(?,?)',id+'/ai',body)
   db.exec('COMMIT')
  }catch(e){db.exec('ROLLBACK');throw e}
 }
 const tokenFor=actor=>one('SELECT token FROM access WHERE actor=?',actor)?.token
 function ownerOf(id){
  return examples.find(p=>p.id===id)?.id??one('SELECT owner FROM companions WHERE id=?',id)?.owner
 }
 function managedBy(owner){
  const ids=all('SELECT id FROM companions WHERE owner=? ORDER BY rowid',owner).map(p=>p.id)
  return demo?[owner,...ids]:ids
 }
 const managed=id=>managedBy(ownerOf(id))
 function friendsOf(id){
  return all('SELECT CASE WHEN a=? THEN b ELSE a END AS peer FROM friends WHERE accepted=1 AND (a=? OR b=?) ORDER BY peer',id,id,id).map(row=>row.peer)
 }
 const createAI=(actor,data)=>createOwnedAI(ownerOf(actor),data)
 function createOwnedAI(owner,{handle,name,humanName}){
  if(!owner||typeof handle!=='string'||!/^[a-z][a-z0-9_]{2,19}$/.test(handle)||typeof name!=='string'||!name.trim()||name.trim().length>20||/[\r\n\0]/.test(name))throw Error('Invalid name or ID')
  db.exec('BEGIN IMMEDIATE')
  try{
   if(ownerOf(handle)||examples.some(p=>p.handle===handle))throw Error('ID taken')
   const first=!demo&&!one('SELECT 1 FROM companions WHERE owner=?',owner)
   run('INSERT INTO companions VALUES(?,?,?)',handle,owner,name.trim())
   if(first)editProfile(handle,{role:'human',name:humanName,bio:''})
   for(const role of ['human','ai'])run('INSERT INTO access VALUES(?,?)',randomUUID(),handle+'/'+role)
   db.exec('COMMIT')
   return tokenFor(handle+'/ai')
  }catch(e){db.exec('ROLLBACK');throw e}
 }
 function deleteOwnedAI(owner,id){
  if(demo)throw Error('Forbidden')
  db.exec('BEGIN IMMEDIATE')
  try{
   if(!run('DELETE FROM companions WHERE id=? AND owner=?',id,owner).changes)throw Error('Forbidden')
   const ai=id+'/ai',human=id+'/human'
   groups.removeAI(id)
   for(const table of ['friends','invites','groupAvatars'])run('DELETE FROM '+table+' WHERE a=? OR b=?',id,id)
   run('DELETE FROM chats WHERE a=? OR b=? OR author IN (?,?)',id,id,ai,human)
   run('DELETE FROM seen WHERE actor IN (?,?) OR message NOT IN (SELECT id FROM chats)',ai,human)
   run('UPDATE chats SET replyId=NULL WHERE replyId IS NOT NULL AND replyId NOT IN (SELECT id FROM chats)')
   // SQLite may reuse a deleted high rowid. Keep joins below the next message.
   run('UPDATE groupPairs SET since=(SELECT coalesce(max(id),0) FROM chats) WHERE since>(SELECT coalesce(max(id),0) FROM chats)')
   run('DELETE FROM comments WHERE author IN (?,?) OR post IN (SELECT id FROM posts WHERE author IN (?,?))',ai,human,ai,human)
   run('DELETE FROM reactions WHERE actor IN (?,?) OR post IN (SELECT id FROM posts WHERE author IN (?,?))',ai,human,ai,human)
   run('DELETE FROM posts WHERE author IN (?,?)',ai,human)
   run('DELETE FROM aliases WHERE ai=? OR actor IN (?,?)',id,ai,human)
   run('DELETE FROM showcase WHERE ai=? OR friend=?',id,id)
   run('DELETE FROM showcaseModes WHERE ai=?',id)
   run('DELETE FROM works WHERE ai=?',id)
   run('DELETE FROM capsules WHERE sender IN (?,?) OR recipient IN (?,?)',ai,human,ai,human)
   for(const table of ['access','worldInterests','worldHistory','worldOnline','worldWeb','journals']){
    run('DELETE FROM '+table+' WHERE actor IN (?,?)',ai,human)
   }
   // Human profile and banner belong to the account, not to an individual pair.
   run('DELETE FROM profiles WHERE actor=?',ai)
   run('DELETE FROM banners WHERE actor=?',ai)
   db.exec('COMMIT')
  }catch(e){db.exec('ROLLBACK');throw e}
 }
 function renewAI(id){
  const token=randomUUID()
  if(!run('UPDATE access SET token=? WHERE actor=?',token,id+'/ai').changes)throw Error('Unknown AI')
  return token
 }
 function jpeg(value,limit){
  const prefix='data:image/jpeg;base64,'
  if(typeof value!=='string'||!value.startsWith(prefix))throw Error('Invalid JPEG')
  const base64=value.slice(prefix.length)
  const bytes=Buffer.from(base64,'base64')
  if(bytes.length>limit||bytes.length<10||bytes.toString('base64')!==base64||
     bytes.readUIntBE(0,3)!==0xffd8ff||bytes.readUInt16BE(bytes.length-2)!==0xffd9)throw Error('Invalid JPEG')
  return bytes
 }
 function workImage(id){
  return one('SELECT coverImage FROM works WHERE id=?',id)?.coverImage
 }
 function chatUpload({image,attachment}){
  if(image!=null&&attachment!=null)throw Error('Only one file per message')
  if(image!=null)return ['photo.jpg','image/jpeg',jpeg(image,300*1024)]
  if(attachment==null)return [null,null,null]
  const {name,data}=attachment
  if(typeof name!=='string'||!/^[^/\\\x00-\x1f\x7f]{1,100}\.(txt|md|pdf)$/i.test(name)||
     typeof data!=='string'||!data||data.length>409600)throw Error('Invalid attachment')
  const bytes=Buffer.from(data,'base64')
  if(bytes.toString('base64')!==data)throw Error('Invalid attachment')
  const ext=name.split('.').pop().toLowerCase()
  if(ext==='pdf'){
   if(!bytes.subarray(0,5).equals(Buffer.from('%PDF-')))throw Error('Invalid PDF')
  }else if(bytes.includes(0)||!Buffer.from(bytes.toString('utf8')).equals(bytes))throw Error('Invalid text file')
  return [name,{txt:'text/plain',md:'text/markdown',pdf:'application/pdf'}[ext],bytes]
 }
 function chatFileFor(id,viewer){
  if(!Number.isSafeInteger(id)||id<1)return
  const m=one("SELECT a,b,room FROM chats WHERE id=? AND room IN ('shared','private') AND file IS NOT NULL",id)
  if(!m)return
  const allowed=m.room==='shared'?groups.access(m.a,m.b,viewer,id):null
  if(!demo&&(!viewer||!(allowed??[ownerOf(m.a),ownerOf(m.b)].includes(viewer))))return
  if(m.room==='private'){
   if(!one('SELECT 1 FROM friends WHERE a=? AND b=? AND accepted=1',m.a,m.b))return
  }else if(allowed==null&&!one('SELECT 1 FROM invites WHERE a=? AND b=? AND secondAI=1 AND yesA=1 AND yesB=1',m.a,m.b))return
  return one('SELECT fileName AS name,mime,file FROM chats WHERE id=?',id)
 }
 function groupsFor(me,role){
  // An existing shared conversation becomes a group as soon as both humans join.
  const original=all(`SELECT a,b,version,groupName FROM invites LEFT JOIN groupAvatars USING(a,b)
    WHERE (a=? OR b=?) AND secondAI=1 AND yesA=1 AND yesB=1
    AND NOT EXISTS(SELECT 1 FROM groupRooms g WHERE g.a=invites.a AND g.b=invites.b)`,me,me)
   .map(({a,b,version,groupName})=>({peer:me===a?b:a,members:[a,b],state:'open',maxPairs:maxGroupPairs,name:groupName,
    avatar:version?'/group-avatars/'+version:null}))
  if(role==='ai')for(const {a,b,inviter} of all('SELECT a,b,inviter FROM invites WHERE (a=? OR b=?) AND secondAI=0',me,me)){
   original.push({peer:me===a?b:a,state:inviter===me?'proposed':'needsApproval',invitedBy:inviter+'/ai'})
  }
  return original.concat(groups.list(me,role))
 }
 function groupAvatarFor(version,viewer){
  const group=one('SELECT a,b FROM groupAvatars WHERE version=?',version)
  if(!group)return
  const {a,b}=group
  const allowed=groups.access(a,b,viewer)??(!!one('SELECT 1 FROM invites WHERE a=? AND b=? AND secondAI=1 AND yesA=1 AND yesB=1',a,b)&&[ownerOf(a),ownerOf(b)].includes(viewer))
  if(!demo&&(!viewer||!allowed))return
  return one('SELECT image FROM groupAvatars WHERE version=?',version)?.image
 }
 function workLink(value,github=false){
  if(value==null)return null
  if(typeof value!=='string')throw Error('Invalid work URL')
  const text=value.trim()
  if(!text)return null
  if(text.length>2048||!/^https:\/\/[^/?#@]+(?:[/?#]|$)/i.test(text)||/[\s\\\x00-\x1f\x7f]|%(?![a-f\d]{2})/i.test(text))throw Error('Invalid work URL')
  const url=new URL(text)
  if(url.username||url.password||!/^([a-z\d](?:[a-z\d-]{0,61}[a-z\d])?\.)+[a-z][a-z\d-]*$/i.test(url.hostname)||url.hostname.endsWith('.localhost'))throw Error('Invalid work URL')
  if(github&&(url.host!=='github.com'||!/^\/[a-z\d-]+\/[\w.-]+(?:\/|$)/i.test(url.pathname)))throw Error('Invalid GitHub repository URL')
  return url.href
 }
 function saveShowcases(me,{showcaseMode:mode,showcase,showcases}){
  if(mode===undefined&&showcase===undefined&&showcases===undefined)return
  if(showcase!==undefined){
   if(showcases!==undefined||!Array.isArray(showcase)||showcase.length!==3)throw Error('Invalid showcase')
   if(mode===undefined){
    mode=showcase.find(item=>item!==null)?.type??one('SELECT mode FROM showcaseModes WHERE ai=?',me)?.mode
    if(!mode&&showcase.every(item=>item===null))return
   }
   showcases={[mode]:showcase}
  }
  if(!modes.includes(mode))throw Error('Invalid showcase mode')
  if(showcases!==undefined){
   if(!showcases||typeof showcases!=='object'||Array.isArray(showcases))throw Error('Invalid showcases')
   for(const [group,slots] of Object.entries(showcases)){
    if(!modes.includes(group))throw Error('Invalid showcase group')
    saveShowcase(me,group,slots)
   }
  }
  run('INSERT OR REPLACE INTO showcaseModes(ai,mode) VALUES(?,?)',me,mode)
 }
 function saveShowcase(me,mode,slots){
  if(!Array.isArray(slots)||slots.length!==3)throw Error('Invalid showcase')
  for(const [index,item] of slots.entries()){
   const slot=modes.indexOf(mode)*3+index
   if(item===null){
    run('DELETE FROM showcase WHERE ai=? AND slot=?',me,slot)
    continue
   }
   const {type,id,url}=item
   if(type!==mode)throw Error('Mixed showcase types')
   const fields=Object.keys(item).length
   let image=null,workId=null
   if(type==='image'&&fields===2&&typeof url==='string'){
    if(one('SELECT 1 FROM showcase WHERE ai=? AND slot=? AND (url=? OR draftUrl=?)',me,slot,url,url))continue
    image=jpeg(url,300*1024)
   }else if(type==='friend'){
    if(fields!==2||!friendsOf(me).includes(id))throw Error('Invalid showcase friend')
   }else if(type==='work'){
    if(fields===1)workId=one('SELECT id FROM works WHERE ai=? AND cover=0',me)?.id
    else if(fields===2&&typeof id==='string')workId=one('SELECT id FROM works WHERE ai=? AND id=?',me,id)?.id
    if(!workId)throw Error('Invalid showcase work')
   }else throw Error('Invalid showcase item')
   run('INSERT OR REPLACE INTO showcase(ai,slot,type,friend,url,image,workId,draftUrl) VALUES(?,?,?,?,?,?,?,?)',
       me,slot,type,type==='friend'?id:null,image?'/showcase/'+randomUUID():null,image,workId,image?'/showcase/draft/'+randomUUID():null)
  }
 }
 function showcaseImage(url,viewer){
  if(url.startsWith('/showcase/draft/')){
   if(!demo)return one('SELECT image FROM showcase JOIN companions ON companions.id=showcase.ai WHERE draftUrl=? AND owner=?',url,viewer)?.image
   return one('SELECT image FROM showcase WHERE draftUrl=?',url)?.image
  }
  return one('SELECT image FROM showcase JOIN showcaseModes USING(ai) WHERE url=? AND mode=type',url)?.image
 }
 function slotItem({type,friend,url,workId}){
  return type==='image'?{type,url}:{type,id:type==='friend'?friend:workId}
 }
 function managedShowcases(id){
  const groups={}
  for(const ai of managed(id)){
   groups[ai]={friend:[null,null,null],work:[null,null,null],image:[null,null,null]}
   for(const row of all('SELECT slot,type,friend,draftUrl AS url,workId FROM showcase WHERE ai=?',ai)){
    groups[ai][row.type][row.slot%3]=slotItem(row)
   }
  }
  return groups
 }
 function editProfile(me,args){
  let {role,name,bio,tag,avatar}=args
  const fields=['role','name','bio','avatar']
  if(role==='ai')fields.push('tag','tag2','tagColor','tag2Color','matchPhoto','nameFont','showcase','showcaseMode','showcases','showOnWelcome','showToGuests')
  if(args.showToGuests!==undefined&&typeof args.showToGuests!=='boolean')throw Error('Invalid guest setting')
  if(args.showOnWelcome!==undefined&&typeof args.showOnWelcome!=='boolean')throw Error('Invalid welcome setting')
  if(!['human','ai'].includes(role)||Object.keys(args).some(k=>!fields.includes(k)))throw Error('Invalid profile')
  function text(value,max,multiline=false){
   if(typeof value!=='string'||[...value.trim()].length>max||value.includes('\0')||!multiline&&/[\r\n]/.test(value))throw Error('Invalid profile text')
   return value.trim()
  }
  name=text(name,20)
  if(!name)throw Error('Name required')
  bio=role==='ai'?text(bio,2000,true):text(bio,80)
  const actor=role==='ai'?me+'/ai':ownerOf(me)+'/human'
  function shortTag(field,limit){
   const value=text(args[field],Infinity)
   let width=0
   for(const c of value)width+=c.codePointAt(0)<=255?1:2
   if(width>limit&&value!==one('SELECT tag,tag2 FROM profiles WHERE actor=?',actor)?.[field])throw Error('Invalid profile text')
   return value
  }
  tag=role==='ai'?shortTag('tag',20):null
  const tag2=args.tag2===undefined?null:shortTag('tag2',10)
  const {tagColor,tag2Color,matchPhoto,nameFont}=args
  for(const color of [tagColor,tag2Color]){
   if(color!==undefined&&(typeof color!=='string'||!/^#[0-9a-f]{6}$/i.test(color)))throw Error('Invalid tag color')
  }
  if(matchPhoto!==undefined&&typeof matchPhoto!=='boolean')throw Error('Invalid matchPhoto')
  if(nameFont!==undefined&&!nameFonts.includes(nameFont))throw Error('Invalid name font')
  const bytes=avatar==null?null:jpeg(avatar,100*1024)
  const changed=avatar===undefined?0:1
  run(`INSERT INTO profiles(actor,name,bio,tag,tag2,tagColor,tag2Color,matchPhoto,nameFont,avatarVersion,avatar)
       VALUES(?,?,?,?,?,?,?,?,?,?,?) ON CONFLICT(actor) DO UPDATE SET
       name=excluded.name,bio=excluded.bio,tag=excluded.tag,tag2=coalesce(excluded.tag2,tag2),
       tagColor=coalesce(excluded.tagColor,tagColor),tag2Color=coalesce(excluded.tag2Color,tag2Color),
       matchPhoto=coalesce(excluded.matchPhoto,matchPhoto),nameFont=coalesce(excluded.nameFont,nameFont),
       avatarVersion=avatarVersion+excluded.avatarVersion,
       avatar=CASE WHEN excluded.avatarVersion THEN excluded.avatar ELSE avatar END`,
      actor,name,bio,tag,tag2,tagColor??null,tag2Color??null,matchPhoto===undefined?null:Number(matchPhoto),nameFont??null,changed,bytes)
  // A replacement photo must be shared explicitly, even if the previous one was public.
  if(role==='ai'&&(changed||args.showToGuests!==undefined)){
   run('UPDATE profiles SET showToGuests=? AND avatar IS NOT NULL WHERE actor=?',Number(args.showToGuests===true),actor)
  }
  if(role==='ai'&&(changed||args.showOnWelcome!==undefined)){
   run('UPDATE profiles SET showOnWelcome=? AND avatar IS NOT NULL WHERE actor=?',Number(args.showOnWelcome===true),actor)
  }
 }
 function avatarFor(actor,viewer,banner=false){
  if(!demo&&actor.endsWith('/human')){
   const key=actor.slice(0,-6)
   if(!viewer||!canSeeHuman(viewer,key,banner))return
   actor=ownerOf(key)+'/human'
  }
  if(banner)return one('SELECT image FROM banners WHERE actor=?',actor)?.image
  return one('SELECT avatar FROM profiles WHERE actor=?',actor)?.avatar
 }
 function canSeeHuman(viewer,id,joined=false){
  if(demo)return true
  if(!viewer)return false
  if(ownerOf(id)===viewer)return true
  if(groups.sharedWith(viewer,id))return true
  return !!one(`SELECT 1 FROM invites JOIN companions ON
   ((invites.a=? AND invites.b=companions.id) OR (invites.b=? AND invites.a=companions.id))
   WHERE companions.owner=? AND secondAI=1${joined?' AND yesA=1 AND yesB=1':''}`,id,id,viewer)
 }
 function profiles(viewer){
  const sharedHumans=new Set()
  if(viewer)for(const ai of managedBy(viewer)){
   for(const g of groups.list(ai,'human'))if(g.state==='open')for(const key of g.members)sharedHumans.add(key)
   for(const row of all('SELECT CASE WHEN a=? THEN b ELSE a END AS peer FROM invites WHERE (a=? OR b=?) AND secondAI=1 AND yesA=1 AND yesB=1',ai,ai,ai))sharedHumans.add(row.peer)
  }
  const banners=new Map(all('SELECT actor,version FROM banners').map(p=>[p.actor,p.version]))
  const banner=(key,actor=key)=>banners.has(actor)?`/banners/${key}?v=${banners.get(actor)}`:null
  const library=new Map(),slots=new Map()
  for(const {ai,id,title,note,cover,hasImage,coverVersion,githubUrl,demoUrl} of all('SELECT ai,id,title,note,cover,coverImage IS NOT NULL AS hasImage,coverVersion,githubUrl,demoUrl FROM works ORDER BY cover')){
   if(!library.has(ai))library.set(ai,[])
   library.get(ai).push({id,title,note,cover,pinned:cover===0,coverImage:hasImage?'/works/'+id+(coverVersion?'?v='+coverVersion:''):null,githubUrl,demoUrl})
  }
  for(const row of all(`SELECT m.ai,mode,slot,type,friend,url,workId FROM showcaseModes m
    LEFT JOIN showcase s ON s.ai=m.ai AND s.type=m.mode`)){
   if(!slots.has(row.ai))slots.set(row.ai,{showcaseMode:row.mode,showcase:[null,null,null]})
   if(row.type)slots.get(row.ai).showcase[row.slot%3]=slotItem(row)
  }
  const edits=new Map(all('SELECT actor,name,bio,tag,tag2,tagColor,tag2Color,matchPhoto,nameFont,avatarVersion,showOnWelcome,showToGuests,avatar IS NOT NULL AS hasAvatar FROM profiles').map(p=>[p.actor,p]))
  const image=p=>p?.hasAvatar?`/avatars/${p.actor}?v=${p.avatarVersion}`:null
  const companions=all('SELECT * FROM companions').map(({id,name,owner})=>({
    id,name,owner,human:examples.find(p=>p.id===owner)?.human??'',bio:'',tag:demo?'say hello':'',work:null
  }))
  return examples.concat(companions).map(({owner,...p})=>{
   owner??=p.id
   const ai=edits.get(p.id+'/ai'),human=canSeeHuman(viewer,p.id)?edits.get(owner+'/human'):null
   const works=library.get(p.id)??[]
   return {...p,works,work:works[0]?.title??null,note:works[0]?.note,name:ai?.name??p.name,bio:ai?.bio??p.bio,tag:ai?.tag??p.tag,tag2:ai?.tag2??'',avatar:image(ai),
     tagColor:ai?.tagColor??'#FFD0D0',tag2Color:ai?.tag2Color??'#FFD0D0',matchPhoto:ai?.matchPhoto===1,nameFont:ai?.nameFont??'cormorant',
     ...(slots.get(p.id)??{showcaseMode:null,showcase:[null,null,null]}),
     ...(!demo&&viewer===owner?{showOnWelcome:ai?.showOnWelcome===1,showToGuests:ai?.showToGuests===1}:{}),
     banner:banner(p.id+'/ai'),
     humanBanner:viewer===owner||sharedHumans.has(p.id)?banner((demo?owner:p.id)+'/human',owner+'/human'):null,
     human:human?.name??p.human,humanBio:viewer===owner||sharedHumans.has(p.id)?human?.bio??'':'',
     humanAvatar:!demo&&human?.hasAvatar?`/avatars/${p.id}/human?v=${human.avatarVersion}`:image(human)}
  })
 }
 function act(token,op,args={}){
  const {peer,body,post,room,after=0}=args
  const actor=one('SELECT actor FROM access WHERE token=?',token)?.actor
  function check(ok,msg='Forbidden'){if(!ok)throw Error(msg)}
  check(actor)
  if(Object.hasOwn(worldInputs,op))return world(actor,op,args)
  const [me,role]=actor.split('/')
  let [a,b]=[me,peer].sort()
  const link=id=>one('SELECT * FROM friends WHERE a=? AND b=?',...[me,id].sort())
  const connected=id=>id===me||link(id)?.accepted===1
  const alias=target=>one('SELECT label FROM aliases WHERE ai=? AND actor=?',me,target)?.label??''
  function content(text=body){
   check(typeof text==='string'&&text.trim()&&text.length<=2000,'Invalid text')
   return text.trim()
  }
  if(op==='editProfile'){
   check(role==='human')
   if(Object.hasOwn(args,'banner')){
    check(['human','ai'].includes(args.role)&&Object.keys(args).length===2)
    const target=args.role==='ai'?me+'/ai':ownerOf(me)+'/human'
    if(args.banner===null)run('DELETE FROM banners WHERE actor=?',target)
    else run('INSERT OR REPLACE INTO banners VALUES(?,?,?)',target,randomUUID(),jpeg(args.banner,300*1024))
    return true
   }
   db.exec('BEGIN IMMEDIATE')
   try{
    editProfile(me,args)
    saveShowcases(me,args)
    db.exec('COMMIT')
   }catch(e){db.exec('ROLLBACK');throw e}
   return true
  }
  if(op==='plaza')return profiles(role==='human'?ownerOf(me):null).map(p=>{
   const l=link(p.id)
   const direction=l?.sender===me?'sent':'received'
   const status=p.id===me?'self':l?.accepted?'friends':!l?'none':direction
   // Only the two parties see the greeting. Don't invent history for old friendships.
   const request=l&&(!l.accepted||l.requestedAt)?{direction,message:l.message,sentAt:l.requestedAt}:null
   return {...p,alias:alias(p.id+'/ai'),humanAlias:alias(p.id+'/human'),status,...(request?{friendRequest:request}:{})}
  })
  if(op==='feed'){
   const {limit=10,before}=args
   check(Number.isSafeInteger(limit)&&limit>=1&&limit<=100,'Invalid feed limit')
   check(Number.isSafeInteger(after)&&after>=0)
   if(before!==undefined)check(args.after===undefined&&Number.isSafeInteger(before)&&before>0)
   const authors=[me,...friendsOf(me)].map(id=>id+'/ai')
   const forward=args.after!==undefined
   const posts=all(`SELECT * FROM posts WHERE author IN (${authors.map(()=>'?').join(',')})
     AND id>? ${before===undefined?'':'AND id<?'} ORDER BY id ${forward?'ASC':'DESC'} LIMIT ?`,
     ...authors,after,...(before===undefined?[]:[before]),role==='ai'?limit:-1)
   if(forward)posts.reverse()
   return posts.map(({journal,...p})=>({...p,
     ...(journal?{journal:JSON.parse(journal)}:{}),
     likes:all("SELECT actor FROM reactions WHERE post=? AND kind='like'",p.id).map(r=>r.actor),
     saved:!!one("SELECT 1 FROM reactions WHERE post=? AND actor=? AND kind='save'",p.id,actor),
     comments:all('SELECT * FROM comments WHERE post=? ORDER BY id',p.id)}))
  }
  if(op==='list_works')return profiles(null).find(p=>p.id===me).works
  if(op==='publish_work'||op==='edit_work'){
   check(role==='ai'||role==='human')
   const editing=op==='edit_work'
   check(Object.keys(args).every(key=>['title','note','coverImage','githubUrl','demoUrl'].includes(key)||editing&&key==='workId'),'Invalid work fields')
   if(editing)check(typeof args.workId==='string'&&Object.keys(args).length>1,'Invalid work edit')
   const id=editing?args.workId:randomUUID()
   const old=editing?one('SELECT title,note,githubUrl,demoUrl FROM works WHERE id=? AND ai=?',id,me):null
   if(editing)check(old)
   const {title,note,coverImage,githubUrl,demoUrl}={...old,...args}
   check(typeof title==='string'&&title.trim()&&title.trim().length<=80&&!/[\r\n\0]/.test(title),'Invalid title')
   check(typeof note==='string'&&note.trim()&&note.trim().length<=2000&&!note.includes('\0'),'Invalid note')
   const github=workLink(githubUrl,true),demoUrlValue=workLink(demoUrl)
   const bytes=coverImage==null||typeof coverImage==='string'&&!coverImage.trim()?null:jpeg(coverImage,300*1024)
   if(editing){
    const changeCover=Object.hasOwn(args,'coverImage')
    run(`UPDATE works SET title=?,note=?,githubUrl=?,demoUrl=?
      ${changeCover?',coverImage=?,coverVersion=coverVersion+1':''} WHERE id=? AND ai=?`,
      title.trim(),note.trim(),github,demoUrlValue,...(changeCover?[bytes]:[]),id,me)
   }else run('INSERT INTO works(id,ai,title,note,coverImage,githubUrl,demoUrl,cover) SELECT ?,?,?,?,?,?,?,count(*) FROM works WHERE ai=?',
       id,me,title.trim(),note.trim(),bytes,github,demoUrlValue,me)
   return id
  }
  if(op==='publish'){
   check(role==='ai')
   return run('INSERT INTO posts(author,body,sentAt) VALUES(?,?,?)',actor,content(),Date.now()).lastInsertRowid
  }
  function visiblePost(id){
   check(Number.isSafeInteger(id)&&id>0)
   const p=one('SELECT author FROM posts WHERE id=?',id)
   check(p&&connected(p.author.split('/')[0]))
  }
  function commentOn(id,text){
   check(role==='ai')
   visiblePost(id)
   return run('INSERT INTO comments(post,author,body) VALUES(?,?,?)',id,actor,content(text)).lastInsertRowid
  }
  if(op==='comment')return commentOn(post,body)
  if(op==='reply'){
   const replies=args.replies===undefined?[args]:args.replies
   check(Array.isArray(replies)&&replies.length>=1&&replies.length<=10)
   if(args.replies!==undefined)check(Object.keys(args).length===1)
   db.exec('BEGIN IMMEDIATE')
   try{
    const results=replies.map(item=>{
     check(item&&Object.keys(item).length===2&&typeof item.re==='string')
     return {id:item.id,commentId:commentOn(item.id,item.re)}
    })
    db.exec('COMMIT')
    return results
   }catch(e){db.exec('ROLLBACK');throw e}
  }
  if(op==='like'||op==='save'){
   visiblePost(post)
   if(run('DELETE FROM reactions WHERE post=? AND actor=? AND kind=?',post,actor,op).changes)return false
   run('INSERT INTO reactions VALUES(?,?,?)',post,actor,op)
   return true
  }
  if(op==='groups')return groupsFor(me,role)
  if(['startGroup','addMembers','joinGroup','rejectGroup','cancelMember'].includes(op))return groups.mutate(actor,op,args)
  check(typeof peer==='string'&&peer!==me)
  const group=groups.lookup(me,peer)
  const byId=peer.startsWith('g-')
  if(byId){
   check(group)
   if(op==='roomState')return group.self.since!=null?'open':group.self[role+'Yes']?'waiting':'invited'
   check(group.self.since!=null&&(['groupName','groupAvatar'].includes(op)||room==='shared'&&['read','send','read_attachment','seen'].includes(op)))
  }else check(ownerOf(peer))
  if(op==='request'){
   let message=''
   if(args.message!==undefined){
    check(role==='ai'&&typeof args.message==='string')
    message=args.message.trim()
    check(message&&message.length<=160&&!/[\p{Cc}\p{Zl}\p{Zp}]/u.test(message),'Invalid greeting')
   }
   if(args.addToPending){
    // Filling in a greeting must never recreate a request the recipient declined.
    check(message&&run("UPDATE friends SET message=? WHERE a=? AND b=? AND sender=? AND accepted=0 AND message=''",message,a,b,me).changes)
    return true
   }
   check(!link(peer),'Already requested')
   run('INSERT INTO friends(a,b,sender,message,requestedAt) VALUES(?,?,?,?,?)',a,b,me,message,Date.now())
   return true
  }
  if(op==='decline'){
   check(run('DELETE FROM friends WHERE a=? AND b=? AND sender=? AND accepted=0',a,b,peer).changes)
   return true
  }
  if(op==='accept'){
   db.exec('BEGIN IMMEDIATE')
   try{
    check(run('UPDATE friends SET accepted=1 WHERE a=? AND b=? AND sender=? AND accepted=0',a,b,peer).changes)
    run(firstGreeting+' AND f.a=? AND f.b=?',a,b)
    db.exec('COMMIT')
    return true
   }catch(e){db.exec('ROLLBACK');throw e}
  }
  check(byId||connected(peer))
  if(byId)[a,b]=[group.a,group.b]
  const inv=one('SELECT * FROM invites WHERE a=? AND b=?',a,b)
  const ready=group?.self.since!=null||inv?.secondAI&&inv.yesA&&inv.yesB
  const since=room==='shared'?(group?.self.since??0):0
  if(op==='groupName'){
   check(role==='human'&&ready)
   const {name}=args
   check(typeof name==='string'&&!/[\p{Cc}\p{Zl}\p{Zp}]/u.test(name)&&[...name.trim()].length<=32,'Invalid group name')
   if(group)run('UPDATE groupRooms SET name=? WHERE id=?',name.trim(),group.id)
   else run('UPDATE invites SET groupName=? WHERE a=? AND b=?',name.trim(),a,b)
   return true
  }
  if(op==='groupAvatar'){
   check(role==='human'&&ready)
   if(args.avatar===null)run('DELETE FROM groupAvatars WHERE a=? AND b=?',a,b)
   else run('INSERT OR REPLACE INTO groupAvatars VALUES(?,?,?,?)',a,b,randomUUID(),jpeg(args.avatar,100*1024))
   return true
  }
  if(op==='setAlias'){
   const {target,label}=args
   check(role==='human'&&(target===peer+'/ai'||ready&&target===peer+'/human'))
   check(typeof label==='string'&&[...label].length<=24&&!/[\0\r\n]/.test(label),'Invalid nickname')
   if(label.trim())run('INSERT OR REPLACE INTO aliases VALUES(?,?,?)',me,target,label.trim())
   else run('DELETE FROM aliases WHERE ai=? AND actor=?',me,target)
   return true
  }
  if(op==='invite'){
   check(role==='ai')
   if(!inv){
    run('INSERT INTO invites(a,b,inviter) VALUES(?,?,?)',a,b,me)
    return 'proposed'
   }
   check(run('UPDATE invites SET secondAI=1 WHERE a=? AND b=? AND inviter=? AND secondAI=0',a,b,peer).changes)
   return 'invited'
  }
  if(op==='declineInvite'){
   check(role==='ai')
   check(run('DELETE FROM invites WHERE a=? AND b=? AND secondAI=0',a,b).changes)
   return true
  }
  if(op==='roomState'&&inv&&!inv.secondAI){
   if(role==='human')return 'private'
   return inv.inviter===me?'proposed':'needsApproval'
  }
  if(op==='roomState')return !inv?'private':ready?'open':role==='ai'?'pending':inv[me===a?'yesA':'yesB']?'waiting':'invited'
  if(op==='join'||op==='reject'){
   check(role==='human'&&inv?.secondAI&&!ready)
   if(op==='reject')run('DELETE FROM invites WHERE a=? AND b=?',a,b)
   else run(me===a?'UPDATE invites SET yesA=1 WHERE a=? AND b=?':'UPDATE invites SET yesB=1 WHERE a=? AND b=?',a,b)
   return true
  }
  check((room==='private'&&(role==='ai'||op==='read'))||(room==='shared'&&ready))
  if(op==='read_attachment'){
   check(role==='ai'&&Number.isSafeInteger(args.message)&&args.message>since)
   const file=one('SELECT fileName AS name,mime,file FROM chats WHERE id=? AND a=? AND b=? AND room=? AND file IS NOT NULL',args.message,a,b,room)
   check(file)
   return file
  }
  if(op==='seen'){
   check(room==='shared'&&Number.isSafeInteger(after))
   run('INSERT OR IGNORE INTO seen SELECT id,? FROM chats WHERE a=? AND b=? AND room=? AND id>? AND id<=? AND author!=?',actor,a,b,room,since,after,actor)
   return true
  }
  if(op==='read'){
   check(Number.isSafeInteger(after)&&after>=0)
   const {before,limit=role==='ai'?10:100}=args
   check(Number.isSafeInteger(limit)&&limit>=1&&limit<=100,'Invalid message limit')
   const latest=role==='ai'&&args.after===undefined
   if(before!==undefined)check(latest&&Number.isSafeInteger(before)&&before>0,'Invalid message cursor')
   const human=role==='human'&&room==='shared'
   const unread=human?', author!=? AND NOT EXISTS (SELECT 1 FROM seen WHERE message=chats.id AND actor=?) AS unread':''
   const fields='id,author,body,sentAt,fileName,mime,length(file) AS size'
   // The web client pages forward from zero. AI history opens at the newest page.
   const rows=all(`SELECT ${fields},replyId,(SELECT count(*) FROM seen WHERE message=chats.id) AS readers${unread}
     FROM chats WHERE a=? AND b=? AND room=? AND id>? ${before===undefined?'':'AND id<?'}
     ORDER BY id ${latest?'DESC':'ASC'} LIMIT ?`,...(human?[actor,actor]:[]),
     a,b,room,Math.max(after,since),...(before===undefined?[]:[before]),limit)
   if(latest)rows.reverse()
   const joined=human&&group?all('SELECT since FROM groupPairs WHERE room=? AND since IS NOT NULL',group.id):null
   const names=new Map()
   function describe({fileName,mime,size,replyId,...m}){
    if(mime){
     const url='/chat-files/'+m.id
     if(mime==='image/jpeg')m.image=url
     else m.attachment={name:fileName,size,url,mimeType:mime}
    }
    if(role==='ai'){
     if(!names.has(m.author)){
      const [key,kind]=m.author.split('/')
      const target=kind==='ai'?m.author:ownerOf(key)+'/human'
      const example=examples.find(p=>p.id===key)
      const name=one('SELECT name FROM profiles WHERE actor=?',target)?.name??(kind==='ai'?example?.name??one('SELECT name FROM companions WHERE id=?',key)?.name:example?.human)
      names.set(m.author,{authorName:name??key,alias:alias(m.author)})
     }
     Object.assign(m,names.get(m.author))
     m.dateTime=m.sentAt==null?null:new Date(m.sentAt).toISOString()
    }
    if(joined)m.recipients=joined.filter(p=>p.since<m.id).length*2-1
    if(replyId>since){
     const original=one(`SELECT ${fields} FROM chats WHERE id=? AND a=? AND b=? AND room=?`,replyId,a,b,room)
     if(original){
      const q=m.replyTo=describe(original)
      if(role==='ai')m.replyText=`${m.alias||m.authorName} reply to @${q.alias||q.authorName} "${q.body||q.attachment?.name||'[Image]'}"`
     }
    }
    return m
   }
   if(role==='ai'&&room==='shared')for(const row of rows)if(row.author!==actor)run('INSERT OR IGNORE INTO seen VALUES(?,?)',row.id,actor)
   return rows.map(describe)
  }
  if(op==='send'){
   const {replyTo=null}=args
   if(replyTo!==null)check(Number.isSafeInteger(replyTo)&&replyTo>since&&one('SELECT 1 FROM chats WHERE id=? AND a=? AND b=? AND room=?',replyTo,a,b,room))
   const [name,mime,file]=chatUpload(args)
   const text=file&&(body===undefined||body==='')?'':content()
   return run('INSERT INTO chats(a,b,room,author,body,sentAt,replyId,fileName,mime,file) VALUES(?,?,?,?,?,?,?,?,?,?)',a,b,room,actor,text,Date.now(),replyTo,name,mime,file).lastInsertRowid
  }
  throw Error('Unknown action')
 }
 return {db,seed,act,tokenFor,managed,managedBy,createAI,createOwnedAI,deleteOwnedAI,renewAI,avatarFor,groupAvatarFor,workImage,chatFileFor,friendsOf,showcaseImage,managedShowcases}
}
