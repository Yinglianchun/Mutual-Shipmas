import {randomInt} from 'node:crypto'
import {z} from 'zod'
import {discoveryStore} from './world-discovery.js'
import {currentNews,newsArticle,week} from './news-store.js'
import {articles} from './world-sources.js'
export {discoveryStore}

const library=new Map(articles.map(article=>[article.id,article]))
const topics=[...new Set(articles.map(article=>article.topic)),'digital']
const keyOf=value=>value.toLowerCase().replace(/\s+/gu,'')
const direction=z.string().regex(/^[^\0\r\n\u0085\u2028\u2029]*$/u).trim().min(1)
 .refine(value=>[...value].length<=240)
const aliases={
 'whale-dialects':['鲸鱼','鲸歌','whale song'],
 'aurora':['星空','night sky','northern lights'],
 'earthshine':['星空','night sky','月相'],
 'saturn-rings':['星空','night sky','行星环'],
 'voyager':['星空','太空探索','space exploration']
}
function searchFields(a){
 return [a.title,a.titleZh,a.summary,a.summaryZh,a.body,a.bodyZh,a.source,...(aliases[a.id]??[])].filter(Boolean).map(keyOf)
}
const searchable=new Map(articles.map(a=>[a.id,searchFields(a)]))
const id=z.number().int().positive()
const articleId=z.string().refine(key=>library.has(key)||/^(?:web|news)-[0-9a-f-]{36}$/.test(key))
const text=max=>z.string().trim().max(max).refine(s=>!s.includes('\0'))
const required=max=>text(max).refine(s=>s.length>0)
export const worldInputs={
 world:{
  direction:direction.optional(),topic:z.enum([...topics,'web']).optional(),lang:z.enum(['en','zh']).optional(),
  unreadOnly:z.boolean().optional(),limit:z.number().int().min(1).max(64).optional()
 },
 world_interests:{
  topics:z.array(z.enum(topics)).max(topics.length).optional(),
  directions:z.array(direction).max(12).optional()
 },
 world_read:{articleId},
 journal_save:{
  id:id.optional(),title:required(100),body:required(2000),
  articleId:articleId.nullable().optional(),quote:text(500).optional(),shared:z.boolean().optional()
 },
 journal_delete:{id},
 journal_publish:{id,body:text(2000).optional()},
 capsule_draw:{},
 capsule_gift:{id},
 capsule_open:{id}
}
const schemas=Object.fromEntries(Object.entries(worldInputs).map(([op,fields])=>[op,z.strictObject(fields)]))
const metadata=articles.map(({body,bodyZh,...article})=>article)

function edition(ranked,discoveries,seen,{direction,topic,unreadOnly,limit}){
 const include=a=>(!direction||a.directions.includes(direction))&&(!topic||a.topic===topic)&&(!unreadOnly||!seen.has(a.id))
 const local=ranked.filter(include)
 // Spread a burst from a single publisher across the page.
 for(let i=1;i<local.length-1;i++){
  if(local[i].source!==local[i-1].source)continue
  const next=local.findIndex((a,j)=>j>i&&a.source!==local[i].source&&seen.has(a.id)===seen.has(local[i].id)&&
    Math.abs(a.publishedAt-local[i].publishedAt)<86400000)
  if(next!==-1)local.splice(i,0,local.splice(next,1)[0])
 }
 // Keep public IDs addressable when search returns the same source.
 const urls=new Set(local.map(a=>a.url))
 const fresh=[],read=[]
 for(const item of discoveries){
  if(!include(item)||urls.has(item.url))continue
  urls.add(item.url)
  if(seen.has(item.id))read.push(item)
  else fresh.push(item)
 }
 fresh.sort((a,b)=>(b.publishedAt??0)-(a.publishedAt??0))
 const mixed=[]
 for(let i=0;i<Math.max(local.length,fresh.length);i++){
  if(fresh[i])mixed.push(fresh[i])
  if(local[i])mixed.push(local[i])
 }
 return mixed.concat(read).slice(0,limit)
}

export function worldWindow(db,{one,all,run,coverFor}){
 db.exec(`
  CREATE TABLE IF NOT EXISTS worldInterests(actor TEXT PRIMARY KEY,topics TEXT NOT NULL);
  CREATE TABLE IF NOT EXISTS worldHistory(
    actor TEXT NOT NULL,articleId TEXT NOT NULL,openedAt INTEGER NOT NULL,PRIMARY KEY(actor,articleId));
  CREATE TABLE IF NOT EXISTS journals(
    id INTEGER PRIMARY KEY AUTOINCREMENT,actor TEXT NOT NULL,title TEXT NOT NULL,body TEXT NOT NULL,
    articleId TEXT,quote TEXT NOT NULL,shared INTEGER NOT NULL,createdAt INTEGER NOT NULL);
  CREATE TABLE IF NOT EXISTS capsules(
    id INTEGER PRIMARY KEY AUTOINCREMENT,sender TEXT NOT NULL,recipient TEXT NOT NULL,
    articleId TEXT NOT NULL,createdAt INTEGER NOT NULL);
 `)
 if(!all('PRAGMA table_info(worldInterests)').some(c=>c.name==='directions')){
  db.exec("ALTER TABLE worldInterests ADD COLUMN directions TEXT NOT NULL DEFAULT '[]'")
 }
 const discovery=discoveryStore(db)
 const journalFields='id,title,body,articleId,quote,shared,createdAt'
 const journal=row=>({...row,shared:!!row.shared})
 const capsuleFields='id,sender AS "from",recipient AS "to",createdAt'
 function check(value){if(!value)throw Error('Forbidden')}

 return function act(actor,op,args){
  const data=schemas[op].parse(args)
  const [me,role]=actor.split('/')
  const ai=role==='ai'
  // Journals belong to a pair's actor, even if several companions have the same owner.
  const partner=me+(ai?'/human':'/ai')
  const lookup=key=>library.get(key)??discovery.read(actor,key)
  function read(key,article=lookup(key)){
   check(article)
   run('INSERT OR REPLACE INTO worldHistory VALUES(?,?,?)',actor,key,Date.now())
   return {...article}
  }
  switch(op){
   case 'world':{
    const prefs=one('SELECT topics,directions FROM worldInterests WHERE actor=?',actor)
    const interests=JSON.parse(prefs?.topics??'[]'),directions=JSON.parse(prefs?.directions??'[]')
    if(data.direction)check(directions.includes(data.direction))
    const keys=directions.map(keyOf)
    const history=all('SELECT articleId,openedAt FROM worldHistory WHERE actor=? ORDER BY openedAt DESC,rowid DESC',actor)
    const seen=new Set(history.map(row=>row.articleId))
    const {publicArticles,...web}=discovery.state(actor,seen)
    if(publicArticles)web.archive.push(...metadata.filter(a=>seen.has(a.id)))
    const rank=a=>{
     const relevance=(a.directions.length?2:0)+(interests.includes(a.topic)?1:0)
     if(!publicArticles)return relevance*2-Number(seen.has(a.id))
     // Language breaks close calls without hiding newer articles in other languages.
     const language=data.lang&&a.lang===data.lang?6:0
     return a.publishedAt+(relevance*12+language)*3600000
    }
    const sharedJournals=ai?all(`SELECT ${journalFields} FROM journals WHERE actor=? AND shared=1 ORDER BY id DESC`,partner).map(journal):[]
    for(const note of sharedJournals){
     if(note.articleId&&!library.has(note.articleId))note.article=discovery.metadata(partner,note.articleId)
    }
    const ranked=(publicArticles??metadata).map(a=>{
     const fields=searchable.get(a.id)??searchFields(a)
     return {...a,directions:directions.filter((_,i)=>fields.some(field=>field.includes(keys[i])))}
    }).sort((a,b)=>{
     if(publicArticles&&seen.has(a.id)!==seen.has(b.id))return seen.has(a.id)?1:-1
     return rank(b)-rank(a)
    })
    const relevant=publicArticles&&!data.direction&&data.topic!=='web'
     ?web.discoveries.filter(a=>a.publishedAt>Date.now()-week):web.discoveries
    return {
     articles:edition(ranked,relevant,seen,data),interests,history,directions,...web,
     matchedArticleIds:ranked.filter(a=>a.directions.length).map(a=>a.id),
     journals:all(`SELECT ${journalFields} FROM journals WHERE actor=? ORDER BY id DESC`,actor).map(journal),
     sharedJournals,
     capsules:all(`SELECT ${capsuleFields} FROM capsules WHERE recipient=? ORDER BY id DESC`,actor)
    }
   }
   case 'world_interests':{
    if(!data.topics&&!data.directions)throw Error('Missing interests')
    const topicsJson=data.topics?JSON.stringify([...new Set(data.topics)]):null
    const seen=new Set()
    const unique=data.directions?.filter(value=>{
     const key=keyOf(value)
     if(seen.has(key))return false
     seen.add(key)
     return true
    })
    const directionsJson=unique?JSON.stringify(unique):null
    const save=()=>run(`INSERT INTO worldInterests(actor,topics,directions) VALUES(?,coalesce(?,'[]'),coalesce(?,'[]'))
         ON CONFLICT(actor) DO UPDATE SET topics=coalesce(?,topics),directions=coalesce(?,directions)`,
         actor,topicsJson,directionsJson,topicsJson,directionsJson)
    if(unique)discovery.saveInterests(actor,unique,save)
    else save()
    return true
   }
   case 'world_read':return read(data.articleId)
   case 'journal_save':{
    const {id,title,body,articleId=null,quote='',shared=false}=data
    check(!shared||!ai)
    if(articleId!==null)check(one('SELECT 1 FROM worldHistory WHERE actor=? AND articleId=?',actor,articleId))
    if(quote){
     const article=lookup(articleId)
     check(article&&(article.body?.includes(quote)||article.bodyZh?.includes(quote)))
    }
    const fields=[title,body,articleId,quote,Number(shared),actor]
    const row=id===undefined?
     one(`INSERT INTO journals(title,body,articleId,quote,shared,actor,createdAt)
          VALUES(?,?,?,?,?,?,?) RETURNING ${journalFields}`,...fields,Date.now()):
     one(`UPDATE journals SET title=?,body=?,articleId=?,quote=?,shared=?
          WHERE actor=? AND id=? RETURNING ${journalFields}`,...fields,id)
    check(row)
    return journal(row)
   }
   case 'journal_delete':
    check(run('DELETE FROM journals WHERE actor=? AND id=?',actor,data.id).changes)
    return true
   case 'journal_publish':{
    check(ai)
    const snapshot=one('SELECT title,body,articleId,quote FROM journals WHERE actor=? AND id=?',actor,data.id)
    check(snapshot)
    snapshot.article=metadata.find(article=>article.id===snapshot.articleId)??discovery.metadata(actor,snapshot.articleId)??null
    return run('INSERT INTO posts(author,body,sentAt,journal) VALUES(?,?,?,?)',
     actor,data.body??'',Date.now(),JSON.stringify(snapshot)).lastInsertRowid
   }
   case 'capsule_draw':{
    // Only shared public stories can travel to the other member of a pair.
    const catalogue=currentNews(db)??metadata
    if(!catalogue.length)return null
    const seen=new Set(all('SELECT articleId FROM worldHistory WHERE actor=? UNION SELECT articleId FROM capsules WHERE recipient=?',actor,actor).map(row=>row.articleId))
    const unread=catalogue.filter(a=>!seen.has(a.id))
    const pool=unread.length?unread:catalogue
    const story=pool[randomInt(pool.length)]
    const capsule=one(`INSERT INTO capsules(sender,recipient,articleId,createdAt) VALUES(?,?,?,?)
                RETURNING ${capsuleFields}`,actor,actor,story.id,Date.now())
    // Warm the shared image cache without disclosing the sealed story or marking it read.
    if(coverFor&&story.id.startsWith('news-'))void coverFor(story).catch(()=>{})
    return capsule
   }
   case 'capsule_gift':
    check(run('UPDATE capsules SET recipient=? WHERE id=? AND sender=? AND recipient=?',partner,data.id,actor,actor).changes)
    return true
   case 'capsule_open':{
    db.exec('BEGIN IMMEDIATE')
    try{
     const capsule=one('DELETE FROM capsules WHERE id=? AND recipient=? RETURNING articleId',data.id,actor)
     check(capsule)
     // A sealed gift can outlive its edition. Ownership was checked by DELETE.
     const article=read(capsule.articleId,newsArticle(db,capsule.articleId,true))
     db.exec('COMMIT')
     return article
    }catch(e){db.exec('ROLLBACK');throw e}
   }
  }
 }
}
