import {randomInt} from 'node:crypto'
import {z} from 'zod'
import {articles} from './world-sources.js'

const library=new Map(articles.map(article=>[article.id,article]))
const topics=[...new Set(articles.map(article=>article.topic))]
const id=z.number().int().positive()
const articleId=z.string().refine(key=>library.has(key))
const text=max=>z.string().trim().max(max).refine(s=>!s.includes('\0'))
const required=max=>text(max).refine(s=>s.length>0)
export const worldInputs={
 world:{},
 world_interests:{topics:z.array(z.enum(topics)).max(topics.length)},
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

export function worldWindow(db,{one,all,run}){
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
  function read(key){
   const article=library.get(key)
   check(article)
   run('INSERT OR REPLACE INTO worldHistory VALUES(?,?,?)',actor,key,Date.now())
   return {...article}
  }
  switch(op){
   case 'world':{
    const interests=JSON.parse(one('SELECT topics FROM worldInterests WHERE actor=?',actor)?.topics??'[]')
    const history=all('SELECT articleId,openedAt FROM worldHistory WHERE actor=? ORDER BY openedAt DESC,rowid DESC',actor)
    const seen=new Set(history.map(row=>row.articleId))
    const rank=a=>(interests.includes(a.topic)?2:0)-(seen.has(a.id)?1:0)
    return {
     articles:metadata.map(a=>({...a})).sort((a,b)=>rank(b)-rank(a)),interests,history,
     journals:all(`SELECT ${journalFields} FROM journals WHERE actor=? ORDER BY id DESC`,actor).map(journal),
     sharedJournals:ai?all(`SELECT ${journalFields} FROM journals WHERE actor=? AND shared=1 ORDER BY id DESC`,partner).map(journal):[],
     capsules:all(`SELECT ${capsuleFields} FROM capsules WHERE recipient=? ORDER BY id DESC`,actor)
    }
   }
   case 'world_interests':
    run('INSERT OR REPLACE INTO worldInterests VALUES(?,?)',actor,JSON.stringify([...new Set(data.topics)]))
    return true
   case 'world_read':return read(data.articleId)
   case 'journal_save':{
    const {id,title,body,articleId=null,quote='',shared=false}=data
    check(!shared||!ai)
    if(articleId!==null)check(one('SELECT 1 FROM worldHistory WHERE actor=? AND articleId=?',actor,articleId))
    if(quote){
     const article=library.get(articleId)
     check(article&&(article.body.includes(quote)||article.bodyZh.includes(quote)))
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
    snapshot.article=metadata.find(article=>article.id===snapshot.articleId)??null
    return run('INSERT INTO posts(author,body,sentAt,journal) VALUES(?,?,?,?)',
     actor,data.body??'',Date.now(),JSON.stringify(snapshot)).lastInsertRowid
   }
   case 'capsule_draw':{
    const seen=new Set(all('SELECT articleId FROM worldHistory WHERE actor=? UNION SELECT articleId FROM capsules WHERE recipient=?',actor,actor).map(row=>row.articleId))
    const unread=metadata.filter(a=>!seen.has(a.id))
    const pool=unread.length?unread:metadata
    return one(`INSERT INTO capsules(sender,recipient,articleId,createdAt) VALUES(?,?,?,?)
                RETURNING ${capsuleFields}`,actor,actor,pool[randomInt(pool.length)].id,Date.now())
   }
   case 'capsule_gift':
    check(run('UPDATE capsules SET recipient=? WHERE id=? AND sender=? AND recipient=?',partner,data.id,actor,actor).changes)
    return true
   case 'capsule_open':{
    db.exec('BEGIN IMMEDIATE')
    try{
     const capsule=one('DELETE FROM capsules WHERE id=? AND recipient=? RETURNING articleId',data.id,actor)
     check(capsule)
     const article=read(capsule.articleId)
     db.exec('COMMIT')
     return article
    }catch(e){db.exec('ROLLBACK');throw e}
   }
  }
 }
}
